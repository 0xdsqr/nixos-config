{ claude-code, lib }:
let
  version = "2.1.335";

  checksums = {
    darwin-arm64 = "8b8c1ed2c31b2343edf17f55f2edf7c41185006456d36cb83430a043e9bf1625";
    darwin-x64 = "02002cbeee57591edc53077e9303b93584f2fde531b84fa5ce1c3fd038baf567";
    linux-arm64 = "5a180a546560a4707e0c8a3093a80aad811d0c921343a03b5e5ac33e36845a8f";
    linux-x64 = "e72c0f72b1e357de364e312490db555d1b82818cdbe7304842b9ebdb8d92143c";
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
