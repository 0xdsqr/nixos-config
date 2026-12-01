{ claude-code, lib }:
let
  version = "2.1.333";

  checksums = {
    darwin-arm64 = "193e8ec63a682b58e829a75a1db02d1df49ae80ec4cca684f8e1ad324d120dd4";
    darwin-x64 = "1938247fbf7e01038189aecf6ccf049c5f810897fbe3a8b4e5ec95ea77d8910f";
    linux-arm64 = "1034cd037c9f5450999888e09058e31418b9a4df141a937224b82b69d188f448";
    linux-x64 = "016e97d633063573c7b8aea756769227eb4e08ec4c1da8bf77ddcd68f37d8c66";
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
