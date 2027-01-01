{
  lib,
  pkgs,
}:
let
  moduleLib = import ../lib { inherit lib; };
  coreAttrs = map (e: e.attr) moduleLib.presets.core;
  goAttrs = map (e: e.attr) moduleLib.presets.go;
  rustAttrs = map (e: e.attr) moduleLib.presets.rust;
  rustCmds = moduleLib.selectCommands {
    inherit pkgs;
    languages = [ "rust" ];
  };
  cmdNames = map (c: lib.getName c.package) rustCmds;
  goCmds = moduleLib.selectCommands {
    inherit pkgs;
    languages = [ "go" ];
    includeCore = false;
  };
  goCmdNames = map (c: lib.getName c.package) goCmds;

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

  hygiene = moduleLib.flakeLockHygiene;
  lockFixturesRoot = ./fixtures/flake-lock-hygiene;
  readLockFixture = name: builtins.fromJSON (builtins.readFile (lockFixturesRoot + "/${name}.json"));

  cleanLockData = readLockFixture "clean";
  leakedDevLockData = readLockFixture "leaked-dev-inputs";
  duplicateInfraLockData = readLockFixture "duplicate-infra";
  forbiddenAggregatorLockData = readLockFixture "forbidden-aggregator";
  excessiveFlakeFalseLockData = readLockFixture "excessive-flake-false";

  fiveFlakeFalseLockData = {
    root = "root";
    nodes = {
      root.inputs = { };
      src-1.flake = false;
      src-2.flake = false;
      src-3.flake = false;
      src-4.flake = false;
      src-5.flake = false;
    };
  };

  leakedDevResult = hygiene.checkLockData { lockData = leakedDevLockData; };
  leakedDevPartialOptOut = hygiene.checkLockData {
    lockData = leakedDevLockData;
    allowedDevInputs = [
      "devshell"
      "treefmt-nix"
      "pre-commit-hooks"
    ];
  };
  duplicateInfraResult = hygiene.checkLockData { lockData = duplicateInfraLockData; };
  forbiddenAggregatorResult = hygiene.checkLockData { lockData = forbiddenAggregatorLockData; };
  excessiveFlakeFalseResult = hygiene.checkLockData { lockData = excessiveFlakeFalseLockData; };
  missingLockResult = hygiene.checkLockFile { lockFile = lockFixturesRoot + "/missing.json"; };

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

  lh = moduleLib.lefthook;
  defaultLefthookConfig = lh.buildConfig { };
  multiPresetLefthookConfig = lh.buildConfig {
    prePush = {
      rust.enable = true;
      plans.enable = true;
      nix.enable = true;
    };
  };
  clojureSwiftLefthookConfig = lh.buildConfig {
    prePush = {
      clojure.enable = true;
      swift.enable = true;
    };
  };
  goPythonTsLefthookConfig = lh.buildConfig {
    prePush = {
      go.enable = true;
      python.enable = true;
      typescript.enable = true;
    };
  };
  overriddenLefthookConfig = lh.buildConfig {
    globMatcher = "gobwas";
    noAutoInstall = false;
    preCommit = {
      parallel = true;
      treefmt = {
        run = "nix fmt -- --fail-on-change {staged_files}";
        glob = [ "**/*.nix" ];
        failText = "Run nix fmt to fix formatting.";
      };
      extraJobs = [
        {
          name = "custom-pre-commit";
          run = "echo pre-commit";
          stage_fixed = false;
        }
      ];
    };
    prePush = {
      rust = {
        enable = true;
        run = "cargo test";
        glob = null;
        exclude = [ "target/**" ];
        failText = "Cargo tests failed.";
        extraAttrs = {
          tags = "rust";
        };
      };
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
      pre-push.parallel = false;
      commit-msg.jobs = [
        {
          name = "check-msg";
          run = "git-marshal check-commit-msg {1}";
        }
      ];
    };
  };
  disabledHooksLefthookConfig = lh.buildConfig {
    preCommit.enable = false;
    prePush = {
      enable = false;
      rust.enable = true;
    };
    extraConfig.no_auto_install = null;
  };

  lc = moduleLib.lintChecks;
  rp = moduleLib.repoPresets;
  presetFixturesRoot = ./fixtures/presets;
  stubPkg = pkgs.hello;

  skillPackNoPlansPlan = rp.planPreset {
    archetype = "skillPack";
    name = "demo-skills";
    root = presetFixturesRoot + "/skill-pack-no-plans";
    plansPackage = stubPkg;
  };
  skillPackWithPlansPlan = rp.planPreset {
    archetype = "skillPack";
    name = "demo-skills";
    root = presetFixturesRoot + "/skill-pack-with-plans";
    plansPackage = stubPkg;
  };
  skillPackPlansNoPkgPlan = rp.planPreset {
    archetype = "skillPack";
    name = "demo-skills";
    root = presetFixturesRoot + "/skill-pack-with-plans";
    plansPackage = null;
  };
  rustPresetPlan = rp.planPreset {
    archetype = "rust";
    name = "demo-rust";
    root = presetFixturesRoot + "/rust-repo";
    plansPackage = stubPkg;
  };
  clojurePresetPlan = rp.planPreset {
    archetype = "clojure";
    name = "demo-clj";
    root = presetFixturesRoot + "/clojure-repo";
    plansPackage = stubPkg;
  };
  nixLibPresetPlan = rp.planPreset {
    archetype = "nixLib";
    name = "demo-lib";
    root = presetFixturesRoot + "/nix-lib";
    plansPackage = stubPkg;
  };
  typescriptPresetPlan = rp.planPreset {
    archetype = "typescript";
    name = "demo-ts";
    root = presetFixturesRoot + "/typescript-repo";
    plansPackage = stubPkg;
  };
  goPresetPlan = rp.planPreset {
    archetype = "go";
    name = "demo-go";
    root = presetFixturesRoot + "/go-repo";
    plansPackage = stubPkg;
  };
  swiftPresetPlan = rp.planPreset {
    archetype = "swift";
    name = "demo-swift";
    root = presetFixturesRoot + "/swift-repo";
    plansPackage = stubPkg;
  };
  pythonPresetPlan = rp.planPreset {
    archetype = "python";
    name = "demo-py";
    root = presetFixturesRoot + "/python-repo";
    plansPackage = stubPkg;
  };

  shellBuiltins = [
    "cd"
    "eval"
    "exec"
    "read"
    "set"
    "test"
    "time"
  ];
  commandsSortedAndSafe =
    cmds:
    let
      keys = map (c: "${c.category}:${c.name}") cmds;
      sorted = lib.sort lib.lessThan keys;
      names = map (c: c.name) cmds;
    in
    keys == sorted && builtins.all (n: !(builtins.elem n shellBuiltins)) names;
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
      "go"
      "python"
      "rust"
      "swift"
      "typescript"
    ];
  };

  testGoContainsExpectedAnalyzers = {
    expr = {
      attrs = lib.sort lib.lessThan goAttrs;
      resolvedNames = lib.sort lib.lessThan goCmdNames;
    };
    expected = {
      attrs = [
        "golangci-lint"
        "govulncheck"
      ];
      resolvedNames = [
        "golangci-lint"
        "govulncheck"
      ];
    };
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

  testFlakeLockHygieneCleanLockPasses = {
    expr = hygiene.checkLockData { lockData = cleanLockData; };
    expected = {
      ok = true;
      findings = [ ];
    };
  };

  testFlakeLockHygieneCleanLockFilePasses = {
    expr = hygiene.checkLockFile { lockFile = lockFixturesRoot + "/clean.json"; };
    expected = {
      ok = true;
      findings = [ ];
    };
  };

  testFlakeLockHygieneMissingLockFileRejected = {
    expr = {
      inherit (missingLockResult) ok;
      codes = map (f: f.code) missingLockResult.findings;
    };
    expected = {
      ok = false;
      codes = [ "missing-lock-file" ];
    };
  };

  testFlakeLockHygieneLeakedDevInputsRejected = {
    expr = {
      inherit (leakedDevResult) ok;
      codes = lib.unique (map (f: f.code) leakedDevResult.findings);
      nodes = map (f: f.node) leakedDevResult.findings;
    };
    expected = {
      ok = false;
      codes = [ "leaked-dev-input" ];
      nodes = [
        "devshell"
        "git-hooks"
        "nix-dev-bundle"
        "nix-perf"
        "nix-unit"
        "pre-commit-hooks"
        "treefmt-nix"
      ];
    };
  };

  testFlakeLockHygieneAllowedDevInputsPartialOptOut = {
    expr = {
      inherit (leakedDevPartialOptOut) ok;
      nodes = map (f: f.node) leakedDevPartialOptOut.findings;
    };
    expected = {
      ok = false;
      nodes = [
        "git-hooks"
        "nix-dev-bundle"
        "nix-perf"
        "nix-unit"
      ];
    };
  };

  testFlakeLockHygieneAllowedDevInputsFullOptOut = {
    expr = hygiene.checkLockData {
      lockData = leakedDevLockData;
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
    expected = {
      ok = true;
      findings = [ ];
    };
  };

  testFlakeLockHygieneDuplicateInfraRejected = {
    expr = {
      inherit (duplicateInfraResult) ok;
      codes = lib.unique (map (f: f.code) duplicateInfraResult.findings);
      nodes = map (f: f.node) duplicateInfraResult.findings;
      mentionsBothFlakeParts = lib.hasInfix "`flake-parts_2`" (builtins.elemAt duplicateInfraResult.findings 0)
      .message;
      mentionsBothSystems = lib.hasInfix "`systems_2`" (builtins.elemAt duplicateInfraResult.findings 1)
      .message;
    };
    expected = {
      ok = false;
      codes = [ "duplicate-infra-input" ];
      nodes = [
        "flake-parts"
        "systems"
      ];
      mentionsBothFlakeParts = true;
      mentionsBothSystems = true;
    };
  };

  testFlakeLockHygieneAllowedDuplicateReposOptOut = {
    expr = {
      byCanonicalNames = hygiene.checkLockData {
        lockData = duplicateInfraLockData;
        allowedDuplicateRepos = [
          "flake-parts"
          "systems"
        ];
      };
      byRepoName = hygiene.checkLockData {
        lockData = duplicateInfraLockData;
        allowedDuplicateRepos = [
          "flake-parts"
          "default"
        ];
      };
    };
    expected = {
      byCanonicalNames = {
        ok = true;
        findings = [ ];
      };
      byRepoName = {
        ok = true;
        findings = [ ];
      };
    };
  };

  testFlakeLockHygieneForbiddenAggregatorRejected = {
    expr = {
      inherit (forbiddenAggregatorResult) ok;
      codes = lib.unique (map (f: f.code) forbiddenAggregatorResult.findings);
      nodes = map (f: f.node) forbiddenAggregatorResult.findings;
    };
    expected = {
      ok = false;
      codes = [ "forbidden-aggregator" ];
      nodes = [
        "agent-skills-nixpkgs"
        "nur"
      ];
    };
  };

  testFlakeLockHygieneForbidAggregatorsDisabled = {
    expr = hygiene.checkLockData {
      lockData = forbiddenAggregatorLockData;
      forbidAggregators = false;
    };
    expected = {
      ok = true;
      findings = [ ];
    };
  };

  testFlakeLockHygieneCustomForbiddenAggregators = {
    expr =
      let
        res = hygiene.checkLockData {
          lockData = forbiddenAggregatorLockData;
          forbiddenAggregators = [ "agent-skills-nixpkgs" ];
        };
      in
      {
        inherit (res) ok;
        nodes = map (f: f.node) res.findings;
      };
    expected = {
      ok = false;
      nodes = [ "agent-skills-nixpkgs" ];
    };
  };

  testFlakeLockHygieneFlakeFalseAtLimitPasses = {
    expr = hygiene.checkLockData { lockData = fiveFlakeFalseLockData; };
    expected = {
      ok = true;
      findings = [ ];
    };
  };

  testFlakeLockHygieneExcessiveFlakeFalseRejected = {
    expr = {
      inherit (excessiveFlakeFalseResult) ok;
      codes = map (f: f.code) excessiveFlakeFalseResult.findings;
      mentionsNpins = lib.hasInfix "`npins`" (builtins.head excessiveFlakeFalseResult.findings).message;
    };
    expected = {
      ok = false;
      codes = [ "excessive-flake-false-sources" ];
      mentionsNpins = true;
    };
  };

  testFlakeLockHygieneMaxFlakeFalseThresholdControls = {
    expr = {
      raisedLimit = hygiene.checkLockData {
        lockData = excessiveFlakeFalseLockData;
        maxFlakeFalseSources = 6;
      };
      disabledLimit = hygiene.checkLockData {
        lockData = excessiveFlakeFalseLockData;
        maxFlakeFalseSources = null;
      };
    };
    expected = {
      raisedLimit = {
        ok = true;
        findings = [ ];
      };
      disabledLimit = {
        ok = true;
        findings = [ ];
      };
    };
  };

  testFlakeLockHygieneFormatFindings = {
    expr = {
      empty = hygiene.formatFindings { findings = [ ]; };
      formatted = hygiene.formatFindings {
        findings = [
          {
            code = "leaked-dev-input";
            node = "devshell";
            message = "Leaked dev input.";
          }
        ];
      };
    };
    expected = {
      empty = "";
      formatted = "Error: flake.lock hygiene check failed:\n- [leaked-dev-input] (devshell) Leaked dev input.";
    };
  };

  testLefthookSupportedCatalogs = {
    expr = {
      globMatchers = lh.supportedGlobMatchers;
      presets = lh.supportedPrePushPresets;
    };
    expected = {
      globMatchers = [
        "doublestar"
        "gobwas"
      ];
      presets = [
        "clojure"
        "go"
        "nix"
        "plans"
        "python"
        "rust"
        "swift"
        "typescript"
      ];
    };
  };

  testLefthookDefaultBuildConfig = {
    expr = defaultLefthookConfig;
    expected = {
      glob_matcher = "doublestar";
      no_auto_install = true;
      pre-commit = {
        jobs = [
          {
            name = "treefmt";
            run = "treefmt --fail-on-change {staged_files}";
            stage_fixed = false;
          }
        ];
      };
    };
  };

  testLefthookPrePushPresetCombinations = {
    expr = {
      multiNames = map (j: j.name) multiPresetLefthookConfig.pre-push.jobs;
      multiParallel = multiPresetLefthookConfig.pre-push.parallel;
      multiRustGlob = (builtins.elemAt multiPresetLefthookConfig.pre-push.jobs 2).glob;
      cljSwiftNames = map (j: j.name) clojureSwiftLefthookConfig.pre-push.jobs;
      cljRun = (builtins.elemAt clojureSwiftLefthookConfig.pre-push.jobs 0).run;
      swiftGlob = (builtins.elemAt clojureSwiftLefthookConfig.pre-push.jobs 1).glob;
      goPythonTsNames = map (j: j.name) goPythonTsLefthookConfig.pre-push.jobs;
      goRun = (builtins.elemAt goPythonTsLefthookConfig.pre-push.jobs 0).run;
      pythonRun = (builtins.elemAt goPythonTsLefthookConfig.pre-push.jobs 1).run;
      tsRun = (builtins.elemAt goPythonTsLefthookConfig.pre-push.jobs 2).run;
    };
    expected = {
      multiNames = [
        "nix"
        "plans"
        "rust"
      ];
      multiParallel = true;
      multiRustGlob = [
        "**/*.rs"
        "**/Cargo.toml"
        "**/Cargo.lock"
      ];
      cljSwiftNames = [
        "clojure"
        "swift"
      ];
      cljRun = "clj-kondo --lint {push_files}";
      swiftGlob = [
        "**/*.swift"
        "**/Package.swift"
        "**/Package.resolved"
      ];
      goPythonTsNames = [
        "go"
        "python"
        "typescript"
      ];
      goRun = "go vet ./... && go test ./...";
      pythonRun = "ruff check .";
      tsRun = "oxlint";
    };
  };

  testLefthookOverridesExtraJobsAndExtraConfigMerge = {
    expr = overriddenLefthookConfig;
    expected = {
      glob_matcher = "gobwas";
      output = [
        "summary"
        "failure"
      ];
      commit-msg = {
        jobs = [
          {
            name = "check-msg";
            run = "git-marshal check-commit-msg {1}";
          }
        ];
      };
      pre-commit = {
        parallel = true;
        jobs = [
          {
            name = "treefmt";
            run = "nix fmt -- --fail-on-change {staged_files}";
            glob = [ "**/*.nix" ];
            stage_fixed = false;
            fail_text = "Run nix fmt to fix formatting.";
          }
          {
            name = "custom-pre-commit";
            run = "echo pre-commit";
            stage_fixed = false;
          }
        ];
      };
      pre-push = {
        parallel = false;
        jobs = [
          {
            name = "rust";
            run = "cargo test";
            exclude = [ "target/**" ];
            fail_text = "Cargo tests failed.";
            tags = "rust";
          }
          {
            name = "docs";
            glob = [ "docs/**/*.md" ];
            run = "rumdl check docs";
          }
        ];
      };
    };
  };

  testLefthookDisabledHooksAndNullUnset = {
    expr = disabledHooksLefthookConfig;
    expected = {
      glob_matcher = "doublestar";
    };
  };

  testLintChecksCatalogAndPlatformGating = {
    expr = {
      supported = lc.supportedChecks;
      allPackagesExist = builtins.all (
        slug: builtins.hasAttr lc.checkSpecs.${slug}.defaultPackageAttr pkgs
      ) lc.supportedChecks;
      swiftlintDarwin = lc.isCheckSupportedOnPlatform {
        slug = "swiftlint";
        isDarwin = true;
      };
      swiftlintLinux = lc.isCheckSupportedOnPlatform {
        slug = "swiftlint";
        isDarwin = false;
      };
      deadnixLinux = lc.isCheckSupportedOnPlatform {
        slug = "deadnix";
        isDarwin = false;
      };
      pyrightOptIn = lc.checkSpecs.pyright.optInOnly;
      literalPath = lc.isLiteralRelPath "ignored/unused.nix";
      globPath = lc.isLiteralRelPath "ignored/*.nix";
      parentEscape = lc.isLiteralRelPath "../outside";
      absPath = lc.isLiteralRelPath "/etc/passwd";
      splitRuntimeExcludes =
        (lc.resolveSource {
          root = presetFixturesRoot + "/nix-lib";
          excludes = [
            "lib/default.nix"
            "**/*.generated.nix"
          ];
          checkName = "deadnix";
        }).runtimeExcludes;
      srcPreservesAllExcludes =
        (lc.resolveSource {
          src = presetFixturesRoot + "/nix-lib";
          excludes = [
            "lib/default.nix"
            "**/*.generated.nix"
          ];
          checkName = "deadnix";
        }).runtimeExcludes;
    };
    expected = {
      supported = [
        "cargoMachete"
        "cljKondo"
        "deadnix"
        "goLint"
        "oxlint"
        "pyright"
        "swiftlint"
      ];
      allPackagesExist = true;
      swiftlintDarwin = true;
      swiftlintLinux = false;
      deadnixLinux = true;
      pyrightOptIn = true;
      literalPath = true;
      globPath = false;
      parentEscape = false;
      absPath = false;
      splitRuntimeExcludes = [ "**/*.generated.nix" ];
      srcPreservesAllExcludes = [
        "lib/default.nix"
        "**/*.generated.nix"
      ];
    };
  };

  testRepoPresetsSupportedArchetypes = {
    expr = rp.supportedArchetypes;
    expected = [
      "clojure"
      "go"
      "nixLib"
      "python"
      "rust"
      "skillPack"
      "swift"
      "typescript"
    ];
  };

  testRepoPresetsTier1LintChecksAndLeanDefaultShell = {
    expr =
      let
        heavyAnalyzers = [
          "cargo-audit"
          "cargo-bloat"
          "cargo-deny"
          "cargo-duplicates"
          "cargo-machete"
          "cargo-modules"
          "deadnix"
          "golangci-lint"
          "govulncheck"
          "pmd"
          "pyright"
          "swiftlint"
        ];
        defaultToolsClean = builtins.all (
          slug:
          let
            spec = rp.archetypes.${slug};
            tools = spec.devShell.extraToolAttrs ++ spec.devShell.darwinToolAttrs;
          in
          builtins.all (heavy: !(builtins.elem heavy tools)) heavyAnalyzers
        ) rp.supportedArchetypes;
      in
      {
        inherit defaultToolsClean;
        allHaveDeadnix = builtins.all (
          slug: builtins.elem "deadnix" rp.archetypes.${slug}.lintChecks
        ) rp.supportedArchetypes;
        lintByArchetype = lib.genAttrs rp.supportedArchetypes (
          slug: lib.sort lib.lessThan rp.archetypes.${slug}.lintChecks
        );
      };
    expected = {
      defaultToolsClean = true;
      allHaveDeadnix = true;
      lintByArchetype = {
        clojure = [
          "cljKondo"
          "deadnix"
        ];
        go = [
          "deadnix"
          "goLint"
        ];
        nixLib = [ "deadnix" ];
        python = [ "deadnix" ];
        rust = [
          "cargoMachete"
          "deadnix"
        ];
        skillPack = [ "deadnix" ];
        swift = [
          "deadnix"
          "swiftlint"
        ];
        typescript = [
          "deadnix"
          "oxlint"
        ];
      };
    };
  };

  testRepoPresetsResolveActiveArchetype = {
    expr = {
      none = rp.resolveActiveArchetype [ ];
      single = rp.resolveActiveArchetype [ "rust" ];
      multipleOk =
        (rp.resolveActiveArchetype [
          "rust"
          "clojure"
        ]).ok;
      multipleMentionsBoth =
        let
          res = rp.resolveActiveArchetype [
            "rust"
            "clojure"
          ];
        in
        lib.hasInfix "rust" res.error && lib.hasInfix "clojure" res.error;
      unknownOk = (rp.resolveActiveArchetype [ "unknown" ]).ok;
    };
    expected = {
      none = {
        ok = true;
        active = null;
        error = "";
      };
      single = {
        ok = true;
        active = "rust";
        error = "";
      };
      multipleOk = false;
      multipleMentionsBoth = true;
      unknownOk = false;
    };
  };

  testRepoPresetsAllToolAttrsExistInNixpkgs = {
    expr = builtins.all (
      slug:
      let
        spec = rp.archetypes.${slug};
        allAttrs =
          spec.devShell.extraToolAttrs
          ++ spec.devShell.darwinToolAttrs
          ++ spec.analysisShell.extraToolAttrs
          ++ spec.analysisShell.darwinToolAttrs;
      in
      builtins.all (attr: builtins.hasAttr attr pkgs) allAttrs
    ) rp.supportedArchetypes;
    expected = true;
  };

  testRepoPresetsCommandsSortedAndSafe = {
    expr = builtins.all (
      slug: commandsSortedAndSafe rp.archetypes.${slug}.devShell.commands
    ) rp.supportedArchetypes;
    expected = true;
  };

  testRepoPresetsPlanDetectionAndDefaults = {
    expr = {
      skillNoPlans = {
        inherit (skillPackNoPlansPlan)
          plansDirExists
          enablePlansCheck
          resolvedPlansPreferencesFile
          lefthookPrePush
          devShellName
          analysisShellName
          ;
      };
      skillWithPlans = {
        inherit (skillPackWithPlansPlan)
          plansDirExists
          enablePlansCheck
          resolvedPlansPreferencesFile
          lefthookPrePush
          ;
      };
      skillPlansNoPkg = {
        inherit (skillPackPlansNoPkgPlan)
          plansDirExists
          enablePlansCheck
          resolvedPlansPreferencesFile
          ;
      };
      rustPlan = {
        inherit (rustPresetPlan)
          enablePlansCheck
          lefthookPrePush
          devShellName
          analysisShellName
          ;
      };
      clojurePlan = {
        inherit (clojurePresetPlan) enablePlansCheck lefthookPrePush;
      };
      nixLibPlan = {
        inherit (nixLibPresetPlan) enablePlansCheck lefthookPrePush lintChecks;
      };
      typescriptPlan = {
        inherit (typescriptPresetPlan)
          enablePlansCheck
          lefthookPrePush
          lintChecks
          devShellName
          analysisShellName
          ;
      };
      goPlan = {
        inherit (goPresetPlan)
          enablePlansCheck
          lefthookPrePush
          lintChecks
          devShellName
          analysisShellName
          ;
      };
      swiftPlan = {
        inherit (swiftPresetPlan)
          enablePlansCheck
          lefthookPrePush
          lintChecks
          devShellName
          analysisShellName
          ;
      };
      pythonPlan = {
        inherit (pythonPresetPlan)
          enablePlansCheck
          lefthookPrePush
          lintChecks
          devShellName
          analysisShellName
          ;
      };
    };
    expected = {
      skillNoPlans = {
        plansDirExists = false;
        enablePlansCheck = false;
        resolvedPlansPreferencesFile = null;
        lefthookPrePush = [ "nix" ];
        devShellName = "demo-skills-dev";
        analysisShellName = "demo-skills-analysis";
      };
      skillWithPlans = {
        plansDirExists = true;
        enablePlansCheck = true;
        resolvedPlansPreferencesFile = rp.defaultPlansPreferencesFile;
        lefthookPrePush = [
          "nix"
          "plans"
        ];
      };
      skillPlansNoPkg = {
        plansDirExists = true;
        enablePlansCheck = false;
        resolvedPlansPreferencesFile = null;
      };
      rustPlan = {
        enablePlansCheck = true;
        lefthookPrePush = [
          "nix"
          "plans"
          "rust"
        ];
        devShellName = "demo-rust-dev";
        analysisShellName = "demo-rust-analysis";
      };
      clojurePlan = {
        enablePlansCheck = false;
        lefthookPrePush = [
          "clojure"
          "nix"
        ];
      };
      nixLibPlan = {
        enablePlansCheck = false;
        lefthookPrePush = [ "nix" ];
        lintChecks = [ "deadnix" ];
      };
      typescriptPlan = {
        enablePlansCheck = false;
        lefthookPrePush = [
          "nix"
          "typescript"
        ];
        lintChecks = [
          "deadnix"
          "oxlint"
        ];
        devShellName = "demo-ts-dev";
        analysisShellName = "demo-ts-analysis";
      };
      goPlan = {
        enablePlansCheck = false;
        lefthookPrePush = [
          "go"
          "nix"
        ];
        lintChecks = [
          "deadnix"
          "goLint"
        ];
        devShellName = "demo-go-dev";
        analysisShellName = "demo-go-analysis";
      };
      swiftPlan = {
        enablePlansCheck = false;
        lefthookPrePush = [
          "nix"
          "swift"
        ];
        lintChecks = [
          "deadnix"
          "swiftlint"
        ];
        devShellName = "demo-swift-dev";
        analysisShellName = "demo-swift-analysis";
      };
      pythonPlan = {
        enablePlansCheck = false;
        lefthookPrePush = [
          "nix"
          "python"
        ];
        lintChecks = [ "deadnix" ];
        devShellName = "demo-py-dev";
        analysisShellName = "demo-py-analysis";
      };
    };
  };
}
