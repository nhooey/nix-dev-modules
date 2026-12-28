{
  inputs,
  lib,
  pkgs,
  self,
  system,
}:
let
  syntheticInputs = {
    inherit (inputs)
      devshell
      flake-parts
      nixpkgs
      treefmt-nix
      ;
  };

  mkSyntheticFlake =
    extraModule:
    inputs.flake-parts.lib.mkFlake
      {
        inputs = syntheticInputs // {
          self = {
            outPath = ../.;
            inputs = syntheticInputs;
          };
        };
      }
      {
        systems = [ system ];
        imports = [
          inputs.devshell.flakeModule
          inputs.treefmt-nix.flakeModule
          self.flakeModules.default
          {
            perSystem =
              { pkgs, ... }:
              {
                devshells.default = {
                  name = "synthetic-default";
                  packages = [ pkgs.hello ];
                };
              };
          }
          extraModule
        ];
      };

  baseline = mkSyntheticFlake { };

  withAnalysis = mkSyntheticFlake {
    perSystem = {
      nixDevModules.analysisShell = {
        enable = true;
        name = "synthetic-analysis";
        languages = [
          "rust"
          "python"
        ];
      };
    };
  };

  baselineDefaultDrv =
    builtins.unsafeDiscardStringContext
      baseline.devShells.${system}.default.drvPath;
  withAnalysisDefaultDrv =
    builtins.unsafeDiscardStringContext
      withAnalysis.devShells.${system}.default.drvPath;
  analysisDrv = builtins.unsafeDiscardStringContext withAnalysis.devShells.${system}.analysis.drvPath;

  stubPlansPkg = pkgs.writeShellApplication {
    name = "plans";
    text = ''
      printf '{"ok":true,"errors":[],"warnings":[]}\n'
    '';
  };

  withPlansCheck = mkSyntheticFlake {
    perSystem = {
      nixDevModules.plansCheck = {
        enable = true;
        root = ../.;
        plansDir = "rules";
        plansPackage = stubPlansPkg;
      };
    };
  };

  withShadowingCheck = mkSyntheticFlake {
    perSystem = {
      nixDevModules.devFlakeInputShadowing = {
        enable = true;
        devFlakePath = ./fixtures/dev-flake-input-shadowing/compliant/dev/flake.nix;
      };
    };
  };

  withFlakeLockHygieneCheck = mkSyntheticFlake {
    perSystem = {
      nixDevModules.flakeLockHygiene = {
        enable = true;
        lockFile = ./fixtures/flake-lock-hygiene/clean.json;
      };
    };
  };

  withFlakeLockHygieneStandalone =
    inputs.flake-parts.lib.mkFlake
      {
        inputs = syntheticInputs // {
          self = {
            outPath = ../.;
            inputs = syntheticInputs;
          };
        };
      }
      {
        systems = [ system ];
        imports = [
          self.flakeModules.flake-lock-hygiene
          {
            perSystem = {
              nixDevModules.flakeLockHygiene = {
                enable = true;
                lockFile = ./fixtures/flake-lock-hygiene/clean.json;
              };
            };
          }
        ];
      };

  stubClojurePkg = pkgs.writeShellApplication {
    name = "clojure";
    text = ''
      printf 'stub-clojure %s\n' "$*"
    '';
  };

  withClojureReplDefault = mkSyntheticFlake {
    perSystem =
      { config, ... }:
      {
        clojureRepl = {
          enable = true;
          clojurePackage = stubClojurePkg;
        };
        legacyPackages = {
          replCommandNames = map (c: c.name) (
            builtins.filter (c: c.category == "repl") config.devshells.default.commands
          );
        };
      };
  };

  withClojureReplStandalone =
    inputs.flake-parts.lib.mkFlake
      {
        inputs = syntheticInputs // {
          self = {
            outPath = ../.;
            inputs = syntheticInputs;
          };
        };
      }
      {
        systems = [ system ];
        imports = [
          inputs.devshell.flakeModule
          self.flakeModules.clojure-repl
          {
            perSystem =
              { config, ... }:
              {
                devshells.default.name = "standalone-clojure";
                clojureRepl = {
                  enable = true;
                  clojurePackage = stubClojurePkg;
                };
                legacyPackages.replCommandNames = map (c: c.name) (
                  builtins.filter (c: c.category == "repl") config.devshells.default.commands
                );
              };
          }
        ];
      };

  stubGitPerfPkg = pkgs.writeShellApplication {
    name = "git-perf";
    text = ''
      printf 'stub-git-perf %s\n' "$*"
    '';
  };

  withNixPerfDefault = mkSyntheticFlake {
    perSystem =
      { config, ... }:
      {
        nixPerf = {
          enable = true;
          gitPerf = {
            enable = true;
            package = stubGitPerfPkg;
          };
        };
        legacyPackages.nixPerfCommandNames = lib.sort lib.lessThan (
          map (c: c.name) (
            builtins.filter (
              c:
              builtins.elem c.category [
                "bench"
                "perf"
              ]
            ) config.devshells.bench.commands
          )
        );
      };
  };

  withNixPerfDefaultDrv =
    builtins.unsafeDiscardStringContext
      withNixPerfDefault.devShells.${system}.default.drvPath;

  withNixPerfStandalone =
    inputs.flake-parts.lib.mkFlake
      {
        inputs = syntheticInputs // {
          self = {
            outPath = ../.;
            inputs = syntheticInputs;
          };
        };
      }
      {
        systems = [ system ];
        imports = [
          inputs.devshell.flakeModule
          self.flakeModules.nix-perf
          {
            perSystem =
              { config, ... }:
              {
                devshells.default.name = "standalone-nix-perf";
                nixPerf = {
                  enable = true;
                  gitPerf = {
                    enable = true;
                    package = stubGitPerfPkg;
                  };
                };
                legacyPackages.nixPerfCommandNames = lib.sort lib.lessThan (
                  map (c: c.name) (
                    builtins.filter (
                      c:
                      builtins.elem c.category [
                        "bench"
                        "perf"
                      ]
                    ) config.devshells.bench.commands
                  )
                );
              };
          }
        ];
      };

  # Verify treefmtPresets scopes Prettier strictly to *.md when markdown = true,
  # yaml = false, and typescript = false (not treefmt-nix's 16-extension default).
  withTreefmtMdOnly =
    inputs.flake-parts.lib.mkFlake
      {
        inputs = syntheticInputs // {
          self = {
            outPath = ../.;
            inputs = syntheticInputs;
          };
        };
      }
      {
        systems = [ system ];
        imports = [
          inputs.treefmt-nix.flakeModule
          self.flakeModules.default
          {
            perSystem =
              { config, ... }:
              {
                nixDevModules.treefmtPresets = {
                  enable = true;
                  markdown = true;
                  yaml = false;
                  typescript = false;
                };
                legacyPackages.prettierIncludes = config.treefmt.settings.formatter.prettier.includes;
              };
          }
        ];
      };

  treefmtMdOnlyPrettierIncludes = withTreefmtMdOnly.legacyPackages.${system}.prettierIncludes;

  withLefthookDefault = mkSyntheticFlake {
    perSystem =
      { config, ... }:
      {
        nixDevModules.lefthook = {
          enable = true;
          root = ./fixtures/lefthook/matching;
          prePush = {
            nix.enable = true;
            plans.enable = true;
            rust.enable = true;
            extraJobs = [
              {
                name = "docs";
                glob = [ "docs/**/*.md" ];
                run = "rumdl check docs";
              }
            ];
          };
          extraConfig = {
            output = [
              "summary"
              "failure"
            ];
          };
        };
        legacyPackages = {
          lefthookCommandNames = map (c: c.name) (
            builtins.filter (c: c.category == "git") config.devshells.default.commands
          );
          startupTexts = map (s: s.text) (builtins.attrValues config.devshells.default.devshell.startup);
        };
      };
  };

  withLefthookNoDevshell = mkSyntheticFlake {
    perSystem = {
      nixDevModules.lefthook = {
        enable = true;
        root = ./fixtures/lefthook/matching;
        devShellName = null;
        prePush = {
          nix.enable = true;
          plans.enable = true;
          rust.enable = true;
          extraJobs = [
            {
              name = "docs";
              glob = [ "docs/**/*.md" ];
              run = "rumdl check docs";
            }
          ];
        };
        extraConfig = {
          output = [
            "summary"
            "failure"
          ];
        };
      };
    };
  };

  withLefthookNoDevshellDefaultDrv =
    builtins.unsafeDiscardStringContext
      withLefthookNoDevshell.devShells.${system}.default.drvPath;

  withLefthookStandalone =
    inputs.flake-parts.lib.mkFlake
      {
        inputs = syntheticInputs // {
          self = {
            outPath = ../.;
            inputs = syntheticInputs;
          };
        };
      }
      {
        systems = [ system ];
        imports = [
          self.flakeModules.lefthook
          {
            perSystem = {
              nixDevModules.lefthook = {
                enable = true;
                root = ./fixtures/lefthook/custom-path;
                configFile = ".config/lefthook.yml";
              };
            };
          }
        ];
      };
