# Pure-Nix catalog and offline check builders for Tier 1 static linters.
{ lib }:
let
  checkSpecs = {
    deadnix = {
      checkName = "deadnix";
      defaultPackageAttr = "deadnix";
      darwinOnly = false;
      optInOnly = false;
      script = ../scripts/run-deadnix-check.sh;
      description = "Read-only deadnix check (`deadnix --fail --no-lambda-pattern-names`) for unused Nix bindings.";
    };

    cargoMachete = {
      checkName = "cargo-machete";
      defaultPackageAttr = "cargo-machete";
      darwinOnly = false;
      optInOnly = false;
      script = ../scripts/run-cargo-machete-check.sh;
      description = "Static cargo-machete scan without --with-metadata, respecting [package.metadata.cargo-machete].";
    };

    cljKondo = {
      checkName = "clj-kondo";
      defaultPackageAttr = "clj-kondo";
      darwinOnly = false;
      optInOnly = false;
      script = ../scripts/run-clj-kondo-check.sh;
      description = "Offline clj-kondo check respecting .clj-kondo/config.edn (failOnWarning = false by default).";
    };

    oxlint = {
      checkName = "oxlint";
      defaultPackageAttr = "oxlint";
      darwinOnly = false;
      optInOnly = false;
      script = ../scripts/run-oxlint-check.sh;
      description = "Offline oxlint check respecting .oxlintrc.json (failOnWarning = false by default).";
    };

    pyright = {
      checkName = "pyright";
      defaultPackageAttr = "pyright";
      darwinOnly = false;
      optInOnly = true;
      script = ../scripts/run-pyright-check.sh;
      description = "Opt-in offline pyright check parameterized by pythonPackage so third-party imports resolve inside the sandbox.";
    };

    goLint = {
      checkName = "go-lint";
      defaultPackageAttr = "golangci-lint";
      darwinOnly = false;
      optInOnly = false;
      script = ../scripts/run-go-lint-check.sh;
      description = "Offline go vet and golangci-lint check parameterized by optional goModules.";
    };

    swiftlint = {
      checkName = "swiftlint";
      defaultPackageAttr = "swiftlint";
      darwinOnly = true;
      optInOnly = false;
      script = ../scripts/run-swiftlint-check.sh;
      description = "Darwin-only offline swiftlint check respecting .swiftlint.yml (failOnWarning = false by default).";
    };
  };

  supportedChecks = lib.sort lib.lessThan (builtins.attrNames checkSpecs);

  isCheckSupportedOnPlatform =
    {
      slug,
      isDarwin,
    }:
    let
      spec =
        if builtins.hasAttr slug checkSpecs then
          checkSpecs.${slug}
        else
          throw "nix-dev-modules: unknown lint check '${slug}'";
    in
    !(spec.darwinOnly or false) || isDarwin;

  globChars = [
    "*"
    "?"
    "["
    "]"
    "{"
    "}"
  ];

  isLiteralRelPath =
    rel:
    rel != ""
    && !(lib.hasPrefix "/" rel)
    && !(lib.hasInfix ".." rel)
    && !(builtins.any (ch: lib.hasInfix ch rel) globChars);

  resolveSource =
    {
      root ? null,
      src ? null,
      excludes ? [ ],
      checkName ? "lint",
    }:
    if src != null then
      {
        lintSrc = src;
        runtimeExcludes = excludes;
      }
    else if root != null then
      let
        literalExcludes = builtins.filter isLiteralRelPath excludes;
        runtimeExcludes = builtins.filter (e: !(isLiteralRelPath e)) excludes;
        excludedFileset = lib.fileset.unions (
          map (rel: lib.fileset.maybeMissing (root + "/${lib.removeSuffix "/" rel}")) literalExcludes
        );
      in
      {
        lintSrc = lib.fileset.toSource {
          inherit root;
          fileset = lib.fileset.difference root excludedFileset;
        };
        inherit runtimeExcludes;
      }
    else
      throw "nix-dev-modules: lintChecks.${checkName} requires either `src` or `root` (or top-level `nixDevModules.lintChecks.root`)";

  mkLintCheck =
    {
      pkgs,
      slug,
      name ? checkSpecs.${slug}.checkName,
      root ? null,
      src ? null,
      excludes ? [ ],
      failOnWarning ? false,
      extraArgs ? [ ],
      nativeBuildInputs ? [ ],
      extraEnv ? { },
    }:
    let
      spec = checkSpecs.${slug};
      resolved = resolveSource {
        inherit root src excludes;
        checkName = slug;
      };
    in
    pkgs.runCommand name
      (
        {
          LINT_LIB_SH = ../scripts/lib-lint-check.sh;
          LINT_SRC = resolved.lintSrc;
          LINT_EXCLUDES = lib.concatStringsSep "\n" resolved.runtimeExcludes;
          LINT_FAIL_ON_WARNING = if failOnWarning then "1" else "0";
          LINT_EXTRA_ARGS = lib.concatStringsSep "\n" extraArgs;
          nativeBuildInputs = [
            pkgs.coreutils
            pkgs.findutils
          ]
          ++ nativeBuildInputs;
        }
        // extraEnv
      )
      ''
        bash ${spec.script}
        touch "$out"
      '';

  mkDeadnixCheck =
    {
      pkgs,
      name ? checkSpecs.deadnix.checkName,
      root ? null,
      src ? null,
      excludes ? [ ],
      failOnWarning ? false,
      extraArgs ? [ ],
      package ? pkgs.deadnix,
    }:
    mkLintCheck {
      inherit
        pkgs
        name
        root
        src
        excludes
        failOnWarning
        extraArgs
        ;
      slug = "deadnix";
      nativeBuildInputs = [ package ];
    };

  mkCargoMacheteCheck =
    {
      pkgs,
      name ? checkSpecs.cargoMachete.checkName,
      root ? null,
      src ? null,
      excludes ? [ ],
      failOnWarning ? false,
      extraArgs ? [ ],
      package ? pkgs.cargo-machete,
    }:
    mkLintCheck {
      inherit
        pkgs
        name
        root
        src
        excludes
        failOnWarning
        extraArgs
        ;
      slug = "cargoMachete";
      nativeBuildInputs = [ package ];
    };

  mkCljKondoCheck =
    {
      pkgs,
      name ? checkSpecs.cljKondo.checkName,
      root ? null,
      src ? null,
      excludes ? [ ],
      failOnWarning ? false,
      extraArgs ? [ ],
      paths ? [ "." ],
      package ? pkgs.clj-kondo,
    }:
    mkLintCheck {
      inherit
        pkgs
        name
        root
        src
        excludes
        failOnWarning
        extraArgs
        ;
      slug = "cljKondo";
      nativeBuildInputs = [ package ];
      extraEnv = {
        LINT_PATHS = lib.concatStringsSep "\n" paths;
      };
    };

  mkOxlintCheck =
    {
      pkgs,
      name ? checkSpecs.oxlint.checkName,
      root ? null,
      src ? null,
      excludes ? [ ],
      failOnWarning ? false,
      extraArgs ? [ ],
      package ? pkgs.oxlint,
    }:
    mkLintCheck {
      inherit
        pkgs
        name
        root
        src
        excludes
        failOnWarning
        extraArgs
        ;
      slug = "oxlint";
      nativeBuildInputs = [ package ];
    };

  mkPyrightCheck =
    {
      pkgs,
      name ? checkSpecs.pyright.checkName,
      root ? null,
      src ? null,
      excludes ? [ ],
      failOnWarning ? false,
      extraArgs ? [ ],
      paths ? [ "." ],
      package ? pkgs.pyright,
      pythonPackage ? pkgs.python3,
    }:
    mkLintCheck {
      inherit
        pkgs
        name
        root
        src
        excludes
        failOnWarning
        extraArgs
        ;
      slug = "pyright";
      nativeBuildInputs = [
        package
        pythonPackage
      ];
      extraEnv = {
        LINT_BIN = lib.getExe package;
        LINT_PYTHON_BIN = lib.getExe pythonPackage;
        LINT_PATHS = lib.concatStringsSep "\n" paths;
      };
    };

  mkGoLintCheck =
    {
      pkgs,
      name ? checkSpecs.goLint.checkName,
      root ? null,
      src ? null,
      excludes ? [ ],
      failOnWarning ? false,
      extraArgs ? [ ],
      goPackage ? pkgs.go,
      package ? pkgs.golangci-lint,
      goModules ? null,
      configFile ? null,
    }:
    mkLintCheck {
      inherit
        pkgs
        name
        root
        src
        excludes
        failOnWarning
        extraArgs
        ;
      slug = "goLint";
      nativeBuildInputs = [
        goPackage
        package
      ];
      extraEnv = {
        LINT_GO_MODULES = if goModules != null then "${goModules}" else "";
        LINT_GO_CONFIG = if configFile != null then configFile else "";
      };
    };

  mkSwiftlintCheck =
    {
      pkgs,
      name ? checkSpecs.swiftlint.checkName,
      root ? null,
      src ? null,
      excludes ? [ ],
      failOnWarning ? false,
      extraArgs ? [ ],
      package ? pkgs.swiftlint,
      disableSourcekit ? true,
      configFile ? null,
    }:
    mkLintCheck {
      inherit
        pkgs
        name
        root
        src
        excludes
        failOnWarning
        extraArgs
        ;
      slug = "swiftlint";
      nativeBuildInputs = [ package ];
      extraEnv = {
        LINT_SWIFTLINT_DISABLE_SOURCEKIT = if disableSourcekit then "1" else "0";
        LINT_SWIFTLINT_CONFIG = if configFile != null then configFile else "";
      };
    };

  checkBuilders = {
    deadnix =
      pkgs: cfg:
      mkDeadnixCheck {
        inherit pkgs;
        name = cfg.checkName;
        inherit (cfg)
          root
          src
          excludes
          failOnWarning
          extraArgs
          package
          ;
      };

    cargoMachete =
      pkgs: cfg:
      mkCargoMacheteCheck {
        inherit pkgs;
        name = cfg.checkName;
        inherit (cfg)
          root
          src
          excludes
          failOnWarning
          extraArgs
          package
          ;
      };

    cljKondo =
      pkgs: cfg:
      mkCljKondoCheck {
        inherit pkgs;
        name = cfg.checkName;
        inherit (cfg)
          root
          src
          excludes
          failOnWarning
          extraArgs
          paths
          package
          ;
      };

    oxlint =
      pkgs: cfg:
      mkOxlintCheck {
        inherit pkgs;
        name = cfg.checkName;
        inherit (cfg)
          root
          src
          excludes
          failOnWarning
          extraArgs
          package
          ;
      };

    pyright =
      pkgs: cfg:
      mkPyrightCheck {
        inherit pkgs;
        name = cfg.checkName;
        inherit (cfg)
          root
          src
          excludes
          failOnWarning
          extraArgs
          paths
          package
          pythonPackage
          ;
      };

    goLint =
      pkgs: cfg:
      mkGoLintCheck {
        inherit pkgs;
        name = cfg.checkName;
        inherit (cfg)
          root
          src
          excludes
          failOnWarning
          extraArgs
          goPackage
          package
          goModules
          configFile
          ;
      };

    swiftlint =
      pkgs: cfg:
      mkSwiftlintCheck {
        inherit pkgs;
        name = cfg.checkName;
        inherit (cfg)
          root
          src
          excludes
          failOnWarning
          extraArgs
          package
          disableSourcekit
          configFile
          ;
      };
  };
in
{
  inherit
    checkBuilders
    checkSpecs
    isCheckSupportedOnPlatform
    isLiteralRelPath
    mkCargoMacheteCheck
    mkCljKondoCheck
    mkDeadnixCheck
    mkGoLintCheck
    mkLintCheck
    mkOxlintCheck
    mkPyrightCheck
    mkSwiftlintCheck
    resolveSource
    supportedChecks
    ;
}
