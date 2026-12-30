{ inputs, ... }: {
  flake.homeModules.tyto =
    { config, lib, ... }:
    let
      inherit (lib.modules) mkDefault mkIf;
      inherit (lib.options) mkEnableOption;

      cfg = config.dsqr.home.tyto;
      inherit (config.dsqr) theme;
    in
    {
      imports = [ inputs.tyto.homeModules.default ];

      options.dsqr.home.tyto.enable = mkEnableOption "Tyto, a window for terminals and coding agents";

      config = mkIf cfg.enable {
        programs.tyto = {
          enable = true;

          # Tyto can't change settings that Nix writes, so all of them belong
          # here: https://github.com/0xdsqr/tyto/blob/main/docs/settings.md
          settings = {
            appearance.theme = mkDefault (if theme.isDark then "dark" else "light");
            terminal.font = mkDefault theme.font.mono.name;
          };
        };
      };
    };
}
