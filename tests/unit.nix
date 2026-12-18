{
  lib,
  pkgs,
}:
let
  moduleLib = import ../lib { inherit lib; };
  coreAttrs = map (e: e.attr) moduleLib.presets.core;
  rustAttrs = map (e: e.attr) moduleLib.presets.rust;
  rustCmds = moduleLib.selectCommands {
    inherit pkgs;
    languages = [ "rust" ];
  };
  cmdNames = map (c: lib.getName c.package) rustCmds;

  shadowing = moduleLib.devFlakeInputShadowing;
  fixturesRoot = ./fixtures/dev-flake-input-shadowing;
  compliantShadowing = shadowing.checkDevFlakeInputShadowing (
    fixturesRoot + "/compliant/dev/flake.nix"
  );
  missingShadowing = shadowing.checkDevFlakeInputShadowing (fixturesRoot + "/missing/dev/flake.nix");
  bareNixpkgsShadowing = shadowing.checkDevFlakeInputShadowing (
    fixturesRoot + "/bare-nixpkgs/dev/flake.nix"
  );
  bareFlakePartsShadowing = shadowing.checkDevFlakeInputShadowing (
    fixturesRoot + "/bare-flake-parts/dev/flake.nix"
  );
  bareSystemsShadowing = shadowing.checkDevFlakeInputShadowing (
    fixturesRoot + "/bare-systems/dev/flake.nix"
  );
  bareAllShadowing = shadowing.checkDevFlakeInputShadowing (fixturesRoot + "/bare-all/dev/flake.nix");

  fakePackageInputs = {
    # Only `default`: promoted to the input's name.
    single.packages.sys.default = "single-default";
    # Named packages: `default` is dropped, not promoted.
    named.packages.sys = {
      default = "named-default";
      tool = "named-tool";
      shared = "from-named";
    };
    # Sorted after `named`, so its `shared` wins.
    zlast.packages.sys.shared = "from-zlast";
    # Legacy packages support.
    legacy.legacyPackages.sys = {
      default = "legacy-default";
      extra = "legacy-extra";
    };
    # No such field, or not this system: contributes nothing.
    nofield.homeModules.default = "module";
    othersystem.packages.other.default = "other-default";
    # An empty set for this system: contributes nothing, promotes nothing.
    empty.packages.sys = { };
  };

  fakeFullFlakeInputs = fakePackageInputs // {
    self.packages.sys.ignored-self = "from-self";
    nixpkgs.legacyPackages.sys.ignored-nixpkgs = "from-nixpkgs";
    flake-parts.packages.sys.ignored-fp = "from-flake-parts";
    systems.packages.sys.ignored-sys = "from-systems";
    vendored-src.outPath = "/nix/store/fake-vendored-src";
  };

  infrastructureInputs = [
    "self"
    "nixpkgs"
    "flake-parts"
    "systems"
    "vendored-src"
  ];

  # Pre-filtered inputs with explicit metaKeys.
  aggregatedPreFiltered = moduleLib.aggregatedFor {
    inputs = fakePackageInputs;
    metaKeys = [ "default" ];
  };

  # Full flake inputs filtered by infrastructureInputs with default metaKeys.
  aggregatedWithInfra = moduleLib.aggregatedFor {
    inputs = fakeFullFlakeInputs;
    inherit infrastructureInputs;
  };
