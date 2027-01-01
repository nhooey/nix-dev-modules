# Pure-Nix root `flake.lock` hygiene analyzer rejecting leaked dev inputs,
# duplicate infrastructure inputs, forbidden aggregators, and excessive
# `flake = false` source pins.
{ lib }:
let
  defaultDevInputRepos = [
    "devshell"
    "treefmt-nix"
    "pre-commit-hooks.nix"
    "git-hooks.nix"
    "nix-unit"
    "nix-perf"
    "nix-dev-bundle"
  ];

  defaultForbiddenAggregators = [
    "agent-skills-nixpkgs"
    "nur-packages"
  ];

  defaultMaxFlakeFalseSources = 5;

  duplicateInfraSpecs = [
    {
      id = "flake-parts";
      repo = "flake-parts";
      owner = null;
      allowKeys = [
        "flake-parts"
        "hercules-ci/flake-parts"
      ];
      label = "flake-parts";
    }
    {
      id = "systems";
      repo = "default";
      owner = "nix-systems";
      allowKeys = [
        "systems"
        "default"
        "nix-systems/default"
      ];
      label = "nix-systems/default";
    }
  ];

  nodeEndpoints =
    node:
    builtins.filter builtins.isAttrs [
      (node.locked or null)
      (node.original or null)
    ];

  nodeRepos =
    node:
    lib.unique (builtins.filter (repo: repo != null) (map (ep: ep.repo or null) (nodeEndpoints node)));

  endpointMatchesSpec =
    spec: ep:
    let
      repoMatches = (ep.repo or null) == spec.repo;
      ownerMatches = spec.owner == null || (ep.owner or null) == spec.owner;
    in
    repoMatches && ownerMatches;

  nodeMatchesSpec = spec: node: builtins.any (endpointMatchesSpec spec) (nodeEndpoints node);

  checkLockData =
    {
      lockData,
      allowedDevInputs ? [ ],
      forbidAggregators ? true,
      forbiddenAggregators ? defaultForbiddenAggregators,
      allowedDuplicateRepos ? [ ],
      maxFlakeFalseSources ? defaultMaxFlakeFalseSources,
    }:
    let
      rootName = lockData.root or "root";
      nodes = lockData.nodes or { };
      nonRootNames = lib.sort lib.lessThan (
        builtins.filter (name: name != rootName) (builtins.attrNames nodes)
      );

      leakedDevFindings = lib.concatMap (
        nodeName:
        let
          matchedRepos = builtins.filter (repo: builtins.elem repo defaultDevInputRepos) (
            nodeRepos nodes.${nodeName}
          );
          isAllowed =
            builtins.elem nodeName allowedDevInputs
            || builtins.any (repo: builtins.elem repo allowedDevInputs) matchedRepos;
        in
        lib.optionals (matchedRepos != [ ] && !isAllowed) [
          {
            code = "leaked-dev-input";
            node = nodeName;
            message =
              let
                repo = builtins.head matchedRepos;
              in
              "Lock node `${nodeName}` pulls dev-only repository `${repo}` into root `flake.lock`; move it to `dev/flake.nix` (`partitions.dev`) or add `${repo}` to `allowedDevInputs`.";
          }
        ]
      ) nonRootNames;

      duplicateInfraFindings = lib.concatMap (
        spec:
        let
          isAllowed = builtins.any (key: builtins.elem key allowedDuplicateRepos) spec.allowKeys;
          matchingNodes = builtins.filter (nodeName: nodeMatchesSpec spec nodes.${nodeName}) nonRootNames;
          count = builtins.length matchingNodes;
        in
        lib.optionals (!isAllowed && count > 1) [
          {
            code = "duplicate-infra-input";
            node = spec.id;
            message =
              let
                nodeList = lib.concatStringsSep ", " (map (n: "`${n}`") matchingNodes);
              in
              "Infrastructure input `${spec.label}` is locked ${toString count} times (${nodeList}); deduplicate with `inputs.<dep>.inputs.${spec.id}.follows = \"${spec.id}\"` or add `${spec.id}` to `allowedDuplicateRepos`.";
          }
        ]
      ) duplicateInfraSpecs;

      forbiddenAggregatorFindings = lib.optionals forbidAggregators (
        lib.concatMap (
          nodeName:
          let
            matchedRepos = builtins.filter (repo: builtins.elem repo forbiddenAggregators) (
              nodeRepos nodes.${nodeName}
            );
          in
          lib.optionals (matchedRepos != [ ]) [
            {
              code = "forbidden-aggregator";
              node = nodeName;
              message =
                let
                  repo = builtins.head matchedRepos;
                in
                "Lock node `${nodeName}` locks forbidden aggregator repository `${repo}` in root `flake.lock`; depend on the standalone upstream flake instead or set `forbidAggregators = false`.";
            }
          ]
        ) nonRootNames
      );

      flakeFalseNodes = builtins.filter (
        nodeName: (nodes.${nodeName}.flake or true) == false
      ) nonRootNames;
      flakeFalseCount = builtins.length flakeFalseNodes;

      excessiveFlakeFalseFindings =
        lib.optionals (maxFlakeFalseSources != null && flakeFalseCount > maxFlakeFalseSources)
          [
            {
              code = "excessive-flake-false-sources";
              node = rootName;
              message =
                let
                  nodeList = lib.concatStringsSep ", " (map (n: "`${n}`") flakeFalseNodes);
                in
                "Root `flake.lock` pins ${toString flakeFalseCount} `flake = false` sources (limit: ${toString maxFlakeFalseSources}; nodes: ${nodeList}); consider managing multi-source pins with `npins` or raising `maxFlakeFalseSources`.";
            }
          ];

      findings =
        leakedDevFindings
        ++ duplicateInfraFindings
        ++ forbiddenAggregatorFindings
        ++ excessiveFlakeFalseFindings;
    in
    {
      ok = findings == [ ];
      inherit findings;
    };

  checkLockFile =
    {
      lockFile,
      allowedDevInputs ? [ ],
      forbidAggregators ? true,
      forbiddenAggregators ? defaultForbiddenAggregators,
      allowedDuplicateRepos ? [ ],
      maxFlakeFalseSources ? defaultMaxFlakeFalseSources,
    }:
    if !builtins.pathExists lockFile then
      {
        ok = false;
        findings = [
          {
            code = "missing-lock-file";
            node = "root";
            message = "Lock file `${toString lockFile}` does not exist.";
          }
        ];
      }
    else
      checkLockData {
        lockData = builtins.fromJSON (builtins.readFile lockFile);
        inherit
          allowedDevInputs
          forbidAggregators
          forbiddenAggregators
          allowedDuplicateRepos
          maxFlakeFalseSources
          ;
      };

  formatFindings =
    {
      findings,
      lockFile ? null,
    }:
    if findings == [ ] then
      ""
    else
      let
        header =
          if lockFile != null then
            "Error: flake.lock hygiene check failed for ${toString lockFile}:"
          else
            "Error: flake.lock hygiene check failed:";
        lines = map (f: "- [${f.code}] (${f.node}) ${f.message}") findings;
      in
      lib.concatStringsSep "\n" ([ header ] ++ lines);

  mkFlakeLockHygieneCommand =
    {
      lockFile,
      allowedDevInputs ? [ ],
      forbidAggregators ? true,
      forbiddenAggregators ? defaultForbiddenAggregators,
      allowedDuplicateRepos ? [ ],
      maxFlakeFalseSources ? defaultMaxFlakeFalseSources,
    }:
    let
      result = checkLockFile {
        inherit
          lockFile
          allowedDevInputs
          forbidAggregators
          forbiddenAggregators
          allowedDuplicateRepos
          maxFlakeFalseSources
          ;
      };
      message = formatFindings {
        inherit lockFile;
        inherit (result) findings;
      };
    in
    if result.ok then
      ''
        echo "OK: root flake.lock passed hygiene checks" > "$out"
      ''
    else
      ''
        printf '%s\n' ${lib.escapeShellArg message} >&2
        exit 1
      '';

  mkFlakeLockHygieneCheck =
    {
      pkgs,
      lockFile,
      name ? "flake-lock-hygiene",
      allowedDevInputs ? [ ],
      forbidAggregators ? true,
      forbiddenAggregators ? defaultForbiddenAggregators,
      allowedDuplicateRepos ? [ ],
      maxFlakeFalseSources ? defaultMaxFlakeFalseSources,
    }:
    pkgs.runCommand name { } (mkFlakeLockHygieneCommand {
      inherit
        lockFile
        allowedDevInputs
        forbidAggregators
        forbiddenAggregators
        allowedDuplicateRepos
        maxFlakeFalseSources
        ;
    });
in
{
  inherit
    defaultDevInputRepos
    defaultForbiddenAggregators
    defaultMaxFlakeFalseSources
    duplicateInfraSpecs
    checkLockData
    checkLockFile
    formatFindings
    mkFlakeLockHygieneCommand
    mkFlakeLockHygieneCheck
    ;
}
