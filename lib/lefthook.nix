# Pure-Nix lefthook configuration catalog, builders, and offline drift-check
# helpers for flakeModules.lefthook.
{ lib }:
let
  supportedGlobMatchers = [
    "doublestar"
    "gobwas"
  ];

  defaultPreCommitTreefmt = {
    name = "treefmt";
    run = "treefmt --fail-on-change {staged_files}";
    stageFixed = false;
  };

  # Declarative pre-push preset catalog keyed by language or workflow slug.
  # Globs use doublestar syntax so patterns match both root and nested paths.
  prePushPresets = {
    clojure = {
      name = "clojure";
      glob = [
        "**/*.clj"
        "**/*.cljs"
        "**/*.cljc"
        "**/*.edn"
      ];
      run = "clj-kondo --lint {push_files}";
      description = "Lint pushed Clojure and EDN files with clj-kondo.";
    };

    go = {
      name = "go";
      glob = [
        "**/*.go"
        "**/go.mod"
        "**/go.sum"
      ];
      run = "go vet ./... && go test ./...";
      description = "Run go vet and Go tests when Go sources or module files change.";
    };

    nix = {
      name = "nix";
      glob = [
        "**/*.nix"
        "**/flake.lock"
      ];
      run = "nix flake check --no-build";
      description = "Evaluate flake outputs without building when Nix files or lockfiles change.";
    };

    plans = {
      name = "plans";
      glob = [ "plans/**" ];
      run = "plans check";
      description = "Validate declarative plan graphs when files under plans/ change.";
    };

    python = {
      name = "python";
      glob = [
        "**/*.py"
        "**/*.pyi"
        "**/pyproject.toml"
        "**/ruff.toml"
      ];
      run = "ruff check .";
      description = "Lint Python sources with ruff when Python files or project config change.";
    };

    rust = {
      name = "rust";
      glob = [
        "**/*.rs"
        "**/Cargo.toml"
        "**/Cargo.lock"
      ];
      run = "cargo clippy --workspace --all-targets -- -D warnings && cargo test --workspace";
      description = "Run Rust clippy and workspace tests when Rust or Cargo files change.";
    };

    swift = {
      name = "swift";
      glob = [
        "**/*.swift"
        "**/Package.swift"
        "**/Package.resolved"
      ];
      run = "swift test";
      description = "Run Swift Package Manager tests when Swift files or manifests change.";
    };

    typescript = {
      name = "typescript";
      glob = [
        "**/*.ts"
        "**/*.tsx"
        "**/*.mts"
        "**/*.cts"
        "**/*.js"
        "**/*.jsx"
        "**/*.mjs"
        "**/*.cjs"
        "**/package.json"
        "**/tsconfig.json"
        "**/.oxlintrc.json"
      ];
      run = "oxlint";
      description = "Lint TypeScript and JavaScript sources with oxlint when source or config files change.";
    };
  };

  supportedPrePushPresets = lib.sort lib.lessThan (builtins.attrNames prePushPresets);

  removeNulls =
    value:
    if builtins.isAttrs value then
      lib.mapAttrs (_: removeNulls) (lib.filterAttrs (_: v: v != null) value)
    else if builtins.isList value then
      map removeNulls value
    else
      value;

  mkJob =
    {
      name,
      run,
      glob ? null,
      exclude ? null,
      stageFixed ? null,
      failText ? null,
      extraAttrs ? { },
    }:
    removeNulls (
      {
        inherit name run;
      }
      // lib.optionalAttrs (glob != null) { inherit glob; }
      // lib.optionalAttrs (exclude != null) { inherit exclude; }
      // lib.optionalAttrs (stageFixed != null) { stage_fixed = stageFixed; }
      // lib.optionalAttrs (failText != null) { fail_text = failText; }
      // extraAttrs
    );

  selectPrePushJobs =
    prePush:
    let
      presetJobs = lib.concatMap (
        slug:
        let
          defaults = prePushPresets.${slug};
          override = prePush.${slug} or { };
        in
        lib.optionals (override.enable or false) [
          (mkJob {
            name = override.name or defaults.name;
            run = override.run or defaults.run;
            glob = if override ? glob then override.glob else defaults.glob;
            exclude = override.exclude or null;
            failText = override.failText or null;
            extraAttrs = override.extraAttrs or { };
          })
        ]
      ) supportedPrePushPresets;
    in
    presetJobs ++ (prePush.extraJobs or [ ]);

  buildConfig =
    {
      globMatcher ? "doublestar",
      noAutoInstall ? true,
      preCommit ? { },
      prePush ? { },
      extraConfig ? { },
    }:
    let
      validMatcher = builtins.elem globMatcher supportedGlobMatchers;
      matcherChecked =
        if validMatcher then
          globMatcher
        else
          throw "nix-dev-modules: unsupported lefthook globMatcher '${globMatcher}' (expected one of: ${lib.concatStringsSep ", " supportedGlobMatchers})";

      treefmtCfg = preCommit.treefmt or { };
      preCommitEnabled = preCommit.enable or true;
      treefmtEnabled = treefmtCfg.enable or true;
      treefmtJob = mkJob {
        name = treefmtCfg.name or defaultPreCommitTreefmt.name;
        run = treefmtCfg.run or defaultPreCommitTreefmt.run;
        glob = treefmtCfg.glob or null;
        exclude = treefmtCfg.exclude or null;
        stageFixed = treefmtCfg.stageFixed or defaultPreCommitTreefmt.stageFixed;
        failText = treefmtCfg.failText or null;
        extraAttrs = treefmtCfg.extraAttrs or { };
      };
      preCommitJobs = lib.optionals preCommitEnabled (
        (lib.optionals treefmtEnabled [ treefmtJob ]) ++ (preCommit.extraJobs or [ ])
      );

      prePushEnabled = prePush.enable or true;
      prePushJobs = lib.optionals prePushEnabled (selectPrePushJobs prePush);

      baseConfig = {
        glob_matcher = matcherChecked;
      }
      // lib.optionalAttrs noAutoInstall {
        no_auto_install = true;
      }
      // lib.optionalAttrs (preCommitJobs != [ ]) {
        pre-commit =
          lib.optionalAttrs (preCommit.parallel or false) {
            parallel = true;
          }
          // {
            jobs = preCommitJobs;
          };
      }
      // lib.optionalAttrs (prePushJobs != [ ]) {
        pre-push =
          lib.optionalAttrs (prePush.parallel or true) {
            parallel = true;
          }
          // {
            jobs = prePushJobs;
          };
      };
    in
    removeNulls (lib.recursiveUpdate baseConfig extraConfig);

  mkLefthookConfigFile =
    {
      pkgs,
      configData,
      name ? "lefthook.yml",
      headerCommand ? "sync-lefthook",
    }:
    let
      jsonFile = pkgs.writeText "${name}.json" (builtins.toJSON configData);
    in
    pkgs.runCommand name
      {
        LEFTHOOK_JSON = jsonFile;
        LEFTHOOK_HEADER_COMMAND = headerCommand;
        nativeBuildInputs = [
          pkgs.prettier
          pkgs.yq-go
        ];
      }
      ''
        bash ${../scripts/render-lefthook-yaml.sh} "$out"
      '';

  mkLefthookDriftCheck =
    {
      pkgs,
      root,
      generatedConfig,
      configFile ? "lefthook.yml",
      name ? "lefthook-config",
      validateWithLefthook ? true,
      lefthookPackage ? pkgs.lefthook,
      syncHint ? "sync-lefthook",
    }:
    let
      trackedSrc = lib.fileset.toSource {
        inherit root;
        fileset = lib.fileset.maybeMissing (root + "/${configFile}");
      };
    in
    pkgs.runCommand name
      {
        LEFTHOOK_TRACKED_SRC = trackedSrc;
        LEFTHOOK_CONFIG_FILE = configFile;
        LEFTHOOK_GENERATED_CONFIG = generatedConfig;
        LEFTHOOK_VALIDATE = if validateWithLefthook then "1" else "0";
        LEFTHOOK_SYNC_HINT = syncHint;
        nativeBuildInputs = [
          pkgs.coreutils
          pkgs.diffutils
        ]
        ++ lib.optionals validateWithLefthook [
          lefthookPackage
          pkgs.git
        ];
      }
      ''
        bash ${../scripts/check-lefthook-config.sh}
        touch "$out"
      '';

  mkSyncLefthookPackage =
    {
      pkgs,
      generatedConfig,
      configFile ? "lefthook.yml",
      name ? "sync-lefthook",
    }:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = [
        pkgs.coreutils
        pkgs.diffutils
        pkgs.git
      ];
      runtimeEnv = {
        LEFTHOOK_GENERATED_CONFIG = generatedConfig;
        LEFTHOOK_CONFIG_FILE = configFile;
      };
      text = builtins.readFile ../scripts/sync-lefthook.sh;
    };
in
{
  inherit
    supportedGlobMatchers
    defaultPreCommitTreefmt
    prePushPresets
    supportedPrePushPresets
    removeNulls
    mkJob
    selectPrePushJobs
    buildConfig
    mkLefthookConfigFile
    mkLefthookDriftCheck
    mkSyncLefthookPackage
    ;
}
