{
  inputs,
  self,
  ...
}:
{
  imports = [
    inputs.devshell.flakeModule
    inputs.treefmt-nix.flakeModule
  ];

  perSystem =
    { pkgs, lib, ... }:
    let
      # The test package's dependencies, which both the setup-hook and
      # composable-architecture checks use.
      tcaDeps = self.lib.fetchDeps pkgs {
        resolved = ../tests/fixtures/composable-architecture/Package.resolved;
      };
    in
    {
      checks = {
        # lib/pins.nix's unit tests, evaluated here; the build only
        # reports them, and fails if any differs from what it expects.
        unit =
          let
            failures = import ../tests/unit { inherit lib; };
          in
          pkgs.runCommand "swiftpm-nix-unit" { } (
            if failures == [ ] then
              "touch $out"
            else
              ''
                echo ${lib.escapeShellArg (builtins.toJSON failures)} >&2
                exit 1
              ''
          );

        # The hook's layout, checked with no Swift build, on every system.
        setup-hook = pkgs.callPackage ../tests/integration/setup-hook.nix {
          swiftpmDeps = tcaDeps;
        };

        # scripts/check.py's argument parsing and the nix commands it builds.
        tools =
          pkgs.runCommand "swiftpm-nix-tools"
            {
              nativeBuildInputs = [ pkgs.python3 ];
              src = lib.fileset.toSource {
                root = ../.;
                fileset = lib.fileset.unions [
                  ../scripts/check.py
                  ../tests/unit/test_check.py
                ];
              };
            }
            ''
              python3 -I "$src/tests/unit/test_check.py"
              touch "$out"
            '';
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        # The Composable Architecture as the test: 14 packages, swift-syntax
        # macros among them, built with only the dependencies from fetchDeps.
        composable-architecture = pkgs.callPackage ../tests/integration/composable-architecture.nix {
          swiftpmDeps = tcaDeps;
        };
      };

      # `nix fmt` runs treefmt; its `treefmt` check verifies the tree.
      treefmt = {
        projectRootFile = "flake.nix";
        programs.nixfmt.enable = true;
        programs.ruff-format.enable = true;
      };

      devshells.default = {
        name = "swiftpm-nix";
        packages = [
          pkgs.swift
          pkgs.swiftpm
        ];
        commands = [
          {
            category = "check";
            name = "check";
            help = "list, build or run the flake's checks (check --help)";
            command = ''${lib.getExe pkgs.python3} ${../scripts/check.py} "$@"'';
          }
          {
            category = "format";
            name = "fmt";
            help = "format every Nix and Python file with treefmt";
            command = ''nix fmt "$@"'';
          }
        ];
      };
    };
}
