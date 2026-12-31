{
  description = "Dagu development shell and NixOS module";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { nixpkgs, self, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forEachSystem = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      # Only what the Makefile expects to find on the host. golangci-lint,
      # gotestsum, oapi-codegen and the protoc plugins are pinned in go.mod and
      # installed into .local/bin by their make targets; nixpkgs versions would
      # drift from what CI runs.
      devShells = forEachSystem (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.go_1_27
            pkgs.nodejs_22
            pkgs.pnpm_10
            pkgs.gnumake
            # Used by make proto and make certs.
            pkgs.curl
            pkgs.unzip
            pkgs.openssl
            # Used by test steps.
            pkgs.git
            pkgs.perl
          ];
        };
      });

      packages = forEachSystem (pkgs: {
        dagu = pkgs.callPackage ./nix/package.nix {
          # goreleaser-equivalent stamping; "dev" when the tree is dirty.
          version = self.shortRev or self.dirtyShortRev or "dev";
          commit = self.rev or self.dirtyRev or "";
        };
        default = self.packages.${pkgs.system}.dagu;
      });

      # NixOS module — system-independent. Injects the flake-built package as
      # a module argument so consumers need no specialArgs.
      nixosModules.default =
        { pkgs, ... }:
        {
          _module.args.dagu = self.packages.${pkgs.system}.dagu;
          imports = [ ./nix/module.nix ];
        };

      formatter = forEachSystem (pkgs: pkgs.nixfmt-tree);
    };
}
