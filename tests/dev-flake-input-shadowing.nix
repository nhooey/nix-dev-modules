{
  pkgs,
  devFlakeInputShadowing,
  fixturesRoot,
}:
let
  inherit (devFlakeInputShadowing)
    mkDevFlakeInputShadowingCommand
    mkDevFlakeInputShadowingCheck
    ;

  compliantCheck = mkDevFlakeInputShadowingCheck {
    inherit pkgs;
    src = fixturesRoot + "/compliant";
    name = "dev-flake-input-shadowing-fixture-compliant";
  };

  missingCheck = mkDevFlakeInputShadowingCheck {
    inherit pkgs;
    src = fixturesRoot + "/missing";
    name = "dev-flake-input-shadowing-fixture-missing";
  };

  mkFailureScript =
    name: devFlakePath:
    pkgs.writeShellScript "run-${name}" (mkDevFlakeInputShadowingCommand devFlakePath);
in
pkgs.runCommand "dev-flake-input-shadowing-tests"
  {
    COMPLIANT_CHECK = compliantCheck;
    MISSING_CHECK = missingCheck;
    BARE_NIXPKGS_SCRIPT = mkFailureScript "bare-nixpkgs" (fixturesRoot + "/bare-nixpkgs/dev/flake.nix");
    BARE_FLAKE_PARTS_SCRIPT = mkFailureScript "bare-flake-parts" (
      fixturesRoot + "/bare-flake-parts/dev/flake.nix"
    );
    BARE_SYSTEMS_SCRIPT = mkFailureScript "bare-systems" (fixturesRoot + "/bare-systems/dev/flake.nix");
    BARE_ALL_SCRIPT = mkFailureScript "bare-all" (fixturesRoot + "/bare-all/dev/flake.nix");
  }
  ''
    bash ${../scripts/test-dev-flake-input-shadowing.sh}
    touch "$out"
  ''
