# nix-dev-modules

Composable pure-Nix `flake-parts` development modules for three-tier static analysis (formatting presets, offline Tier 1 lint checks, and opt-in Tier 2 analysis shells), declarative `lefthook` hook configs, offline `plans` checks, `ast-grep` structural taste lints, and repository archetype presets.

Designed to live strictly inside a consumer repository's `partitions.dev` (`dev/flake.nix`) so downstream consumers never inherit analysis or formatting inputs in root `flake.lock`, while contributors can run offline checks via `nix flake check` and enter `nix develop .#analysis` to discover the project's full quality toolchain.

## Exported modules and library outputs

| Output                                   | Purpose                                                                                                                                                                                                                                                                                                                         |
| ---------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `flakeModules.default`                   | Imports all eleven modules below with every option disabled until opted in.                                                                                                                                                                                                                                                     |
| `flakeModules.analysis-shell`            | Defines opt-in Tier 2 `devshells.analysis` (`nix develop .#analysis`) without altering `devshells.default`.                                                                                                                                                                                                                     |
| `flakeModules.clojure-repl`              | Re-exports standalone `github:nhooey/clojure-repl-nix`, augmenting a `devshell` with Clojure warm-REPL commands (`repl`, `repl-nrepl`, `clj-skill`, `repl-eval`, `repl-test`, with `clj-skill` shipped by default), tooling packages, and an offline smoke check under `clojureRepl`.                                           |
| `flakeModules.nix-perf`                  | Re-exports standalone `github:nhooey/nix-perf`, adding opt-in Nix build/eval profiling (`bench-build`, `bench-eval-flamegraph`, `bench-variants`) and `git-perf` historical stats commands (`perf-record`, `perf-audit`, `perf-report`, `perf-sync`) under `nixPerf`.                                                           |
| `flakeModules.presets`                   | Opt-in repository archetype presets (`skillPack`, `rust`, `clojure`, `nixLib`, `typescript`, `go`, `swift`, `python`) under `nixDevModules.presets.*` composing `lintChecks`, `analysisShell`, `treefmtPresets`, `plansCheck`, `astGrepChecks`, `lefthook`, lockfile hygiene, and lean `devshells.default` via `lib.mkDefault`. |
| `flakeModules.lint-checks`               | Adds opt-in Tier 1 offline static lint checks (`deadnix`, `cargo-machete`, `clj-kondo`, `oxlint`, opt-in `pyright`, `go-lint`, and Darwin-only `swiftlint`) under `nixDevModules.lintChecks.*` with uniform `enable`, `excludes`, `failOnWarning`, and `extraArgs` escape hatches.                                              |
| `flakeModules.treefmt-presets`           | Configures composable `treefmt-nix` defaults for Nix (`nixfmt` and read-only `nixf-diagnose`, never `deadnix`), shell, Markdown, Rust, Clojure (`cljfmt`), Go (`gofmt` or `gofumpt`), Python (`ruff-check` and `ruff-format`), Darwin-safe Swift (`swift-format`), TypeScript (`biome`), and YAML.                              |
| `flakeModules.plans-check`               | Adds an offline `checks.plans` derivation validating declarative plan graphs via `plans check --json`, including non-volatile `linkedPaths` (`AGENTS.md`, `README.md`, `docs`, `spec`) and `extraPaths` so parent-relative links resolve inside the sandbox.                                                                    |
| `flakeModules.ast-grep-checks`           | Adds an offline `checks.ast-grep` derivation running `ast-grep scan` over standalone YAML rules.                                                                                                                                                                                                                                |
| `flakeModules.dev-flake-input-shadowing` | Adds an offline `checks.dev-flake-input-shadowing` derivation rejecting bare `nixpkgs`, `flake-parts`, or `systems` in `dev/flake.nix`.                                                                                                                                                                                         |
| `flakeModules.flake-lock-hygiene`        | Adds an offline `checks.flake-lock-hygiene` derivation rejecting leaked dev inputs (including `nix-dev-bundle`), duplicate `flake-parts`/`systems` pins, forbidden aggregators, and excessive `flake = false` sources in root `flake.lock`.                                                                                     |
| `flakeModules.lefthook`                  | Generates canonical `lefthook.yml` with `pre-commit` formatting and opt-in `pre-push` presets (`clojure`, `go`, `nix`, `plans`, `python`, `rust`, `swift`, `typescript`), adds an offline `checks.lefthook-config` drift and schema check, and exports `sync-lefthook` without running `lefthook install`.                      |
| `lib.presets` / `lib.selectCommands`     | Pure-Nix data catalog of pinned `nixpkgs` analyzers keyed by language (`core`, `rust`, `clojure`, `go`, `typescript`, `python`, `swift`).                                                                                                                                                                                       |
| `lib.lintChecks`                         | Pure-Nix Tier 1 lint-check catalog and builders (`checkSpecs`, `supportedChecks`, `isCheckSupportedOnPlatform`, `resolveSource`, `mkDeadnixCheck`, `mkCargoMacheteCheck`, `mkCljKondoCheck`, `mkOxlintCheck`, `mkPyrightCheck`, `mkGoLintCheck`, `mkSwiftlintCheck`).                                                           |
| `lib.repoPresets`                        | Pure-Nix archetype catalog and planning helpers (`archetypes`, `supportedArchetypes`, `resolveActiveArchetype`, `resolveToolPackages`, `detectPlansPreferencesFile`, `mkAstGrepSource`, `planPreset`) backing `flakeModules.presets`.                                                                                           |
| `lib.astGrepRules`                       | Store path to the standalone `rules/ast-grep/` rulepack (`nix-no-inline-files`, `bash-no-inline-heredoc-files`, `bash-no-inline-embedded-program`, `*-data-over-control-flow`, `rust-allow-hotspot`) and `sgconfig.yml`.                                                                                                        |
| `lib.devFlakeInputShadowing`             | Pure-Nix `dev/flake.nix` shadowing linter (`checkDevFlakeInputShadowing`, `mkDevFlakeInputShadowingCheck`, `mkDevFlakeInputShadowingCommand`, `devFlakeShadowedInputs`).                                                                                                                                                        |
| `lib.flakeLockHygiene`                   | Pure-Nix root `flake.lock` hygiene analyzer (`checkLockData`, `checkLockFile`, `formatFindings`, `mkFlakeLockHygieneCheck`, `mkFlakeLockHygieneCommand`, `defaultDevInputRepos`, `defaultForbiddenAggregators`, `defaultMaxFlakeFalseSources`).                                                                                 |
| `lib.lefthook`                           | Pure-Nix lefthook preset catalog and builders (`prePushPresets`, `supportedPrePushPresets`, `supportedGlobMatchers`, `defaultPreCommitTreefmt`, `buildConfig`, `mkLefthookConfigFile`, `mkLefthookDriftCheck`, `mkSyncLefthookPackage`).                                                                                        |
| `lib.aggregatedFor`                      | Pure-Nix fold merging `<field>.<system>` outputs across non-infrastructure flake inputs, stripping `metaKeys` and promoting single-`default` flakes to their input name.                                                                                                                                                        |

