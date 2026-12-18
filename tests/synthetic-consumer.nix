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
}
