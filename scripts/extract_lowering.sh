#!/usr/bin/env bash
# =============================================================================
# Mojo 커널의 KGEN 내부 lowering 단계 추출 (lit → pop → ptx)
#
# 원리: Mojo는 표준 C++ mlir::PassManager::run으로 pass를 돌린다. 각 PM.run
#   진입 시 rsi=대상 module 포인터. 이를 mlirOperationDump(C API)로 덤프하면
#   그 시점 IR을 얻는다. PM.run마다 덤프해 커널 담은 module을 시간순 수집.
#
# 필수: 컴파일 캐시를 비운다(캐시 있으면 pass 안 돌고 캐시 결과만 씀).
#   앵커 주소(PM.run, mlirOperationDump)는 바이너리에서 자동 탐색(버전 무관).
#
# 사용법: ./extract_lowering.sh [--emission <kind>] <kernel.mojo> <out_dir> [kernel_fn_name]
#   --emission: asm | llvm | llvm-opt | object | llvm-bitcode | llvm-opt-bitcode
# =============================================================================
set -uo pipefail

EMISSION=""
if [ "${1:-}" = "--emission" ]; then EMISSION="${2:?--emission 값을 지정하세요}"; shift 2; fi

KERNEL_SRC="${1:?사용법: $0 [--emission <kind>] <kernel.mojo> <out_dir> [kernel_fn_name]}"
OUT_DIR="${2:?출력 디렉토리를 지정하세요}"
KFN="${3:-vadd}"

# --emission 이 주어지면 커널 소스의 emission_kind="..." 를 바꾼 사본으로 추적한다.
# 유효값: asm | llvm | llvm-opt | object | llvm-bitcode | llvm-opt-bitcode
# (lit/pop/kgen은 dialect 이름이지 emission 대상이 아니라 컴파일러가 거부한다.)
if [ -n "$EMISSION" ]; then
  case "$EMISSION" in
    asm|llvm|llvm-opt|object|llvm-bitcode|llvm-opt-bitcode) ;;
    *) echo "ERROR: 지원하지 않는 emission_kind: $EMISSION"; exit 1 ;;
  esac
  if ! grep -q 'emission_kind="[a-z-]*"' "$KERNEL_SRC"; then
    echo "ERROR: $KERNEL_SRC 에 emission_kind=\"...\" 가 없어 --emission 을 적용할 수 없음"; exit 1
  fi
  # 주의: 임시 파일의 basename이 곧 Mojo 모듈명이 되고, 그게 커널 심볼
  # mangling에 들어간다. 파일명을 바꾸면 emission 간 IR 비교가 이름 차이로
  # 오염된다(파이프라인 차이처럼 보임). 임시 "디렉토리"를 쓰고 basename은
  # 원본 그대로 유지한다.
  _SRC_ORIG="$KERNEL_SRC"
  _EMIT_DIR="$(mktemp -d /tmp/kern_emit.XXXXXX)"
  KERNEL_SRC="$_EMIT_DIR/$(basename "$_SRC_ORIG")"
  sed "s/emission_kind=\"[a-z-]*\"/emission_kind=\"$EMISSION\"/" "$_SRC_ORIG" > "$KERNEL_SRC"
  echo "[*] emission_kind=$EMISSION 로 추적 (원본: $_SRC_ORIG)"
fi

MOJO_ROOT="${MOJO_ROOT:?MOJO_ROOT를 Mojo 설치 경로(bin/, lib/ 포함)로 지정하세요}"
# 1.0.0b2는 bin/mojo(래퍼) + bin/mojo.real(실제 컴파일러) 구성이고,
# 1.0.0b3부터는 bin/mojo 자체가 실제 컴파일러다. mojo.real이 있으면 그걸,
# 없으면 bin/mojo를 쓰되 MLIR C API 심볼 유무로 실제 컴파일러인지 검증한다.
BIN="$MOJO_ROOT/bin/mojo.real"; [ -x "$BIN" ] || BIN="$MOJO_ROOT/bin/mojo"
[ -x "$BIN" ] || { echo "ERROR: 실행 가능한 mojo 바이너리 없음: $MOJO_ROOT/bin/"; exit 1; }
if ! nm -D "$BIN" 2>/dev/null | grep -q ' mlirOperationDump$'; then
  echo "ERROR: $BIN 에 MLIR C API 심볼(mlirOperationDump)이 없습니다."
  echo "       래퍼 스크립트를 가리켰거나 지원되지 않는 빌드입니다."
  exit 1
fi
export LD_LIBRARY_PATH="$MOJO_ROOT/lib"
export MODULAR_MOJO_MAX_PACKAGE_ROOT="$MOJO_ROOT"
export MODULAR_MOJO_MAX_IMPORT_PATH="$MOJO_ROOT/lib/mojo"
export MODULAR_MOJO_MAX_DRIVER_PATH="$BIN"
export MODULAR_HOME="$MOJO_ROOT"

