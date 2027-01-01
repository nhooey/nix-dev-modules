{
  description = "Composable pure-Nix flake-parts dev modules for opt-in analysis devShells, treefmt presets, plans checks, and ast-grep lints";

  inputs = {
    # Rolling unstable for current nixpkgs analyzer packages and flake-parts.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    systems.url = "github:nix-systems/default";
    clojure-repl-nix = {
      url = "github:nhooey/clojure-repl-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        systems.follows = "systems";
      };
    };
    nix-perf = {
      url = "github:nhooey/nix-perf";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { flake-parts, ... }@inputs:
    let
      mkModule = name: module: {
        key = "nix-dev-modules/${name}";
        imports = [ module ];
      };
      moduleLib = import ./lib { inherit (inputs.nixpkgs) lib; };
      analysisShellModule = mkModule "analysis-shell" (
        import ./modules/analysis-shell.nix { inherit moduleLib; }
      );
      astGrepChecksModule = mkModule "ast-grep-checks" (
        import ./modules/ast-grep-checks.nix { inherit moduleLib; }
      );
      clojureReplModule = mkModule "clojure-repl" inputs.clojure-repl-nix.flakeModules.default;
      devFlakeInputShadowingModule = mkModule "dev-flake-input-shadowing" (
        import ./modules/dev-flake-input-shadowing.nix {
          inherit moduleLib;
        }
      );
      flakeLockHygieneModule = mkModule "flake-lock-hygiene" (
        import ./modules/flake-lock-hygiene.nix {
          inherit moduleLib;
        }
      );
      lefthookModule = mkModule "lefthook" (
        import ./modules/lefthook.nix {
          inherit moduleLib;
        }
      );
      lintChecksModule = mkModule "lint-checks" (
        import ./modules/lint-checks.nix {
          inherit moduleLib;
        }
      );
      nixPerfModule = mkModule "nix-perf" inputs.nix-perf.flakeModules.default;
      plansCheckModule = mkModule "plans-check" (import ./modules/plans-check.nix);
      treefmtPresetsModule = mkModule "treefmt-presets" (import ./modules/treefmt-presets.nix);
      presetsModule = mkModule "presets" (
        import ./modules/presets.nix {
          inherit moduleLib;
          subModules = [
            analysisShellModule
            astGrepChecksModule
            devFlakeInputShadowingModule
            flakeLockHygieneModule
            lefthookModule
            lintChecksModule
            plansCheckModule
            treefmtPresetsModule
          ];
        }
      );
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;
      imports = [
        inputs.flake-parts.flakeModules.partitions
      ];

      partitionedAttrs = {
        checks = "dev";
        devShells = "dev";
        formatter = "dev";
      };

      partitions.dev = {
        extraInputsFlake = ./dev;
        module = {
          imports = [ ./dev/flake-module.nix ];
        };
      };

      flake = {
        lib = moduleLib;
        flakeModules = {
          analysis-shell = analysisShellModule;
          ast-grep-checks = astGrepChecksModule;
          clojure-repl = clojureReplModule;
          dev-flake-input-shadowing = devFlakeInputShadowingModule;
          flake-lock-hygiene = flakeLockHygieneModule;
          lefthook = lefthookModule;
          lint-checks = lintChecksModule;
          nix-perf = nixPerfModule;
          plans-check = plansCheckModule;
          presets = presetsModule;
          treefmt-presets = treefmtPresetsModule;
          default = {
            key = "nix-dev-modules/default";
            imports = [
              analysisShellModule
              astGrepChecksModule
              clojureReplModule
              devFlakeInputShadowingModule
              flakeLockHygieneModule
              lefthookModule
              lintChecksModule
              nixPerfModule
              plansCheckModule
              presetsModule
              treefmtPresetsModule
            ];
          };
        };
      };
    };
}
