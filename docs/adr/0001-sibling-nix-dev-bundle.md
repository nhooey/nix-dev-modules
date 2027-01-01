# ADR 0001: Expose the dev-input bundle as a thin sibling `nix-dev-bundle` flake

## Status

Accepted.

## Context

Repositories that isolate development tooling in `partitions.dev` repeat the same eight inputs across dozens of `dev/flake.nix` files:

- `dev-nixpkgs`, `dev-flake-parts`, and `dev-systems` (the three prefixed partition infrastructure pins).
- `devshell` and `treefmt-nix` (shell and formatting frameworks).
- `nix-dev-modules` (reusable modules and archetype presets).
- `declarative-plans` and `document-skills` (first-party `plans` and `markdown-sentence-per-line` packages).

With `flakeModules.presets` collapsing `dev/flake-module.nix`, the remaining boilerplate lives in `dev/flake.nix` and its repeated `follows` stanzas.
Collapsing those eight inputs down to a single bundle input requires an acyclic dependency graph across both Nix flake evaluation and repository-level input-bump cascades (`nix-flake-bump-cascade`), without leaking dev-only inputs into root `flake.lock` files of pure-Nix library consumers such as `nur-packages` and `agent-skills-nixpkgs`.

## Options considered

| Option                                                                                                                    | Cycle-free across root + `dev/`?         | Root `flake.lock` clean for `lib.*` consumers?                             | Consumer `dev/flake.nix` inputs              | Main drawback                                                                            |
| ------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------- | -------------------------------------------------------------------------- | -------------------------------------------- | ---------------------------------------------------------------------------------------- |
| [Option 1: Add dev tools to `nix-dev-modules` root `flake.nix`](#option-1-add-dev-tools-to-nix-dev-modules-root-flakenix) | ❌ Direct 2- and 3-repo cycles           | ❌ Leaks `devshell`, `treefmt-nix`, `declarative-plans`, `document-skills` | `4` (`dev-*` + `nix-dev-modules`)            | Breaks root `flakeLockHygiene` and bump-cascade DAG                                      |
| [Option 2: Add a `?dir=bundle` sub-flake in `nix-dev-modules`](#option-2-add-a-dirbundle-sub-flake-in-nix-dev-modules)    | ❌ Still cycles at repo bump-graph level | ✅ Root `flake.lock` unaffected                                            | `4` (`dev-*` + `nix-dev-modules?dir=bundle`) | Cannot `path:..` across remote flakes or self-reference by URL; duplicates inputs        |
| [Option 3: Thin sibling `nix-dev-bundle` flake repository](#option-3-thin-sibling-nix-dev-bundle-flake-repository)        | ✅ Strictly layered DAG (Layers 0–4)     | ✅ `nix-dev-modules` stays pure-Nix                                        | `4` (`dev-*` + `nix-dev-bundle`)             | Layer 1–2 bootstrap repos stay on explicit Layer 0/2 `dev/flake.nix`; one extra bump hop |

### Option 1: Add dev tools to `nix-dev-modules` root `flake.nix`

Adding `devshell`, `treefmt-nix`, `declarative-plans`, and `document-skills` to `nix-dev-modules/flake.nix` fails on two invariants:

- **Repository cycles:** `declarative-plans/dev/flake.nix` depends on `nix-dev-modules`, creating a direct cycle (`nix-dev-modules` → `declarative-plans` → `nix-dev-modules`), and `agent-skills-nix/dev/flake.nix` depends on `nix-dev-modules` while `document-skills/flake.nix` depends on `agent-skills-nix`, creating a three-repo cycle (`nix-dev-modules` → `document-skills` → `agent-skills-nix` → `nix-dev-modules`).
- **Root lockfile contamination:** Pure-Nix consumers that import `nix-dev-modules` in root `flake.nix` for `lib.aggregatedFor` (such as `nur-packages` and `agent-skills-nixpkgs`) would inherit `devshell`, `treefmt-nix`, `declarative-plans`, `document-skills`, and `unicode-cldr` in their root `flake.lock`, violating `flakeModules.flake-lock-hygiene`.

### Option 2: Add a `?dir=bundle` sub-flake in `nix-dev-modules`

Placing a `bundle/flake.nix` sub-flake inside `nix-dev-modules` avoids polluting `nix-dev-modules`'s root `flake.lock`, but fails on Nix flake mechanics and repo-level ordering:

- **No clean reference to parent modules:** Relative `path:..` inputs fail when locked through intermediate flakes and inside sandboxed builders, while self-referencing `github:nhooey/nix-dev-modules` locks an older commit and breaks atomic updates.
- **Repo-level bump cycles remain:** Even if `bundle/flake.nix` imports `../modules` directly and duplicates `clojure-repl-nix` and `nix-perf`, the `nix-dev-modules` repository still depends on `declarative-plans` and `document-skills`, preserving the same bump-cascade cycles as Option 1.

### Option 3: Thin sibling `nix-dev-bundle` flake repository

A dedicated thin sibling flake `github:nhooey/nix-dev-bundle` sits strictly above all Layer 1 tool flakes and Layer 2 `nix-dev-modules`, and is consumed exclusively inside Layer 4 repositories' `dev/flake.nix` partitions.

```mermaid
flowchart TD
  L0["Layer 0: nixpkgs, flake-parts, systems, devshell, treefmt-nix"]
  DP["Layer 1: declarative-plans"]
  ASN["Layer 1: agent-skills-nix"]
  DS["Layer 1: document-skills"]
  CR["Layer 1: clojure-repl-nix & nix-perf"]
  NDM["Layer 2: nix-dev-modules (pure-Nix root + lib.*)"]
  NDB["Layer 3: nix-dev-bundle (dev-partition-only bundle)"]
  C["Layer 4: consumer repositories (dev/flake.nix)"]

  L0 --> DP
  L0 --> ASN
  L0 --> CR
  ASN --> DS
  L0 --> DS
  CR --> NDM
  L0 --> NDM
  L0 --> NDB
  DP --> NDB
  DS --> NDB
  NDM --> NDB
  NDB --> C
```

## Decision

Keep `nix-dev-modules` pure-Nix and cycle-free at Layer 2, and introduce a thin sibling `github:nhooey/nix-dev-bundle` repository at Layer 3 that:

1. Declares `nixpkgs`, `flake-parts`, `systems`, `devshell`, `treefmt-nix`, `nix-dev-modules`, `declarative-plans`, and `document-skills` with `follows` deduplication.
2. Exports `flakeModules.default`, which imports `devshell.flakeModule`, `treefmt-nix.flakeModule`, and `nix-dev-modules.flakeModules.default`, and populates the shared preset package defaults via `lib.mkDefault`:

```nix
{
  imports = [
    inputs.devshell.flakeModule
    inputs.treefmt-nix.flakeModule
    inputs.nix-dev-modules.flakeModules.default
  ];

  perSystem =
    { lib, system, ... }:
    {
      nixDevModules.presets = {
        markdownSentencePerLinePkg = lib.mkDefault inputs.document-skills.packages.${system}.markdown-sentence-per-line;
        plansPackage = lib.mkDefault inputs.declarative-plans.packages.${system}.plans;
      };
    };
}
```

Consumer `dev/flake.nix` then collapses from eight inputs to four:

```nix
{
  inputs = {
    dev-nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    dev-flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "dev-nixpkgs";
    };
    dev-systems.url = "github:nix-systems/default";
    nix-dev-bundle = {
      url = "github:nhooey/nix-dev-bundle";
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

Consumer `dev/flake-module.nix` reduces to enabling one archetype preset plus any repository-specific checks or overrides:

```nix
{ inputs, ... }:
{
  imports = [ inputs.nix-dev-bundle.flakeModules.default ];

  perSystem.nixDevModules.presets.skillPack = {
    enable = true;
    name = "my-skills";
    root = ../.;
  };
}
```

## Consequences and explicit compromises

- **Bootstrap tier stays explicit:** Layer 1 and Layer 2 repositories (`agent-skills-nix`, `clojure-repl-nix`, `declarative-plans`, `document-skills`, `nix-dev-modules`, `nix-perf`) must not import `nix-dev-bundle` in their own `dev/flake.nix`; they keep explicit Layer 0/2 dev inputs so the graph remains strictly acyclic.
- **One extra cascade hop reduces fan-out:** `nix-flake-bump-cascade` gains one intermediate hop (`Layer 1/2` → `nix-dev-bundle` → `Layer 4`), which collapses five per-consumer dev-input updates (`devshell`, `treefmt-nix`, `nix-dev-modules`, `declarative-plans`, `document-skills`) into one `nix-dev-bundle` update across downstream consumers.
- **Lazy evaluation avoids unused builds:** `nixDevModules.presets.*` only references `plansPackage` when `<root>/plans` exists, so consumers without `plans/` do not build `declarative-plans` despite bundling it.
- **Root lockfile guardrail:** Once `nix-dev-bundle` is published, add `"nix-dev-bundle"` to `lib.flakeLockHygiene.defaultDevInputRepos` so root `flake.lock` checks reject accidental root imports automatically.