CACHE_DIR="$(mktemp -d /tmp/mojo_nocache.XXXXXX)"
export MODULAR_CACHE_DIR="$CACHE_DIR"
rm -rf "$HOME/.cache/modular/.mojo_cache" 2>/dev/null || true
DUMPDIR="$(mktemp -d /tmp/pmdumps.XXXXXX)"
GDB_SCRIPT="$(mktemp /tmp/extract.XXXXXX.gdb)"
TMP_EMIT_DIR="${_EMIT_DIR:-}"
trap 'rm -rf "$CACHE_DIR" "$DUMPDIR" "$GDB_SCRIPT"; [ -n "$TMP_EMIT_DIR" ] && rm -rf "$TMP_EMIT_DIR"' EXIT

mkdir -p "$OUT_DIR"
echo "[*] 바이너리: $BIN"
echo "[*] 커널: $KERNEL_SRC  (함수 필터: $KFN)"
echo "[*] 앵커 자동 탐색 중..."

read PM_RUN_VA DUMP_VA < <(python3 - "$BIN" <<'PYEOF'
import sys, subprocess, struct, re
from capstone import Cs, CS_ARCH_X86, CS_MODE_64
BIN=sys.argv[1]; data=open(BIN,'rb').read()
def nm_va(sym):
    out=subprocess.run("nm -D %s | grep ' %s$'"%(BIN,sym),shell=True,
                       capture_output=True).stdout.decode().strip()
    if not out: raise SystemExit("ERROR: 심볼 %s 를 찾을 수 없음 (%s)"%(sym,BIN))
    return int(out.split()[0],16)
# VA -> 파일 오프셋 변환은 ELF program header를 직접 파싱해서 구한다.
# (readelf/objdump 같은 외부 도구에 의존하지 않는다. 예전 구현은 readelf가
#  없으면 b2 전용 주소로 조용히 폴백해서, 다른 빌드에서 breakpoint가 빗나가도
#  아무 경고 없이 잘못된 결과를 냈다. 하드코딩 폴백은 제거했다.)
def load_segments():
    assert data[:4]==b'\x7fELF' and data[4]==2, "64-bit ELF이 아님"
    e_phoff, = struct.unpack_from('<Q', data, 0x20)
    e_phentsize, e_phnum = struct.unpack_from('<HH', data, 0x36)
    segs=[]
    for i in range(e_phnum):
        off=e_phoff+i*e_phentsize
        p_type, = struct.unpack_from('<I', data, off)
        if p_type!=1: continue   # PT_LOAD
        p_offset,p_vaddr = struct.unpack_from('<QQ', data, off+0x08)
        p_filesz, = struct.unpack_from('<Q', data, off+0x20)
        segs.append((p_vaddr,p_offset,p_filesz))
    return segs
SEGS=load_segments()
def va2fo(va):
    for p_vaddr,p_offset,p_filesz in SEGS:
        if p_vaddr <= va < p_vaddr+p_filesz:
            return p_offset+(va-p_vaddr)
    raise SystemExit("ERROR: VA %#x 가 어떤 PT_LOAD 세그먼트에도 없음"%va)
dump_va=nm_va("mlirOperationDump"); runonop=nm_va("mlirPassManagerRunOnOp")
md=Cs(CS_ARCH_X86,CS_MODE_64); pm_run=None
for insn in md.disasm(data[va2fo(runonop):va2fo(runonop)+200],runonop):
    if insn.mnemonic in ('call','jmp') and insn.bytes[0] in (0xe8,0xe9):
        pm_run=insn.address+insn.size+struct.unpack('<i',insn.bytes[1:5])[0]; break
    if insn.mnemonic=='ret': break
if pm_run is None:
    raise SystemExit("ERROR: mlirPassManagerRunOnOp 에서 PassManager::run 호출을 "
                     "찾지 못함 (이 빌드에서 thunk 구조가 바뀌었을 수 있음)")
print(hex(pm_run), hex(dump_va))
PYEOF
)
echo "    PM.run VA=$PM_RUN_VA  mlirOperationDump VA=$DUMP_VA"

# --- gdb 드라이버: python 본문은 따옴표 heredoc으로 보호, 파라미터만 sed 주입 ---
cat > "$GDB_SCRIPT" <<'GDBEOF'
set pagination off
set disable-randomization on
set follow-fork-mode parent
set unwindonsignal on
python
import gdb, os
KFN       = "@@KFN@@"
DUMPDIR   = "@@DUMPDIR@@"
BINNAME   = "@@BINNAME@@"   # b2: mojo.real / b3+: mojo
PM_RUN_VA = int("@@PM_RUN_VA@@", 16)
DUMP_VA   = int("@@DUMP_VA@@", 16)

