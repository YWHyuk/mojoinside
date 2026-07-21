# warp reduction — per-stage IR

Kernel: a warp-level sum, `res[i] = warp_sum(a[i])` (see `kernel.mojo`).

These are the kernel's IR snapshots as it lowers inside KGEN, captured by
dumping the module at each `PassManager::run` (see `../../docs/METHOD.md`).

| file | stage | kernel form |
|------|-------|-------------|
| `stages/0_source.mojo` | Mojo source | the input kernel |
| `stages/1_lit.mlir` | lit | dunder call chain, `warp::sum` still one call |
| `stages/2_pop_raw.mlir` | pop (raw) | shuffle expanded, nvvm intrinsics explicit |
| `stages/3_pop_opt.mlir` | pop (opt) | lifetime markers removed |
| `stages/4_ptx_embedded.mlir` | ptx-embedded | kernel body replaced by PTX string |
| `stages/emit_llvm.ll` | LLVM IR | standard emit (reference) |
| `stages/emit_ptx.ptx` | PTX | standard emit (reference) |

## The interesting part: one call becomes a shuffle tree

This is the whole reason to look at this kernel. In **lit**, the entire
reduction is a single stdlib call — no hardware operation is visible:

```
lit.call tail @std::@gpu::@primitives::@warp::@"sum[::DType,::SIMDSize](::SIMD[$0, $1])"
```

By **pop (raw)** that one call has been expanded into the butterfly
shuffle tree it actually is:

```
llvm.nvvm.shfl.sync.bfly.f32   x5     <- log2(32) = 5 steps
pop.add                        x5     <- one accumulate per step
```

The expansion happens during comptime generator execution, so it is not
visible as a separate snapshot — between the `lit` stage and the `pop`
stage the reduction simply *is* already a tree. (See the granularity note
in `docs/METHOD.md`: the elaboration passes run inside the generator and
can't be split at this anchor.)

The full intrinsic profile at pop (raw):

```
llvm.nvvm.read.ptx.sreg.tid.x     x1
llvm.nvvm.read.ptx.sreg.ctaid.x   x1
llvm.nvvm.read.ptx.sreg.ntid.x    x1     <- global_idx.x, as in vadd
llvm.nvvm.shfl.sync.bfly.f32      x5     <- the reduction
```

and the emitted PTX contains exactly `shfl.sync.bfly.b32` ×5 with
`add.f32` ×5, matching the pop form one-to-one.

**pop (raw) → pop (opt)** — as in vadd, the `pop.stack_alloc.lifetime`
markers are dropped between these two snapshots.
