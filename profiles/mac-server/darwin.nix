# Baseline for every Mac server, the macOS counterpart of
# profiles/server/nixos.nix: always on, a bare home environment, and three
# ways in over the tailnet, Rex, Charon and Screen Sharing. Hosts import this
# and add only what they need on top.
{
  config,
  hostName,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib.meta) getExe;
  inherit (lib.modules) mkAfter;

  userName = config.dsqr.darwin.personal.user.name;
  userHome = config.dsqr.darwin.personal.user.home;

  rex = inputs.rex.packages.${pkgs.stdenv.hostPlatform.system}.rex;
  tailscale = getExe config.services.tailscale.package;

  # Same port as the NixOS hosts, so every server is
  # https://<host>.<tailnet>:7297 in Rex.
  rexHttpsPort = 7297;

  # Tailscale Serve terminates HTTPS on the tailnet and forwards to this
  # socket. Rex asks tailscaled who each caller is and admits only this
  # machine's owner.
  rexServeSocket = "${userHome}/.local/state/rex/tailnet-serve.sock";
in
{
  imports = [ inputs.charon.darwinModules.default ];

  dsqr.darwin = {
    bat.enable = false;
    determinate.enable = true;
    homebrew.enable = false;
    packages.screen.enable = false;

    desktop = {
      tailscale.mode = "daemon";

      browsers.helium.policy.enable = false;
      dock.enable = false;
      docker.enable = false;
      lapdog.enable = false;
      maccy.enable = false;
      obsidian.enable = false;
      spotify.enable = false;
      system.enable = false;
    };
  };

  dsqr.nix.settings = {
    trusted-users = [
      "root"
      userName
    ];
    max-jobs = 2;
  };

  home-manager.users.${userName} = {
    programs.pi.enable = false;

    dsqr.home = {
      aws.enable = false;
      bat.enable = false;
      btop.enable = false;
      claudeCode.enable = false;
      codex.enable = false;
      difftastic.enable = false;
      hushlogin.enable = false;
      neovim.enable = false;
      ollama.enable = false;
      opencode.enable = false;
      ssh.enable = false;
      tailscale.enable = false;
      versionControl.enable = false;
      xdg.enable = false;

      # The same shell and prompt as the other Macs, but with the vim that
      # macOS has, as Neovim is not here.
      nu = {
        extraAliases = {
          v = "^vim";
          vim = "^vim";
        };
        extraConfig = /* nu */ ''
          $env.EDITOR = "vim"
          $env.VISUAL = "vim"
          $env.config.buffer_editor = "vim"
        '';
      };

      packages = {
        containers.enable = false;
        databases.enable = false;
        debugging.enable = false;
        kubernetes.enable = false;
        media.enable = false;
        networkTools.enable = false;
        node.enable = false;
        shellUtils.enable = false;
        signing.enable = false;
      };

      desktop = {
        browsers.helium.enable = false;
        codexbar.enable = false;
        ghostty.enable = false;
        hammerspoon.enable = false;
        obsidian.enable = false;
      };
    };
  };

  # Rex. On a desktop Mac the Rex app runs the server; a headless server has
  # no app session, so launchd runs it as the user instead.
  launchd.daemons.rex-server = {
    script = ''
      /bin/mkdir -p ${lib.escapeShellArg (dirOf rexServeSocket)}
      exec ${getExe rex} server run \
        --extra-listen ${lib.escapeShellArg "tailnet-serve://${rexServeSocket}"}
    '';
    serviceConfig = {
      UserName = userName;
      GroupName = "staff";
      EnvironmentVariables = {
        HOME = userHome;
        LANG = "en_US.UTF-8";
        LOGNAME = userName;
        PATH = lib.concatStringsSep ":" [
          "/etc/profiles/per-user/${userName}/bin"
          "/run/current-system/sw/bin"
          "/nix/var/nix/profiles/default/bin"
          "/usr/local/bin"
          "/usr/bin"
          "/bin"
          "/usr/sbin"
          "/sbin"
        ];
        # Rex terminals use TERM=xterm-rex; programs need its terminfo entry.
        TERMINFO_DIRS = "${rex}/share/terminfo:";
        USER = userName;
      };
      KeepAlive = true;
      ProcessType = "Interactive";
      RunAtLoad = true;
      WorkingDirectory = userHome;
      StandardErrorPath = "${userHome}/Library/Logs/rex-server.log";
      StandardOutPath = "${userHome}/Library/Logs/rex-server.log";
    };
  };

  # `tailscale wait` holds until tailscaled is connected, so this also works
  # at boot. Serve keeps its config, so one successful run is enough; launchd
  # retries until then.
  launchd.daemons.rex-tailscale-serve = {
    script = ''
      ${tailscale} wait
      exec ${tailscale} serve --bg --https=${toString rexHttpsPort} unix:${rexServeSocket}
    '';
    serviceConfig = {
      KeepAlive.SuccessfulExit = false;
      RunAtLoad = true;
      ThrottleInterval = 10;
      StandardErrorPath = "/var/log/rex-tailscale-serve.log";
      StandardOutPath = "/var/log/rex-tailscale-serve.log";
    };
  };

  # Charon answers on the tailnet address and asks Tailscale who each caller
  # is, admitting only this machine's owner. Like Rex, it runs from boot.
  programs.charon = {
    enable = true;
    host.enable = true;
  };

  # Terminals say with COLORTERM that they show every colour. macOS only lets
  # the language settings through.
  services.openssh.extraConfig = "AcceptEnv COLORTERM";

  # Screen Sharing, the GUI way in: from another Mac, open
  # vnc://<host>.<tailnet>. Admin accounts can sign in.
  system.activationScripts.postActivation.text = mkAfter /* bash */ ''
    /bin/launchctl enable system/com.apple.screensharing
    /bin/launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist 2>/dev/null || true
  '';

  networking = {
    inherit hostName;
    computerName = hostName;
    localHostName = hostName;
  };

  power = {
    restartAfterFreeze = true;
    restartAfterPowerFailure = true;

    sleep = {
      allowSleepByPowerButton = false;
      computer = "never";
      display = "never";
      harddisk = "never";
    };
  };

  system.activationScripts.power.text = mkAfter /* bash */ ''
    /usr/bin/pmset -a \
      standby 0 \
      powermode 2 \
      womp 1 \
      tcpkeepalive 1 \
      powernap 1
  '';
}