def dump(ptr, path, dump_rt):
    # scheduler-locking: Mojo 1.0.0b3부터 PassManager가 여러 스레드에서 돈다.
    # inferior call(dup/open/dump) 도중 다른 스레드가 같은 breakpoint를 때리면
    # gdb가 "The program stopped in another thread while making a function call"
    # 로 그 호출을 폐기하고 세션이 사실상 죽는다(그러면 lit 단계 하나만 나옴).
    # 덤프하는 동안은 현재 스레드만 돌도록 잠근다.
    gdb.execute("set scheduler-locking on")
    try:
        saved=int(gdb.parse_and_eval("(int)dup(2)"))
        try: fd=int(gdb.parse_and_eval('(int)open("%s",577,420)'%path))
        except gdb.error: return 0
        gdb.parse_and_eval("(int)dup2(%d,2)"%fd)
        ok=True
        try: gdb.execute("call (void)((void(*)(long))%#x)(%#x)"%(dump_rt,ptr))
        except gdb.error: ok=False
        gdb.parse_and_eval("(int)dup2(%d,2)"%saved); gdb.parse_and_eval("(int)close(%d)"%fd)
        return os.path.getsize(path) if (ok and os.path.exists(path)) else 0
    finally:
        gdb.execute("set scheduler-locking off")

def exec_seg_base():
    # ELF PIE load base = 파일 오프셋 0x0인 매핑의 시작 주소.
    # (VA는 ELF 기준이므로 런타임주소 = base + VA)
    maps=gdb.execute("info proc mappings", to_string=True)
    cands=[]
    for line in maps.splitlines():
        p=line.split()
        if len(p)>=6 and os.path.basename(p[-1])==BINNAME:
            start=int(p[0],16); off=int(p[3],16)
            cands.append((start,off))
    # off==0 매핑 우선
    for start,off in cands:
        if off==0: return start
    # 없으면 가장 낮은 주소 - 그 off
    if cands:
        cands.sort()
        return cands[0][0]-cands[0][1]
    return 0

gdb.execute("starti")
base=exec_seg_base()
pm_run_rt=base+PM_RUN_VA; dump_rt=base+DUMP_VA
gdb.write("base=%#x PM.run_rt=%#x dump_rt=%#x\n"%(base,pm_run_rt,dump_rt), gdb.STDERR)
gdb.execute("break *%#x"%pm_run_rt)

n=0; saved=0
gdb.execute("continue")
while n<400:
    try: pc=int(gdb.parse_and_eval("$pc"))
    except gdb.error: break
    if pc!=pm_run_rt: break
    n+=1
    rsi=int(gdb.parse_and_eval("$rsi"))
    if 0x555555554000<=rsi<0x800000000000:
        tmp=os.path.join(DUMPDIR,"pm_%03d.mlir"%n)
        sz=dump(rsi,tmp,dump_rt)
        keep=False
        if sz>200:
            with open(tmp,errors="replace") as f: txt=f.read()
            if KFN in txt:
                keep=True; saved+=1
                gdb.write("PM#%d saved sz=%d\n"%(n,sz), gdb.STDERR)
        if not keep and os.path.exists(tmp):
            os.remove(tmp)
    try: gdb.execute("continue")
    except gdb.error: break
gdb.write("DONE: %d개 %s-포함 module 저장\n"%(saved,KFN), gdb.STDERR)
gdb.execute("quit 0")
end
GDBEOF

# 파라미터 주입
sed -i "s|@@KFN@@|$KFN|g; s|@@DUMPDIR@@|$DUMPDIR|g; s|@@BINNAME@@|$(basename "$BIN")|g; s|@@PM_RUN_VA@@|$PM_RUN_VA|g; s|@@DUMP_VA@@|$DUMP_VA|g" "$GDB_SCRIPT"

echo "[*] gdb 추적 (캐시 비활성)..."
timeout 400 gdb -batch -x "$GDB_SCRIPT" --args "$BIN" run "$KERNEL_SRC" 2>&1 \
  | grep -iE "base=|PM#|DONE" || true

echo "[*] 단계 정리..."
python3 - "$DUMPDIR" "$OUT_DIR" "$KFN" "$KERNEL_SRC" <<'PYEOF'
import sys, os, re, glob
dumpdir,outdir,kfn,ksrc=sys.argv[1],sys.argv[2],sys.argv[3],sys.argv[4]
files=sorted(glob.glob(os.path.join(dumpdir,"pm_*.mlir")),
             key=lambda p:int(re.search(r'pm_(\d+)',p).group(1)))
