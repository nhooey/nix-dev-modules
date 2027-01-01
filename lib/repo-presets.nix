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

  # Declarative archetype catalog keyed by preset option name.
  archetypes = {
    skillPack = {
      description = "Agent skill-pack repositories with Nix, shell, and Markdown formatting, plan checks when plans/ exists, ast-grep, lockfile hygiene, and a lean dev shell.";
      analysisShell = {
        enable = false;
        languages = [ ];
        extraToolAttrs = [ ];
        darwinToolAttrs = [ ];
      };
      treefmt = {
        nix = true;
        shell = true;
        markdown = true;
        rust = false;
        clojure = false;
      };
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
      description = "Rust CLI and library repositories with analysis shell, rustfmt/treefmt, plans check, ast-grep, lefthook, and lockfile hygiene.";
      analysisShell = {
        enable = true;
        languages = [ "rust" ];
        extraToolAttrs = [
          "cargo"
          "rustc"
        ];
        darwinToolAttrs = [ "libiconv" ];
      };
      treefmt = {
        nix = true;
        shell = true;
        markdown = true;
        rust = true;
        clojure = false;
      };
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
      description = "Clojure and Babashka repositories with analysis shell, cljfmt/treefmt, plans check, ast-grep, lefthook, and lockfile hygiene.";
      analysisShell = {
        enable = true;
        languages = [ "clojure" ];
        extraToolAttrs = [ ];
        darwinToolAttrs = [ ];
      };
      treefmt = {
        nix = true;
        shell = true;
        markdown = true;
        rust = false;
        clojure = true;
      };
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
      description = "Pure-Nix libraries, flake modules, and package aggregators with core analysis shell, treefmt, plans check, ast-grep, lefthook, and lockfile hygiene.";
      analysisShell = {
        enable = true;
        languages = [ ];
        extraToolAttrs = [ ];
        darwinToolAttrs = [ ];
      };
      treefmt = {
        nix = true;
        shell = true;
        markdown = true;
        rust = false;
        clojure = false;
      };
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
        error = "nix-dev-modules: at most one nixDevModules.presets.* archetype may be enabled at once (enabled: ${lib.concatStringsSep ", " enabledSlugs}); enable one primary archetype and compose extra languages via nixDevModules.treefmtPresets, nixDevModules.analysisShell, and nixDevModules.lefthook.";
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
    in
    {
      inherit
        archetype
        enablePlansCheck
        lefthookPrePush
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
    mkAstGrepSource
    planPreset
    resolveActiveArchetype
    resolveToolPackages
    rustCommands
    supportedArchetypes
    ;
}
