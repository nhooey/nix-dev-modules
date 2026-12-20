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

  stubClojurePkg = pkgs.writeShellApplication {
    name = "clojure";
    text = ''
      printf 'stub-clojure %s\n' "$*"
    '';
  };

  stubCljSkillPkg = pkgs.writeShellApplication {
    name = "clj-skill";
    text = ''
      printf 'stub-clj-skill %s\n' "$*"
    '';
  };

  withClojureReplNoSkill = mkSyntheticFlake {
    perSystem =
      { config, ... }:
      {
        nixDevModules.clojureRepl = {
          enable = true;
          clojurePackage = stubClojurePkg;
        };
        legacyPackages =
          let
            replCommands = builtins.filter (c: c.category == "repl") config.devshells.default.commands;
          in
          {
            allCommandNames = map (c: c.name) config.devshells.default.commands;
            replCommandNames = map (c: c.name) replCommands;
            packageNames = map (p: p.pname or p.name) config.devshells.default.packages;
            replPackage = (lib.findFirst (c: c.name == "repl") null replCommands).package;
            replNreplPackage = (lib.findFirst (c: c.name == "repl-nrepl") null replCommands).package;
          };
      };
  };

  withClojureReplWithSkill = mkSyntheticFlake {
    perSystem =
      { config, ... }:
      {
        nixDevModules.clojureRepl = {
          enable = true;
          clojurePackage = stubClojurePkg;
          cljSkillPackage = stubCljSkillPkg;
          enableLsp = false;
          enableKondo = false;
        };
        legacyPackages =
          let
            replCommands = builtins.filter (c: c.category == "repl") config.devshells.default.commands;
          in
          {
            replCommandNames = map (c: c.name) replCommands;
            packageNames = map (p: p.pname or p.name) config.devshells.default.packages;
          };
      };
  };

  withClojureReplCheckDisabled = mkSyntheticFlake {
    perSystem = {
      nixDevModules.clojureRepl = {
        enable = true;
        clojurePackage = stubClojurePkg;
        cljSkillPackage = stubCljSkillPkg;
        enableCheck = false;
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
                nixDevModules.clojureRepl = {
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
in
{
  invarianceCheck =
    assert lib.assertMsg (
      !(baseline.devShells.${system} ? analysis)
    ) "analysisShell.enable = false must not create devShells.analysis";
    assert lib.assertMsg (
      !(baseline.checks.${system} or { } ? dev-flake-input-shadowing)
    ) "devFlakeInputShadowing.enable = false must not create checks.dev-flake-input-shadowing";
    assert lib.assertMsg (
      !(baseline.checks.${system} or { } ? clj-skill)
    ) "clojureRepl.enable = false must not create checks.clj-skill";
    assert lib.assertMsg (
      !(withClojureReplNoSkill.checks.${system} or { } ? clj-skill)
    ) "clojureRepl without cljSkillPackage must not create checks.clj-skill";
    assert lib.assertMsg (
      !(withClojureReplCheckDisabled.checks.${system} or { } ? clj-skill)
    ) "clojureRepl with enableCheck = false must not create checks.clj-skill";
    assert lib.assertMsg (
      withClojureReplNoSkill.legacyPackages.${system}.replCommandNames == [
        "repl"
        "repl-nrepl"
      ]
    ) "clojureRepl without cljSkillPackage must expose only repl and repl-nrepl commands";
    assert lib.assertMsg (
      !(builtins.elem "clj-skill" withClojureReplNoSkill.legacyPackages.${system}.allCommandNames)
      && !(builtins.elem "repl-eval" withClojureReplNoSkill.legacyPackages.${system}.allCommandNames)
      && !(builtins.elem "repl-test" withClojureReplNoSkill.legacyPackages.${system}.allCommandNames)
    ) "clojureRepl without cljSkillPackage must omit clj-skill, repl-eval, and repl-test";
    assert lib.assertMsg (
      builtins.elem "clojure-lsp" withClojureReplNoSkill.legacyPackages.${system}.packageNames
      && builtins.elem "clj-kondo" withClojureReplNoSkill.legacyPackages.${system}.packageNames
      && builtins.elem "ripgrep" withClojureReplNoSkill.legacyPackages.${system}.packageNames
    ) "clojureRepl defaults must include clojure-lsp, clj-kondo, and ripgrep";
    assert lib.assertMsg (
      withClojureReplWithSkill.legacyPackages.${system}.replCommandNames == [
        "clj-skill"
        "repl"
        "repl-eval"
        "repl-nrepl"
        "repl-test"
      ]
    ) "clojureRepl with cljSkillPackage must expose all five REPL commands";
    assert lib.assertMsg (
      !(builtins.elem "clojure-lsp" withClojureReplWithSkill.legacyPackages.${system}.packageNames)
      && !(builtins.elem "clj-kondo" withClojureReplWithSkill.legacyPackages.${system}.packageNames)
      && builtins.elem "ripgrep" withClojureReplWithSkill.legacyPackages.${system}.packageNames
    ) "clojureRepl must omit clojure-lsp and clj-kondo when enableLsp/enableKondo are false";
    assert lib.assertMsg (
      withClojureReplStandalone.legacyPackages.${system}.replCommandNames == [
        "repl"
        "repl-nrepl"
      ]
    ) "flakeModules.clojure-repl must evaluate cleanly when imported standalone";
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
  clojureReplSkillCheck = withClojureReplWithSkill.checks.${system}.clj-skill;
  clojureReplWrappersCheck =
    pkgs.runCommand "clojure-repl-wrappers-smoke"
      {
        nativeBuildInputs = [
          withClojureReplNoSkill.legacyPackages.${system}.replPackage
          withClojureReplNoSkill.legacyPackages.${system}.replNreplPackage
        ];
      }
      ''
        bash ${../scripts/test-clojure-repl-wrappers.sh}
        touch "$out"
      '';
}
