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
      cfg = config.nixDevModules.devFlakeInputShadowing;
    in
    {
      options.nixDevModules.devFlakeInputShadowing = {
        enable = lib.mkEnableOption "offline check rejecting bare root input names in dev/flake.nix";

        checkName = lib.mkOption {
          type = lib.types.str;
          default = "dev-flake-input-shadowing";
          description = "Attribute name created under perSystem checks.";
        };

        devFlakePath = lib.mkOption {
          type = lib.types.path;
          default = self + "/dev/flake.nix";
          description = "Path to the dev/flake.nix partition file to lint when present.";
        };
      };

      config = lib.mkIf cfg.enable {
        checks.${cfg.checkName} = moduleLib.devFlakeInputShadowing.mkDevFlakeInputShadowingCheck {
          inherit pkgs;
          inherit (cfg) devFlakePath;
          name = cfg.checkName;
        };
      };
    }
  );
}
