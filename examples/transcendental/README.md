# transcendentals (exp / sqrt) — per-stage IR

Kernel: `c[i] = exp(a[i]) + sqrt(a[i])` (see `kernel.mojo`).

These are the kernel's IR snapshots as it lowers inside KGEN, captured by
dumping the module at each `PassManager::run` (see `../../docs/METHOD.md`).

| file | stage | kernel form |
|------|-------|-------------|
| `stages/0_source.mojo` | Mojo source | the input kernel |
| `stages/1_lit.mlir` | lit | dunder call chain, `exp` carries a comptime predicate |
| `stages/2_pop_raw.mlir` | pop (raw) | `sqrt` → nvvm intrinsic, `exp` → inline PTX asm |
| `stages/3_pop_opt.mlir` | pop (opt) | lifetime markers removed |
| `stages/4_ptx_embedded.mlir` | ptx-embedded | kernel body replaced by PTX string |
| `stages/emit_llvm.ll` | LLVM IR | standard emit (reference) |
| `stages/emit_ptx.ptx` | PTX | standard emit (reference) |

## Observation 1 — `exp` carries a comptime dtype predicate, `sqrt` does not

In **lit**, the call to `sqrt` is plain:

```
@std::@math::@math::@"sqrt[::DType,::SIMDSize](::SIMD[$0, $1])"
```

but `exp` has a compile-time predicate attached to the overload, in
braces after the signature:

```
@std::@math::@math::@"exp[::DType,::SIMDSize](::SIMD[$0, $1])
    {(xor (eq #pop.dtype_to_ui8<...DType..., "_mlir_value"> and 64, 0), True)}"
```

Read the predicate inside-out: take the `DType` parameter, convert it to
its `ui8` tag, mask with `64`, compare to `0`, then `xor` with `True` —
i.e. **`(dtype_tag & 64) != 0`**. That bit selects the floating-point
family. This is Mojo's comptime metaprogramming visible as a constraint
carried on the symbol itself: the `exp` overload is only viable when the
dtype satisfies it, and the check is resolved before any code is
generated.

## Observation 2 — the two functions lower by different mechanisms

By **pop (raw)**, `sqrt` and `exp` have taken different routes to the
same hardware:

```
sqrt  ->  pop.call_llvm_intrinsic "llvm.nvvm.sqrt.approx.ftz.f"
exp   ->  pop.inline_asm "ex2.approx.ftz.f32 $0, $1;", "=f,f"
```

`sqrt` maps onto an NVVM intrinsic that LLVM's NVPTX backend knows how to
lower. `exp` has no such intrinsic, so the stdlib drops to **inline PTX
assembly** — the `ex2.approx.ftz.f32` instruction is written out
literally in the IR, constraint string and all, and survives verbatim
into the final PTX. (`exp(x)` = `ex2(x · log₂e)`; the multiply by
log₂e is one of the `pop.mul`s in the same stage.)

The emitted PTX contains exactly `ex2.approx.ftz.f32` ×1 and
`sqrt.approx.ftz.f32` ×1, matching the pop form one-to-one.

**pop (raw) → pop (opt)** — as in vadd, the `pop.stack_alloc.lifetime`
markers are dropped between these two snapshots.
