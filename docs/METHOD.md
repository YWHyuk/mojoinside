# Method: extracting KGEN-internal MLIR stages

## Background

The Mojo compiler (`mojo` / `mojo.real`) is a stripped, statically-linked
binary with MLIR and LLVM built in. Internally it uses several custom
dialects:

- `lit` — language level. Every Mojo operator is expressed as a call to a
  stdlib dunder method (`i < n` → `Int.__lt__`, `a[i]` →
  `UnsafePointer.__getitem__`, `x + y` → `SIMD.__add__`). Control flow
  uses the `hlcf` dialect. This is essentially the Python data model
  rendered in MLIR.
- `pop` — portable low-level ops (`pop.load`, `pop.add`, `pop.store`,
  `pop.offset`, `pop.fma`, `pop.call_llvm_intrinsic`, ...).
- `kgen` — kernel generation / the function + generator wrappers.

The standard MLIR IR-printing infrastructure is **not** usable here:
`mlir-print-ir-after-all`, `mlir-print-ir-tree-dir`, the crash
reproducer (`.repro.mlir`), and save-temps all exist as strings in the
binary but the option-registration code is dead, so none of it fires.
The only way in is to dump module pointers directly.

## The key realization: the MLIR C API is exported

Even though the binary is stripped of its own symbols, the MLIR **C API**
symbols are exported (`nm -D` shows them): `mlirOperationDump`,
`mlirModuleGetOperation`, `mlirPassManagerRunOnOp`, and many more.

`mlirOperationDump(MlirOperation)` prints a full textual dump of an
operation (and everything nested under it) to `stderr`. If we can get a
valid module/operation pointer and call this function on it, we get the
IR at that moment — for free, in the compiler's own printer.

## Finding the right moment: PassManager::run

Mojo uses the standard C++ `mlir::PassManager::run`. That function is not
exported by name, but the exported C-API wrapper `mlirPassManagerRunOnOp`
tail-calls it. Disassembling the wrapper and reading its single internal
`call`/`jmp` target recovers the address of the real C++ `run`:

```
mlirPassManagerRunOnOp:
    ... -> call  <mlir::PassManager::run>     <- this is our anchor
```

On entry to `PassManager::run`, by the System V x86-64 ABI:

- `rdi` = the `PassManager` (this)
- `rsi` = the target operation (the module being processed)

So: break on `PassManager::run`, and on every hit, `rsi` is a module
pointer we can feed to `mlirOperationDump`.

## The cache trap

This is the single most important practical detail. Mojo caches compiled
kernels in `.mojo_cache` (under `~/.cache/modular/` or `MODULAR_CACHE_DIR`).
If the kernel is already cached, **re-running compiles nothing** — the
PassManager is never invoked, and every breakpoint above gets zero hits.

Early attempts failed entirely for this reason and led to the wrong
conclusion that Mojo bypasses the standard PassManager. It does not; the
cache was hiding all pass activity.

Fix: wipe the cache before every run.

```bash
rm -rf ~/.cache/modular/.mojo_cache
export MODULAR_CACHE_DIR=$(mktemp -d)   # empty, disposable
```

With the cache cleared, `PassManager::run` fires for the whole pipeline,
and internal pass functions (e.g. `KGENVerifierPass`) run hundreds of
thousands of times.

## Dumping across a breakpoint (the fd trick)

`mlirOperationDump` writes to the inferior's `stderr` (fd 2) directly.
gdb's own logging redirect does **not** capture that. The workaround is to
have gdb call the inferior's `open`/`dup2` to point fd 2 at a file, run
the dump, then restore fd 2:

```python
saved = call dup(2)
fd    = call open("out.mlir", O_WRONLY|O_CREAT|O_TRUNC, 0644)
call dup2(fd, 2)
call mlirOperationDump(ptr)     # writes into out.mlir
call dup2(saved, 2)
call close(fd)
```

Invalid pointers make the dump segfault; `set unwindonsignal on` lets the
session recover so we can keep going.

## The multithreading trap (new in 1.0.0b3)

As of Mojo 1.0.0b3, the compiler runs `PassManager::run` on **many
threads** (the trace shows hits arriving on `Thread 2`, `Thread 15`,
`Thread 27`, ...). This breaks the fd trick in a way that is easy to
misread.

