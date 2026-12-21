{
  description = "VPN Connect, a macOS client for FortiGate SSL-VPN and Check Point (tomsozolins fork)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        inherit (pkgs) lib;

        tauriConf = lib.importJSON ./src-tauri/tauri.conf.json;
        version = "${tauriConf.version}-unstable-${builtins.substring 0 8 self.lastModifiedDate}";

        # TODO: Cargo 1.100 breaks tauri-build 2.5.6 (upstream .github/workflows/release.yml).
        # Before a nixpkgs update brings Cargo 1.100 or later, update tauri-build or pin Rust 1.99.
        vpnconnect = pkgs.rustPlatform.buildRustPackage {
          pname = "vpnconnect";
          inherit version;
          src = self;

          cargoRoot = "src-tauri";
          buildAndTestSubdir = "src-tauri";
          cargoHash = "sha256-6qKjdhdatKTsPp7Cuwao6r+Zie11DXfQSDo067HDlHc=";

          npmDeps = pkgs.fetchNpmDeps {
            name = "vpnconnect-npm-deps";
            src = self;
            hash = "sha256-X1+f8RJ8wo/T/sFVOmr+mVrZxgZ9JZoTKfmV+o8/gsw=";
          };

          nativeBuildInputs = [
            pkgs.cargo-tauri.hook
            pkgs.nodejs
            pkgs.npmHooks.npmConfigHook
            pkgs.jq
            pkgs.rcodesign
          ];

          env.CARGO_NET_OFFLINE = "true";

          # The bundle takes the Helper from src-tauri/target/release. The tauri hook later sets
          # CARGO_TARGET_DIR and --target, so build the front end and the Helper here, before it.
          postPatch = ''
            jq 'del(.build.beforeBuildCommand)' src-tauri/tauri.conf.json > tauri.conf.json.new
            mv tauri.conf.json.new src-tauri/tauri.conf.json
          '';

          preBuild = ''
            npm run build
            test -x src-tauri/target/release/vpnconnect-helper
          '';

          tauriBundleType = "app";

          # Some upstream tests need osascript and the login keychain, which the sandbox does not have.
          doCheck = false;

          postInstall = ''
            mkdir -p "$out/bin"
            ln -s "$out/Applications/VPN Connect.app/Contents/MacOS/vpnconnect" "$out/bin/vpnconnect"
          '';

          # The linker signs only the executable. Seal the bundle after strip.
          postFixup = ''
            rcodesign sign "$out/Applications/VPN Connect.app"
          '';

          meta = {
            description = "macOS client for FortiGate SSL-VPN and Check Point VPNs";
            homepage = "https://github.com/tomsozolins/vpnconnect";
            license = lib.licenses.mit;
            mainProgram = "vpnconnect";
            platforms = lib.platforms.darwin;
          };
        };
      in
      {
        packages = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
          inherit vpnconnect;
          default = vpnconnect;
        };

        checks = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
          default = vpnconnect;
        };

        devShells.default = pkgs.mkShell {
          packages = [
            pkgs.cargo
            pkgs.rustc
            pkgs.clippy
            pkgs.rustfmt
            pkgs.cargo-tauri
            pkgs.nodejs
          ];
          shellHook = ''
            export CARGO_HOME="$PWD/.cargo-home"
            export npm_config_cache="$PWD/.npm-cache"
          '';
        };
      }
    );
}
