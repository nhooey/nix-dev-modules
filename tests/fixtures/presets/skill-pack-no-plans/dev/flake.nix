{
  description = "Skill-pack dev partition fixture without plans";

  inputs = {
    dev-nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    dev-flake-parts.url = "github:hercules-ci/flake-parts";
    dev-systems.url = "github:nix-systems/default";
  };

  outputs = _: { };
}
