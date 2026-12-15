{
  description = "SwiftPM dependencies for Nix builds, fetched from the package's own Package.resolved";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ flake-parts, nixpkgs, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      # Explicit, not nix-systems/default, to leave out x86_64-darwin,
      # which nixpkgs-unstable doesn't build.
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];

      # Partition development-only outputs (`checks`, `devShells`, `formatter`)
      # into `./dev`, keeping `devshell` and `treefmt-nix` out of the root
      # flake inputs for downstream consumers.
      imports = [
        inputs.flake-parts.flakeModules.partitions
      ];

      partitionedAttrs = {
        checks = "dev";
        devShells = "dev";
        formatter = "dev";
      };

      partitions.dev = {
        extraInputsFlake = ./dev;
        module = ./dev/flake-module.nix;
      };

      flake.lib = import ./lib { inherit (nixpkgs) lib; };
    };
}
