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
      cfg = config.nixDevModules.lefthook;
      lefthookLib = moduleLib.lefthook;

      mkPresetOptions = slug: preset: {
        enable = lib.mkEnableOption "pre-push ${slug} preset (${preset.description})";

        name = lib.mkOption {
          type = lib.types.str;
          default = preset.name;
          description = "Lefthook job name for the ${slug} pre-push preset.";
        };

        glob = lib.mkOption {
          type = lib.types.nullOr (lib.types.listOf lib.types.str);
          default = preset.glob;
          description = "Path-filtering globs for the ${slug} pre-push preset (null omits glob filtering).";
        };

        exclude = lib.mkOption {
          type = lib.types.nullOr (lib.types.listOf lib.types.str);
          default = null;
          description = "Optional exclude globs for the ${slug} pre-push preset.";
        };

        run = lib.mkOption {
          type = lib.types.str;
          default = preset.run;
          description = "Command executed by the ${slug} pre-push preset.";
        };

        failText = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Optional failure message printed when the ${slug} pre-push job fails.";
        };

        extraAttrs = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = { };
          description = "Additional lefthook job fields merged into the ${slug} pre-push job.";
        };
      };

      hasDevshellCommand = (options ? devshells) && (cfg.devShellName != null);
      syncHint =
        if cfg.syncPackageName != null && hasDevshellCommand then
          "`${cfg.syncCommandName}` (in `nix develop`) or `nix run .#${cfg.syncPackageName}`"
        else if cfg.syncPackageName != null then
          "`nix run .#${cfg.syncPackageName}`"
        else
          "`${cfg.syncCommandName}`";

      builtConfigData = lefthookLib.buildConfig {
        inherit (cfg)
          globMatcher
          noAutoInstall
          preCommit
          prePush
          extraConfig
          ;
      };

      builtConfigFile = lefthookLib.mkLefthookConfigFile {
        inherit pkgs;
        configData = builtConfigData;
        name = builtins.baseNameOf cfg.configFile;
        headerCommand = cfg.syncCommandName;
      };

      builtSyncPackage = lefthookLib.mkSyncLefthookPackage {
        inherit pkgs;
        generatedConfig = builtConfigFile;
        inherit (cfg) configFile;
        name = cfg.syncCommandName;
      };
    in
    {
      options.nixDevModules.lefthook = {
        enable = lib.mkEnableOption "declarative lefthook configuration, offline drift check, and sync helper";

        root = lib.mkOption {
          type = lib.types.path;
          description = "Repository root path used to filter the tracked lefthook config file via lib.fileset.";
        };

        configFile = lib.mkOption {
          type = lib.types.str;
          default = "lefthook.yml";
          description = "Relative path under root to the tracked lefthook configuration file.";
        };

        checkName = lib.mkOption {
          type = lib.types.str;
          default = "lefthook-config";
          description = "Attribute name created under perSystem checks.";
        };

        globMatcher = lib.mkOption {
          type = lib.types.enum lefthookLib.supportedGlobMatchers;
          default = "doublestar";
          description = "Top-level lefthook glob_matcher setting.";
        };

        noAutoInstall = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Emit no_auto_install: true so lefthook run never modifies repo hooks or warns on global core.hooksPath.";
        };

        validateWithLefthook = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Validate the generated YAML offline with pkgs.lefthook inside the drift check.";
        };

        lefthookPackage = lib.mkOption {
          type = lib.types.package;
          default = pkgs.lefthook;
          defaultText = lib.literalExpression "pkgs.lefthook";
          description = "Lefthook package used for offline schema validation inside checks.<checkName>.";
        };

        syncPackageName = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = "sync-lefthook";
          description = "Attribute name exported under perSystem packages for the sync helper, or null to omit.";
        };

        syncCommandName = lib.mkOption {
          type = lib.types.str;
          default = "sync-lefthook";
          description = "Executable and devshell command name for the sync helper.";
        };

        devShellName = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = "default";
          description = "Attribute name under perSystem devshells to receive the sync-lefthook command when numtide/devshell is imported, or null to omit.";
        };

        category = lib.mkOption {
          type = lib.types.str;
          default = "git";
          description = "Devshell command category for the sync-lefthook helper.";
        };

        preCommit = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Include pre-commit jobs in the generated lefthook configuration.";
          };

          parallel = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Run pre-commit jobs in parallel.";
          };

          treefmt = {
            enable = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = "Include a fast staged formatting/lint check with treefmt in pre-commit.";
            };

            name = lib.mkOption {
              type = lib.types.str;
              default = lefthookLib.defaultPreCommitTreefmt.name;
              description = "Lefthook job name for the pre-commit treefmt check.";
            };

            run = lib.mkOption {
              type = lib.types.str;
              default = lefthookLib.defaultPreCommitTreefmt.run;
              description = "Command executed by the pre-commit treefmt check.";
            };

            stageFixed = lib.mkOption {
              type = lib.types.bool;
              default = lefthookLib.defaultPreCommitTreefmt.stageFixed;
              description = "Whether lefthook should re-stage files modified by the treefmt job (defaults to false so hooks never mutate the git index silently).";
            };

            glob = lib.mkOption {
              type = lib.types.nullOr (lib.types.listOf lib.types.str);
              default = null;
              description = "Optional path-filtering globs for the pre-commit treefmt check.";
            };

            exclude = lib.mkOption {
              type = lib.types.nullOr (lib.types.listOf lib.types.str);
              default = null;
              description = "Optional exclude globs for the pre-commit treefmt check.";
            };

            failText = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = "Optional failure message printed when the pre-commit treefmt check fails.";
            };

            extraAttrs = lib.mkOption {
              type = lib.types.attrsOf lib.types.anything;
              default = { };
              description = "Additional lefthook job fields merged into the pre-commit treefmt job.";
            };
          };

          extraJobs = lib.mkOption {
            type = lib.types.listOf (lib.types.attrsOf lib.types.anything);
            default = [ ];
            description = "Additional pre-commit jobs appended after the built-in treefmt job.";
          };
        };

        prePush = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Include enabled pre-push presets and extraJobs in the generated lefthook configuration.";
          };

          parallel = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Run pre-push jobs in parallel.";
          };

          extraJobs = lib.mkOption {
            type = lib.types.listOf (lib.types.attrsOf lib.types.anything);
            default = [ ];
            description = "Additional pre-push jobs appended after enabled language/workflow presets.";
          };
        }
        // lib.mapAttrs mkPresetOptions lefthookLib.prePushPresets;

        extraConfig = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = { };
          description = "Top-level escape hatch recursively merged into the generated lefthook configuration.";
        };

        configData = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          readOnly = true;
          description = "Computed pure-Nix lefthook configuration attribute set.";
        };

        generatedConfig = lib.mkOption {
          type = lib.types.package;
          readOnly = true;
          description = "Derivation containing the generated canonical lefthook YAML file.";
        };

        syncPackage = lib.mkOption {
          type = lib.types.package;
          readOnly = true;
          description = "Executable package writing the generated lefthook configuration to the repository root.";
        };
      };

      config = lib.mkIf cfg.enable (
        lib.mkMerge [
          {
            nixDevModules.lefthook = {
              configData = builtConfigData;
              generatedConfig = builtConfigFile;
              syncPackage = builtSyncPackage;
            };

            checks.${cfg.checkName} = lefthookLib.mkLefthookDriftCheck {
              inherit pkgs syncHint;
              inherit (cfg)
                root
                configFile
                validateWithLefthook
                lefthookPackage
                ;
              generatedConfig = builtConfigFile;
              name = cfg.checkName;
            };
          }
          (lib.optionalAttrs (options ? packages) (
            lib.mkIf (cfg.syncPackageName != null) {
              packages.${cfg.syncPackageName} = builtSyncPackage;
            }
          ))
          (lib.optionalAttrs (options ? devshells) (
            lib.mkIf (cfg.devShellName != null) {
              devshells.${cfg.devShellName}.commands = [
                {
                  name = cfg.syncCommandName;
                  inherit (cfg) category;
                  help = "Write the Nix-generated ${cfg.configFile} to the repository root";
                  package = builtSyncPackage;
                }
              ];
            }
          ))
        ]
      );
    }
  );
}
