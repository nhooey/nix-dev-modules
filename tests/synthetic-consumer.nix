{
  inputs,
  lib,
  pkgs,
  self,
  system,
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;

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

  stubVerifyingPlansPkg = pkgs.writeShellApplication {
    name = "plans";
    runtimeInputs = [ pkgs.coreutils ];
    runtimeEnv = {
      EXPECT_EXTRA_PATH = "1";
      EXPECT_EXCLUDED_SRC = "1";
    };
    text = builtins.readFile ../scripts/test-plans-check-stub.sh;
  };

  stubMarkdownSentencePerLinePkg = pkgs.writeShellApplication {
    name = "markdown-sentence-per-line";
    text = ''
      exit 0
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

  withPlansRelativeLinks = mkSyntheticFlake {
    perSystem = {
      nixDevModules.plansCheck = {
        enable = true;
        root = ./fixtures/plans-check;
        extraPaths = [ "extra" ];
        plansPackage = stubVerifyingPlansPkg;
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
                legacyPackages = {
                  prettierIncludes = config.treefmt.settings.formatter.prettier.includes;
                  deadnixEnabled = config.treefmt.programs.deadnix.enable;
                  nixfDiagnoseAutoFix = config.treefmt.programs.nixf-diagnose.autoFix;
                };
              };
          }
        ];
      };

  treefmtMdOnlyPrettierIncludes = withTreefmtMdOnly.legacyPackages.${system}.prettierIncludes;

  withTreefmtGoGofumpt = mkPresetFlake {
    modules = [
      inputs.treefmt-nix.flakeModule
      self.flakeModules.treefmt-presets
    ];
    extraModule = {
      perSystem =
        { config, ... }:
        {
          nixDevModules.treefmtPresets = {
            enable = true;
            go = true;
            goFormatter = "gofumpt";
          };
          legacyPackages = {
            gofmtEnabled = config.treefmt.programs.gofmt.enable;
            gofumptEnabled = config.treefmt.programs.gofumpt.enable;
            deadnixEnabled = config.treefmt.programs.deadnix.enable;
          };
        };
    };
  };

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

  mkPresetFlakeForSystems =
    {
      systems ? [ system ],
      modules ? [
        inputs.devshell.flakeModule
        inputs.treefmt-nix.flakeModule
        self.flakeModules.default
      ],
      extraModule,
    }:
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
        inherit systems;
        imports = modules ++ [ extraModule ];
      };

  mkPresetFlake =
    {
      modules ? [
        inputs.devshell.flakeModule
        inputs.treefmt-nix.flakeModule
        self.flakeModules.default
      ],
      extraModule,
    }:
    mkPresetFlakeForSystems {
      inherit modules extraModule;
    };

  withSkillPackNoPlans = mkPresetFlake {
    extraModule = {
      perSystem =
        { config, ... }:
        {
          nixDevModules.presets.skillPack = {
            enable = true;
            name = "demo-skills";
            root = ./fixtures/presets/skill-pack-no-plans;
            markdownSentencePerLinePkg = stubMarkdownSentencePerLinePkg;
            plansPackage = stubPlansPkg;
          };
          legacyPackages = {
            devShellName = config.devshells.default.devshell.name;
            devShellMotd = config.devshells.default.devshell.motd;
            devShellCommands = lib.sort lib.lessThan (
              map (c: c.name) (builtins.filter (c: c.name != "menu") config.devshells.default.commands)
            );
            hasMenuCommand = builtins.any (c: c.name == "menu") config.devshells.default.commands;
            hasSentenceFormatter = config.treefmt.settings.formatter ? markdown-sentence-per-line;
            treefmtPrograms = {
              nixfmt = config.treefmt.programs.nixfmt.enable;
              shfmt = config.treefmt.programs.shfmt.enable;
              prettier = config.treefmt.programs.prettier.enable;
            };
          };
        };
    };
  };

  # Exercises the shared top-level nixDevModules.presets.{plansPackage,markdownSentencePerLinePkg}
  # pattern used by a thin sibling nix-dev-bundle flake.
  withSkillPackWithPlans = mkPresetFlake {
    extraModule = {
      perSystem =
        { config, ... }:
        {
          nixDevModules.presets = {
            plansPackage = lib.mkDefault stubPlansPkg;
            markdownSentencePerLinePkg = lib.mkDefault stubMarkdownSentencePerLinePkg;
            skillPack = {
              enable = true;
              name = "demo-skills";
              root = ./fixtures/presets/skill-pack-with-plans;
            };
          };
          legacyPackages = {
            detectedPreferences = config.nixDevModules.plansCheck.preferencesFile;
            devShellPkgNames = map lib.getName config.devshells.default.packages;
          };
        };
    };
  };

  withRustPreset = mkPresetFlake {
    extraModule = {
      perSystem =
        { config, ... }:
        {
          nixDevModules.presets.rust = {
            enable = true;
            name = "demo-rust";
            root = ./fixtures/presets/rust-repo;
            plansPackage = stubPlansPkg;
            markdownSentencePerLinePkg = stubMarkdownSentencePerLinePkg;
          };
          legacyPackages = {
            devShellName = config.devshells.default.devshell.name;
            analysisShellName = config.devshells.analysis.devshell.name;
            devShellCommands = lib.sort lib.lessThan (
              map (c: c.name) (builtins.filter (c: c.name != "menu") config.devshells.default.commands)
            );
            rustfmtEnabled = config.treefmt.programs.rustfmt.enable;
          };
        };
    };
  };

  withRustOverrides = mkPresetFlake {
    extraModule = {
      perSystem =
        { config, pkgs, ... }:
        {
          nixDevModules = {
            presets.rust = {
              enable = true;
              name = "demo-rust";
              root = ./fixtures/presets/rust-repo;
              plansPackage = stubPlansPkg;
            };
            analysisShell.enable = false;
            astGrepChecks.enable = false;
            lefthook.enable = false;
            lintChecks = {
              deadnix.enable = false;
              cargoMachete.enable = false;
            };
            plansCheck.enable = false;
            treefmtPresets = {
              markdown = false;
              shell = false;
            };
          };
          devshells.default = {
            name = "custom-rust-shell";
            packages = [ pkgs.hello ];
          };
          legacyPackages = {
            devShellName = config.devshells.default.devshell.name;
            devShellPkgNames = map lib.getName config.devshells.default.packages;
            markdownEnabled = config.nixDevModules.treefmtPresets.markdown;
            shellEnabled = config.nixDevModules.treefmtPresets.shell;
          };
        };
    };
  };

  withClojurePreset = mkPresetFlake {
    extraModule = {
      perSystem =
        { config, ... }:
        {
          nixDevModules.presets.clojure = {
            enable = true;
            name = "demo-clj";
            root = ./fixtures/presets/clojure-repo;
            plansPackage = stubPlansPkg;
          };
          clojureRepl = {
            enable = true;
            clojurePackage = stubClojurePkg;
          };
          legacyPackages = {
            devShellCommands = lib.sort lib.lessThan (
              map (c: c.name) (builtins.filter (c: c.name != "menu") config.devshells.default.commands)
            );
            cljfmtEnabled = config.treefmt.programs.cljfmt.enable;
            analysisLanguages = config.nixDevModules.analysisShell.languages;
          };
        };
    };
  };

  # Exercises standalone flakeModules.presets without flakeModules.default.
  withNixLibStandalone = mkPresetFlake {
    modules = [
      inputs.devshell.flakeModule
      inputs.treefmt-nix.flakeModule
      self.flakeModules.presets
    ];
    extraModule = {
      perSystem =
        { config, ... }:
        {
          nixDevModules.presets.nixLib = {
            enable = true;
            name = "demo-lib";
            root = ./fixtures/presets/nix-lib;
          };
          legacyPackages = {
            devShellName = config.devshells.default.devshell.name;
            analysisLanguages = config.nixDevModules.analysisShell.languages;
          };
        };
    };
  };

  # Proves importing flakeModules.default + flakeModules.presets + individual
  # modules deduplicates cleanly via stable module keys.
  withDeduplicatedModules = mkPresetFlake {
    modules = [
      inputs.devshell.flakeModule
      inputs.treefmt-nix.flakeModule
      self.flakeModules.default
      self.flakeModules.presets
      self.flakeModules.lint-checks
      self.flakeModules.treefmt-presets
      self.flakeModules.lefthook
    ];
    extraModule = {
      perSystem = {
        nixDevModules.presets.nixLib = {
          enable = true;
          name = "dedup-lib";
          root = ./fixtures/presets/nix-lib;
        };
      };
    };
  };

  withTypescriptPreset = mkPresetFlake {
    extraModule = {
      perSystem =
        { config, ... }:
        {
          nixDevModules.presets.typescript = {
            enable = true;
            name = "demo-ts";
            root = ./fixtures/presets/typescript-repo;
          };
          legacyPackages = {
            devShellName = config.devshells.default.devshell.name;
            analysisLanguages = config.nixDevModules.analysisShell.languages;
            biomeEnabled = config.treefmt.programs.biome.enable;
          };
        };
    };
  };

  withGoPreset = mkPresetFlake {
    extraModule = {
      perSystem =
        { config, ... }:
        {
          nixDevModules.presets.go = {
            enable = true;
            name = "demo-go";
            root = ./fixtures/presets/go-repo;
          };
          legacyPackages = {
            devShellName = config.devshells.default.devshell.name;
            devShellCommands = lib.sort lib.lessThan (
              map (c: c.name) (builtins.filter (c: c.name != "menu") config.devshells.default.commands)
            );
            analysisLanguages = config.nixDevModules.analysisShell.languages;
            gofmtEnabled = config.treefmt.programs.gofmt.enable;
            gofumptEnabled = config.treefmt.programs.gofumpt.enable;
          };
        };
    };
  };

  withGoPresetModules = mkPresetFlake {
    extraModule = {
      perSystem =
        { config, ... }:
        {
          nixDevModules.presets.go = {
            enable = true;
            name = "demo-go-vendored";
            root = ./fixtures/lint-checks/go-lint/vendored;
            goModules = ./fixtures/lint-checks/go-lint/fake-go-modules;
          };
          legacyPackages = {
            wiredGoModules = config.nixDevModules.lintChecks.goLint.goModules;
          };
        };
    };
  };

  withSwiftPreset = mkPresetFlakeForSystems {
    systems = lib.unique [
      system
      "x86_64-linux"
    ];
    extraModule = {
      perSystem =
        { config, ... }:
        {
          nixDevModules.presets.swift = {
            enable = true;
            name = "demo-swift";
            root = ./fixtures/presets/swift-repo;
          };
          legacyPackages = {
            devShellName = config.devshells.default.devshell.name;
            devShellCommands = lib.sort lib.lessThan (
              map (c: c.name) (builtins.filter (c: c.name != "menu") config.devshells.default.commands)
            );
            analysisLanguages = config.nixDevModules.analysisShell.languages;
            swiftFormatEnabled = config.treefmt.programs.swift-format.enable;
          };
        };
    };
  };

  withPythonPreset = mkPresetFlake {
    extraModule = {
      perSystem =
        { config, ... }:
        {
          nixDevModules.presets.python = {
            enable = true;
            name = "demo-py";
            root = ./fixtures/presets/python-repo;
          };
          legacyPackages = {
            devShellName = config.devshells.default.devshell.name;
            devShellPkgNames = map lib.getName config.devshells.default.packages;
            analysisLanguages = config.nixDevModules.analysisShell.languages;
            ruffCheckEnabled = config.treefmt.programs.ruff-check.enable;
            ruffFormatEnabled = config.treefmt.programs.ruff-format.enable;
          };
        };
    };
  };

  withPythonOptInPyright = mkPresetFlake {
    extraModule = {
      perSystem =
        { pkgs, ... }:
        {
          nixDevModules = {
            presets.python = {
              enable = true;
              name = "demo-py-typed";
              root = ./fixtures/presets/python-repo;
            };
            lintChecks.pyright = {
              enable = true;
              root = ./fixtures/lint-checks/pyright/third-party;
              pythonPackage = pkgs.python3.withPackages (ps: [ ps.packaging ]);
            };
          };
        };
    };
  };

  withLintChecksStandalone = mkPresetFlake {
    modules = [ self.flakeModules.lint-checks ];
    extraModule = {
      perSystem = {
        nixDevModules.lintChecks = {
          root = ./fixtures/lint-checks/deadnix/with-unused;
          deadnix = {
            enable = true;
            excludes = [ "ignored/unused.nix" ];
          };
        };
      };
    };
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
      !(baseline.checks.${system} or { } ? deadnix)
      && !(baseline.checks.${system} or { } ? cargo-machete)
      && !(baseline.checks.${system} or { } ? clj-kondo)
      && !(baseline.checks.${system} or { } ? oxlint)
      && !(baseline.checks.${system} or { } ? pyright)
      && !(baseline.checks.${system} or { } ? go-lint)
      && !(baseline.checks.${system} or { } ? swiftlint)
    ) "lintChecks disabled by default must not create any Tier 1 lint checks";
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
    assert lib.assertMsg (
      !withTreefmtMdOnly.legacyPackages.${system}.deadnixEnabled
      && !withTreefmtMdOnly.legacyPackages.${system}.nixfDiagnoseAutoFix
    ) "treefmtPresets must never enable deadnix and must keep nixf-diagnose autoFix = false";
    assert lib.assertMsg
      (
        !withTreefmtGoGofumpt.legacyPackages.${system}.gofmtEnabled
        && withTreefmtGoGofumpt.legacyPackages.${system}.gofumptEnabled
        && !withTreefmtGoGofumpt.legacyPackages.${system}.deadnixEnabled
      )
      "treefmtPresets with go = true and goFormatter = gofumpt must enable gofumpt without gofmt or deadnix";
    assert lib.assertMsg
      (withSkillPackNoPlans.legacyPackages.${system}.devShellName == "demo-skills-dev")
      "presets.skillPack devShellName mismatch: ${
        withSkillPackNoPlans.legacyPackages.${system}.devShellName
      }";
    assert lib.assertMsg (lib.hasInfix "menu"
      withSkillPackNoPlans.legacyPackages.${system}.devShellMotd
    ) "presets.skillPack must point motd at menu";
    assert lib.assertMsg
      (
        withSkillPackNoPlans.legacyPackages.${system}.devShellCommands == [
          "check"
          "fmt"
          "update-flake"
        ]
      )
      "presets.skillPack devShellCommands mismatch: ${
        builtins.toJSON withSkillPackNoPlans.legacyPackages.${system}.devShellCommands
      }";
    assert lib.assertMsg (withSkillPackNoPlans.legacyPackages.${system}.hasMenuCommand
    ) "presets.skillPack devshell must expose menu command";
    assert lib.assertMsg (withSkillPackNoPlans.legacyPackages.${system}.hasSentenceFormatter
    ) "presets.skillPack must wire markdown-sentence-per-line when provided";
    assert lib.assertMsg (
      withSkillPackNoPlans.legacyPackages.${system}.treefmtPrograms == {
        nixfmt = true;
        shfmt = true;
        prettier = true;
      }
    ) "presets.skillPack must enable nixfmt, shfmt, and prettier on markdown";
    assert lib.assertMsg (
      !(withSkillPackNoPlans.devShells.${system} ? analysis)
    ) "presets.skillPack must leave analysisShell disabled by default";
    assert lib.assertMsg (
      !(withSkillPackNoPlans.checks.${system} ? plans)
    ) "presets.skillPack without plans/ must omit checks.plans";
    assert lib.assertMsg (
      !(withSkillPackNoPlans.checks.${system} ? lefthook-config)
    ) "presets.skillPack must leave lefthook disabled by default";
    assert lib.assertMsg
      (
        (withSkillPackNoPlans.checks.${system} ? ast-grep)
        && (withSkillPackNoPlans.checks.${system} ? deadnix)
        && (withSkillPackNoPlans.checks.${system} ? dev-flake-input-shadowing)
        && (withSkillPackNoPlans.checks.${system} ? flake-lock-hygiene)
      )
      "presets.skillPack must enable ast-grep, deadnix, dev-flake-input-shadowing, and flake-lock-hygiene";
    assert lib.assertMsg
      (
        (withSkillPackWithPlans.checks.${system} ? plans)
        &&
          withSkillPackWithPlans.legacyPackages.${system}.detectedPreferences
          == ".agents/skills/software-design-declarative-plan-graph.preferences.md"
        && builtins.elem "plans" withSkillPackWithPlans.legacyPackages.${system}.devShellPkgNames
        &&
          builtins.elem "markdown-sentence-per-line"
            withSkillPackWithPlans.legacyPackages.${system}.devShellPkgNames
      )
      "presets.skillPack with plans/ must auto-enable plansCheck, detect preferencesFile, and inherit shared top-level package defaults";
    assert lib.assertMsg (
      (withRustPreset.devShells.${system} ? analysis)
      && withRustPreset.legacyPackages.${system}.devShellName == "demo-rust-dev"
      && withRustPreset.legacyPackages.${system}.analysisShellName == "demo-rust-analysis"
      && withRustPreset.legacyPackages.${system}.rustfmtEnabled
    ) "presets.rust must configure devShell, analysisShell, and rustfmt";
    assert lib.assertMsg
      (
        withRustPreset.legacyPackages.${system}.devShellCommands == [
          "build"
          "check"
          "clippy"
          "fmt"
          "sync-lefthook"
          "tests"
          "update-flake"
        ]
      )
      "presets.rust devShellCommands mismatch: ${
        builtins.toJSON withRustPreset.legacyPackages.${system}.devShellCommands
      }";
    assert lib.assertMsg
      (
        (withRustPreset.checks.${system} ? ast-grep)
        && (withRustPreset.checks.${system} ? cargo-machete)
        && (withRustPreset.checks.${system} ? deadnix)
        && (withRustPreset.checks.${system} ? dev-flake-input-shadowing)
        && (withRustPreset.checks.${system} ? flake-lock-hygiene)
        && (withRustPreset.checks.${system} ? lefthook-config)
        && (withRustPreset.checks.${system} ? plans)
      )
      "presets.rust must compose ast-grep, cargo-machete, deadnix, shadowing, lockfile hygiene, lefthook, and plans checks";
    assert lib.assertMsg
      (
        !(withRustOverrides.devShells.${system} ? analysis)
        && !(withRustOverrides.checks.${system} ? ast-grep)
        && !(withRustOverrides.checks.${system} ? cargo-machete)
        && !(withRustOverrides.checks.${system} ? deadnix)
        && !(withRustOverrides.checks.${system} ? lefthook-config)
        && !(withRustOverrides.checks.${system} ? plans)
        && !withRustOverrides.legacyPackages.${system}.markdownEnabled
        && !withRustOverrides.legacyPackages.${system}.shellEnabled
        && withRustOverrides.legacyPackages.${system}.devShellName == "custom-rust-shell"
        && builtins.elem "hello" withRustOverrides.legacyPackages.${system}.devShellPkgNames
        && builtins.elem "cargo" withRustOverrides.legacyPackages.${system}.devShellPkgNames
      )
      "presets.rust must allow full normal-priority overrides via lib.mkDefault while preserving appended devshell packages";
    assert lib.assertMsg
      (
        (withClojurePreset.devShells.${system} ? analysis)
        && withClojurePreset.legacyPackages.${system}.cljfmtEnabled
        && withClojurePreset.legacyPackages.${system}.analysisLanguages == [ "clojure" ]
        && !(withClojurePreset.checks.${system} ? plans)
        && (withClojurePreset.checks.${system} ? clj-kondo)
        && (withClojurePreset.checks.${system} ? deadnix)
        && (withClojurePreset.checks.${system} ? lefthook-config)
        && (withClojurePreset.checks.${system} ? clj-skill)
      )
      "presets.clojure must enable cljfmt, clj-kondo, deadnix, analysisShell, lefthook, and clojureRepl checks";
    assert lib.assertMsg
      (
        withClojurePreset.legacyPackages.${system}.devShellCommands == [
          "check"
          "clj-skill"
          "fmt"
          "repl"
          "repl-eval"
          "repl-nrepl"
          "repl-test"
          "sync-lefthook"
          "update-flake"
        ]
      )
      "presets.clojure devShellCommands mismatch: ${
        builtins.toJSON withClojurePreset.legacyPackages.${system}.devShellCommands
      }";
    assert lib.assertMsg
      (
        (withNixLibStandalone.devShells.${system} ? analysis)
        && withNixLibStandalone.legacyPackages.${system}.devShellName == "demo-lib-dev"
        && withNixLibStandalone.legacyPackages.${system}.analysisLanguages == [ ]
        && (withNixLibStandalone.checks.${system} ? deadnix)
        && (withNixLibStandalone.checks.${system} ? lefthook-config)
        && (withNixLibStandalone.checks.${system} ? ast-grep)
        && (withDeduplicatedModules.checks.${system} ? deadnix)
        && (withDeduplicatedModules.checks.${system} ? lefthook-config)
        && (withLintChecksStandalone.checks.${system} ? deadnix)
      )
      "presets.nixLib and standalone flakeModules.lint-checks must evaluate and deduplicate cleanly alongside flakeModules.default";
    assert lib.assertMsg (
      (withTypescriptPreset.devShells.${system} ? analysis)
      && withTypescriptPreset.legacyPackages.${system}.devShellName == "demo-ts-dev"
      && withTypescriptPreset.legacyPackages.${system}.analysisLanguages == [ "typescript" ]
      && withTypescriptPreset.legacyPackages.${system}.biomeEnabled
      && (withTypescriptPreset.checks.${system} ? deadnix)
      && (withTypescriptPreset.checks.${system} ? oxlint)
      && (withTypescriptPreset.checks.${system} ? lefthook-config)
    ) "presets.typescript must enable biome, deadnix, oxlint, analysisShell, and lefthook";
    assert lib.assertMsg
      (
        (withGoPreset.devShells.${system} ? analysis)
        && withGoPreset.legacyPackages.${system}.devShellName == "demo-go-dev"
        && withGoPreset.legacyPackages.${system}.analysisLanguages == [ "go" ]
        && withGoPreset.legacyPackages.${system}.gofmtEnabled
        && !withGoPreset.legacyPackages.${system}.gofumptEnabled
        &&
          withGoPreset.legacyPackages.${system}.devShellCommands == [
            "build"
            "check"
            "fmt"
            "sync-lefthook"
            "tests"
            "update-flake"
            "vet"
          ]
        && (withGoPreset.checks.${system} ? deadnix)
        && (withGoPreset.checks.${system} ? go-lint)
        && (withGoPreset.checks.${system} ? lefthook-config)
        && withGoPresetModules.legacyPackages.${system}.wiredGoModules != null
      )
      "presets.go must enable gofmt, deadnix, go-lint, analysisShell (go), lefthook, and forward goModules";
    assert lib.assertMsg (
      (withSwiftPreset.devShells.${system} ? analysis)
      && withSwiftPreset.legacyPackages.${system}.devShellName == "demo-swift-dev"
      && withSwiftPreset.legacyPackages.${system}.analysisLanguages == [ "swift" ]
      &&
        withSwiftPreset.legacyPackages.${system}.devShellCommands == [
          "build"
          "check"
          "fmt"
          "sync-lefthook"
          "tests"
          "update-flake"
        ]
      && (withSwiftPreset.checks.${system} ? deadnix)
      && (withSwiftPreset.checks.${system} ? lefthook-config)
      && (
        if isDarwin then
          withSwiftPreset.checks.${system} ? swiftlint
        else
          !(withSwiftPreset.checks.${system} ? swiftlint)
      )
      && (withSwiftPreset.legacyPackages.${system}.swiftFormatEnabled == isDarwin)
      && !(withSwiftPreset.checks.x86_64-linux ? swiftlint)
      && !withSwiftPreset.legacyPackages.x86_64-linux.swiftFormatEnabled
    ) "presets.swift must gate swiftlint and swift-format strictly to Darwin while keeping Linux clean";
    assert lib.assertMsg
      (
        (withPythonPreset.devShells.${system} ? analysis)
        && withPythonPreset.legacyPackages.${system}.devShellName == "demo-py-dev"
        && withPythonPreset.legacyPackages.${system}.analysisLanguages == [ "python" ]
        && withPythonPreset.legacyPackages.${system}.ruffCheckEnabled
        && withPythonPreset.legacyPackages.${system}.ruffFormatEnabled
        && (withPythonPreset.checks.${system} ? deadnix)
        && (withPythonPreset.checks.${system} ? lefthook-config)
        && !(withPythonPreset.checks.${system} ? pyright)
        && !(builtins.elem "pyright" withPythonPreset.legacyPackages.${system}.devShellPkgNames)
        && (withPythonOptInPyright.checks.${system} ? pyright)
      )
      "presets.python must keep pyright opt-in and out of devshells.default while enabling ruff and deadnix";
    pkgs.runCommand "analysis-shell-invariance" { } ''
      echo "default drv (invariant): ${baselineDefaultDrv}"
      echo "analysis drv (distinct): ${analysisDrv}"
      touch "$out"
    '';

  plansSmokeCheck = withPlansCheck.checks.${system}.plans;
  plansRelativeLinksCheck = withPlansRelativeLinks.checks.${system}.plans;
  shadowingSmokeCheck = withShadowingCheck.checks.${system}.dev-flake-input-shadowing;
  flakeLockHygieneSmokeCheck = withFlakeLockHygieneCheck.checks.${system}.flake-lock-hygiene;
  flakeLockHygieneStandaloneSmokeCheck =
    withFlakeLockHygieneStandalone.checks.${system}.flake-lock-hygiene;
  lefthookSmokeCheck = withLefthookDefault.checks.${system}.lefthook-config;
  lefthookStandaloneSmokeCheck = withLefthookStandalone.checks.${system}.lefthook-config;
  clojureReplSkillCheck = withClojureReplDefault.checks.${system}.clj-skill;
  presetSkillPackChecks =
    pkgs.runCommand "preset-skill-pack-checks"
      {
        astGrepNoPlans = withSkillPackNoPlans.checks.${system}.ast-grep;
        deadnixNoPlans = withSkillPackNoPlans.checks.${system}.deadnix;
        shadowingNoPlans = withSkillPackNoPlans.checks.${system}.dev-flake-input-shadowing;
        lockNoPlans = withSkillPackNoPlans.checks.${system}.flake-lock-hygiene;
        plansWithPlans = withSkillPackWithPlans.checks.${system}.plans;
      }
      ''
        touch "$out"
      '';
  presetRustChecks =
    pkgs.runCommand "preset-rust-checks"
      {
        astGrep = withRustPreset.checks.${system}.ast-grep;
        cargoMachete = withRustPreset.checks.${system}.cargo-machete;
        deadnix = withRustPreset.checks.${system}.deadnix;
        shadowing = withRustPreset.checks.${system}.dev-flake-input-shadowing;
        lock = withRustPreset.checks.${system}.flake-lock-hygiene;
        lefthook = withRustPreset.checks.${system}.lefthook-config;
        plans = withRustPreset.checks.${system}.plans;
      }
      ''
        touch "$out"
      '';
  presetClojureChecks =
    pkgs.runCommand "preset-clojure-checks"
      {
        astGrep = withClojurePreset.checks.${system}.ast-grep;
        cljKondo = withClojurePreset.checks.${system}.clj-kondo;
        deadnix = withClojurePreset.checks.${system}.deadnix;
        shadowing = withClojurePreset.checks.${system}.dev-flake-input-shadowing;
        lock = withClojurePreset.checks.${system}.flake-lock-hygiene;
        lefthook = withClojurePreset.checks.${system}.lefthook-config;
      }
      ''
        touch "$out"
      '';
  presetNixLibChecks =
    pkgs.runCommand "preset-nix-lib-checks"
      {
        astGrep = withNixLibStandalone.checks.${system}.ast-grep;
        deadnix = withNixLibStandalone.checks.${system}.deadnix;
        shadowing = withNixLibStandalone.checks.${system}.dev-flake-input-shadowing;
        lock = withNixLibStandalone.checks.${system}.flake-lock-hygiene;
        lefthook = withNixLibStandalone.checks.${system}.lefthook-config;
        dedupLefthook = withDeduplicatedModules.checks.${system}.lefthook-config;
        standaloneDeadnix = withLintChecksStandalone.checks.${system}.deadnix;
      }
      ''
        touch "$out"
      '';
  presetTypescriptChecks =
    pkgs.runCommand "preset-typescript-checks"
      {
        astGrep = withTypescriptPreset.checks.${system}.ast-grep;
        deadnix = withTypescriptPreset.checks.${system}.deadnix;
        oxlint = withTypescriptPreset.checks.${system}.oxlint;
        shadowing = withTypescriptPreset.checks.${system}.dev-flake-input-shadowing;
        lock = withTypescriptPreset.checks.${system}.flake-lock-hygiene;
        lefthook = withTypescriptPreset.checks.${system}.lefthook-config;
      }
      ''
        touch "$out"
      '';
  presetGoChecks =
    pkgs.runCommand "preset-go-checks"
      {
        astGrep = withGoPreset.checks.${system}.ast-grep;
        deadnix = withGoPreset.checks.${system}.deadnix;
        goLint = withGoPreset.checks.${system}.go-lint;
        goLintVendored = withGoPresetModules.checks.${system}.go-lint;
        shadowing = withGoPreset.checks.${system}.dev-flake-input-shadowing;
        lock = withGoPreset.checks.${system}.flake-lock-hygiene;
        lefthook = withGoPreset.checks.${system}.lefthook-config;
      }
      ''
        touch "$out"
      '';
  presetSwiftChecks =
    pkgs.runCommand "preset-swift-checks"
      (
        {
          astGrep = withSwiftPreset.checks.${system}.ast-grep;
          deadnix = withSwiftPreset.checks.${system}.deadnix;
          shadowing = withSwiftPreset.checks.${system}.dev-flake-input-shadowing;
          lock = withSwiftPreset.checks.${system}.flake-lock-hygiene;
          lefthook = withSwiftPreset.checks.${system}.lefthook-config;
        }
        // lib.optionalAttrs isDarwin {
          swiftlint = withSwiftPreset.checks.${system}.swiftlint;
        }
      )
      ''
        touch "$out"
      '';
  presetPythonChecks =
    pkgs.runCommand "preset-python-checks"
      {
        astGrep = withPythonPreset.checks.${system}.ast-grep;
        deadnix = withPythonPreset.checks.${system}.deadnix;
        pyrightOptIn = withPythonOptInPyright.checks.${system}.pyright;
        shadowing = withPythonPreset.checks.${system}.dev-flake-input-shadowing;
        lock = withPythonPreset.checks.${system}.flake-lock-hygiene;
        lefthook = withPythonPreset.checks.${system}.lefthook-config;
      }
      ''
        touch "$out"
      '';
}
