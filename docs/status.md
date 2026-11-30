# PRD milestone evidence

This file distinguishes reproducible local evidence from unavailable physical
hardware evidence. `nix flake check` is the release-gate command.

| Milestone | Locally verified evidence | Remaining external evidence |
|---|---|---|
| M0 | Allocation-free Odin VM, explicit statuses, unit demo | None |
| M1 | v1 sections/checksum/metadata, deterministic encoder, allocation-free validator, corrupt and truncation tests, CLI inspect/validate/run | None |
| M2 | Documented normalized input, hybrid locals/stack lowering, calls and proper tail recursion, resource report, differential check against Shen/CL 3.3.0 on ShenOSKernel 43.4 (flake) and a supplied Shen/CL on 43.7 (script; see PROVENANCE.md) | Broader generated-program corpus is future coverage, not an advertised feature |
| M3 | Arena lists/vectors, static imports, mock ADC/GPIO controller, deterministic capacity failures | Copying and region heaps are unsupported profiles |
| M4 | Freestanding C99 runtime and reproducible `armv6m-none-eabi` RP2040 object | Physical boot, GPIO/ADC, board trace, RAM/flash/timing measurements |
| M5 | Synthesizable SystemVerilog arithmetic/boolean/branch subset and common Odin/C/RTL simulation vector | Board run and post-route device utilization/frequency |
| M6 | Static repeated-value scheduling and checked `dup-mul` superinstruction; portable instruction counts and AOT decision in `optimization.md` | Native AOT is deferred until representative board measurements justify its maintenance cost |

Unsupported language/device constructs are compilation errors. The RTL target
is a declared subset and must not receive heap, call/local, quotation, or
device-import images. There are no physical-hardware or speed claims in this
repository.

## Kernel baseline

The subset follows the community ShenOSKernel 43.7 (default) and 43.4
(`Shen-Language/shen-sources`), adopted wholesale. The flake pins the 43.4
reference, Shen/CL 3.3.0 (`pyrex41/shen-cl`). A pinned 43.7 reference is
pending a Shen/CL release on that kernel; until then the 43.7 differential run
is manual. [PROVENANCE.md](../PROVENANCE.md) records the hashes and the local
43.7 evidence.
[shen-to-joy.md](shen-to-joy.md#kernel-baseline-shenoskernel-437-and-434)
records the kernel changes in or out of scope; none changes bounded device
semantics.

Yggdrasil owns the `joy` integration and its stage-1 host.
`tests/joy-sum.shen` builds and runs (`32004000`) on both kernels.
`tests/fib.shen` is a capability SKIP (exit 3) by design: its
`(output "fib 20 = ~A~%" ...)` is outside the single-`~A` output form, and
`fib` makes non-tail recursive calls, which the bounded return-stack proof
rejects. The joy target therefore cannot run `fib.shen` on any kernel version.
