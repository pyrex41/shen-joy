# Supported community ShenOSKernel releases (Shen-Language/shen-sources tag
# shen-<version>), unmodified. shen-joy runs no kernel code: a kernel entry
# fixes the semantic baseline of the bounded subset and the differential
# reference used to check it. See PROVENANCE.md.
#
# `reference` is the published Shen/CL source release built on that kernel, or
# null while there is none. A null reference gets no differential flake check;
# run scripts/differential.sh with SHEN_REFERENCE instead.
{
  default = "43.7";
  versions = {
    "43.7" = {
      commit = "7b1d1305a4acab575cffda344c6048b14b0e37c7";
      sha256 = "55911dd95b719aa0eaeff8fbd926fcbbb9cfafab04dc01f6e283750b9461e487";
      reference = null;
    };
    "43.4" = {
      commit = "f34b307b490880eedcfe1f5e5d3cc24ca3d2602e";
      sha256 = "15e7972e6bf0cd65d37c2eba85750b8839d2dbadda41027eae0c88e5017a2756";
      reference = {
        # pyrex41/shen-cl tag v3.3.0, commit b4759cd82dd13e7f3ffaee402cee4c325c957dcd.
        shenVersion = "3.3.0";
        sha256 = "4c901d693ec3cbf6b94f09372c34e0ede3075e56345001a8904c54a199011cf0";
      };
    };
  };
}
