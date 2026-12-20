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
      cfg = config.nixDevModules.clojureRepl;
      replRuntimeInputs = [
        cfg.clojurePackage
        pkgs.git
      ];
      replRuntimeEnv = {
        CLOJURE_REPL_ALIASES = cfg.aliases;
        CLOJURE_REPL_MIDDLEWARE = cfg.middleware;
      };
      replWrapper = pkgs.writeShellApplication {
        name = "repl";
        runtimeInputs = replRuntimeInputs;
        runtimeEnv = replRuntimeEnv;
        text = builtins.readFile ../scripts/clojure-repl.sh;
      };
      replNreplWrapper = pkgs.writeShellApplication {
        name = "repl-nrepl";
        runtimeInputs = replRuntimeInputs;
        runtimeEnv = replRuntimeEnv;
        text = builtins.readFile ../scripts/clojure-repl-nrepl.sh;
      };
    in
    {
      options.nixDevModules.clojureRepl = {
        enable = lib.mkEnableOption "Clojure warm-REPL devshell commands and tooling";

        devShellName = lib.mkOption {
          type = lib.types.str;
          default = "default";
          description = "Attribute name under perSystem devshells to augment with Clojure REPL commands and packages.";
        };

        category = lib.mkOption {
          type = lib.types.str;
          default = "repl";
          description = "Devshell command category for Clojure REPL commands.";
        };

        aliases = lib.mkOption {
          type = lib.types.str;
          default = "-M:test:dev";
          description = "Clojure CLI alias flag passed to clojure.";
        };

        middleware = lib.mkOption {
          type = lib.types.str;
          default = "[cider.nrepl/cider-middleware]";
          description = "nREPL middleware vector passed to nrepl.cmdline.";
        };

        clojurePackage = lib.mkOption {
          type = lib.types.package;
          default = pkgs.clojure;
          description = "Clojure CLI package used by REPL wrappers and added to the devshell.";
        };

        cljSkillPackage = lib.mkOption {
          type = lib.types.nullOr lib.types.package;
          default = null;
          description = "Optional clj-skill CLI package, for example from agent-skills-nixpkgs.packages.<system>.clj-skill.";
        };

        enableLsp = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Include clojure-lsp in devshell packages.";
        };

        enableKondo = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Include clj-kondo in devshell packages.";
        };

        enableCheck = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Create an offline clj-skill smoke check when cljSkillPackage is set.";
        };

        checkName = lib.mkOption {
          type = lib.types.str;
          default = "clj-skill";
          description = "Attribute name created under perSystem checks.";
        };
      };

      config = lib.mkIf cfg.enable (
        lib.mkMerge [
          (lib.optionalAttrs (options ? devshells) {
            devshells.${cfg.devShellName} = {
              packages = [
                cfg.clojurePackage
              ]
              ++ lib.optional cfg.enableLsp pkgs.clojure-lsp
              ++ lib.optional cfg.enableKondo pkgs.clj-kondo
              ++ [ pkgs.ripgrep ];
              commands =
                lib.optional (cfg.cljSkillPackage != null) {
                  name = "clj-skill";
                  category = cfg.category;
                  help = "Clojure nREPL, CIDER, and static analysis CLI";
                  package = cfg.cljSkillPackage;
                }
                ++ [
                  {
                    name = "repl";
                    category = cfg.category;
                    help = "Start interactive Rebel Readline REPL with embedded nREPL server";
                    package = replWrapper;
                  }
                ]
                ++ lib.optional (cfg.cljSkillPackage != null) {
                  name = "repl-eval";
                  category = cfg.category;
                  help = "Evaluate a Clojure expression against the running nREPL server";
                  command = ''exec clj-skill repl eval "$@"'';
                }
                ++ [
                  {
                    name = "repl-nrepl";
                    category = cfg.category;
                    help = "Start headless nREPL server with CIDER middleware";
                    package = replNreplWrapper;
                  }
                ]
                ++ lib.optional (cfg.cljSkillPackage != null) {
                  name = "repl-test";
                  category = cfg.category;
                  help = "Run Clojure tests via CIDER nREPL";
                  command = ''exec clj-skill cider test "$@"'';
                };
            };
          })
          (lib.mkIf (cfg.cljSkillPackage != null && cfg.enableCheck) {
            checks.${cfg.checkName} =
              pkgs.runCommand "clj-skill-check"
                {
                  nativeBuildInputs = [ cfg.cljSkillPackage ];
                }
                ''
                  bash ${../scripts/check-clj-skill.sh}
                  touch "$out"
                '';
          })
        ]
      );
    }
  );
}
