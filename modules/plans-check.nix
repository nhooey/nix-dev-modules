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
      cfg = config.nixDevModules.plansCheck;
      plansFileset = lib.fileset.unions (
        [
          (cfg.root + "/${cfg.plansDir}")
        ]
        ++ lib.optionals (cfg.preferencesFile != null) [
          (lib.fileset.maybeMissing (cfg.root + "/${cfg.preferencesFile}"))
        ]
        ++ map (rel: lib.fileset.maybeMissing (cfg.root + "/${rel}")) (cfg.linkedPaths ++ cfg.extraPaths)
      );
      plansSrc = lib.fileset.toSource {
        inherit (cfg) root;
        fileset = plansFileset;
      };
    in
    {
      options.nixDevModules.plansCheck = {
        enable = lib.mkEnableOption "offline declarative-plans validation check";

        checkName = lib.mkOption {
          type = lib.types.str;
          default = "plans";
          description = "Attribute name created under perSystem checks.";
        };

        root = lib.mkOption {
          type = lib.types.path;
          description = "Repository root path used to filter plan files via lib.fileset.";
        };

        plansDir = lib.mkOption {
          type = lib.types.str;
          default = "plans";
          description = "Relative directory under root holding declarative plan graphs.";
        };

        preferencesFile = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Optional relative path under root to the plan-graph preferences file.";
        };

        linkedPaths = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [
            "AGENTS.md"
            "README.md"
            "docs"
            "spec"
          ];
          description = "Non-volatile repository paths relative to root included via lib.fileset.maybeMissing so parent-relative Markdown links from plans/ resolve inside the Nix sandbox without invalidating checks.plans on source-code edits.";
        };

        extraPaths = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Additional repository paths relative to root included alongside linkedPaths via lib.fileset.maybeMissing.";
        };

        plansPackage = lib.mkOption {
          type = lib.types.package;
          description = "The declarative-plans CLI package providing the `plans` binary.";
        };
      };

      config = lib.mkIf cfg.enable {
        checks.${cfg.checkName} =
          pkgs.runCommand "plans-check"
            {
              PLANS_SRC = plansSrc;
              nativeBuildInputs = [
                cfg.plansPackage
                pkgs.jq
              ];
            }
            ''
              bash ${../scripts/run-plans-check.sh}
              touch "$out"
            '';
      };
    }
  );
}
