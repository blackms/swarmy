{
  # `nix run github:koorchik/swarmy` or `nix profile install github:koorchik/swarmy`: built from
  # this checkout with nixpkgs' Rust, the man page and shell completions installed.
  description = "Real-time analytics dashboard for coding agents (Claude Code, Antigravity, Codex)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAll = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      cargo = builtins.fromTOML (builtins.readFile ./Cargo.toml);
    in
    {
      packages = forAll (pkgs: rec {
        swarmy = pkgs.rustPlatform.buildRustPackage {
          pname = "swarmy";
          inherit (cargo.package) version;
          src = pkgs.lib.cleanSourceWith {
            src = self;
            # The README media and the tools are not needed to build.
            filter =
              path: _type:
              let
                rel = pkgs.lib.removePrefix (toString self + "/") (toString path);
              in
              !(pkgs.lib.hasPrefix "docs" rel || pkgs.lib.hasPrefix "tools" rel);
          };
          cargoLock.lockFile = ./Cargo.lock;
          # nixpkgs' SQLite instead of the bundled copy, as distributions build it.
          buildNoDefaultFeatures = true;
          buildInputs = [ pkgs.sqlite ];
          nativeBuildInputs = [
            pkgs.installShellFiles
            pkgs.pkg-config
          ];
          # The tests run in CI on Linux, macOS and Windows; a Nix build only builds.
          doCheck = false;
          postInstall = pkgs.lib.optionalString (pkgs.stdenv.buildPlatform.canExecute pkgs.stdenv.hostPlatform) ''
            $out/bin/swarmy man > swarmy.1
            installManPage swarmy.1
            installShellCompletion --cmd swarmy \
              --bash <($out/bin/swarmy completions bash) \
              --zsh <($out/bin/swarmy completions zsh) \
              --fish <($out/bin/swarmy completions fish)
          '';
          meta = {
            inherit (cargo.package) description homepage;
            license = with pkgs.lib.licenses; [
              mit
              asl20
            ];
            mainProgram = "swarmy";
            platforms = systems;
          };
        };
        default = swarmy;
      });
    };
}