## Usage inside a `dev/` partition

Add `nix-dev-modules` to `dev/flake.nix` for development modules (pure-Nix library helpers such as `lib.aggregatedFor` can also be imported from root `flake.nix` because this flake isolates its own dev tools in `partitions.dev`):

```nix
{
  inputs = {
    dev-nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    dev-flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "dev-nixpkgs";
    };
    dev-systems.url = "github:nix-systems/default";
    devshell = {
      url = "github:numtide/devshell";
      inputs.nixpkgs.follows = "dev-nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "dev-nixpkgs";
    };
    nix-dev-modules = {
      url = "github:nhooey/nix-dev-modules";
      inputs = {
        nixpkgs.follows = "dev-nixpkgs";
        flake-parts.follows = "dev-flake-parts";
        systems.follows = "dev-systems";
      };
    };
  };

  outputs = _: { };
}
```

Enable the desired modules in `dev/flake-module.nix`:

```nix
{ inputs, ... }:
{
  imports = [
    inputs.devshell.flakeModule
    inputs.treefmt-nix.flakeModule
    inputs.nix-dev-modules.flakeModules.default
  ];

  perSystem = { pkgs, ... }: {
    clojureRepl = {
      enable = true;
      aliases = "-M:test:dev";
    };
    nixDevModules = {
      analysisShell = {
        enable = true;
        name = "my-project-analysis";
        languages = [ "rust" ];
        extraPackages = [ pkgs.cargo pkgs.rustc ];
      };
      lintChecks = {
        root = ../.;
        deadnix.enable = true;
        cargoMachete.enable = true;
      };
      treefmtPresets = {
        enable = true;
        rust = true;
      };
      devFlakeInputShadowing.enable = true;
      flakeLockHygiene.enable = true;
      lefthook = {
        enable = true;
        root = ../.;
        prePush = {
          rust.enable = true;
          plans.enable = true;
          nix.enable = true;
        };
      };
    };
  };
}
```