def op_block(d, m):
    """헤더 매치 m 이 속한 op 전체를 들여쓰기 기준으로 잘라낸다.

    MLIR pretty-print는 op를 일정 들여쓰기로 찍고 같은 들여쓰기의 '}'로 닫는다.
    (예전 구현은 '.*?lit\\.end_fn' 같은 non-greedy 정규식으로 끊어서 토큰 한가운데가
     잘린 조각이 나오기도 했다 — 커밋된 b2의 2_kgen_generator.mlir이 그 예로,
     '!kgen.po' 에서 끊겨 있다.)
    """
    ls = d.rfind('\n', 0, m.start()) + 1
    indent = len(d[ls:]) - len(d[ls:].lstrip())
    close = '\n' + ' '*indent + '}'
    e = d.find(close, m.end())
    return d[ls:e+len(close)] if e >= 0 else None

def kbody(d):
    # 커널이 나타나는 형태들. 시간순 lowering 순서대로 시도한다.
    #   1) lit.fn                    — 초기 lit
    #   2) kgen.generator export @"<module>::<fn>("  — comptime generator 래핑
    #      (b2/b3 공통. 스크립트 초기 버전은 generic 형태 '"kgen.generator"()' 만
    #       찾아서 이 단계를 통째로 놓쳤다.)
    #   3) kgen.func                 — 완전 lowering된 pop 형태
    pats = [r'lit\.fn @"%s\(' % re.escape(kfn),
            r'kgen\.generator export @"[^"]*::%s\(' % re.escape(kfn),
            r'kgen\.func[^\n]*%s' % re.escape(kfn).replace('_', '.')]
    for pat in pats:
        m = re.search(pat, d)
        if m:
            b = op_block(d, m)
            if b: return b
    return None
def prof(b):
    c={}
    for x in re.findall(r'\b(lit|pop|kgen|hlcf|llvm|nvvm|scf|cf|arith|index)\.',b):c[x]=c.get(x,0)+1
    return " ".join("%s:%d"%(k,v) for k,v in sorted(c.items(),key=lambda y:-y[1])[:6])
# 커널 본체(body)를 실제 담은 module만 단계로 채택. 
# body 못 뽑은 module(=stdlib 헬퍼 등 잡음)은 제외.
# 단, 커널 함수명이 def로 정의된 초기 lit도 body로 잡히므로 그건 포함됨.
stages=[]; prev=None
for f in files:
    d=open(f,errors="replace").read()
    b=kbody(d)
    if not b:
        continue   # 커널 본체 없는 module은 스킵
    p=prof(b)
    if p!=prev:
        stages.append((f,b,p,len(d))); prev=p
os.makedirs(outdir,exist_ok=True); man=[]
# stage_00 = 입력 Mojo 소스 그대로. 체인을 source -> lit -> pop -> ... 로 완결시킨다.
src=open(ksrc,errors="replace").read()
open(os.path.join(outdir,"stage_00_source.mojo"),"w").write(src)
man.append("stage_00 | Mojo source (input)")
for i,(f,b,p,tot) in enumerate(stages,1):
    open(os.path.join(outdir,"stage_%02d.mlir"%i),"w").write(b)
    man.append("stage_%02d | %s"%(i,p))
open(os.path.join(outdir,"STAGES.txt"),"w").write(
    "커널 %s의 KGEN 내부 lowering 단계 (시간순)\n"%kfn+"="*60+"\n\n"+"\n".join(man)+"\n")
print("\n".join(man)); print("\n[*] %d개 단계(+소스) -> %s"%(len(stages),outdir))
PYEOF

echo "[*] LLVM/PTX emit 보완..."
TMP_LLVM="$(mktemp --suffix=.mojo)"
sed 's/emission_kind="asm"/emission_kind="llvm"/' "$KERNEL_SRC" > "$TMP_LLVM" 2>/dev/null || cp "$KERNEL_SRC" "$TMP_LLVM"
rm -rf "${MODULAR_CACHE_DIR:?}/"* 2>/dev/null || true
timeout 120 "$BIN" run "$TMP_LLVM" 2>/dev/null > "$OUT_DIR/emit_llvm.ll" || echo "  (llvm emit 스킵)"
rm -rf "${MODULAR_CACHE_DIR:?}/"* 2>/dev/null || true
timeout 120 "$BIN" run "$KERNEL_SRC" 2>/dev/null > "$OUT_DIR/emit_ptx.ptx" || echo "  (ptx emit 스킵)"
rm -f "$TMP_LLVM"

echo ""
echo "[완료] 결과: $OUT_DIR/"
echo "  stage_NN.mlir : KGEN 내부 단계별 커널 IR"
echo "  STAGES.txt    : 단계 목록/프로파일"
echo "  emit_llvm.ll / emit_ptx.ptx : 표준 emit 참고본"
