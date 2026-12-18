{ claude-code, lib }:
let
  version = "2.1.352";

  checksums = {
    darwin-arm64 = "04078d14d71f7b91cac2d3b219c3b0cb2cb0e43e28e720d0655a689bd1b31a70";
    darwin-x64 = "5d8631896564231d878d7447690e082ce2bb88c98df8f66e3ecf5c780b9e13c0";
    linux-arm64 = "1f3b1201fc96e87f68cb2653db49673242c8b1035b24847db9e0db0354316a2b";
    linux-x64 = "300b913d935ff95808859086b1e9c5649cc1218ff62ec6922085f005719eb5db";
  };

  manifest = {
    inherit version;
    platforms = lib.mapAttrs (_: checksum: {
      binary = "claude.zst";
      inherit checksum;
    }) checksums;
  };
in
claude-code.override { inherit manifest; }
