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
# 사용법: ./extract_lowering.sh <kernel.mojo> <out_dir> [kernel_fn_name]
# =============================================================================
set -uo pipefail

KERNEL_SRC="${1:?사용법: $0 <kernel.mojo> <out_dir> [kernel_fn_name]}"
OUT_DIR="${2:?출력 디렉토리를 지정하세요}"
KFN="${3:-vadd}"

MOJO_ROOT="${MOJO_ROOT:-/home/claude/mojo_b2/final/modular}"
BIN="$MOJO_ROOT/bin/mojo.real"; [ -x "$BIN" ] || BIN="$MOJO_ROOT/bin/mojo"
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
trap 'rm -rf "$CACHE_DIR" "$DUMPDIR" "$GDB_SCRIPT"' EXIT

mkdir -p "$OUT_DIR"
echo "[*] 바이너리: $BIN"
echo "[*] 커널: $KERNEL_SRC  (함수 필터: $KFN)"
echo "[*] 앵커 자동 탐색 중..."

read PM_RUN_VA DUMP_VA < <(python3 - "$BIN" <<'PYEOF'
import sys, subprocess, struct, re
from capstone import Cs, CS_ARCH_X86, CS_MODE_64
BIN=sys.argv[1]; data=open(BIN,'rb').read()
def nm_va(sym):
    out=subprocess.check_output("nm -D %s | grep ' %s$'"%(BIN,sym),shell=True).decode()
    return int(out.split()[0],16)
text_va=text_fo=None
for line in subprocess.check_output("readelf -lW %s"%BIN,shell=True).decode().splitlines():
    m=re.search(r'LOAD\s+(0x[0-9a-f]+)\s+(0x[0-9a-f]+)\s+0x[0-9a-f]+\s+0x[0-9a-f]+\s+0x[0-9a-f]+\s+R E',line)
    if m: text_fo=int(m.group(1),16); text_va=int(m.group(2),16); break
if text_va is None: text_va,text_fo=0x3e6f280,0x3e6e280
def va2fo(va): return text_fo+(va-text_va)
dump_va=nm_va("mlirOperationDump"); runonop=nm_va("mlirPassManagerRunOnOp")
md=Cs(CS_ARCH_X86,CS_MODE_64); pm_run=None
for insn in md.disasm(data[va2fo(runonop):va2fo(runonop)+200],runonop):
    if insn.mnemonic in ('call','jmp') and insn.bytes[0] in (0xe8,0xe9):
        pm_run=insn.address+insn.size+struct.unpack('<i',insn.bytes[1:5])[0]; break
    if insn.mnemonic=='ret': break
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
PM_RUN_VA = int("@@PM_RUN_VA@@", 16)
DUMP_VA   = int("@@DUMP_VA@@", 16)

def dump(ptr, path, dump_rt):
    saved=int(gdb.parse_and_eval("(int)dup(2)"))
    try: fd=int(gdb.parse_and_eval('(int)open("%s",577,420)'%path))
    except gdb.error: return 0
    gdb.parse_and_eval("(int)dup2(%d,2)"%fd)
    ok=True
    try: gdb.execute("call (void)((void(*)(long))%#x)(%#x)"%(dump_rt,ptr))
    except gdb.error: ok=False
    gdb.parse_and_eval("(int)dup2(%d,2)"%saved); gdb.parse_and_eval("(int)close(%d)"%fd)
    return os.path.getsize(path) if (ok and os.path.exists(path)) else 0

def exec_seg_base():
    # ELF PIE load base = 파일 오프셋 0x0인 매핑의 시작 주소.
    # (VA는 ELF 기준이므로 런타임주소 = base + VA)
    maps=gdb.execute("info proc mappings", to_string=True)
    cands=[]
    for line in maps.splitlines():
        p=line.split()
        if len(p)>=6 and p[-1].endswith("mojo.real"):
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
        if sz>200:
            with open(tmp,errors="replace") as f: txt=f.read()
            if KFN in txt:
                saved+=1
                gdb.write("PM#%d saved sz=%d\n"%(n,sz), gdb.STDERR)
            else:
                os.remove(tmp)
    try: gdb.execute("continue")
    except gdb.error: break
gdb.write("DONE: %d개 %s-포함 module 저장\n"%(saved,KFN), gdb.STDERR)
gdb.execute("quit 0")
end
GDBEOF

# 파라미터 주입
sed -i "s|@@KFN@@|$KFN|g; s|@@DUMPDIR@@|$DUMPDIR|g; s|@@PM_RUN_VA@@|$PM_RUN_VA|g; s|@@DUMP_VA@@|$DUMP_VA|g" "$GDB_SCRIPT"

echo "[*] gdb 추적 (캐시 비활성)..."
timeout 400 gdb -batch -x "$GDB_SCRIPT" --args "$BIN" run "$KERNEL_SRC" 2>&1 \
  | grep -iE "base=|PM#|DONE" || true

echo "[*] 단계 정리..."
python3 - "$DUMPDIR" "$OUT_DIR" "$KFN" <<'PYEOF'
import sys, os, re, glob
dumpdir,outdir,kfn=sys.argv[1],sys.argv[2],sys.argv[3]
files=sorted(glob.glob(os.path.join(dumpdir,"pm_*.mlir")),
             key=lambda p:int(re.search(r'pm_(\d+)',p).group(1)))
def kbody(d):
    for pat in [r'lit\.fn @"%s\('%kfn+r'.*?lit\.end_fn',
                r'"kgen\.generator"\(\)[^\n]*?sourceName = "%s".*?(?=\n  "kgen|\n  kgen\.func|\n  lit\.fn|\Z)'%kfn,
                r'kgen\.func[^\n]*?%s.*?\n\}'%kfn.replace('_','.')]:
        m=re.search(pat,d,re.S)
        if m: return m.group(0)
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
for i,(f,b,p,tot) in enumerate(stages,1):
    open(os.path.join(outdir,"stage_%02d.mlir"%i),"w").write(b)
    man.append("stage_%02d | %s"%(i,p))
open(os.path.join(outdir,"STAGES.txt"),"w").write(
    "커널 %s의 KGEN 내부 lowering 단계 (시간순)\n"%kfn+"="*60+"\n\n"+"\n".join(man)+"\n")
print("\n".join(man)); print("\n[*] %d개 단계 -> %s"%(len(stages),outdir))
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