in
{
  invarianceCheck =
    assert lib.assertMsg (
      !(baseline.devShells.${system} ? analysis)
    ) "analysisShell.enable = false must not create devShells.analysis";
    assert lib.assertMsg (
      !(baseline.devShells.${system} ? bench)
    ) "nixPerf.enable = false must not create devShells.bench";
    assert lib.assertMsg (
      !(baseline.checks.${system} or { } ? dev-flake-input-shadowing)
    ) "devFlakeInputShadowing.enable = false must not create checks.dev-flake-input-shadowing";
    assert lib.assertMsg (
      !(baseline.checks.${system} or { } ? flake-lock-hygiene)
    ) "flakeLockHygiene.enable = false must not create checks.flake-lock-hygiene";
    assert lib.assertMsg (
      !(baseline.checks.${system} or { } ? clj-skill)
    ) "clojureRepl.enable = false must not create checks.clj-skill";
    assert lib.assertMsg (
      !(baseline.checks.${system} or { } ? lefthook-config)
    ) "lefthook.enable = false must not create checks.lefthook-config";
    assert lib.assertMsg (
      !(baseline.packages.${system} or { } ? sync-lefthook)
    ) "lefthook.enable = false must not create packages.sync-lefthook";
    assert lib.assertMsg (
      baselineDefaultDrv == withLefthookNoDevshellDefaultDrv
    ) "lefthook with devShellName = null must not alter devShells.default.drvPath";
    assert lib.assertMsg (
      withLefthookDefault.legacyPackages.${system}.lefthookCommandNames == [ "sync-lefthook" ]
    ) "lefthook enabled with numtide/devshell must add sync-lefthook to devshells.default.commands";
    assert lib.assertMsg (builtins.all (t: !(lib.hasInfix "lefthook install" t))
      withLefthookDefault.legacyPackages.${system}.startupTexts
    ) "lefthook must never inject `lefthook install` into devshell startup hooks";
    assert lib.assertMsg (
      withLefthookDefault.packages.${system} ? sync-lefthook
    ) "lefthook enabled must export packages.sync-lefthook";
    assert lib.assertMsg (
      withLefthookStandalone.packages.${system} ? sync-lefthook
    ) "flakeModules.lefthook standalone must export packages.sync-lefthook without devshell";
    assert lib.assertMsg (
      withClojureReplDefault.legacyPackages.${system}.replCommandNames == [
        "clj-skill"
        "repl"
        "repl-eval"
        "repl-nrepl"
        "repl-test"
      ]
    ) "flakeModules.default must expose options.clojureRepl from clojure-repl-nix";
    assert lib.assertMsg
      (
        withClojureReplStandalone.legacyPackages.${system}.replCommandNames == [
          "clj-skill"
          "repl"
          "repl-eval"
          "repl-nrepl"
          "repl-test"
        ]
      )
      "flakeModules.clojure-repl must expose options.clojureRepl with clj-skill by default when imported standalone";
    assert lib.assertMsg (
      withNixPerfDefault.legacyPackages.${system}.nixPerfCommandNames == [
        "bench-build"
        "bench-eval-flamegraph"
        "perf-audit"
        "perf-record"
        "perf-report"
        "perf-sync"
      ]
    ) "flakeModules.default must expose options.nixPerf from nix-perf";
    assert lib.assertMsg (
      withNixPerfStandalone.legacyPackages.${system}.nixPerfCommandNames == [
        "bench-build"
        "bench-eval-flamegraph"
        "perf-audit"
        "perf-record"
        "perf-report"
        "perf-sync"
      ]
    ) "flakeModules.nix-perf must expose options.nixPerf when imported standalone";
    assert lib.assertMsg (
      baselineDefaultDrv == withNixPerfDefaultDrv
    ) "nixPerf with default bench devShell must not alter devShells.default.drvPath";
    assert lib.assertMsg (
      baselineDefaultDrv == withAnalysisDefaultDrv
    ) "analysisShell must not alter devShells.default.drvPath";
    assert lib.assertMsg (
      analysisDrv != baselineDefaultDrv
    ) "analysisShell must produce a distinct devShells.analysis derivation";
    assert lib.assertMsg (
      treefmtMdOnlyPrettierIncludes == [ "*.md" ]
    ) "treefmtPresets with markdown=true and yaml=false must scope prettier strictly to *.md";
    pkgs.runCommand "analysis-shell-invariance" { } ''
      echo "default drv (invariant): ${baselineDefaultDrv}"
      echo "analysis drv (distinct): ${analysisDrv}"
      touch "$out"
    '';

  plansSmokeCheck = withPlansCheck.checks.${system}.plans;
  shadowingSmokeCheck = withShadowingCheck.checks.${system}.dev-flake-input-shadowing;
  flakeLockHygieneSmokeCheck = withFlakeLockHygieneCheck.checks.${system}.flake-lock-hygiene;
  flakeLockHygieneStandaloneSmokeCheck =
    withFlakeLockHygieneStandalone.checks.${system}.flake-lock-hygiene;
  lefthookSmokeCheck = withLefthookDefault.checks.${system}.lefthook-config;
  lefthookStandaloneSmokeCheck = withLefthookStandalone.checks.${system}.lefthook-config;
  clojureReplSkillCheck = withClojureReplDefault.checks.${system}.clj-skill;
}
