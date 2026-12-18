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
}
