{
  inputs,
  self,
  ...
}:
{
  imports = [
    inputs.devshell.flakeModule
    inputs.treefmt-nix.flakeModule
    self.flakeModules.default
  ];

  perSystem =
    {
      lib,
      pkgs,
      system,
      ...
    }:
    let
      syntheticConsumer = import ../tests/synthetic-consumer.nix {
        inherit
          inputs
          lib
          pkgs
          self
          system
          ;
      };
    in
    {
      nixDevModules = {
        analysisShell = {
          enable = true;
          name = "nix-dev-modules-analysis";
        };
        devFlakeInputShadowing.enable = true;
        flakeLockHygiene = {
          enable = true;
          allowedDevInputs = [ "nix-perf" ];
        };
        treefmtPresets = {
          enable = true;
          yaml = true;
        };
        lintChecks = {
          root = ../.;
          deadnix = {
            enable = true;
            excludes = [ "tests/fixtures/lint-checks/deadnix" ];
          };
        };
        astGrepChecks = {
          enable = true;
          src = lib.fileset.toSource {
            root = ../.;
            fileset = lib.fileset.unions [
              ../dev
              ../flake.nix
              ../lib
              ../modules
              ../scripts
              ../tests
            ];
          };
        };
      };

      treefmt.programs.nixf-diagnose.excludes = [ "tests/fixtures/lint-checks/deadnix/*" ];

      devshells.default = {
        name = "nix-dev-modules-dev";
        motd = "nix-dev-modules-dev — run 'menu' to list commands.";
        packages = [
          pkgs.ast-grep
          pkgs.nix-unit
        ];
      };

      checks = {
        # Runs ast-grep's built-in YAML rule test suite offline.
        ast-grep-test =
          pkgs.runCommand "nix-dev-modules-ast-grep-test"
            {
              RULES_DIR = ../rules/ast-grep;
              nativeBuildInputs = [ pkgs.ast-grep ];
            }
            ''
              ast-grep test --config "$RULES_DIR/sgconfig.yml"
              touch "$out"
            '';

        # Pure-Nix unit tests of preset catalogs and helper functions.
        nix-unit =
          let
            src = lib.fileset.toSource {
              root = ../.;
              fileset = lib.fileset.unions [
                ../lib
                ../rules
                ../scripts
                ../tests/fixtures
                ../tests/unit.nix
              ];
            };
          in
          pkgs.runCommand "nix-dev-modules-nix-unit"
            {
              nativeBuildInputs = [ pkgs.nix-unit ];
            }
            ''
              export HOME="$TMPDIR"
              nix-unit \
                --show-trace \
                --eval-store "$TMPDIR/store" \
                --arg lib 'import ${inputs.nixpkgs}/lib' \
                --arg pkgs 'import ${inputs.nixpkgs} { system = "${system}"; }' \
                ${src}/tests/unit.nix
              touch "$out"
            '';

        # Proves enabling analysisShell leaves devShells.default bit-for-bit identical
        # and verifies plansCheck and devFlakeInputShadowing evaluate cleanly on synthetic fixtures.
        analysis-shell-invariance = syntheticConsumer.invarianceCheck;
        clojure-repl-skill-smoke = syntheticConsumer.clojureReplSkillCheck;
        plans-check-smoke = syntheticConsumer.plansSmokeCheck;
        plans-check-relative-links = syntheticConsumer.plansRelativeLinksCheck;
        preset-skill-pack-smoke = syntheticConsumer.presetSkillPackChecks;
        preset-rust-smoke = syntheticConsumer.presetRustChecks;
        preset-clojure-smoke = syntheticConsumer.presetClojureChecks;
        preset-nix-lib-smoke = syntheticConsumer.presetNixLibChecks;
        preset-typescript-smoke = syntheticConsumer.presetTypescriptChecks;
        preset-go-smoke = syntheticConsumer.presetGoChecks;
        preset-swift-smoke = syntheticConsumer.presetSwiftChecks;
        preset-python-smoke = syntheticConsumer.presetPythonChecks;
        lint-checks-tests = import ../tests/lint-checks.nix {
          inherit lib pkgs;
          inherit (self.lib) lintChecks;
          fixturesRoot = ../tests/fixtures/lint-checks;
        };
        dev-flake-input-shadowing-smoke = syntheticConsumer.shadowingSmokeCheck;
        dev-flake-input-shadowing-tests = import ../tests/dev-flake-input-shadowing.nix {
          inherit pkgs;
          inherit (self.lib) devFlakeInputShadowing;
          fixturesRoot = ../tests/fixtures/dev-flake-input-shadowing;
        };
        flake-lock-hygiene-smoke = syntheticConsumer.flakeLockHygieneSmokeCheck;
        flake-lock-hygiene-standalone-smoke = syntheticConsumer.flakeLockHygieneStandaloneSmokeCheck;
        flake-lock-hygiene-tests = import ../tests/flake-lock-hygiene.nix {
          inherit pkgs;
          inherit (self.lib) flakeLockHygiene;
          fixturesRoot = ../tests/fixtures/flake-lock-hygiene;
        };
        lefthook-smoke = syntheticConsumer.lefthookSmokeCheck;
        lefthook-standalone-smoke = syntheticConsumer.lefthookStandaloneSmokeCheck;
        lefthook-tests = import ../tests/lefthook.nix {
          inherit lib pkgs;
          inherit (self.lib) lefthook;
          fixturesRoot = ../tests/fixtures/lefthook;
        };
      };
    };
}
