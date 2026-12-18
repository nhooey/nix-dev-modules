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
      pkgs,
      ...
    }:
    let
      cfg = config.nixDevModules.astGrepChecks;
    in
    {
      options.nixDevModules.astGrepChecks = {
        enable = lib.mkEnableOption "offline ast-grep structural taste check";

        checkName = lib.mkOption {
          type = lib.types.str;
          default = "ast-grep";
          description = "Attribute name created under perSystem checks.";
        };

        src = lib.mkOption {
          type = lib.types.path;
          description = "Source tree scanned by ast-grep.";
        };

        configPath = lib.mkOption {
          type = lib.types.path;
          default = "${moduleLib.astGrepRules}/sgconfig.yml";
          description = "Path to the ast-grep sgconfig.yml file.";
        };

        failOnWarning = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Treat warning-severity ast-grep matches as check failures.";
        };
      };

      config = lib.mkIf cfg.enable {
        checks.${cfg.checkName} =
          pkgs.runCommand "ast-grep-check"
            {
              AST_GREP_CONFIG = cfg.configPath;
              AST_GREP_SRC = cfg.src;
              AST_GREP_FAIL_ON_WARNING = if cfg.failOnWarning then "1" else "0";
              nativeBuildInputs = [ pkgs.ast-grep ];
            }
            ''
              bash ${../scripts/run-ast-grep-check.sh}
              touch "$out"
            '';
      };
    }
  );
}
