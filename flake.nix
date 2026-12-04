{
  description = "Dev shell and Linting";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    precommit = {
      url = "github:FredSystems/pre-commit-checks";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      precommit,
      ...
    }:
    let
      systems = precommit.lib.supportedSystems;

      inherit (nixpkgs) lib;

      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          overlays = [ precommit.overlays.rust ];
        };

      # The one Rust toolchain: the dev shell and the lint hooks.
      rustToolchainFor = system: (pkgsFor system).rust-bin.fromRustupToolchainFile ./rust-toolchain.toml;
    in
    {
      ##########################################################################
      ## PRE-COMMIT CHECKS
      ##########################################################################
      checks = lib.genAttrs systems (system: {
        pre-commit = precommit.lib.mkCheck {
          inherit system;
          src = ./.;

          # ── Feature toggles ─────────────────────────────
          check_rust = true;
          rustToolchain = rustToolchainFor system;

          # Rust-specific knobs (safe to leave here)
          enableXtask = false;
        };
      });

      ##########################################################################
      ## DEV SHELL
      ##########################################################################
      devShells = lib.genAttrs systems (
        system:
        let
          pkgs = pkgsFor system;
          chk = self.checks.${system}.pre-commit;
          corePkgs = chk.enabledPackages or [ ];
        in
        {
          default = pkgs.mkShell {
            buildInputs = [
              (rustToolchainFor system)
            ]
            ++ corePkgs
            ++ (with pkgs; [
              pre-commit
              check-jsonschema
              codespell
              typos
              nixfmt
              markdownlint-cli2
            ]);

            shellHook = ''
              ${chk.shellHook}
              alias pre-commit="pre-commit run --all-files"
            '';
          };
        }
      );
    };
}
