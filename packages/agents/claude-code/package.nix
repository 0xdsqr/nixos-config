{ claude-code, lib }:
let
  version = "2.1.347";

  checksums = {
    darwin-arm64 = "c4ec190a8a0307c0c5424f43b307c87c73b557823bfc115c98791170ca160fa1";
    darwin-x64 = "1d1d78bc9aeb73894ff3b5bdad62881d50e134db4ccc09a72b446fecad036ee7";
    linux-arm64 = "a7792592f3c407095f8cc9688b03d409557550914275e3634b29977086727a4a";
    linux-x64 = "48a3a2dc5d2e38468a07bbde2590b043c185aa99a8168c808eb84373208d533e";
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
