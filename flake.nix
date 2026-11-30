{
  description = "shen-joy — bounded Shen-derived concatenative VM";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    odin-src = {
      url = "github:odin-lang/Odin/a2fb372b76e81ef31fbbc8a2cf2b4fdf5ac6c924";
      flake = false;
    };
  };
  outputs = { self, nixpkgs, odin-src }:
    let
      systems = [ "aarch64-darwin" "x86_64-linux" ];
      forAll = nixpkgs.lib.genAttrs systems;
      kernels = import ./nix/kernels.nix;
    in {
      packages = forAll (system:
        let
          pkgs = import nixpkgs { inherit system; };
          odin = pkgs.callPackage ./nix/odin.nix {
            src = odin-src;
            llvmPackages_22 = pkgs.llvmPackages_22;
          };
          shen-joy = pkgs.callPackage ./nix/shen-joy.nix { inherit odin; };
          # Differential references (see PROVENANCE.md and nix/kernels.nix):
          # one per kernel that has a published Shen/CL release. Archives are
          # pinned by SHA-256. `shen-reference` is the default kernel's, or the
          # newest published one while the default has none.
          references = nixpkgs.lib.mapAttrs
            (kernelVersion: _: pkgs.callPackage ./nix/shen-reference.nix { inherit kernelVersion; })
            (nixpkgs.lib.filterAttrs (_: k: k.reference != null) kernels.versions);
          shen-reference = references.${kernels.default} or
            references.${nixpkgs.lib.last (builtins.attrNames references)};
          mcu-runtime = pkgs.runCommand "shen-joy-rp2040-runtime" { nativeBuildInputs = [ pkgs.llvmPackages_22.clang-unwrapped ]; } ''
            mkdir -p $out/lib $out/include
            clang --target=armv6m-none-eabi -std=c99 -Oz -ffreestanding -fno-builtin -nostdlib -I${./runtime/c} \
              -c ${./runtime/c/shen_joy_vm.c} -o $out/lib/shen_joy_vm.o
            cp ${./runtime/c/shen_joy_vm.h} $out/include/
            ${pkgs.llvmPackages_22.llvm}/bin/llvm-size $out/lib/shen_joy_vm.o > $out/resource.txt
            printf '%s\n' 'target=armv6m-none-eabi' 'compiler=clang-22' > $out/toolchain.txt
          '';
          toolchain = pkgs.buildEnv {
            name = "shen-joy-toolchain";
            paths = [ shen-joy odin pkgs.gnumake ];
          };
        in { default = shen-joy; inherit shen-joy odin shen-reference mcu-runtime toolchain; }
          // nixpkgs.lib.mapAttrs' (v: nixpkgs.lib.nameValuePair
            "shen-reference-${builtins.replaceStrings [ "." ] [ "_" ] v}") references);
      apps = forAll (system: {
        default = { type = "app"; program = "${self.packages.${system}.shen-joy}/bin/shen-joy"; };
      });
      devShells = forAll (system:
        let pkgs = import nixpkgs { inherit system; };
        in { default = pkgs.mkShell { packages = [ self.packages.${system}.odin pkgs.gnumake ]; }; });
      checks = forAll (system:
        let
          pkgs = import nixpkgs { inherit system; };
          package = self.packages.${system}.shen-joy;
          # kernel-<v>: the pinned archive matches its hash and VERSION.
          kernelChecks = nixpkgs.lib.mapAttrs' (v: _: nixpkgs.lib.nameValuePair
            "kernel-${builtins.replaceStrings [ "." ] [ "_" ] v}"
            (pkgs.runCommand "shen-joy-kernel-${v}" { } ''
              got="$(tar -xzOf ${import ./nix/kernel-archive.nix { inherit (pkgs) fetchurl; } v} ShenOSKernel-${v}/VERSION | tr -d '[:space:]')"
              test "$got" = "${v}"
              grep -Eq '^SUPPORTED="(.* )?${builtins.replaceStrings [ "." ] [ "[.]" ] v}( .*)?"$' ${./scripts/differential.sh}
              grep -qx 'kernel="''${SHEN_KERNEL:-${kernels.default}}"' ${./scripts/differential.sh}
              touch $out
            '')) kernels.versions;
          # differential-<v>: only for kernels with a pinned reference.
          differentialChecks = nixpkgs.lib.mapAttrs' (v: _:
            let key = builtins.replaceStrings [ "." ] [ "_" ] v; in
            nixpkgs.lib.nameValuePair "differential-${key}"
              (pkgs.runCommand "shen-joy-differential-${v}" { nativeBuildInputs = [ package ]; } ''
                SHEN_KERNEL=${v} \
                SHEN_REFERENCE=${self.packages.${system}."shen-reference-${key}"}/bin/shen-reference \
                  bash ${./scripts/differential.sh} ${./tests}
                touch $out
              ''))
            (nixpkgs.lib.filterAttrs (_: k: k.reference != null) kernels.versions);
        in kernelChecks // differentialChecks // {
          inherit package;
          # The package derivation runs the Odin unit tests before building,
          # so this check cannot accidentally validate a different toolchain.
          unit = package;
          demo = pkgs.runCommand "shen-joy-demo" { } ''
            test "$(${package}/bin/shen-joy --demo)" = 37
            touch $out
          '';
          conformance = pkgs.runCommand "shen-joy-cross-conformance" { nativeBuildInputs = [ package pkgs.stdenv.cc pkgs.iverilog pkgs.yosys ]; } ''
            mkdir -p conformance runtime/c rtl
            cp ${./conformance/core.hex} conformance/core.hex
            cp ${./conformance/branch.hex} conformance/branch.hex
            cp ${./conformance/overflow.hex} conformance/overflow.hex
            cp ${./runtime/c/shen_joy_vm.c} runtime/c/shen_joy_vm.c
            cp ${./runtime/c/shen_joy_vm.h} runtime/c/shen_joy_vm.h
            cp ${./runtime/c/conformance.c} runtime/c/conformance.c
            cp ${./rtl/shen_joy_core.sv} rtl/shen_joy_core.sv
            cp ${./rtl/conformance_tb.sv} rtl/conformance_tb.sv
            cc -std=c99 -Wall -Wextra -Werror runtime/c/shen_joy_vm.c runtime/c/conformance.c -o c-conformance
            mkdir -p $out
            for vector in core branch overflow; do
              case "$vector" in
                core) expected=37; expected_status=0; expected_steps=6 ;;
                branch) expected=42; expected_status=0; expected_steps=4 ;;
                overflow) expected=0; expected_status=5; expected_steps=3 ;;
              esac
              c_result="$(./c-conformance conformance/$vector.hex)"
              odin_result="$(shen-joy run-hex conformance/$vector.hex)"
              iverilog -g2012 -s conformance_tb \
                -Pconformance_tb.CODE_FILE=\"conformance/$vector.hex\" \
                -Pconformance_tb.EXPECTED=$expected -Pconformance_tb.EXPECTED_STATUS=$expected_status \
                -Pconformance_tb.EXPECTED_STEPS=$expected_steps \
                -o rtl-sim rtl/shen_joy_core.sv rtl/conformance_tb.sv
              rtl_result="$(vvp rtl-sim | sed -n '/RESULT=/p' | head -n1)"
              test "$c_result" = "$odin_result"
              test "$rtl_result" = "$odin_result"
              printf '%s %s\n' "$vector" "$odin_result" >> $out/traces.txt
            done
            yosys -p 'read_verilog -sv rtl/shen_joy_core.sv; synth -top shen_joy_core; stat' > $out/synthesis.txt
          '';
          mcu = self.packages.${system}.mcu-runtime;
        });
    };
}