gdb is in all-stop mode: while an inferior function call (`dup`, `open`,
or the dump itself) is in flight on one thread, another thread can hit
the same breakpoint. When that happens gdb abandons the in-flight call:

```
The program stopped in another thread while making a function call from GDB.
Evaluation of the expression containing the function (dup) will be abandoned.
```

After that the Python driver's next `parse_and_eval` throws and the loop
exits. The symptom is **not** an obvious crash — you get a small number
of early stages (in our case only the `lit` module) and an otherwise
clean-looking run, which reads like "b3 stops lowering early" rather
than "the tracer died".

Fix: hold `scheduler-locking` for the duration of each dump, so no other
thread can run (and therefore cannot hit the breakpoint) while an
inferior call is outstanding:

```python
gdb.execute("set scheduler-locking on")
try:
    ...  # dup / open / dup2 / mlirOperationDump / restore
finally:
    gdb.execute("set scheduler-locking off")
```

It must be released before `continue`, or the other threads never make
progress. With this in place a vadd trace goes from 1 stage to 4, and
from 2 usable `PassManager::run` hits to 105.

## Runtime base / address resolution

Function addresses in the file (from `nm -D` / disassembly) are ELF
virtual addresses. Mapping a VA to a file offset (needed to disassemble
`mlirPassManagerRunOnOp`) is done by parsing the ELF `PT_LOAD` program
headers directly in Python, rather than shelling out to `readelf` — one
less external dependency, and it avoids a failure mode where a missing
`readelf` silently fell back to hardcoded addresses from an older build.

The runtime address is `base + file_va`, where `base` is the PIE load
base. Read it from gdb's `info proc mappings`:

> **Gotcha:** use the mapping whose **file offset is `0x0`** and take its
> start address as `base`. Computing `start - offset` from the executable
> (`r-xp`) segment is off by one page (`0x1000`) due to alignment, which
> silently shifts every breakpoint and produces zero hits.

## Putting it together

1. Clear the cache.
2. Auto-find anchors: `mlirOperationDump` via `nm -D`; `PassManager::run`
   by disassembling `mlirPassManagerRunOnOp`.
3. `starti`, read `base` from the off-0 mapping, break on
   `base + PassManager::run VA`.
4. On each hit, dump `rsi` via the fd trick. Keep dumps that contain the
   kernel's name; discard the rest (stdlib helpers get their own
   `PassManager::run` calls too).
5. De-duplicate by dialect profile of the kernel body → these are the
   distinct lowering stages.

`scripts/extract_lowering.sh` does all of this.

## What you can and can't see

The kernel appears in three textual shapes as it lowers, so any filter
must match all of them:

- `lit.fn @"vadd(...)"` — the initial lit form
- `kgen.generator export @"kernel::vadd(...)"` — the comptime generator
  wrapper (its body already contains `pop` ops). Note this is the
  *named* op form; an earlier version of the script looked only for the
  generic `"kgen.generator"() {... sourceName = "vadd" ...}` spelling,
  which never appears in these dumps, and so dropped this stage
  entirely.
- `kgen.func @kernel_vadd_...` — the fully-lowered pop form

Op bodies are cut out by indentation — find the header, then find the
closing `}` at the same indent — rather than by a non-greedy regex.
Regex-based cutting produced fragments that ended mid-token (the b2-era
`2_kgen_generator.mlir` in this repo's history ended at `!kgen.po`).

`PassManager::run` is coarser than a single pass. Adjacent snapshots
sometimes isolate exactly one pass (e.g. `pop.stack_alloc.lifetime`
markers disappearing), but the elaboration passes that turn `lit` into
`pop` run *inside* the comptime generator's own execution and cannot be
split at this anchor — during that window the kernel is a
mid-execution generator, not a dumpable module.

Approaches that did **not** work for finer granularity, for the record:

- Breaking on the per-op pass dispatch (`OpToOpPassAdaptor`) — the
  argument in `rsi` there doesn't classify cleanly as the op.
- Breaking on the verifier pass — the op isn't in a register at entry.
- Injecting `mlirPassManagerEnableIRPrinting` on the live PM — the
  pointer we hold is a stack `PassManager`, and the C-API wrapper
  struct's ABI doesn't match, so the call traps.
