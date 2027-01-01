{ lib }:
let
  aggregatedFor = import ./aggregated-for.nix { inherit lib; };
  astGrepRules = ../rules/ast-grep;
  devFlakeInputShadowing = import ./dev-flake-input-shadowing.nix { inherit lib; };
  flakeLockHygiene = import ./flake-lock-hygiene.nix { inherit lib; };
  lefthook = import ./lefthook.nix { inherit lib; };
  lintChecks = import ./lint-checks.nix { inherit lib; };
  repoPresets = import ./repo-presets.nix { inherit lib; };

  # Declarative analyzer preset catalog keyed by language slug.
  # Every `attr` names a package in nixpkgs; `darwinOnly` gates macOS tools.
  presets = {
    core = [
      {
        attr = "ast-grep";
        help = "Search and lint code structurally by AST pattern";
      }
      {
        attr = "deadnix";
        help = "Find unused variable bindings in Nix files";
      }
      {
        attr = "nix-diff";
        help = "Explain differences between two Nix derivations";
      }
      {
        attr = "nix-du";
        help = "Inspect Nix store closure size attribution";
      }
      {
        attr = "nix-tree";
        help = "Explore Nix derivation and runtime closures";
      }
      {
        attr = "nixf-diagnose";
        help = "Run static Nix AST diagnostics";
      }
      {
        attr = "pmd";
        help = "Detect copy-paste token clones across languages (pmd cpd)";
      }
      {
        attr = "scc";
        help = "Count lines of code and complexity by language";
      }
      {
        attr = "tokei";
        help = "Count lines of code by language and directory";
      }
    ];

    rust = [
      {
        attr = "cargo-audit";
        help = "Audit Cargo.lock against RustSec advisories";
      }
      {
        attr = "cargo-bloat";
        help = "Measure per-function and per-crate binary size";
      }
      {
        attr = "cargo-deny";
        help = "Check Cargo advisories, bans, licenses, and sources";
      }
      {
        attr = "cargo-duplicates";
        help = "List duplicate crate versions in Cargo.lock";
      }
      {
        attr = "cargo-machete";
        help = "Detect unused Cargo dependencies";
      }
      {
        attr = "cargo-modules";
        help = "Inspect Rust module trees and visibility graphs";
      }
    ];

    clojure = [
      {
        attr = "clj-kondo";
        help = "Run static Clojure and ClojureScript AST and var analysis";
      }
      {
        attr = "clojure-lsp";
        help = "Inspect Clojure namespaces, diagnostics, and references";
      }
    ];

    go = [
      {
        attr = "golangci-lint";
        help = "Run aggregated Go static analyzers including staticcheck";
      }
      {
        attr = "govulncheck";
        help = "Audit Go packages and dependencies against known vulnerabilities";
      }
    ];

    typescript = [
      {
        attr = "biome";
        help = "Fast linter and formatter for TypeScript, JS, and JSON";
      }
      {
        attr = "oxlint";
        help = "Fast native linter for TypeScript and JavaScript";
      }
    ];

    python = [
      {
        attr = "pyright";
        help = "Run static type checking for Python";
      }
      {
        attr = "ruff";
        help = "Run fast Python linting and dead-code checks";
      }
    ];

    swift = [
      {
        attr = "swiftlint";
        darwinOnly = true;
        help = "Lint Swift source files on Darwin";
      }
    ];
  };

  supportedLanguages = builtins.filter (k: k != "core") (builtins.attrNames presets);

  # Resolve preset entries for `languages` into numtide/devshell command records,
  # filtered for host platform and sorted alphabetically by package attribute.
  selectCommands =
    {
      pkgs,
      languages ? [ ],
      includeCore ? true,
      category ? "analysis",
    }:
    let
      isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
      keys = (lib.optionals includeCore [ "core" ]) ++ lib.unique languages;
      rawEntries = lib.concatMap (
        key:
        if builtins.hasAttr key presets then
          presets.${key}
        else
          throw "nix-dev-modules: unknown analysis language preset '${key}'"
      ) keys;
      eligible = builtins.filter (entry: !(entry.darwinOnly or false) || isDarwin) rawEntries;
      sorted = lib.sort (a: b: a.attr < b.attr) eligible;
    in
    map (entry: {
      inherit category;
      inherit (entry) help;
      package = pkgs.${entry.attr};
    }) sorted;
in
{
  inherit
    aggregatedFor
    astGrepRules
    devFlakeInputShadowing
    flakeLockHygiene
    lefthook
    lintChecks
    presets
    repoPresets
    selectCommands
    supportedLanguages
    ;
}
