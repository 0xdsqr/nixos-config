{ claude-code, lib }:
let
  version = "2.1.351";

  checksums = {
    darwin-arm64 = "b13c2a56cafaaa49e341729f5590af1389614e0c08c974a73f07093b3afda39b";
    darwin-x64 = "00e802b1f12125fa703eef4b1edd8abc4c1ef3466a0f5350bbb64b3b168d04db";
    linux-arm64 = "152da5e7090517c7c63e65116597fa5f60b4f7f51a02a2372c9725b19e8af753";
    linux-x64 = "bd7fa666e497eee61ba934dba1135d0b625cd65eb668d77c81707cd910d41ed8";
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
