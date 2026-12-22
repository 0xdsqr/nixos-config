{ claude-code, lib }:
let
  version = "2.1.355";

  checksums = {
    darwin-arm64 = "ab57703c66f6da53767aba34309ba69dea142dcc1a39bd4845878ec6db94b026";
    darwin-x64 = "8e0dad10ec0077a812886ea72a9f563617185e55238de5e0fbf27f16391662fe";
    linux-arm64 = "95a32606169178802aeb6196df14ba3b79dab9ce77c7d10e7ca36f8dbe2ee869";
    linux-x64 = "e0e4c62c5d9c9ae6b8c66104ab3dedca89d8b702fddd21a219a44e4a57a18426";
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
