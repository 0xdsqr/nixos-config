{ claude-code, lib }:
let
  version = "2.1.336";

  checksums = {
    darwin-arm64 = "29ccd88501db103f95eaee154d4b59f91d81fbf6a3f37dc4bca7f8f61b9abab9";
    darwin-x64 = "eade11ef9df0d61ea0e4d4b342b6a3b5ec5ea3c9a04435829cbf4a56ed4d9067";
    linux-arm64 = "2e144d2cc0ed7517747fa28c4f137f0696440ed60b4d46717bc8434b57222d59";
    linux-x64 = "7acff5087d2b643ad150053fad712be85caa30a09b6f140664a150bdf97e2909";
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
