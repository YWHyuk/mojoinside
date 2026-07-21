# Pipelines: does `emission_kind` change the KGEN-internal lowering?

`_compile_code[fn, emission_kind=..., target=...]` accepts
`asm | llvm | llvm-opt | object | llvm-bitcode | llvm-opt-bitcode`.
(`lit`, `pop`, `kgen` are dialect names, not emission targets — the
compiler rejects them.)

The question this document answers: when you change `emission_kind`, does
a *different pipeline* run over the kernel, or only a different final
step? The extraction script can answer it directly, since it snapshots
the kernel at every `PassManager::run`:

```bash
./scripts/extract_lowering.sh --emission llvm-opt examples/vadd/kernel.mojo ./out_llvmopt vadd
```

## Result: `asm` vs `llvm-opt` — no difference at all

For `examples/vadd/kernel.mojo`, all five observable stages are
**byte-identical** between `emission_kind="asm"` and
`emission_kind="llvm-opt"`:

| stage | asm | llvm-opt |
|-------|-----|----------|
| `stage_01` lit | `lit:248 kgen:8 hlcf:4` | identical |
| `stage_02` kgen.generator | `kgen:59 pop:16 hlcf:3` | identical |
| `stage_03` pop raw | `kgen:40 pop:25 llvm:3 nvvm:3 hlcf:3` | identical |
| `stage_04` pop opt | `kgen:36 pop:20 llvm:3 nvvm:3 hlcf:3` | identical |
| `stage_05` ptx-embedded | `kgen:36 pop:3` | identical |

Both traces also produce the same number of `PassManager::run` hits
containing the kernel (9).

The conclusion is that `emission_kind` does **not** select a device-side
pipeline. The GPU kernel is lowered to PTX either way — note that
`stage_05` is the *ptx-embedded* form even under `llvm-opt`, i.e. the
kernel body has already been replaced by a PTX string. `emission_kind`
selects what the surrounding host module hands back to you (PTX text vs.
optimized LLVM IR), after the device kernel has taken an identical route.

### A methodology trap worth recording

The first comparison appeared to show differences at `stage_02`,
`stage_03` and `stage_04`. They were entirely an artifact of the
measurement: `--emission` rewrites the kernel into a temporary file, the
temp file's **basename becomes the Mojo module name**, and the module
name is baked into the mangled kernel symbol:

```
kernel_vadd_Pointer_Bool_Tr6A6AoA6A6AcB6A6AoA_b780efd92c13ab4e     (asm)
kern_emit_w1ZwaX_vadd_PointeruA6A6AoA6A6A_c6eb65bed9dd9042         (llvm-opt, temp file)
```

Every "difference" was that string. The script now writes the rewritten
kernel into a temporary *directory* while preserving the original
basename, which removes the confound — and the IR then matches exactly.
Any future emission comparison should keep the filename fixed.

## `object` — fails on this toolchain

`emission_kind="object"` does not complete:

```
error: ptxas fatal   : Value 'sm_60' is not defined for option 'gpu-name'
error: failed to run the pass manager
```

Two things are worth stating precisely:

1. **The truncated stage list is a failed compile, not a shorter
   pipeline.** The trace yields fewer stages (it dies before the ptx-embedded stage)
   purely because the compiler aborts. It would be
   wrong to read this as "the object pipeline skips a stage".

2. **`sm_60` is not what we asked for.** The kernel targets `sm_80`.
   Re-running with `target=get_gpu_target["sm_90"]()` produces the
   *identical* `sm_60` error, so the architecture in the failing `ptxas`
   invocation is a default inside the object path, not the target passed
   to `_compile_code`.

The locally installed CUDA 12.6 `ptxas` does support `sm_60`, so the
rejection comes from a newer NVPTX compiler bundled with Mojo (recent
CUDA releases dropped Pascal-era targets). The net effect is that the
object pipeline could not be extracted in this environment; whether it
works on a machine whose bundled backend still accepts `sm_60` is
untested.

## Scope

Measured on Mojo `1.0.0b3.dev2026072006 (7d0f0c04)`, Linux x86-64, with
`examples/vadd/kernel.mojo`. Only `asm`, `llvm-opt` and `object` were
run; `llvm`, `llvm-bitcode` and `llvm-opt-bitcode` were not. The
identical-pipeline result is a single-kernel observation — it is
consistent with the design, but it has not been checked across kernels
with more complex device code.
