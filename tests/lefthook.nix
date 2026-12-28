{
  lib,
  pkgs,
  lefthook,
  fixturesRoot,
}:
let
  fullConfigData = lefthook.buildConfig {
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

  fullGeneratedConfig = lefthook.mkLefthookConfigFile {
    inherit pkgs;
    configData = fullConfigData;
  };

  minimalConfigData = lefthook.buildConfig { };

  minimalGeneratedConfig = lefthook.mkLefthookConfigFile {
    inherit pkgs;
    configData = minimalConfigData;
  };

  invalidConfigData = lefthook.buildConfig {
    extraConfig = {
      unknown_top_level_key = 42;
    };
  };

  invalidGeneratedConfig = lefthook.mkLefthookConfigFile {
    inherit pkgs;
    configData = invalidConfigData;
    name = "invalid-lefthook.yml";
  };

  matchingCheck = lefthook.mkLefthookDriftCheck {
    inherit pkgs;
    root = fixturesRoot + "/matching";
    generatedConfig = fullGeneratedConfig;
    name = "lefthook-fixture-matching";
  };

  customPathCheck = lefthook.mkLefthookDriftCheck {
    inherit pkgs;
    root = fixturesRoot + "/custom-path";
    configFile = ".config/lefthook.yml";
    generatedConfig = minimalGeneratedConfig;
    name = "lefthook-fixture-custom-path";
  };

  driftedSrc = lib.fileset.toSource {
    root = fixturesRoot + "/drifted";
    fileset = lib.fileset.maybeMissing (fixturesRoot + "/drifted/lefthook.yml");
  };

  missingSrc = lib.fileset.toSource {
    root = fixturesRoot + "/missing";
    fileset = lib.fileset.maybeMissing (fixturesRoot + "/missing/lefthook.yml");
  };

  syncPackage = lefthook.mkSyncLefthookPackage {
    inherit pkgs;
    generatedConfig = fullGeneratedConfig;
  };
in
pkgs.runCommand "lefthook-tests"
  {
    MATCHING_CHECK = matchingCheck;
    CUSTOM_PATH_CHECK = customPathCheck;
    CHECK_SCRIPT = ../scripts/check-lefthook-config.sh;
    GENERATED_CONFIG = fullGeneratedConfig;
    INVALID_GENERATED_CONFIG = invalidGeneratedConfig;
    DRIFTED_SRC = driftedSrc;
    MISSING_SRC = missingSrc;
    SYNC_BIN = lib.getExe syncPackage;
    nativeBuildInputs = [
      pkgs.coreutils
      pkgs.diffutils
      pkgs.git
      pkgs.lefthook
      pkgs.prettier
    ];
  }
  ''
    bash ${../scripts/test-lefthook.sh}
    touch "$out"
  ''
