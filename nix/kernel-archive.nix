# The unmodified kernel release archive for one entry of kernels.nix.
{ fetchurl }:
kernelVersion:
let
  kernels = import ./kernels.nix;
  entry = kernels.versions.${kernelVersion} or (throw
    "unsupported SHEN_KERNEL '${kernelVersion}'; supported: ${toString (builtins.attrNames kernels.versions)}");
in
fetchurl {
  url = "https://github.com/Shen-Language/shen-sources/releases/download/shen-${kernelVersion}/ShenOSKernel-${kernelVersion}.tar.gz";
  inherit (entry) sha256;
}
