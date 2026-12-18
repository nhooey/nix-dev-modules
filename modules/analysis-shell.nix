{ moduleLib }:
{
  flake-parts-lib,
  ...
}:
{
  options.perSystem = flake-parts-lib.mkPerSystemOption (
    {
      config,
      lib,
      options,
      pkgs,
      ...
    }:
    let
      cfg = config.nixDevModules.analysisShell;
      selectedCommands = moduleLib.selectCommands {
        inherit pkgs;
        inherit (cfg) includeCore languages;
      };
    in
    {
      options.nixDevModules.analysisShell = {
        enable = lib.mkEnableOption "opt-in devshells.analysis structural analysis shell";

        name = lib.mkOption {
          type = lib.types.str;
          default = "analysis";
          description = "Devshell launcher name on PATH (pick a name that does not shadow the project's CLI).";
        };

        motd = lib.mkOption {
          type = lib.types.str;
          default = "${cfg.name} — run 'menu' to list commands.";
          description = "Greeting printed when entering the analysis devshell.";
        };

        includeCore = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Include language-agnostic and Nix structural analysis tools.";
        };

        languages = lib.mkOption {
          type = lib.types.listOf (lib.types.enum moduleLib.supportedLanguages);
          default = [ ];
          description = "Language-specific analyzer presets to add to devshells.analysis.";
        };

        extraPackages = lib.mkOption {
          type = lib.types.listOf lib.types.package;
          default = [ ];
          description = "Additional packages (such as a pinned toolchain) included in devshells.analysis.";
        };

        extraCommands = lib.mkOption {
          type = lib.types.listOf (lib.types.attrsOf lib.types.anything);
          default = [ ];
          description = "Additional numtide/devshell command entries appended to devshells.analysis.";
        };
      };

      config = lib.optionalAttrs (options ? devshells) {
        devshells = lib.mkIf cfg.enable {
          analysis = {
            inherit (cfg) motd name;
            packages = cfg.extraPackages;
            commands = selectedCommands ++ cfg.extraCommands;
          };
        };
      };
    }
  );
}
