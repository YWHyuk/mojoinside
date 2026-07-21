# vector add — per-stage IR

Kernel: `c[i] = a[i] + b[i]` (see `kernel.mojo`).

These are the kernel's IR snapshots as it lowers inside KGEN, captured by
dumping the module at each `PassManager::run` (see `../../docs/METHOD.md`).

> **Version note.** The IR files in `stages/` were captured on Mojo
> **1.0.0b2**. The kernel still compiles unchanged on **1.0.0b3**, and
> the stage structure is the same, with one observed codegen change:
> `global_idx.x` no longer lowers to a single `pop.fma`. On b3 it is
> `pop.mul` + `pop.add` (`pop.fma` ×0). The `reduction` and
> `transcendental` examples were captured on b3.

| file | stage | kernel form |
|------|-------|-------------|
| `stages/0_source.mojo` | Mojo source | the input kernel |
| `stages/1_lit.mlir` | lit | dunder call chain |
| `stages/2_kgen_generator.mlir` | kgen.generator | comptime wrapper (pop body inside) |
| `stages/3_pop_raw.mlir` | pop (raw) | pop ops + nvvm sreg intrinsics |
| `stages/4_pop_opt.mlir` | pop (opt) | lifetime markers removed, opt level attached |
| `stages/5_ptx_embedded.mlir` | ptx-embedded | kernel body replaced by PTX string |
| `stages/6_llvm.ll` | LLVM IR | standard emit (reference) |
| `stages/7_ptx.ptx` | PTX | standard emit (reference) |

## The mapping, stage by stage

**lit** — nothing is a machine operation yet:
```
i < n          -> Int.__lt__
a[i],b[i],c[i] -> UnsafePointer.__getitem__   (x3)
a[i] + b[i]    -> SIMD.__add__
```

**pop (raw)** — dunders are gone, GPU is explicit:
```
global_idx.x -> pop.call_llvm_intrinsic "llvm.nvvm.read.ptx.sreg.tid.x"
                pop.call_llvm_intrinsic "llvm.nvvm.read.ptx.sreg.ctaid.x"
                pop.call_llvm_intrinsic "llvm.nvvm.read.ptx.sreg.ntid.x"
                pop.fma  (global = ctaid*ntid + tid)
                         (b3: pop.mul + pop.add instead — see version note)
a[i]         -> pop.pointer.bitcast + pop.offset + pop.load
a[i] + b[i]  -> pop.add
c[i] = ...   -> pop.store
if i < n     -> index.cmp slt + hlcf.if
```

**pop (opt)** — between raw and opt, the `pop.stack_alloc.lifetime`
markers are dropped and the module gains `kgen.env{__OPTIMIZATION_LEVEL=3}`
plus the sm_80 target info. This is one of the few places a single pass
is cleanly isolated by adjacent snapshots.