in
{
  testSupportedLanguagesExcludesCore = {
    expr = builtins.elem "core" moduleLib.supportedLanguages;
    expected = false;
  };

  testSupportedLanguagesSet = {
    expr = lib.sort lib.lessThan moduleLib.supportedLanguages;
    expected = [
      "clojure"
      "python"
      "rust"
      "swift"
      "typescript"
    ];
  };

  testCoreContainsExpectedAnalyzers = {
    expr = builtins.all (a: builtins.elem a coreAttrs) [
      "ast-grep"
      "deadnix"
      "nix-tree"
      "nixf-diagnose"
      "pmd"
      "tokei"
    ];
    expected = true;
  };

  testRustContainsExpectedAnalyzers = {
    expr = builtins.all (a: builtins.elem a rustAttrs) [
      "cargo-audit"
      "cargo-bloat"
      "cargo-deny"
      "cargo-duplicates"
      "cargo-machete"
      "cargo-modules"
    ];
    expected = true;
  };

  testSelectCommandsResolvesPackages = {
    expr = builtins.all (a: builtins.elem a cmdNames) [
      "ast-grep"
      "cargo-machete"
      "cargo-modules"
      "tokei"
    ];
    expected = true;
  };

  testAllPresetAttrsExistInNixpkgs = {
    expr = builtins.all (
      lang: builtins.all (entry: builtins.hasAttr entry.attr pkgs) moduleLib.presets.${lang}
    ) (builtins.attrNames moduleLib.presets);
    expected = true;
  };

  testAstGrepRulesPathExists = {
    expr = builtins.pathExists (moduleLib.astGrepRules + "/sgconfig.yml");
    expected = true;
  };

  testDevFlakeShadowingCompliantPasses = {
    expr = {
      inherit (compliantShadowing)
        ok
        present
        shadowed
        diagnostics
        message
        ;
    };
    expected = {
      ok = true;
      present = true;
      shadowed = [ ];
      diagnostics = [ ];
      message = "";
    };
  };

  testDevFlakeShadowingMissingPasses = {
    expr = {
      inherit (missingShadowing) ok present shadowed;
    };
    expected = {
      ok = true;
      present = false;
      shadowed = [ ];
    };
  };

  testDevFlakeShadowingBareNixpkgsRejected = {
    expr =
      !bareNixpkgsShadowing.ok
      && bareNixpkgsShadowing.shadowed == [ "nixpkgs" ]
      && lib.hasInfix "`nixpkgs`" bareNixpkgsShadowing.message
      && lib.hasInfix "`dev-nixpkgs`" bareNixpkgsShadowing.message;
    expected = true;
  };

  testDevFlakeShadowingBareFlakePartsRejected = {
    expr =
      !bareFlakePartsShadowing.ok
      && bareFlakePartsShadowing.shadowed == [ "flake-parts" ]
      && lib.hasInfix "`flake-parts`" bareFlakePartsShadowing.message
      && lib.hasInfix "`dev-flake-parts`" bareFlakePartsShadowing.message;
    expected = true;
  };

  testDevFlakeShadowingBareSystemsRejected = {
    expr =
      !bareSystemsShadowing.ok
      && bareSystemsShadowing.shadowed == [ "systems" ]
      && lib.hasInfix "`systems`" bareSystemsShadowing.message
      && lib.hasInfix "`dev-systems`" bareSystemsShadowing.message;
    expected = true;
  };

  testDevFlakeShadowingBareAllRejected = {
    expr =
      !bareAllShadowing.ok
      &&
        bareAllShadowing.shadowed == [
          "flake-parts"
          "nixpkgs"
          "systems"
        ]
      && lib.hasInfix "`flake-parts`" bareAllShadowing.message
      && lib.hasInfix "`dev-flake-parts`" bareAllShadowing.message
      && lib.hasInfix "`nixpkgs`" bareAllShadowing.message
      && lib.hasInfix "`dev-nixpkgs`" bareAllShadowing.message
      && lib.hasInfix "`systems`" bareAllShadowing.message
      && lib.hasInfix "`dev-systems`" bareAllShadowing.message;
    expected = true;
  };

  testAggregatedForPreFilteredPromotesDefaultAndMerges = {
    expr = aggregatedPreFiltered "packages" "sys";
    expected = {
      single = "single-default";
      tool = "named-tool";
      shared = "from-zlast";
    };
  };

  testAggregatedForWithInfrastructureInputsFiltersInfra = {
    expr = aggregatedWithInfra "packages" "sys";
    expected = {
      single = "single-default";
      tool = "named-tool";
      shared = "from-zlast";
    };
  };

  testAggregatedForLegacyPackages = {
    expr = aggregatedWithInfra "legacyPackages" "sys";
    expected = {
      extra = "legacy-extra";
    };
  };

  testAggregatedForCustomMetaKeys = {
    expr = moduleLib.aggregatedFor {
      inputs = {
        onlyMeta.packages.sys = {
          default = "only-meta-default";
          all = "only-meta-all";
        };
        withNamed.packages.sys = {
          default = "drop-default";
          all = "drop-all";
          cli = "keep-cli";
        };
      };
      metaKeys = [
        "default"
        "all"
      ];
    } "packages" "sys";
    expected = {
      onlyMeta = "only-meta-default";
      cli = "keep-cli";
    };
  };

  testAggregatedForMissingSystemReturnsEmpty = {
    expr = aggregatedPreFiltered "packages" "missing-system";
    expected = { };
  };

  testAggregatedForEmptyInputsReturnsEmpty = {
    expr = moduleLib.aggregatedFor { inputs = { }; } "packages" "sys";
    expected = { };
  };
}
