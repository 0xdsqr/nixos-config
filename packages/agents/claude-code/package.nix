{ claude-code, lib }:
let
  version = "2.1.346";

  checksums = {
    darwin-arm64 = "c9458c623c8ed12e01f97fd75e7bacb5e401a624b7da2ede0c346e44d30541a3";
    darwin-x64 = "dd96b243c25703ceb0368a64b1e8f9c97b94c3a0c3f8793c5ed368f12a0ad810";
    linux-arm64 = "051e9b4128d7d97658950b0a9d0f86d9dafdfa202c2c2cd9442cae1dbbfa9b1a";
    linux-x64 = "1f7663578db0a763a9cc295f4176fdcf9c680c019345f4925a77e35f43a3553e";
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
