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
      cfg = config.nixDevModules.treefmtPresets;
      mdIncludes = [ "*.md" ] ++ cfg.extraPrettierIncludes;
    in
    {
      options.nixDevModules.treefmtPresets = {
        enable = lib.mkEnableOption "composable treefmt-nix formatting and lint presets";

        projectRootFile = lib.mkOption {
          type = lib.types.str;
          default = "flake.nix";
          description = "Root marker file passed to treefmt.projectRootFile.";
        };

        nix = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Enable nixfmt and nixf-diagnose with canonical ignores.";
        };

        nixfDiagnoseIgnore = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ "sema-primop-removed-prefix" ];
          description = "Diagnostic codes ignored by nixf-diagnose.";
        };

        shell = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Enable shfmt and shellcheck (excluding .envrc).";
        };

        shfmtIndent = lib.mkOption {
          type = lib.types.int;
          default = 2;
          description = "Indentation width passed to shfmt (set 0 for tabs to match bare treefmt-nix defaults).";
        };

        shellcheckExcludes = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ".envrc" ];
          description = "File globs excluded from shellcheck.";
        };

        markdown = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Enable Prettier on Markdown files (*.md). Setting this to false disables Prettier without gating markdownSentencePerLinePkg.";
        };

        markdownSentencePerLinePkg = lib.mkOption {
          type = lib.types.nullOr lib.types.package;
          default = null;
          description = "Optional markdown-sentence-per-line package applied to *.md files.";
        };

        extraPrettierIncludes = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Additional file globs formatted by prettier alongside Markdown.";
        };

        rust = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Enable rustfmt.";
        };

        clojure = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Enable cljfmt for Clojure and ClojureScript files.";
        };

        go = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Enable Go formatting (`gofmt` by default, or `gofumpt` when `goFormatter = \"gofumpt\"`).";
        };

        goFormatter = lib.mkOption {
          type = lib.types.enum [
            "gofmt"
            "gofumpt"
          ];
          default = "gofmt";
          description = "Go formatter enabled when `go = true` (`gofmt` or stricter `gofumpt`).";
        };

        python = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Enable ruff-check and ruff-format.";
        };

        swift = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Enable swift-format on Darwin hosts (no-op on non-Darwin hosts).";
        };

        typescript = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Enable biome for TypeScript, JavaScript, and JSON.";
        };

        yaml = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Format YAML files with prettier.";
        };
      };

      config = lib.optionalAttrs (options ? treefmt) {
        treefmt = lib.mkIf cfg.enable {
          projectRootFile = lib.mkDefault cfg.projectRootFile;
          programs = {
            nixf-diagnose = lib.mkIf cfg.nix {
              enable = lib.mkDefault true;
              autoFix = lib.mkDefault false;
              ignore = lib.mkDefault cfg.nixfDiagnoseIgnore;
            };
            nixfmt.enable = lib.mkIf cfg.nix (lib.mkDefault true);
            shfmt = lib.mkIf cfg.shell {
              enable = lib.mkDefault true;
              indent_size = lib.mkDefault cfg.shfmtIndent;
            };
            shellcheck = lib.mkIf cfg.shell {
              enable = lib.mkDefault true;
              excludes = lib.mkDefault cfg.shellcheckExcludes;
            };
            prettier = lib.mkIf (cfg.markdown || cfg.yaml) {
              enable = lib.mkDefault true;
              includes = lib.mkDefault (
                (lib.optionals cfg.markdown mdIncludes)
                ++ (lib.optionals cfg.yaml [
                  "*.yml"
                  "*.yaml"
                ])
              );
            };
            rustfmt.enable = lib.mkIf cfg.rust (lib.mkDefault true);
            cljfmt.enable = lib.mkIf cfg.clojure (lib.mkDefault true);
            gofmt.enable = lib.mkIf (cfg.go && cfg.goFormatter == "gofmt") (lib.mkDefault true);
            gofumpt.enable = lib.mkIf (cfg.go && cfg.goFormatter == "gofumpt") (lib.mkDefault true);
            ruff-check.enable = lib.mkIf cfg.python (lib.mkDefault true);
            ruff-format.enable = lib.mkIf cfg.python (lib.mkDefault true);
            swift-format.enable = lib.mkIf (cfg.swift && pkgs.stdenv.hostPlatform.isDarwin) (
              lib.mkDefault true
            );
            biome.enable = lib.mkIf cfg.typescript (lib.mkDefault true);
          };
          settings.formatter = lib.optionalAttrs (cfg.markdownSentencePerLinePkg != null) {
            markdown-sentence-per-line = {
              command = lib.getExe cfg.markdownSentencePerLinePkg;
              includes = lib.mkDefault [ "*.md" ];
            };
          };
        };
      };
    }
  );
}
