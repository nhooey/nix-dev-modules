{ moduleLib }:
{
  flake-parts-lib,
  ...
}:
{
  options.perSystem = flake-parts-lib.mkPerSystemOption (
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      lintChecksLib = moduleLib.lintChecks;
      topCfg = config.nixDevModules.lintChecks;
      isDarwin = pkgs.stdenv.hostPlatform.isDarwin;

      mkCommonCheckOptions = slug: spec: {
        enable = lib.mkEnableOption "offline Tier 1 ${spec.checkName} check (${spec.description})";

        checkName = lib.mkOption {
          type = lib.types.str;
          default = spec.checkName;
          description = "Attribute name created under perSystem checks for ${slug}.";
        };

        root = lib.mkOption {
          type = lib.types.nullOr lib.types.path;
          default = topCfg.root;
          defaultText = lib.literalExpression "config.nixDevModules.lintChecks.root";
          description = "Repository root path filtered via lib.fileset when `src` is null.";
        };

        src = lib.mkOption {
          type = lib.types.nullOr (
            lib.types.oneOf [
              lib.types.package
              lib.types.path
            ]
          );
          default = null;
          description = "Optional pre-filtered source tree overriding `root` for ${slug}.";
        };

        excludes = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Relative paths or glob patterns excluded from the ${spec.checkName} check.";
        };

        failOnWarning = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Treat warnings as check failures when supported by ${spec.checkName}.";
        };

        extraArgs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Additional CLI arguments appended to the ${spec.checkName} invocation.";
        };

        package = lib.mkOption {
          type = lib.types.package;
          default = pkgs.${spec.defaultPackageAttr};
          defaultText = lib.literalExpression "pkgs.${spec.defaultPackageAttr}";
          description = "Analyzer package used by checks.<system>.${spec.checkName}.";
        };
      };

      extraCheckOptions = {
        cljKondo = {
          paths = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ "." ];
            description = "Paths passed to `clj-kondo --lint`.";
          };
        };

        pyright = {
          pythonPackage = lib.mkOption {
            type = lib.types.package;
            default = pkgs.python3;
            defaultText = lib.literalExpression "pkgs.python3";
            description = "Python interpreter or environment (`pkgs.python3.withPackages ...`) passed via `--pythonpath` so third-party imports resolve offline.";
          };

          paths = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ "." ];
            description = "Paths passed to `pyright`.";
          };
        };

        goLint = {
          goPackage = lib.mkOption {
            type = lib.types.package;
            default = pkgs.go;
            defaultText = lib.literalExpression "pkgs.go";
            description = "Go toolchain package providing `go vet`.";
          };

          goModules = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.oneOf [
                lib.types.package
                lib.types.path
              ]
            );
            default = null;
            description = "Optional `buildGoModule.goModules` derivation (or vendor directory path) copied to `vendor/` so `go vet -mod=vendor` and `golangci-lint` run offline; leave null for stdlib-only Go repositories.";
          };

          configFile = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Optional relative path to a golangci-lint configuration file (auto-discovered when null).";
          };
        };

        swiftlint = {
          disableSourcekit = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Pass `--disable-sourcekit` so swiftlint runs offline inside Darwin Nix sandboxes without Xcode SourceKit.";
          };

          configFile = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Optional relative path to a `.swiftlint.yml` configuration file (auto-discovered when null).";
          };
        };
      };

      activeChecks = lib.concatMapAttrs (
        slug: _:
        let
          checkCfg = topCfg.${slug};
          platformAllowed = lintChecksLib.isCheckSupportedOnPlatform {
            inherit slug isDarwin;
          };
        in
        lib.optionalAttrs (checkCfg.enable && platformAllowed) {
          ${checkCfg.checkName} = lintChecksLib.checkBuilders.${slug} pkgs checkCfg;
        }
      ) lintChecksLib.checkSpecs;
    in
    {
      options.nixDevModules.lintChecks = {
        root = lib.mkOption {
          type = lib.types.nullOr lib.types.path;
          default = null;
          description = "Shared default repository root inherited by all enabled Tier 1 lintChecks unless overridden per check.";
        };
      }
      // lib.mapAttrs (
        slug: spec: mkCommonCheckOptions slug spec // (extraCheckOptions.${slug} or { })
      ) lintChecksLib.checkSpecs;

      config.checks = activeChecks;
    }
  );
}
