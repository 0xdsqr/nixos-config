{
  claudeConfigDir ? null,
  lib,
  stdenv,
  t3code,
  fetchFromGitHub,
  fetchPnpmDeps,
  libsecret,
  pkg-config,
  pnpm_12,
  rustPlatform,
  spdx-license-list-data,
}:
let
  version = "0.1.14";
  hash = "sha256-sR8dtnMN4GgSDIxpHf184n5LmclPPLGXsw+twSI/IlE=";
  pnpmDepsHash = "sha256-K7j5WuvXwTOWtK1o17e1Eh540BZtIm/8tvA8g1FHDnM=";
  cargoHash = "sha256-QartZALjE2BxgfKcV3CJjtG6oSNE/Vcbz2ESx1UrRbk=";
  wrapperArgs = [
    "--set-default"
    "NODE_EXTRA_CA_CERTS"
    "/etc/ssl/certs/ca-certificates.crt"
  ]
  ++ lib.optionals (claudeConfigDir != null) [
    "--set-default"
    "CLAUDE_CONFIG_DIR"
    claudeConfigDir
  ];

  src = fetchFromGitHub {
    owner = "pingdotgg";
    repo = "t3code";
    tag = "v${version}";
    inherit hash;
  };

  unwrapped = t3code.unwrapped.overrideAttrs (
    final: prev: {
      inherit version src;
      # nixpkgs packages an older release and rewrites the Vite dev host from
      # "localhost" to "127.0.0.1". Upstream defaults to "127.0.0.1" itself
      # since 0.1.14 and the line it matched is gone, so skip that patch. Its
      # SPDX cache seeding is covered by preBuild below.
      postPatch = "";
      # The desktop build compiles a libsecret helper (native/browser-secret) on Linux.
      nativeBuildInputs = prev.nativeBuildInputs ++ lib.optionals stdenv.hostPlatform.isLinux [ pkg-config ];
      buildInputs = (prev.buildInputs or [ ]) ++ lib.optionals stdenv.hostPlatform.isLinux [ libsecret ];
      # The third-party-licenses plugin downloads SPDX texts during the build, which
      # the sandbox blocks; seed its cache from nixpkgs for whatever version it pins.
      preBuild = ''
        spdxVersion=$(sed -n 's/^const SPDX_LICENSE_LIST_VERSION = "\(.*\)";$/\1/p' scripts/lib/third-party-licenses.ts)
        rm -rf ".generated/third-party-licenses/spdx/$spdxVersion"
        mkdir -p ".generated/third-party-licenses/spdx/$spdxVersion"
        cp ${spdx-license-list-data.json}/json/details/*.json ".generated/third-party-licenses/spdx/$spdxVersion/"
        chmod u+w ".generated/third-party-licenses/spdx/$spdxVersion/"*.json
      ''
      + prev.preBuild;
      # pnpmBuildHook's recursive `pnpm run --filter=...` collapses vp's task output,
      # hiding build errors; run the same root script directly so it streams.
      buildPhase = ''
        runHook preBuild
        pnpm run build:desktop
        runHook postBuild
      '';
      # Match nixpkgs' build hooks and upstream's packageManager (pnpm 12).
      pnpmDeps = fetchPnpmDeps {
        pnpm = pnpm_12;
        inherit (final)
          pname
          version
          src
          pnpmWorkspaces
          ;
        fetcherVersion = 5;
        hash = pnpmDepsHash;
      };
    }
  );

  resourceMonitor = t3code.resourceMonitor.overrideAttrs (_: {
    inherit version src;
    # This test compares its own readings with /bin/ps, which the macOS build
    # sandbox does not provide.
    checkFlags = [ "--skip=mac_process_identities::reports_the_same_process_group_and_start_second_as_ps" ];
    cargoDeps = rustPlatform.fetchCargoVendor {
      pname = "t3code-resource-monitor";
      inherit version src;
      sourceRoot = "${src.name}/native/resource-monitor";
      hash = cargoHash;
    };
  });
  wrapped = t3code.override {
    t3code-unwrapped = unwrapped;
    t3code-resource-monitor = resourceMonitor;
    enableCodex = false;
  };
in
wrapped.overrideAttrs (prev: {
  # Finder-launched apps do not reliably inherit Home Manager's shell
  # environment. Give T3's Electron/Node process the host CA bundle directly
  # so private roots added through security.pki are available to Claude Code.
  # t3code is a symlinkJoin-style derivation with a custom buildCommand, so
  # ordinary phase hooks such as postBuild are not executed.
  buildCommand = prev.buildCommand + ''
    for program in "$out/bin"/*; do
      wrapProgram "$program" ${lib.escapeShellArgs wrapperArgs}
    done
  '';
})
