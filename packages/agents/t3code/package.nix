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
  zstd,
}:
let
  version = "0.1.19-nightly.20261230.7005";
  hash = "sha256-pp0JCEn/aufufN0K1pzu3K9ea1Qqy/CP72hLzshdifg=";
  pnpmDepsHash = "sha256-v7AnHdDBnQtbRS8KFZQAwLG9ABX2B6xLJcLOlsryeQo=";
  cargoHash = "sha256-QartZALjE2BxgfKcV3CJjtG6oSNE/Vcbz2ESx1UrRbk=";
  # T3 Code pins its pnpm in package.json (packageManager), and nightlies move
  # past nixpkgs' pnpm_12, which then rejects the lockfile. Build the pinned
  # version; update-pins keeps these in step with each T3 Code bump.
  pnpmVersion = "12.26.0";
  pnpmSrcHash = "sha256-2tfLwn9otsByuIEozksOVV9f7jcPhIkVveMd6CfkQdc=";
  pnpmCargoHash = "sha256-VIwECY9es+86zTHN6nI+E8AakBn+1aB1+U0jbcV2H88=";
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

  pnpm =
    (pnpm_12.override {
      version = pnpmVersion;
      srcHash = pnpmSrcHash;
      cargoHash = pnpmCargoHash;
      # nixpkgs' patches target its own pnpm release.
      patches = [ ];
      cargoPatches = [ ];
    }).overrideAttrs
      (prev: {
        # Newer pnpm links the system zstd (zstd-sys), which nixpkgs' build omits.
        buildInputs = prev.buildInputs ++ [ zstd ];
      });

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
      nativeBuildInputs =
        map (input: if (input.pname or "") == "pnpm" then pnpm else input) prev.nativeBuildInputs
        ++ lib.optionals stdenv.hostPlatform.isLinux [ pkg-config ];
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
      pnpmDeps = fetchPnpmDeps {
        inherit pnpm;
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
  # Exposed so update-pins can resolve the pinned pnpm's Cargo hash.
  passthru = (prev.passthru or { }) // {
    inherit pnpm;
  };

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
