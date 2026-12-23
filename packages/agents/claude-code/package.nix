{ claude-code, lib }:
let
  version = "2.1.357";

  checksums = {
    darwin-arm64 = "72ff1e8731e95610283ceefb19941c99c0320e1ec3a116b0d273bdf4d33ed70e";
    darwin-x64 = "01bb2c615177de4e1625585603fde718137b5c0aac47a70f030f68a525772b8a";
    linux-arm64 = "5f77998705cb1de090977fa74dfbe68451ff1edd99189f88cf3c6906de1cc6f0";
    linux-x64 = "c81b613497998c45b2e87dfb0416a35aefbe0656a7401a05b98d4b108032d2df";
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
