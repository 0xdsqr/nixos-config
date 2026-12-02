{ claude-code, lib }:
let
  version = "2.1.334";

  checksums = {
    darwin-arm64 = "b1b0a7005a87bc0f46fa6d7f2a80d6b827463e8eaae341fc07163586f5d6ddf9";
    darwin-x64 = "83c5f6b3c41d2bfc2e10808918ffd39d3b765c19964f595c0d85f50f71a120cb";
    linux-arm64 = "35f12a8209b1e961e9517f080ac2bb2b182c9f22c73c4e558fb9c63a1df4a44c";
    linux-x64 = "6e9a33ea03db155d11eeb65ce30ae18067247dc47115499cbc1c3fd769759b35";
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
