# mojoinside

Reverse-engineering the Mojo compiler's internal MLIR lowering pipeline.

Mojo ships as a closed-source, stripped binary. Its internal dialects
(`lit`, `kgen`, `pop`) and the passes that lower a kernel from
source-level MLIR down to LLVM IR are not exposed through any CLI flag —
`mlir-print-ir-after-all` and friends are sealed (dead code). This
repo documents a working method to extract those intermediate stages
anyway, and includes a fully-automated script plus three worked examples
(vector add, warp reduction, transcendentals).

## What this shows

For a GPU kernel like `c[i] = a[i] + b[i]`, the compiler walks through:

```
lit            every operator is a stdlib dunder call
  │            (a[i] -> UnsafePointer.__getitem__, + -> SIMD.__add__, ...)
  │  elaboration  (inline dunders, specialize types)   <- dunder → pop
kgen.generator the kernel is wrapped as a comptime generator
  │  comptime execution  (the generator compiles the GPU kernel)
pop            hardware-level ops + explicit GPU intrinsics
  │            (global_idx -> nvvm sreg reads + mul/add, a[i] -> bitcast+offset+load)
  │  optimization passes  (drop stack-alloc lifetimes, attach opt level)
pop (opt)
  │  NVPTX backend
PTX
```

The two interesting transformations are **dunder → pop** (happens in
elaboration) and **GPU intrinsic expansion** (happens when the comptime
generator runs). Mojo's compile-time metaprogramming is literally what
drives GPU kernel compilation — and you can see it in the IR.

See [`examples/vadd/`](examples/vadd/) for the actual per-stage IR and
[`docs/METHOD.md`](docs/METHOD.md) for how the extraction works.

## Examples

Each example is `kernel.mojo` + `stages/` (source → lit → generator →
pop → pop-opt → ptx-embedded, plus reference LLVM/PTX emits) + a README
explaining the source-to-IR mapping.

| example | kernel | what it shows |
|---------|--------|---------------|
| [`vadd`](examples/vadd/) | `c[i] = a[i] + b[i]` | the baseline: dunder calls → `pop` ops; `global_idx.x` → three nvvm sreg reads |
| [`reduction`](examples/reduction/) | `res[i] = warp_sum(a[i])` | one `warp::sum` call in lit becomes a butterfly shuffle tree: `nvvm.shfl.sync.bfly.f32` ×5 + `pop.add` ×5 |
| [`transcendental`](examples/transcendental/) | `c[i] = exp(a[i]) + sqrt(a[i])` | `exp` carries a comptime dtype predicate in lit; `sqrt` → nvvm intrinsic while `exp` → **inline PTX asm** |

All three lower through the same five observable stages, which is itself
the point: the pipeline shape is uniform and the interesting per-kernel
work happens inside comptime generator execution.

## Pipelines

`--emission <kind>` re-runs the same kernel through a different
`emission_kind`. Findings are written up in
[`docs/PIPELINES.md`](docs/PIPELINES.md); the short version:

| emission_kind | status | KGEN-internal stages |
|---------------|--------|----------------------|
| `asm` (PTX) | works | 5 (lit → generator → pop → pop-opt → ptx-embedded) |
| `llvm-opt` | works | same 5, byte-identical throughout |
| `object` | **fails** on this toolchain | truncates at pop-opt — see below |

`object` aborts in the backend with `ptxas fatal: Value 'sm_60' is not
defined for option 'gpu-name'`, and it does so **regardless of the
`target=` passed to `_compile_code`** (verified with `sm_80` and
`sm_90`). The truncated stage list is a failed compile, not a shorter
pipeline.

## Quick start

```bash
# point MOJO_ROOT at your Mojo install (dir containing bin/, lib/)
export MOJO_ROOT=/path/to/modular
./scripts/extract_lowering.sh examples/vadd/kernel.mojo ./out vadd

# a different compilation pipeline for the same kernel
./scripts/extract_lowering.sh --emission llvm-opt examples/vadd/kernel.mojo ./out_llvmopt vadd
```

Output:

```
out/
  stage_00_source.mojo  the input kernel, verbatim
  stage_01.mlir   lit             (dunder call chain)
  stage_02.mlir   kgen.generator  (comptime wrapper)
  stage_03.mlir   pop raw         (pop.load/add/store, nvvm sreg intrinsics)
  stage_04.mlir   pop opt         (lifetime markers cleaned up)
  stage_05.mlir   ptx-embedded    (body replaced by a PTX string)
  STAGES.txt      dialect profile per stage
  emit_llvm.ll    LLVM IR  (standard emit, for reference)
  emit_ptx.ptx    PTX      (standard emit, for reference)
```

Requirements: `gdb`, `python3` + `capstone`, `nm` (binutils). ELF program
headers are parsed in Python, so `readelf` is not needed.

A run takes roughly 10–20 minutes: the trace stops on every
`PassManager::run` (~105 hits for vadd) and dumps the module each time,
and the first two dumps are 58 MB and 21 MB whole-program modules.

## How it works (short version)

Mojo *does* use the standard C++ `mlir::PassManager::run`. On every
call, the target module pointer is in `rsi`. The MLIR **C API is
exported** in the stripped binary, so `mlirOperationDump` can be called
on that pointer from within gdb to dump the IR at that moment. Break on
`PassManager::run`, dump `rsi` each time, keep the modules that contain
your kernel — that sequence is the lowering trace.

Two things that cost a lot of time to figure out, so they're worth
stating up front:

1. **The compile cache will silently defeat you.** If `.mojo_cache`
   has the kernel, no passes run at all on re-invocation — you'll see
   zero pass activity and conclude (wrongly) that Mojo doesn't use a
   standard PassManager. Clear the cache every run. The script does
   this automatically.

2. **Anchors are found automatically, not hardcoded.** Addresses differ
   per build. `mlirOperationDump` comes from `nm -D`; `PassManager::run`
   is recovered by disassembling the exported `mlirPassManagerRunOnOp`
   and reading the internal function it calls.

Full write-up: [`docs/METHOD.md`](docs/METHOD.md).

## Limitations

- `PassManager::run` is a coarser boundary than an individual pass, so
  you get pipeline-granularity snapshots, not one-per-pass diffs. Some
  adjacent stages do isolate a single pass (e.g. stack-alloc lifetime
  removal), but the elaboration passes between `lit` and `pop` run
  inside comptime execution and can't be split this way.
- All example IR in this repo is captured on Mojo 1.0.0b3
  (`1.0.0b3.dev2026072006`, `7d0f0c04`), Linux x86-64. The method also
  worked on 1.0.0b2 (`26.4.0`) and the anchor auto-discovery survived
  the b2→b3 change unmodified, but the register/ABI details (module
  pointer in `rsi`) are x86-64 System V specific.
- **b3 runs the PassManager on many threads**, which breaks the dump
  technique unless `scheduler-locking` is held across each inferior
  call. The failure is quiet — you get a short, plausible-looking stage
  list instead of an error. See `docs/METHOD.md`.
- One codegen change observed between b2 and b3, in case you compare
  against older dumps: `global_idx.x` lowered to a single `pop.fma` on
  b2, and to `pop.mul` + `pop.add` on b3.

## Disclaimer

This is independent reverse-engineering for research and educational
purposes, based on observing a locally-installed compiler's runtime
behavior. It reproduces no source code and ships no Modular binaries.
Mojo is a product of Modular Inc.; this project is not affiliated with
or endorsed by Modular.