### Three-tier static analysis and `flakeModules.lint-checks`

Static analysis is split into three composable tiers so `nix fmt` stays non-destructive, `devshells.default` stays lean, and `nix flake check` enforces deterministic offline checks:

- **Tier 0 (`treefmtPresets` / `nix fmt`):** deterministic formatters and read-only Nix AST diagnostics (`nixf-diagnose` with `autoFix = false`); `treefmt.programs.deadnix` is never enabled because `treefmt-nix` hardcodes `--edit` and mutates work-in-progress bindings.
- **Tier 1 (`lintChecks` / `nix flake check`):** offline static lint checks wired automatically via `lib.mkDefault true` by `flakeModules.presets` without adding heavy analyzers to `devshells.default`.
  Every check exposes uniform `enable`, `excludes`, `failOnWarning`, `extraArgs`, `checkName`, `root`, `src`, and `package` options:
  - **`deadnix`:** read-only `deadnix --fail --no-lambda-pattern-names` enabled across all eight archetypes (`failOnWarning = true` adds `--warn-used-underscore`).
  - **`cargoMachete`:** static `cargo-machete` scan without `--with-metadata`, respecting `[package.metadata.cargo-machete]`.
  - **`cljKondo`:** `clj-kondo --repro --cache false --lint` respecting `.clj-kondo/config.edn` (`failOnWarning = false` by default).
  - **`oxlint`:** `oxlint` respecting `.oxlintrc.json` (`failOnWarning = false` by default; `failOnWarning = true` adds `--deny-warnings`).
  - **`pyright`:** explicitly opt-in (`enable = false` by default across all archetypes), parameterized by `pythonPackage` (`pkgs.python3` or `pkgs.python3.withPackages ...`) so third-party imports resolve inside the offline Nix sandbox.
  - **`goLint`:** `go vet` and `golangci-lint run ./...` with `GOPROXY=off`, parameterized by optional `goModules` (`buildGoModule.goModules` for `-mod=vendor`, or `null` for stdlib-only repositories).
  - **`swiftlint`:** Darwin-only `checks.<system>.swiftlint` gated via `lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin`, respecting `.swiftlint.yml` (`failOnWarning = false` by default; passes `--no-cache --disable-sourcekit` for offline Darwin Nix sandboxes).
- **Tier 2 (`analysisShell` / `nix develop .#analysis`):** deeper interactive, clone-detection, and vulnerability/advisory analyzers (`core`, `rust`, `clojure`, `go` with `golangci-lint` and `govulncheck`, `typescript`, `python`, and Darwin-gated `swift`).

### Archetype presets (`flakeModules.presets`)

Enable one archetype under `nixDevModules.presets.*` to replace repetitive `dev/flake-module.nix` wiring with `lib.mkDefault`-backed composition.
Every underlying module option (`lintChecks`, `analysisShell`, `treefmtPresets`, `plansCheck`, `astGrepChecks`, `lefthook`, `devFlakeInputShadowing`, `flakeLockHygiene`) remains overridable at normal priority without `lib.mkForce`.

