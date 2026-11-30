# Differential reference for one kernel: the Shen/CL (pyrex41/shen-cl fork)
# source release that kernels.nix names for it. The source release carries
# precompiled kernel/compiler Lisp and is built with SBCL; the kernel archive
# is fetched separately so its bytes and VERSION remain release-gated.
{ stdenv, fetchurl, sbcl, gnumake, gnutar, gzip, kernelVersion }:
let
  kernels = import ./kernels.nix;
  kernel = import ./kernel-archive.nix { inherit fetchurl; } kernelVersion;
  inherit (kernels.versions.${kernelVersion}) reference;
  shenVersion = reference.shenVersion;
  src = fetchurl {
    url = "https://github.com/pyrex41/shen-cl/releases/download/v${shenVersion}/shen-cl-v${shenVersion}-sources.tar.gz";
    inherit (reference) sha256;
  };
in
stdenv.mkDerivation {
  pname = "shen-reference";
  version = "shen-cl-${shenVersion}-kernel-${kernelVersion}";
  inherit src;
  nativeBuildInputs = [ sbcl gnumake gnutar gzip ];
  dontConfigure = true;
  dontStrip = true;
  postPatch = ''
    mkdir -p _kernel
    tar -xzf ${kernel} -C _kernel
    test -d _kernel/ShenOSKernel-${kernelVersion}
    test "$(cat _kernel/ShenOSKernel-${kernelVersion}/VERSION | tr -d '[:space:]')" = "${kernelVersion}"
  '';
  buildPhase = ''
    make build-sbcl
  '';
  installPhase = ''
    mkdir -p $out/bin
    cp bin/sbcl/shen $out/bin/shen-reference
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    got="$($out/bin/shen-reference eval -e '(version)' | tr -d '[:space:]"')"
    echo "shen-reference (version) = $got"
    test "$got" = "${kernelVersion}"
  '';
}
