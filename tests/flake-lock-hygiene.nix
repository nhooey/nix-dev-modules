{
  pkgs,
  flakeLockHygiene,
  fixturesRoot,
}:
let
  inherit (flakeLockHygiene)
    mkFlakeLockHygieneCommand
    mkFlakeLockHygieneCheck
    ;

  cleanCheck = mkFlakeLockHygieneCheck {
    inherit pkgs;
    lockFile = fixturesRoot + "/clean.json";
    name = "flake-lock-hygiene-fixture-clean";
  };

  optOutCheck = mkFlakeLockHygieneCheck {
    inherit pkgs;
    lockFile = fixturesRoot + "/leaked-dev-inputs.json";
    name = "flake-lock-hygiene-fixture-opt-out";
    allowedDevInputs = [
      "devshell"
      "git-hooks.nix"
      "nix-dev-bundle"
      "nix-perf"
      "nix-unit"
      "pre-commit-hooks.nix"
      "treefmt-nix"
    ];
  };

  mkFailureScript =
    name: lockFile:
    pkgs.writeShellScript "run-flake-lock-hygiene-${name}" (mkFlakeLockHygieneCommand {
      inherit lockFile;
    });
in
pkgs.runCommand "flake-lock-hygiene-tests"
  {
    CLEAN_CHECK = cleanCheck;
    OPT_OUT_CHECK = optOutCheck;
    LEAKED_DEV_SCRIPT = mkFailureScript "leaked-dev-inputs" (fixturesRoot + "/leaked-dev-inputs.json");
    DUPLICATE_INFRA_SCRIPT = mkFailureScript "duplicate-infra" (fixturesRoot + "/duplicate-infra.json");
    FORBIDDEN_AGGREGATOR_SCRIPT = mkFailureScript "forbidden-aggregator" (
      fixturesRoot + "/forbidden-aggregator.json"
    );
    EXCESSIVE_FLAKE_FALSE_SCRIPT = mkFailureScript "excessive-flake-false" (
      fixturesRoot + "/excessive-flake-false.json"
    );
    MISSING_LOCK_SCRIPT = mkFailureScript "missing-lock-file" (fixturesRoot + "/missing.json");
  }
  ''
    bash ${../scripts/test-flake-lock-hygiene.sh}
    touch "$out"
  ''