| Archetype            | Tier 1 `lintChecks`                     | `analysisShell`                    | `treefmtPresets`                                                   | `lefthook` `prePush`                                  | `plansCheck`                                      | `astGrepChecks` / shadowing / lock hygiene | `devshells.default`                                                         |
| -------------------- | --------------------------------------- | ---------------------------------- | ------------------------------------------------------------------ | ----------------------------------------------------- | ------------------------------------------------- | ------------------------------------------ | --------------------------------------------------------------------------- |
| `presets.skillPack`  | `deadnix`                               | Off by default                     | `nix`, `shell`, `markdown` (+ `markdownSentencePerLinePkg`)        | Off by default                                        | Auto when `<root>/plans` and `plansPackage` exist | Enabled                                    | Lean shell (`git` + `check`, `fmt`, `update-flake`)                         |
| `presets.rust`       | `deadnix`, `cargoMachete`               | Enabled (`rust` + `cargo`/`rustc`) | `nix`, `shell`, `markdown`, `rust`                                 | Enabled (`nix`, `rust`, + `plans` when present)       | Auto when `<root>/plans` and `plansPackage` exist | Enabled                                    | Rust toolchain + `build`, `check`, `clippy`, `fmt`, `tests`, `update-flake` |
| `presets.clojure`    | `deadnix`, `cljKondo`                   | Enabled (`clojure`)                | `nix`, `shell`, `markdown`, `clojure` (`cljfmt`)                   | Enabled (`clojure`, `nix`, + `plans` when present)    | Auto when `<root>/plans` and `plansPackage` exist | Enabled                                    | `babashka`, `clj-kondo`, `cljfmt`, `git` + `check`, `fmt`, `update-flake`   |
| `presets.nixLib`     | `deadnix`                               | Enabled (core Nix analyzers)       | `nix`, `shell`, `markdown`                                         | Enabled (`nix`, + `plans` when present)               | Auto when `<root>/plans` and `plansPackage` exist | Enabled                                    | `git`, `nix-unit` + `check`, `fmt`, `update-flake`                          |
| `presets.typescript` | `deadnix`, `oxlint`                     | Enabled (`typescript`)             | `nix`, `shell`, `markdown`, `typescript` (`biome`)                 | Enabled (`nix`, `typescript`, + `plans` when present) | Auto when `<root>/plans` and `plansPackage` exist | Enabled                                    | `git`, `nodejs`, `oxlint` + `check`, `fmt`, `update-flake`                  |
| `presets.go`         | `deadnix`, `goLint`                     | Enabled (`go` + `go` toolchain)    | `nix`, `shell`, `markdown`, `go` (`gofmt` or `gofumpt`)            | Enabled (`go`, `nix`, + `plans` when present)         | Auto when `<root>/plans` and `plansPackage` exist | Enabled                                    | `git`, `go` + `build`, `check`, `fmt`, `tests`, `update-flake`, `vet`       |
| `presets.swift`      | `deadnix`, `swiftlint` (Darwin-only)    | Enabled (`swift`, Darwin-gated)    | `nix`, `shell`, `markdown`, `swift` (Darwin-safe `swift-format`)   | Enabled (`nix`, `swift`, + `plans` when present)      | Auto when `<root>/plans` and `plansPackage` exist | Enabled                                    | `git` + `build`, `check`, `fmt`, `tests`, `update-flake`                    |
| `presets.python`     | `deadnix` (`pyright` explicitly opt-in) | Enabled (`python` + `python3`)     | `nix`, `shell`, `markdown`, `python` (`ruff-check`, `ruff-format`) | Enabled (`nix`, `python`, + `plans` when present)     | Auto when `<root>/plans` and `plansPackage` exist | Enabled                                    | `git`, `python3`, `ruff` + `check`, `fmt`, `update-flake`                   |

```nix
{ inputs, self, ... }:
{
  imports = [
    inputs.devshell.flakeModule
    inputs.treefmt-nix.flakeModule
    inputs.nix-dev-modules.flakeModules.default
  ];

  perSystem =
    { system, ... }:
    {
      nixDevModules = {
        presets.go = {
          enable = true;
          name = "my-service";
          root = ../.;
          goModules = self.packages.${system}.my-service.goModules;
          markdownSentencePerLinePkg =
            inputs.document-skills.packages.${system}.markdown-sentence-per-line;
          plansPackage = inputs.declarative-plans.packages.${system}.plans;
        };

        # Override any composed setting directly without lib.mkForce.
        lintChecks.deadnix.excludes = [ "generated" ];
        treefmtPresets.goFormatter = "gofumpt";
      };
    };
}
```

For Python repositories that want offline type checking in `nix flake check`, opt into `lintChecks.pyright` with a Python environment carrying third-party dependencies:

```nix
nixDevModules.lintChecks.pyright = {
  enable = true;
  pythonPackage = pkgs.python3.withPackages (ps: [ ps.httpx ]);
};
```

