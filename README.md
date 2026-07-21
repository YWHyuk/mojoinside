# mojoinside

Reverse-engineering the Mojo compiler's internal MLIR lowering pipeline.

Mojo ships as a closed-source, stripped binary. Its internal dialects
(`lit`, `kgen`, `pop`) and the passes that lower a kernel from
source-level MLIR down to LLVM IR are not exposed through any CLI flag —
`mlir-print-ir-after-all` and friends are sealed (dead code). This
repo documents a working method to extract those intermediate stages
anyway, and includes a fully-automated script plus a worked example
(vector add).

## What this shows

For a GPU kernel like `c[i] = a[i] + b[i]`, the compiler walks through:

```
lit            every operator is a stdlib dunder call
  │            (a[i] -> UnsafePointer.__getitem__, + -> SIMD.__add__, ...)
  │  elaboration  (inline dunders, specialize types)   <- dunder → pop
kgen.generator the kernel is wrapped as a comptime generator
  │  comptime execution  (the generator compiles the GPU kernel)
pop            hardware-level ops + explicit GPU intrinsics
  │            (global_idx -> nvvm sreg reads + fma, a[i] -> bitcast+offset+load)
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

## Quick start

```bash
# point MOJO_ROOT at your Mojo install (dir containing bin/, lib/)
export MOJO_ROOT=/path/to/modular
./scripts/extract_lowering.sh examples/vadd/kernel.mojo ./out vadd
```

Output:

```
out/
  stage_01.mlir   lit      (dunder call chain)
  stage_02.mlir   pop raw  (pop.load/add/store, nvvm sreg intrinsics, pop.fma)
  stage_03.mlir   pop opt  (lifetime markers cleaned up)
  stage_NN.mlir   ...
  STAGES.txt      dialect profile per stage
  emit_llvm.ll    LLVM IR  (standard emit, for reference)
  emit_ptx.ptx    PTX      (standard emit, for reference)
```

Requirements: `gdb`, `python3` + `capstone`, `nm`, `readelf` (binutils).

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
- Tested against Mojo 1.0.0b2 (internal version string `26.4.0`) on
  Linux x86-64. The anchor auto-discovery is designed to survive
  version changes, but the register/ABI details (module pointer in
  `rsi`) are x86-64 System V specific.

## Disclaimer

This is independent reverse-engineering for research and educational
purposes, based on observing a locally-installed compiler's runtime
behavior. It reproduces no source code and ships no Modular binaries.
Mojo is a product of Modular Inc.; this project is not affiliated with
or endorsed by Modular.
