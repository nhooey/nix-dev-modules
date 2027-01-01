# Pure-Nix data catalog and planning helpers for repository archetype dev presets.
{ lib }:
let
  defaultPlansDir = "plans";
  defaultPlansPreferencesFile = ".agents/skills/software-design-declarative-plan-graph.preferences.md";
  defaultAstGrepExcludes = [
    ".agents"
    ".claude"
  ];

  updateFlakeCommand = "nix flake update && if [ -f dev/flake.nix ]; then nix flake update --flake ./dev; fi";

  # Commands are pre-sorted by (category, name) and avoid shadowing shell builtins.
  baseCommands = [
    {
      category = "ci";
      name = "check";
      help = "Run all flake checks";
      command = "nix flake check";
    }
    {
      category = "dev";
      name = "fmt";
      help = "Format all repository files with treefmt";
      command = "nix fmt";
    }
    {
      category = "maintenance";
      name = "update-flake";
      help = "Update root and dev flake.lock inputs";
      command = updateFlakeCommand;
    }
  ];

  goCommands = [
    {
      category = "build";
      name = "build";
      help = "Build Go packages";
      command = "go build ./...";
    }
    {
      category = "ci";
      name = "check";
      help = "Run all flake checks";
      command = "nix flake check";
    }
    {
      category = "dev";
      name = "fmt";
      help = "Format all repository files with treefmt";
      command = "nix fmt";
    }
    {
      category = "dev";
      name = "tests";
      help = "Run Go test suites";
      command = "go test ./...";
    }
    {
      category = "dev";
      name = "vet";
      help = "Run go vet across packages";
      command = "go vet ./...";
    }
    {
      category = "maintenance";
      name = "update-flake";
      help = "Update root and dev flake.lock inputs";
      command = updateFlakeCommand;
    }
  ];

  rustCommands = [
    {
      category = "build";
      name = "build";
      help = "Build workspace crates with cargo";
      command = "cargo build";
    }
    {
      category = "ci";
      name = "check";
      help = "Run all flake checks";
      command = "nix flake check";
    }
    {
      category = "dev";
      name = "clippy";
      help = "Run clippy with warnings denied";
      command = "cargo clippy --workspace --all-targets -- -D warnings";
    }
    {
      category = "dev";
      name = "fmt";
      help = "Format all repository files with treefmt";
      command = "nix fmt";
    }
    {
      category = "dev";
      name = "tests";
      help = "Run workspace tests with cargo";
      command = "cargo test --workspace";
    }
    {
      category = "maintenance";
      name = "update-flake";
      help = "Update root and dev flake.lock inputs";
      command = updateFlakeCommand;
    }
  ];

  swiftCommands = [
    {
      category = "build";
      name = "build";
      help = "Build Swift package targets";
      command = "swift build";
    }
    {
      category = "ci";
      name = "check";
      help = "Run all flake checks";
      command = "nix flake check";
    }
    {
      category = "dev";
      name = "fmt";
      help = "Format all repository files with treefmt";
      command = "nix fmt";
    }
    {
      category = "dev";
      name = "tests";
      help = "Run Swift Package Manager tests";
      command = "swift test";
    }
    {
      category = "maintenance";
      name = "update-flake";
      help = "Update root and dev flake.lock inputs";
      command = updateFlakeCommand;
    }
  ];

  baseTreefmt = {
    nix = true;
    shell = true;
    markdown = true;
    rust = false;
    clojure = false;
    go = false;
    python = false;
    swift = false;
    typescript = false;
  };

  # Declarative archetype catalog keyed by preset option name.
  archetypes = {
    skillPack = {
      description = "Agent skill-pack repositories with Nix, shell, and Markdown formatting, read-only deadnix, plan checks when plans/ exists, ast-grep, lockfile hygiene, and a lean dev shell.";
      analysisShell = {
        enable = false;
        languages = [ ];
        extraToolAttrs = [ ];
        darwinToolAttrs = [ ];
      };
      treefmt = baseTreefmt;
      lintChecks = [ "deadnix" ];
      astGrep = {
        enable = true;
      };
      devFlakeInputShadowing = {
        enable = true;
      };
      flakeLockHygiene = {
        enable = true;
      };
      lefthook = {
        enable = false;
        prePush = [ "nix" ];
      };
      devShell = {
        extraToolAttrs = [ "git" ];
        darwinToolAttrs = [ ];
        commands = baseCommands;
      };
    };

    rust = {
      description = "Rust CLI and library repositories with analysis shell, rustfmt/treefmt, deadnix, cargo-machete, plans check, ast-grep, lefthook, and lockfile hygiene.";
      analysisShell = {
        enable = true;
        languages = [ "rust" ];
        extraToolAttrs = [
          "cargo"
          "rustc"
        ];
        darwinToolAttrs = [ "libiconv" ];
      };
      treefmt = baseTreefmt // {
        rust = true;
      };
      lintChecks = [
        "deadnix"
        "cargoMachete"
      ];
      astGrep = {
        enable = true;
      };
      devFlakeInputShadowing = {
        enable = true;
      };
      flakeLockHygiene = {
        enable = true;
      };
      lefthook = {
        enable = true;
        prePush = [
          "nix"
          "rust"
        ];
      };
      devShell = {
        extraToolAttrs = [
          "cargo"
          "cargo-nextest"
          "clippy"
          "git"
          "rustc"
          "rustfmt"
        ];
        darwinToolAttrs = [ "libiconv" ];
        commands = rustCommands;
      };
    };

    clojure = {
      description = "Clojure and Babashka repositories with analysis shell, cljfmt/treefmt, deadnix, clj-kondo, plans check, ast-grep, lefthook, and lockfile hygiene.";
      analysisShell = {
        enable = true;
        languages = [ "clojure" ];
        extraToolAttrs = [ ];
        darwinToolAttrs = [ ];
      };
      treefmt = baseTreefmt // {
        clojure = true;
      };
      lintChecks = [
        "deadnix"
        "cljKondo"
      ];
      astGrep = {
        enable = true;
      };
      devFlakeInputShadowing = {
        enable = true;
      };
      flakeLockHygiene = {
        enable = true;
      };
      lefthook = {
        enable = true;
        prePush = [
          "clojure"
          "nix"
        ];
      };
      devShell = {
        extraToolAttrs = [
          "babashka"
          "clj-kondo"
          "cljfmt"
          "git"
        ];
        darwinToolAttrs = [ ];
        commands = baseCommands;
      };
    };

    nixLib = {
      description = "Pure-Nix libraries, flake modules, and package aggregators with core analysis shell, treefmt, deadnix, plans check, ast-grep, lefthook, and lockfile hygiene.";
      analysisShell = {
        enable = true;
        languages = [ ];
        extraToolAttrs = [ ];
        darwinToolAttrs = [ ];
      };
      treefmt = baseTreefmt;
      lintChecks = [ "deadnix" ];
      astGrep = {
        enable = true;
      };
      devFlakeInputShadowing = {
        enable = true;
      };
      flakeLockHygiene = {
        enable = true;
      };
      lefthook = {
        enable = true;
        prePush = [ "nix" ];
      };
      devShell = {
        extraToolAttrs = [
          "git"
          "nix-unit"
        ];
        darwinToolAttrs = [ ];
        commands = baseCommands;
      };
    };

    typescript = {
      description = "TypeScript and JavaScript repositories with analysis shell, biome/treefmt, deadnix, oxlint, plans check, ast-grep, lefthook, and lockfile hygiene.";
      analysisShell = {
        enable = true;
        languages = [ "typescript" ];
        extraToolAttrs = [ ];
        darwinToolAttrs = [ ];
      };
      treefmt = baseTreefmt // {
        typescript = true;
      };
      lintChecks = [
        "deadnix"
        "oxlint"
      ];
      astGrep = {
        enable = true;
      };
      devFlakeInputShadowing = {
        enable = true;
      };
      flakeLockHygiene = {
        enable = true;
      };
      lefthook = {
        enable = true;
        prePush = [
          "nix"
          "typescript"
        ];
      };
      devShell = {
        extraToolAttrs = [
          "git"
          "nodejs"
          "oxlint"
        ];
        darwinToolAttrs = [ ];
        commands = baseCommands;
      };
    };

    go = {
      description = "Go CLI and service repositories with analysis shell, gofmt/treefmt, deadnix, go-lint, plans check, ast-grep, lefthook, and lockfile hygiene.";
      analysisShell = {
        enable = true;
        languages = [ "go" ];
        extraToolAttrs = [ "go" ];
        darwinToolAttrs = [ ];
      };
      treefmt = baseTreefmt // {
        go = true;
      };
      lintChecks = [
        "deadnix"
        "goLint"
      ];
      astGrep = {
        enable = true;
      };
      devFlakeInputShadowing = {
        enable = true;
      };
      flakeLockHygiene = {
        enable = true;
      };
      lefthook = {
        enable = true;
        prePush = [
          "go"
          "nix"
        ];
      };
      devShell = {
        extraToolAttrs = [
          "git"
          "go"
        ];
        darwinToolAttrs = [ ];
        commands = goCommands;
      };
    };

    swift = {
      description = "Swift package repositories with Darwin-safe swift-format/treefmt, deadnix, Darwin-only swiftlint, analysis shell, plans check, ast-grep, lefthook, and lockfile hygiene.";
      analysisShell = {
        enable = true;
        languages = [ "swift" ];
        extraToolAttrs = [ ];
        darwinToolAttrs = [ ];
      };
      treefmt = baseTreefmt // {
        swift = true;
      };
      lintChecks = [
        "deadnix"
        "swiftlint"
      ];
      astGrep = {
        enable = true;
      };
      devFlakeInputShadowing = {
        enable = true;
      };
      flakeLockHygiene = {
        enable = true;
      };
      lefthook = {
        enable = true;
        prePush = [
          "nix"
          "swift"
        ];
      };
      devShell = {
        extraToolAttrs = [ "git" ];
        darwinToolAttrs = [ ];
        commands = swiftCommands;
      };
    };

    python = {
      description = "Python repositories with ruff-check/ruff-format treefmt, deadnix, opt-in pyright, Tier 2 analysis shell, plans check, ast-grep, lefthook, and lockfile hygiene.";
      analysisShell = {
        enable = true;
        languages = [ "python" ];
        extraToolAttrs = [ "python3" ];
        darwinToolAttrs = [ ];
      };
      treefmt = baseTreefmt // {
        python = true;
      };
      lintChecks = [ "deadnix" ];
      astGrep = {
        enable = true;
      };
      devFlakeInputShadowing = {
        enable = true;
      };
      flakeLockHygiene = {
        enable = true;
      };
      lefthook = {
        enable = true;
        prePush = [
          "nix"
          "python"
        ];
      };
      devShell = {
        extraToolAttrs = [
          "git"
          "python3"
          "ruff"
        ];
        darwinToolAttrs = [ ];
        commands = baseCommands;
      };
    };
  };

  supportedArchetypes = lib.sort lib.lessThan (builtins.attrNames archetypes);

  resolveActiveArchetype =
    enabledSlugs:
    let
      unknown = builtins.filter (slug: !(builtins.hasAttr slug archetypes)) enabledSlugs;
      count = builtins.length enabledSlugs;
    in
    if unknown != [ ] then
      {
        ok = false;
        active = null;
        error = "nix-dev-modules: unknown repository archetype preset(s): ${lib.concatStringsSep ", " unknown}";
      }
    else if count == 0 then
      {
        ok = true;
        active = null;
        error = "";
      }
    else if count == 1 then
      {
        ok = true;
        active = builtins.head enabledSlugs;
        error = "";
      }
    else
      {
        ok = false;
        active = null;
        error = "nix-dev-modules: at most one nixDevModules.presets.* archetype may be enabled at once (enabled: ${lib.concatStringsSep ", " enabledSlugs}); enable one primary archetype and compose extra languages via nixDevModules.treefmtPresets, nixDevModules.lintChecks, nixDevModules.analysisShell, and nixDevModules.lefthook.";
      };

  resolveToolPackages =
    {
      pkgs,
      attrs ? [ ],
      darwinAttrs ? [ ],
    }:
    let
      isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
      selectedAttrs = attrs ++ lib.optionals isDarwin darwinAttrs;
    in
    map (attr: pkgs.${attr}) selectedAttrs;

  detectPlansPreferencesFile =
    root:
    if builtins.pathExists (root + "/${defaultPlansPreferencesFile}") then
      defaultPlansPreferencesFile
    else
      null;

  mkAstGrepSource =
    {
      root,
      excludes ? defaultAstGrepExcludes,
    }:
    let
      excludedFileset = lib.fileset.unions (
        map (rel: lib.fileset.maybeMissing (root + "/${rel}")) excludes
      );
    in
    lib.fileset.toSource {
      inherit root;
      fileset = lib.fileset.difference root excludedFileset;
    };

  planPreset =
    {
      archetype,
      name,
      root,
      plansDir ? defaultPlansDir,
      plansPackage ? null,
      plansPreferencesFile ? null,
    }:
    let
      spec =
        if builtins.hasAttr archetype archetypes then
          archetypes.${archetype}
        else
          throw "nix-dev-modules: unknown repository archetype preset '${archetype}'";
      plansDirExists = builtins.pathExists (root + "/${plansDir}");
      enablePlansCheck = plansDirExists && (plansPackage != null);
      resolvedPlansPreferencesFile =
        if plansPreferencesFile != null then
          plansPreferencesFile
        else if enablePlansCheck then
          detectPlansPreferencesFile root
        else
          null;
      lefthookPrePush = lib.sort lib.lessThan (
        lib.unique (spec.lefthook.prePush ++ lib.optionals enablePlansCheck [ "plans" ])
      );
      lintChecks = lib.sort lib.lessThan spec.lintChecks;
    in
    {
      inherit
        archetype
        enablePlansCheck
        lefthookPrePush
        lintChecks
        plansDirExists
        resolvedPlansPreferencesFile
        spec
        ;
      analysisShellName = "${name}-analysis";
      devShellName = "${name}-dev";
    };
in
{
  inherit
    archetypes
    baseCommands
    defaultAstGrepExcludes
    defaultPlansDir
    defaultPlansPreferencesFile
    detectPlansPreferencesFile
    goCommands
    mkAstGrepSource
    planPreset
    resolveActiveArchetype
    resolveToolPackages
    rustCommands
    supportedArchetypes
    swiftCommands
    ;
}
