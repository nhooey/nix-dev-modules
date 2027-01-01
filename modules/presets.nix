{
  moduleLib,
  subModules ? [ ],
}:
{
  flake-parts-lib,
  ...
}:
{
  imports = subModules;

  options.perSystem = flake-parts-lib.mkPerSystemOption (
    {
      config,
      lib,
      options,
      pkgs,
      ...
    }:
    let
      repoPresets = moduleLib.repoPresets;
      topCfg = config.nixDevModules.presets;

      mkArchetypeOptions =
        slug: spec:
        let
          archCfg = topCfg.${slug};
          defaultToolPackages = repoPresets.resolveToolPackages {
            inherit pkgs;
            attrs = spec.devShell.extraToolAttrs;
            darwinAttrs = spec.devShell.darwinToolAttrs;
          };
        in
        {
          enable = lib.mkEnableOption "the ${slug} repository archetype preset (${spec.description})";

          name = lib.mkOption {
            type = lib.types.str;
            description = "Repository name used to derive default devshell (`<name>-dev`) and analysis shell (`<name>-analysis`) names.";
          };

          root = lib.mkOption {
            type = lib.types.path;
            description = "Repository root path (typically `../.`) used for plans detection, ast-grep scanning, lefthook drift checks, and lockfile checks.";
          };

          plansDir = lib.mkOption {
            type = lib.types.str;
            default = topCfg.plansDir;
            defaultText = lib.literalExpression "config.nixDevModules.presets.plansDir";
            description = "Relative directory under root holding declarative plan graphs.";
          };

          plansPackage = lib.mkOption {
            type = lib.types.nullOr lib.types.package;
            default = topCfg.plansPackage;
            defaultText = lib.literalExpression "config.nixDevModules.presets.plansPackage";
            description = "Optional declarative-plans package; enables plansCheck automatically when `<root>/<plansDir>` exists.";
          };

          plansPreferencesFile = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = topCfg.plansPreferencesFile;
            defaultText = lib.literalExpression "config.nixDevModules.presets.plansPreferencesFile";
            description = "Optional relative path under root to the plan-graph preferences file (auto-detected when null).";
          };

          markdownSentencePerLinePkg = lib.mkOption {
            type = lib.types.nullOr lib.types.package;
            default = topCfg.markdownSentencePerLinePkg;
            defaultText = lib.literalExpression "config.nixDevModules.presets.markdownSentencePerLinePkg";
            description = "Optional markdown-sentence-per-line package wired into treefmtPresets and devshells.default.";
          };

          astGrepExcludes = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = topCfg.astGrepExcludes;
            defaultText = lib.literalExpression "config.nixDevModules.presets.astGrepExcludes";
            description = "Relative paths under root excluded from the default ast-grep source fileset.";
          };
        }
        // lib.optionalAttrs (slug == "go") {
          goModules = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.oneOf [
                lib.types.package
                lib.types.path
              ]
            );
            default = null;
            description = "Optional `buildGoModule.goModules` derivation (or vendor directory path) forwarded to `nixDevModules.lintChecks.goLint.goModules`.";
          };
        }
        // {
          devShell = {
            enable = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = "Configure devshells.default with the ${slug} archetype shell name, greeting, tools, and commands.";
            };

            name = lib.mkOption {
              type = lib.types.str;
              default = "${archCfg.name}-dev";
              description = "Devshell launcher name on PATH (suffixed with `-dev` by default so it never shadows a project's CLI).";
            };

            motd = lib.mkOption {
              type = lib.types.str;
              default = "${archCfg.devShell.name} — run 'menu' to list commands.";
              description = "Greeting printed when entering devshells.default.";
            };

            packages = lib.mkOption {
              type = lib.types.listOf lib.types.package;
              default = defaultToolPackages;
              defaultText = lib.literalExpression "archetype default packages from nixpkgs";
              description = "Base tool packages for devshells.default (override to replace archetype toolchain packages wholesale).";
            };

            extraPackages = lib.mkOption {
              type = lib.types.listOf lib.types.package;
              default = [ ];
              description = "Additional packages appended to devshells.default alongside base archetype packages.";
            };

            commands = lib.mkOption {
              type = lib.types.listOf (lib.types.attrsOf lib.types.anything);
              default = spec.devShell.commands;
              defaultText = lib.literalExpression "archetype default devshell commands";
              description = "Base numtide/devshell command entries for devshells.default (override to replace archetype commands wholesale).";
            };

            extraCommands = lib.mkOption {
              type = lib.types.listOf (lib.types.attrsOf lib.types.anything);
              default = [ ];
              description = "Additional numtide/devshell command entries appended to devshells.default.";
            };
          };
        };

      enabledSlugs = builtins.filter (slug: topCfg.${slug}.enable) repoPresets.supportedArchetypes;
      resolved = repoPresets.resolveActiveArchetype enabledSlugs;
      hasActive =
        assert lib.assertMsg resolved.ok resolved.error;
        resolved.active != null;

      activeSlug = resolved.active;
      activeCfg = topCfg.${activeSlug};
      plan = repoPresets.planPreset {
        archetype = activeSlug;
        inherit (activeCfg)
          name
          root
          plansDir
          plansPackage
          plansPreferencesFile
          ;
      };
      spec = plan.spec;

      analysisExtraPackages = repoPresets.resolveToolPackages {
        inherit pkgs;
        attrs = spec.analysisShell.extraToolAttrs;
        darwinAttrs = spec.analysisShell.darwinToolAttrs;
      };

      hasTreefmtWrapper = (options ? treefmt) && config.nixDevModules.treefmtPresets.enable;
    in
    {
      options.nixDevModules.presets = {
        plansDir = lib.mkOption {
          type = lib.types.str;
          default = repoPresets.defaultPlansDir;
          description = "Shared default relative directory under root holding declarative plan graphs across all presets.";
        };

        plansPackage = lib.mkOption {
          type = lib.types.nullOr lib.types.package;
          default = null;
          description = "Shared default declarative-plans package inherited by all presets unless overridden per archetype.";
        };

        plansPreferencesFile = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Shared default relative path to the plan-graph preferences file inherited by all presets.";
        };

        markdownSentencePerLinePkg = lib.mkOption {
          type = lib.types.nullOr lib.types.package;
          default = null;
          description = "Shared default markdown-sentence-per-line package inherited by all presets unless overridden per archetype.";
        };

        astGrepExcludes = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = repoPresets.defaultAstGrepExcludes;
          description = "Shared default relative paths excluded from the default ast-grep source fileset across all presets.";
        };
      }
      // lib.mapAttrs mkArchetypeOptions repoPresets.archetypes;

      # Static top-level attribute keys prevent module-collection cycles when
      # resolving `config.nixDevModules.presets.<archetype>.enable`.
      config = {
        nixDevModules = {
          analysisShell = lib.mkIf hasActive {
            enable = lib.mkIf spec.analysisShell.enable (lib.mkDefault true);
            name = lib.mkDefault plan.analysisShellName;
            languages = lib.mkDefault spec.analysisShell.languages;
            extraPackages = lib.mkIf (analysisExtraPackages != [ ]) (lib.mkDefault analysisExtraPackages);
          };

          astGrepChecks = lib.mkIf hasActive {
            enable = lib.mkIf spec.astGrep.enable (lib.mkDefault true);
            src = lib.mkDefault (
              repoPresets.mkAstGrepSource {
                inherit (activeCfg) root;
                excludes = activeCfg.astGrepExcludes;
              }
            );
          };

          devFlakeInputShadowing = lib.mkIf hasActive {
            enable = lib.mkIf spec.devFlakeInputShadowing.enable (lib.mkDefault true);
            devFlakePath = lib.mkDefault (activeCfg.root + "/dev/flake.nix");
          };

          flakeLockHygiene = lib.mkIf hasActive {
            enable = lib.mkIf spec.flakeLockHygiene.enable (lib.mkDefault true);
            lockFile = lib.mkDefault (activeCfg.root + "/flake.lock");
          };

          lefthook = lib.mkIf hasActive {
            enable = lib.mkIf spec.lefthook.enable (lib.mkDefault true);
            root = lib.mkDefault activeCfg.root;
            prePush = lib.genAttrs moduleLib.lefthook.supportedPrePushPresets (slug: {
              enable = lib.mkIf (builtins.elem slug plan.lefthookPrePush) (lib.mkDefault true);
            });
          };

          lintChecks = lib.mkIf hasActive (
            {
              root = lib.mkDefault activeCfg.root;
            }
            // lib.genAttrs moduleLib.lintChecks.supportedChecks (
              slug:
              {
                enable = lib.mkIf (builtins.elem slug spec.lintChecks) (lib.mkDefault true);
              }
              // lib.optionalAttrs (slug == "goLint") {
                goModules = lib.mkIf ((activeCfg.goModules or null) != null) (lib.mkDefault activeCfg.goModules);
              }
            )
          );

          plansCheck = lib.mkIf (hasActive && plan.enablePlansCheck) {
            enable = lib.mkDefault true;
            root = lib.mkDefault activeCfg.root;
            plansDir = lib.mkDefault activeCfg.plansDir;
            plansPackage = lib.mkDefault activeCfg.plansPackage;
            preferencesFile = lib.mkIf (plan.resolvedPlansPreferencesFile != null) (
              lib.mkDefault plan.resolvedPlansPreferencesFile
            );
          };

          treefmtPresets = lib.mkIf hasActive {
            enable = lib.mkDefault true;
            nix = lib.mkDefault spec.treefmt.nix;
            shell = lib.mkDefault spec.treefmt.shell;
            markdown = lib.mkDefault spec.treefmt.markdown;
            rust = lib.mkIf spec.treefmt.rust (lib.mkDefault true);
            clojure = lib.mkIf spec.treefmt.clojure (lib.mkDefault true);
            go = lib.mkIf spec.treefmt.go (lib.mkDefault true);
            python = lib.mkIf spec.treefmt.python (lib.mkDefault true);
            swift = lib.mkIf spec.treefmt.swift (lib.mkDefault true);
            typescript = lib.mkIf spec.treefmt.typescript (lib.mkDefault true);
            markdownSentencePerLinePkg = lib.mkIf (activeCfg.markdownSentencePerLinePkg != null) (
              lib.mkDefault activeCfg.markdownSentencePerLinePkg
            );
          };
        };
      }
      // lib.optionalAttrs (options ? devshells) {
        devshells = lib.mkIf (hasActive && activeCfg.devShell.enable) {
          default = {
            name = lib.mkDefault activeCfg.devShell.name;
            motd = lib.mkDefault activeCfg.devShell.motd;
            packages =
              activeCfg.devShell.packages
              ++ lib.optionals hasTreefmtWrapper [ config.treefmt.build.wrapper ]
              ++ lib.optionals plan.enablePlansCheck [ activeCfg.plansPackage ]
              ++ lib.optionals (activeCfg.markdownSentencePerLinePkg != null) [
                activeCfg.markdownSentencePerLinePkg
              ]
              ++ activeCfg.devShell.extraPackages;
            commands = activeCfg.devShell.commands ++ activeCfg.devShell.extraCommands;
          };
        };
      };
    }
  );
}