Shared package defaults (`nixDevModules.presets.plansPackage` and `nixDevModules.presets.markdownSentencePerLinePkg`) can also be populated once by a thin sibling `nix-dev-bundle` flake so consumer `dev/flake.nix` collapses from eight inputs to four without introducing flake cycles; see [ADR 0001](docs/adr/0001-sibling-nix-dev-bundle.md).

### Declarative `lefthook.yml` (`flakeModules.lefthook`)

Enable `nixDevModules.lefthook` to generate a canonical, Prettier-compatible `lefthook.yml` (`glob_matcher: doublestar`, `no_auto_install: true`) backed by an offline drift and `lefthook validate` check (`checks.<checkName>`).
Devshells never invoke `lefthook install` so global `core.hooksPath` forwarding stays intact; run `sync-lefthook` (available in `devshells.default` and as `packages.sync-lefthook`) whenever options change to update the tracked file.

- **`preCommit`:** defaults to a `treefmt --fail-on-change {staged_files}` job with `stage_fixed: false` (never mutating the git index silently), customizable or disableable under `preCommit.treefmt` alongside `preCommit.extraJobs`.
- **`prePush`:** opt-in composable language and workflow presets (`clojure`, `go`, `nix`, `plans`, `python`, `rust`, `swift`, `typescript`) with path-filtered `doublestar` globs and overridable `run`, `glob`, `exclude`, `failText`, and `extraAttrs`, plus `prePush.extraJobs`.
- **`extraConfig`:** recursive top-level merge escape hatch for repository-specific hooks or lefthook settings (set a key to `null` to unset it).

Or import `flakeModules.clojure-repl` standalone (re-exported from `github:nhooey/clojure-repl-nix`) without `flakeModules.default` or any other module (`clj-skill` is shipped by default; set `cljSkillPackage = null;` to omit it):

```nix
{ inputs, ... }:
{
  imports = [
    inputs.devshell.flakeModule
    inputs.nix-dev-modules.flakeModules.clojure-repl
  ];

  perSystem = {
    clojureRepl = {
      enable = true;
      aliases = "-M:test:dev";
    };
  };
}
```

## Pure-Nix library helpers

Merge `packages` and `legacyPackages` across aggregated flake inputs with `lib.aggregatedFor`:

```nix
let
  aggregatedFor = inputs.nix-dev-modules.lib.aggregatedFor {
    inherit inputs;
    infrastructureInputs = [ "self" "nixpkgs" "flake-parts" "systems" ];
    metaKeys = [ "default" ];
  };
in
{
  packages = aggregatedFor "packages" system;
  legacyPackages = aggregatedFor "legacyPackages" system;
}
```

Both `infrastructureInputs` (default `[ ]`) and `metaKeys` (default `[ "default" ]`) are optional, so callers with pre-filtered input sets or default alias handling only pass the arguments they need.

Lint a `dev/flake.nix` partition outside `flakeModules.dev-flake-input-shadowing` via `lib.devFlakeInputShadowing.checkDevFlakeInputShadowing` or `lib.devFlakeInputShadowing.mkDevFlakeInputShadowingCheck`.

Lint a root `flake.lock` outside `flakeModules.flake-lock-hygiene` via `lib.flakeLockHygiene.checkLockData`, `lib.flakeLockHygiene.checkLockFile`, or `lib.flakeLockHygiene.mkFlakeLockHygieneCheck`.
Under `nixDevModules.flakeLockHygiene`, configure `lockFile`, `allowedDevInputs`, `forbidAggregators`, `forbiddenAggregators`, `allowedDuplicateRepos`, and `maxFlakeFalseSources` (set `null` to disable the `flake = false` source count check).

## Verification

- Setting `treefmtPresets.markdown = false` disables Prettier on `*.md` without disabling `markdownSentencePerLinePkg` when provided.
- Setting `treefmtPresets.shfmtIndent = 0` preserves tab indentation for repositories migrating from bare `treefmt-nix` defaults.
- Setting `treefmtPresets.goFormatter = "gofumpt"` switches Go formatting from `gofmt` to `gofumpt`.
- `treefmtPresets.swift = true` enables `swift-format` on Darwin hosts and stays a no-op on non-Darwin hosts.

```bash
nix fmt
nix flake check
nix develop .#analysis --command menu
```
