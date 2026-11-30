#!/usr/bin/env bash
# Compare shen-joy with a reference Shen on one kernel.
#
# USAGE
#   SHEN_REFERENCE=<shen> [SHEN_KERNEL=<version>] scripts/differential.sh [testsdir]
#
# SHEN_REFERENCE is a Shen/CL binary built on SHEN_KERNEL (default 43.7); it
# must accept `eval -e` and `eval -l`, and its (version) must equal
# SHEN_KERNEL. SHEN_JOY names the shen-joy binary (default: shen-joy on PATH).
# The supported versions are the ones listed in nix/kernels.nix.
set -euo pipefail

SUPPORTED="43.7 43.4"
kernel="${SHEN_KERNEL:-43.7}"
case " $SUPPORTED " in
  *" $kernel "*) ;;
  *) echo "differential: unsupported SHEN_KERNEL '$kernel'; supported: $SUPPORTED" >&2; exit 2 ;;
esac
if [ -z "${SHEN_REFERENCE:-}" ]; then
  echo "differential: set SHEN_REFERENCE to a Shen built on kernel $kernel" >&2
  exit 2
fi
joy="${SHEN_JOY:-shen-joy}"
tests="$(cd "${1:-$(dirname "$0")/../tests}" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

got="$("$SHEN_REFERENCE" eval -e '(version)' | tr -d '[:space:]"')"
if [ "$got" != "$kernel" ]; then
  echo "differential: reference (version) is '$got', expected '$kernel'" >&2
  exit 1
fi

compare() { # compare <name> <profile>
  "$joy" compile --profile "$2" "$tests/$1.sjk" --output "$work/$1.sji" >/dev/null
  actual="$("$joy" run "$work/$1.sji")"
  expected="$("$SHEN_REFERENCE" eval -l "$tests/$1.shen" | sed -n 's/^SJ_RESULT=//p' | head -n1)"
  if [ -z "$expected" ] || [ "$actual" != "$expected" ]; then
    echo "differential: $1 on kernel $kernel: shen-joy '$actual', reference '$expected'" >&2
    exit 1
  fi
  echo "differential: $1 on kernel $kernel: $actual (matches reference)"
}

compare differential core
compare data-differential arena
