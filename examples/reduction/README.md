# warp reduction — per-stage IR

Kernel: a warp-level sum, `res[i] = warp_sum(a[i])` (see `kernel.mojo`).

These are the kernel's IR snapshots as it lowers inside KGEN, captured by
dumping the module at each `PassManager::run` (see `../../docs/METHOD.md`).
Captured on Mojo 1.0.0b3 (`1.0.0b3.dev2026072006`).

| file | stage | kernel form |
|------|-------|-------------|
| `stages/0_source.mojo` | Mojo source | the input kernel |
| `stages/1_lit.mlir` | lit | dunder call chain, `warp::sum` still one call |
| `stages/2_kgen_generator.mlir` | kgen.generator | comptime wrapper, `warp::sum` **still one call** |
| `stages/3_pop_raw.mlir` | pop (raw) | shuffle tree expanded, nvvm intrinsics explicit |
| `stages/4_pop_opt.mlir` | pop (opt) | lifetime markers removed |
| `stages/5_ptx_embedded.mlir` | ptx-embedded | kernel body replaced by PTX string |
| `stages/6_llvm.ll` | LLVM IR | standard emit (reference) |
| `stages/7_ptx.ptx` | PTX | standard emit (reference) |

## The interesting part: one call becomes a shuffle tree

This is the whole reason to look at this kernel. In **lit**, the entire
reduction is a single stdlib call — no hardware operation is visible:

```
lit.call tail @std::@gpu::@primitives::@warp::@"sum[::DType,::SIMDSize](::SIMD[$0, $1])"
```

It is *still* a single call at the **kgen.generator** stage, now spelled
as a `kgen.call`:

```
kgen.call tail @"std::gpu::primitives::warp::sum[::DType,::SIMDSize](::SIMD[$0, $1])"
```

By **pop (raw)** it has become the butterfly shuffle tree it actually is:

```
llvm.nvvm.shfl.sync.bfly.f32   x5     <- log2(32) = 5 steps
pop.add                        x5     <- one accumulate per step
```

So the snapshots bracket the expansion precisely: `shfl` count is **0**
at both lit and generator, and **5** at pop raw. The expansion happens
during the generator's comptime execution, which is exactly the window
this anchor cannot subdivide — see the granularity note in
`docs/METHOD.md`. We can see that it happened there, not how.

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
