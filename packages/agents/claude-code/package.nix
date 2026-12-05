{ claude-code, lib }:
let
  version = "2.1.337";

  checksums = {
    darwin-arm64 = "84368621dcb97a94a811160bd2b00dbe890f14e96251c51d115d9a15e3655eea";
    darwin-x64 = "73cb73726ce7c0ab53b969a0c143dd26224ecbe859f08493edab13acc7d2358a";
    linux-arm64 = "7f5746dff209ed41aa3fdd20c65b1f33b85e77e3748f393d681e846583001523";
    linux-x64 = "ed9c665a03a0c26f0fb42e8b7a1d50772ed0f38bebcbecaf15960b54e5f5c3ca";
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
