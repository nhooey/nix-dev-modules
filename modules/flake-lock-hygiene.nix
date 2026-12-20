{ moduleLib }:
{
  flake-parts-lib,
  self,
  ...
}:
{
  options.perSystem = flake-parts-lib.mkPerSystemOption (
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.nixDevModules.flakeLockHygiene;
      hygiene = moduleLib.flakeLockHygiene;
    in
    {
      options.nixDevModules.flakeLockHygiene = {
        enable = lib.mkEnableOption "offline root flake.lock hygiene check";

        checkName = lib.mkOption {
          type = lib.types.str;
          default = "flake-lock-hygiene";
          description = "Attribute name created under perSystem checks.";
        };

        lockFile = lib.mkOption {
          type = lib.types.path;
          default = self + "/flake.lock";
          description = "Path to the root flake.lock file to inspect.";
        };

        allowedDevInputs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Dev-only repository or lock node names explicitly allowed in root flake.lock.";
        };

        forbidAggregators = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to reject aggregator repositories listed in forbiddenAggregators.";
        };

        forbiddenAggregators = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = hygiene.defaultForbiddenAggregators;
          description = "Aggregator repository names rejected when forbidAggregators is true.";
        };

        allowedDuplicateRepos = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Infrastructure input identifiers or repository names allowed to appear more than once in root flake.lock.";
        };

        maxFlakeFalseSources = lib.mkOption {
          type = lib.types.nullOr lib.types.int;
          default = hygiene.defaultMaxFlakeFalseSources;
          description = "Maximum number of flake = false nodes allowed in root flake.lock, or null to disable the threshold.";
        };
      };

      config = lib.mkIf cfg.enable {
        checks.${cfg.checkName} = hygiene.mkFlakeLockHygieneCheck {
          inherit pkgs;
          inherit (cfg)
            lockFile
            allowedDevInputs
            forbidAggregators
            forbiddenAggregators
            allowedDuplicateRepos
            maxFlakeFalseSources
            ;
          name = cfg.checkName;
        };
      };
    }
  );
}
