{
  lib,
  pkgs,
  lintChecks,
  fixturesRoot,
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  pythonWithPackaging = pkgs.python3.withPackages (ps: [ ps.packaging ]);

  deadnixExcludedLiteral = lintChecks.mkDeadnixCheck {
    inherit pkgs;
    name = "lint-fixture-deadnix-excluded-literal";
    root = fixturesRoot + "/deadnix/with-unused";
    excludes = [ "ignored/unused.nix" ];
  };

  deadnixExcludedGlob = lintChecks.mkDeadnixCheck {
    inherit pkgs;
    name = "lint-fixture-deadnix-excluded-glob";
    root = fixturesRoot + "/deadnix/with-unused";
    excludes = [ "ignored/*.nix" ];
  };

  deadnixWarnAllowed = lintChecks.mkDeadnixCheck {
    inherit pkgs;
    name = "lint-fixture-deadnix-warn-allowed";
    root = fixturesRoot + "/deadnix/used-underscore";
    failOnWarning = false;
  };

  cargoMacheteIgnoredMetadata = lintChecks.mkCargoMacheteCheck {
    inherit pkgs;
    name = "lint-fixture-cargo-machete-ignored";
    root = fixturesRoot + "/cargo-machete/ignored-metadata";
  };

  cljKondoWarnAllowed = lintChecks.mkCljKondoCheck {
    inherit pkgs;
    name = "lint-fixture-clj-kondo-warn-allowed";
    root = fixturesRoot + "/clj-kondo/warning";
    failOnWarning = false;
  };

  cljKondoConfigSuppressed = lintChecks.mkCljKondoCheck {
    inherit pkgs;
    name = "lint-fixture-clj-kondo-config-suppressed";
    root = fixturesRoot + "/clj-kondo/config-suppressed";
    failOnWarning = true;
  };

  oxlintWarnAllowed = lintChecks.mkOxlintCheck {
    inherit pkgs;
    name = "lint-fixture-oxlint-warn-allowed";
    root = fixturesRoot + "/oxlint/warning";
    failOnWarning = false;
  };

  oxlintExcludedLiteral = lintChecks.mkOxlintCheck {
    inherit pkgs;
    name = "lint-fixture-oxlint-excluded-literal";
    root = fixturesRoot + "/oxlint/error";
    excludes = [ "src/err.ts" ];
  };

  oxlintExcludedGlob = lintChecks.mkOxlintCheck {
    inherit pkgs;
    name = "lint-fixture-oxlint-excluded-glob";
    root = fixturesRoot + "/oxlint/error";
    excludes = [ "src/err.*" ];
  };

  pyrightStdlib = lintChecks.mkPyrightCheck {
    inherit pkgs;
    name = "lint-fixture-pyright-stdlib";
    root = fixturesRoot + "/pyright/stdlib";
  };

  pyrightThirdParty = lintChecks.mkPyrightCheck {
    inherit pkgs;
    name = "lint-fixture-pyright-third-party";
    root = fixturesRoot + "/pyright/third-party";
    pythonPackage = pythonWithPackaging;
  };

  goLintVendored = lintChecks.mkGoLintCheck {
    inherit pkgs;
    name = "lint-fixture-go-lint-vendored";
    root = fixturesRoot + "/go-lint/vendored";
    goModules = fixturesRoot + "/go-lint/fake-go-modules";
  };

  swiftlintWarnAllowed = lintChecks.mkSwiftlintCheck {
    inherit pkgs;
    name = "lint-fixture-swiftlint-warn-allowed";
    root = fixturesRoot + "/swiftlint/warning";
    failOnWarning = false;
  };

  swiftlintConfigSuppressed = lintChecks.mkSwiftlintCheck {
    inherit pkgs;
    name = "lint-fixture-swiftlint-config-suppressed";
    root = fixturesRoot + "/swiftlint/config-suppressed";
    failOnWarning = true;
  };
in
pkgs.runCommand "lint-checks-tests"
  (
    {
      LINT_LIB_SH = ../scripts/lib-lint-check.sh;
      DEADNIX_SCRIPT = ../scripts/run-deadnix-check.sh;
      CARGO_MACHETE_SCRIPT = ../scripts/run-cargo-machete-check.sh;
      CLJ_KONDO_SCRIPT = ../scripts/run-clj-kondo-check.sh;
      OXLINT_SCRIPT = ../scripts/run-oxlint-check.sh;
      PYRIGHT_SCRIPT = ../scripts/run-pyright-check.sh;
      GO_LINT_SCRIPT = ../scripts/run-go-lint-check.sh;
      SWIFTLINT_SCRIPT = ../scripts/run-swiftlint-check.sh;

      DEADNIX_EXCLUDED_LITERAL = deadnixExcludedLiteral;
      DEADNIX_EXCLUDED_GLOB = deadnixExcludedGlob;
      DEADNIX_WARN_ALLOWED = deadnixWarnAllowed;
      CARGO_MACHETE_IGNORED_METADATA = cargoMacheteIgnoredMetadata;
      CLJ_KONDO_WARN_ALLOWED = cljKondoWarnAllowed;
      CLJ_KONDO_CONFIG_SUPPRESSED = cljKondoConfigSuppressed;
      OXLINT_WARN_ALLOWED = oxlintWarnAllowed;
      OXLINT_EXCLUDED_LITERAL = oxlintExcludedLiteral;
      OXLINT_EXCLUDED_GLOB = oxlintExcludedGlob;
      PYRIGHT_STDLIB = pyrightStdlib;
      PYRIGHT_THIRD_PARTY = pyrightThirdParty;
      GO_LINT_VENDORED = goLintVendored;

      FIXTURE_DEADNIX_UNUSED = fixturesRoot + "/deadnix/with-unused";
      FIXTURE_DEADNIX_UNDERSCORE = fixturesRoot + "/deadnix/used-underscore";
      FIXTURE_CARGO_MACHETE_UNUSED = fixturesRoot + "/cargo-machete/unused";
      FIXTURE_CLJ_KONDO_WARN = fixturesRoot + "/clj-kondo/warning";
      FIXTURE_CLJ_KONDO_ERR = fixturesRoot + "/clj-kondo/error";
      FIXTURE_OXLINT_WARN = fixturesRoot + "/oxlint/warning";
      FIXTURE_OXLINT_ERR = fixturesRoot + "/oxlint/error";
      FIXTURE_PYRIGHT_THIRD_PARTY = fixturesRoot + "/pyright/third-party";
      FIXTURE_PYRIGHT_TYPE_ERROR = fixturesRoot + "/pyright/type-error";
      FIXTURE_GO_VENDORED = fixturesRoot + "/go-lint/vendored";
      FIXTURE_GO_VET_ERROR = fixturesRoot + "/go-lint/vet-error";
      FIXTURE_SWIFTLINT_WARN = fixturesRoot + "/swiftlint/warning";

      BARE_PYTHON_BIN = lib.getExe pkgs.python3;
      PYRIGHT_BIN = lib.getExe pkgs.pyright;
      IS_DARWIN = if isDarwin then "1" else "0";

      nativeBuildInputs = [
        pkgs.cargo-machete
        pkgs.clj-kondo
        pkgs.coreutils
        pkgs.deadnix
        pkgs.findutils
        pkgs.gnugrep
        pkgs.go
        pkgs.golangci-lint
        pkgs.oxlint
        pkgs.pyright
        pkgs.python3
      ]
      ++ lib.optionals isDarwin [ pkgs.swiftlint ];
    }
    // lib.optionalAttrs isDarwin {
      SWIFTLINT_WARN_ALLOWED = swiftlintWarnAllowed;
      SWIFTLINT_CONFIG_SUPPRESSED = swiftlintConfigSuppressed;
    }
  )
  ''
    bash ${../scripts/test-lint-checks.sh}
    touch "$out"
  ''
