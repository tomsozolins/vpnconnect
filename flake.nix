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

        cargoToml = lib.importTOML ./rust/Cargo.toml;
        version = "${cargoToml.workspace.package.version}-unstable-${builtins.substring 0 8 self.lastModifiedDate}";

        vpnconnect = pkgs.rustPlatform.buildRustPackage {
          pname = "vpnconnect";
          inherit version;
          src = self;

          cargoRoot = "rust";
          cargoHash = "sha256-5lSI+8S7WAT1FD3JMdRWV9YMAPx/S6SaMkNmni69uYI=";

          nativeBuildInputs = [
            pkgs.swift
            pkgs.swiftpm
            pkgs.xcbuild
            pkgs.rcodesign
            pkgs.perl
          ];

          # The sandbox has no codesign and no hdiutil. A deep sign would change the Helper after its hash is taken.
          postPatch = ''
            substituteInPlace macos/build.sh \
              --replace-fail 'codesign --force --sign -' 'rcodesign sign --shallow' \
              --replace-fail '[ "$config" = release ] || exit 0' 'exit 0'
          '';

          buildPhase = ''
            runHook preBuild
            sh macos/build.sh release
            runHook postBuild
          '';

          # Some upstream tests need osascript and the login keychain, which the sandbox does not have.
          doCheck = false;

          installPhase = ''
            runHook preInstall
            mkdir -p "$out/Applications" "$out/bin"
            app="macos/.build/app/release/VPN Connect.app"
            otool -l "$app/Contents/MacOS/vpnconnect" | sed -n 's|^ *path \(/nix/store/.*\) (offset.*|\1|p' |
              while read -r rpath; do
                install_name_tool -delete_rpath "$rpath" "$app/Contents/MacOS/vpnconnect"
              done
            rcodesign sign --shallow "$app"
            cp -R "$app" "$out/Applications/"
            ln -s "$out/Applications/VPN Connect.app/Contents/MacOS/vpnconnect" "$out/bin/vpnconnect"
            runHook postInstall
          '';

          # The Swift linker adds rpaths to the toolchain, which would put 7 GiB in the closure.
          allowedReferences = [
            "out"
            pkgs.libiconv
          ];

          # The app holds the hash of the signed Helper and refuses to install a changed one.
          dontFixup = true;
          doInstallCheck = true;
          installCheckPhase = ''
            app="$out/Applications/VPN Connect.app/Contents"
            hash="$(sha256sum < "$app/Resources/vpnconnect-helper")"
            grep -qF "''${hash%% *}" "$app/MacOS/vpnconnect"
            "$out/bin/vpnconnect" --version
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
          ];
          shellHook = ''
            export CARGO_HOME="$PWD/.cargo-home"
          '';
        };
      }
    );
}
