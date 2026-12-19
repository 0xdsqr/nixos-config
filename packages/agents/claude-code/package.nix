{ claude-code, lib }:
let
  version = "2.1.353";

  checksums = {
    darwin-arm64 = "18ad07e85cb99016d24ea1de1b1c43c7db86621d554fe25fe4d1326a7ee5f9d8";
    darwin-x64 = "a8d8c78c9e0f3812919aff316843c083168564107ff154f59d7f2d0c12deb1d1";
    linux-arm64 = "936c94327bf4a5adfdb073941fd44312425f7456a33b165c7ad8043f5cbe7763";
    linux-x64 = "95c3acaccb362875218c36a2bb9f8f3019a7b92298f9bedbbcfc1bc4fa561bb2";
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
