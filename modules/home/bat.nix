{
  flake.homeModules.bat =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (lib.meta) getExe;
      inherit (lib.modules) mkIf;
      inherit (lib.options) mkEnableOption mkOption;
      inherit (lib.types) package;

      cfg = config.dsqr.home.bat;

      batPager = pkgs.callPackage (
        {
          bat,
          lib,
          writeShellScriptBin,
        }:
        writeShellScriptBin "bat-pager" /* bash */ ''
          exec ${lib.meta.getExe bat} --plain "$@"
        ''
      ) { };
    in
    {
      options.dsqr.home.bat = {
        enable = mkEnableOption "bat defaults for the shell and pager" // {
          default = true;
        };

        package = mkOption {
          type = package;
          default = pkgs.bat;
          description = "bat package to install and configure.";
        };
      };

      config = mkIf cfg.enable {
        home.packages = [
          cfg.package
          pkgs.less
          batPager
        ];

        # Resolved through PATH: a store path would keep shells opened before a
        # rebuild on the old bat, which cannot read the refreshed cache.
        home.sessionVariables.MANPAGER = "bat-pager";
        home.sessionVariables.PAGER = "bat-pager";

        programs.nushell.shellAliases.cat = "bat";
        programs.nushell.shellAliases.less = "bat --plain";

        xdg.configFile."bat/config" = {
          text = /* ini */ ''
            --style=numbers,changes,header
            --theme=dsqr
            --pager="${getExe pkgs.less} --quit-if-one-screen --quit-on-intr --RAW-CONTROL-CHARS"
          '';
        };

        xdg.configFile."bat/themes/dsqr.tmTheme" = {
          text = config.dsqr.theme.batTheme;
        };
      };
    };
}
