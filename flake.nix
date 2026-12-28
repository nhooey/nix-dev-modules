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
      moduleLib = import ./lib { inherit (inputs.nixpkgs) lib; };
      analysisShellModule = import ./modules/analysis-shell.nix { inherit moduleLib; };
      astGrepChecksModule = import ./modules/ast-grep-checks.nix { inherit moduleLib; };
      devFlakeInputShadowingModule = import ./modules/dev-flake-input-shadowing.nix {
        inherit moduleLib;
      };
      flakeLockHygieneModule = import ./modules/flake-lock-hygiene.nix {
        inherit moduleLib;
      };
      lefthookModule = import ./modules/lefthook.nix {
        inherit moduleLib;
      };
      plansCheckModule = import ./modules/plans-check.nix;
      treefmtPresetsModule = import ./modules/treefmt-presets.nix;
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
          clojure-repl = inputs.clojure-repl-nix.flakeModules.default;
          dev-flake-input-shadowing = devFlakeInputShadowingModule;
          flake-lock-hygiene = flakeLockHygieneModule;
          lefthook = lefthookModule;
          nix-perf = inputs.nix-perf.flakeModules.default;
          plans-check = plansCheckModule;
          treefmt-presets = treefmtPresetsModule;
          default = {
            imports = [
              analysisShellModule
              astGrepChecksModule
              inputs.clojure-repl-nix.flakeModules.default
              devFlakeInputShadowingModule
              flakeLockHygieneModule
              lefthookModule
              inputs.nix-perf.flakeModules.default
              plansCheckModule
              treefmtPresetsModule
            ];
          };
        };
      };
    };
}
