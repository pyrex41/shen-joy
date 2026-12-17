# shen-joy

`shen-joy` is an experiment in compiling a useful, explicitly bounded subset
of Shen into a small concatenative machine suitable for microcontrollers and
eventually FPGAs.

The complete product scope, requirements, milestones, and release gates are in
the [Product Requirements Document](PRD.md).

It is not another complete Shen runtime and it is not an ANS Forth.  Parsing,
typechecking, lambda lifting, closure analysis, and image construction happen
on a development machine.  A target receives a validated static image and a
small deterministic VM:

```text
Shen / KLambda
      |
      v
host lowering and validation
      |
      v
32-bit Joy-shaped image
      |
      +---- Odin reference/device VM
      +---- native AOT backend (later)
      +---- FPGA RTL engine (later)
```

The first VM has 32-bit instructions and values, caller-supplied data and
return stacks, no allocation, no garbage collector, and no operating-system
dependency.  It supports fixnums, booleans, direct calls/tail calls, branches,
and static Joy quotations through `quote` and `i`.

Build and test with the pinned toolchain:

```sh
nix flake check
nix run . -- --demo
```

The demo evaluates Joy-style `6 dup * 1 +` and prints `37`.

## Kernels

The subset is defined against the community ShenOSKernel **43.7** (default)
and **43.4**, with the same bounds on both. shen-joy runs no kernel code, so
there is no kernel directory, no `(version)` and no kernel test suite here. A
kernel matters for the KLambda a host lowerer receives and for the reference
shen-joy is compared with.

| Kernel | Differential reference | Checked by |
|---|---|---|
| 43.7 | a Shen/CL build on 43.7 that you supply; no published release yet | `scripts/differential.sh` (manual) |
| 43.4 | Shen/CL 3.3.0 (`pyrex41/shen-cl`), pinned (`.#shen-reference`) | `nix flake check` (`differential-43_4`) |

`SHEN_KERNEL` selects the kernel for the script (default `43.7`); an unknown
version is an error that lists the supported ones:

```sh
nix build . -o result
SHEN_JOY=result/bin/shen-joy SHEN_REFERENCE=/path/to/shen-on-43.7 scripts/differential.sh
nix build .#shen-reference-43_4 -o result-ref
SHEN_KERNEL=43.4 SHEN_JOY=result/bin/shen-joy \
  SHEN_REFERENCE=result-ref/bin/shen-reference scripts/differential.sh
```

To add a kernel:

1. Add its version, release commit and archive SHA-256 to `nix/kernels.nix`
   (and its Shen/CL release, once there is one).
2. Add the version to `SUPPORTED` in `scripts/differential.sh`; the
   `kernel-<version>` flake check fails until you do. To change the default,
   change it in both files.
3. Diff the two releases' `klambda/`, compare the user KLambda shaken from the
   fixtures on both, and record the result in
   [docs/shen-to-joy.md](docs/shen-to-joy.md#kernel-baseline-shenoskernel-437-and-434).

See [PROVENANCE.md](PROVENANCE.md) for the lineage and hashes.

See [docs/shen-to-joy.md](docs/shen-to-joy.md) for why the compiler uses a
hybrid stack/local representation instead of mechanically translating all
lambda terms through S/K combinators.

The packaged CLI supports:

```sh
nix run . -- compile --profile core tests/differential.sjk --output program.sji
nix run . -- inspect program.sji
nix run . -- validate program.sji
nix run . -- run program.sji --fuel 100000
nix run . -- bench program.sji --iterations 500 --warmup 20
```

Profiles are `core` (no heap/imports), `arena` (bounded lists/vectors), and
`embedded` (arena plus declared device imports). The target never contains a
Shen reader, mutable dictionary, JIT, or host filesystem dependency.

For the reproducible comparison with shen-go, Bifrost composes both pinned port
toolchains and runs their steady-state VM benchmarks:

```sh
cd ../bifrost
nix run .#env -- shen-go shen-joy -- go run . bench shen-joy-vs-shen-go
```

The latest local measurement and exact method are recorded in
[docs/benchmark.md](docs/benchmark.md). Yggdrasil also exposes a bounded `joy`
target; unsupported KLambda is an explicit capability skip, not silently
interpreted on the device.

## Reviewing a kernel with Bifrost

Run these optional maintainer commands from the repository root with the
standard Bifrost CLI, shen-compose 0.4.0, and two verified upstream source
trees. Set PREVIOUS to the baseline (for example 43.7) and CANDIDATE
to the new release. No kernel version is encoded in the profile.

```sh
bifrost kernel review --previous "$PREVIOUS" --kernel "$CANDIDATE" .
out=$(mktemp -d)
bifrost kernel compose --kernel "$CANDIDATE" --out "$out" .
bifrost kernel check --kernel "$CANDIDATE" --out "$out" .
```

The [upgrade layer](port/bifrost/upgrade.shen)
anchors checks to **shen->kl**.
This checks the host lowering boundary only. The device VM does not load Shen. Review flagged definitions before accepting an upgrade.
The generated `$out/shen-joy/core.shen` contains only the added checks.
Load it in a fresh full Shen reference runtime and require a successful exit and
`BIFROST-PASS shen-joy` followed by the expected runtime version.
To enforce both checks automatically, add `--runner ./shen --runner-arg script`
before the final dot in the check command for a launcher using `shen script FILE`.
Adjust the executable and arguments to match your launcher.
Composition alone does not switch the bundled kernel or certify the port.

## Bifrost upgrade adapter

Use a clean committed checkout and a Bifrost CLI with `kernel upgrade`.
The [adapter](bifrost-upgrade.json) runs in a separate clone.
Host-only. Supply SHEN_RELEASE_COMMIT and an absolute SHEN_REFERENCE executable built for the candidate. The pinned Nix flake builds and tests the bounded VM. Two differential programs run against the reference. The VM does not boot the kernel.

Set VERSION and SHA256 from the trusted upstream release. Commit values are
full upstream Git IDs. Suite counts are reviewed totals for the selected
release. SHEN_SUITE_COUNTS is a quoted pair of kernel and extension counts.

```sh
bifrost kernel upgrade "$VERSION" --sha256 "$SHA256" --execute \
  --out "$(mktemp -d)/candidate" .
```

Inspect the staged diff under the reported clone path. Only add `--pr`
when the local Git and gh accounts should publish the passing change.
