{ claude-code, lib }:
let
  version = "2.1.348";

  checksums = {
    darwin-arm64 = "06e23f44928497e18570fab70873ab4f52f3ff7344cc3f19002d18dfac319b8c";
    darwin-x64 = "a799966f5456222d83f5e01946d69cb2267deef96525d50c0d2cd452f3995c86";
    linux-arm64 = "becd4eb79e3cf65d577c91cab45a61a590cccee9a3f3b8ca347abaea1a3fb6d2";
    linux-x64 = "c6fed7cb54db2fa631dda18c49fafbbc0bac80aaec97393d909357e9879c03f9";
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
