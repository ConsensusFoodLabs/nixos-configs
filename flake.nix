{
  description = "Consensus Food Labs — engineering laptop fleet";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Only darwinConfigurations uses this. A spike (D45).
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, disko, nix-darwin, ... }@inputs:
    let
      inherit (nixpkgs) lib;

      inventory = import ./fleet/inventory.nix;

      pkgs = nixpkgs.legacyPackages.x86_64-linux;

      # One nixosConfiguration per device in the inventory (D3). Adding a
      # machine is an inventory entry; this file does not change.
      mkDevice = hostname: device:
        lib.nixosSystem {
          system = "x86_64-linux";

          specialArgs = inputs // { inherit inventory hostname device; };

          modules = [
            disko.nixosModules.disko
            home-manager.nixosModules.home-manager

            ./modules/fleet
            ./profiles/base.nix
            ./hosts/${device.model}
            ./profiles/${device.profile}.nix
          ]
          # One optional file per machine, for the things that belong to a
          # single laptop rather than to its model, its profile or its owner
          # (D40). Most machines have none, and then this adds nothing.
          ++ lib.optional
            (builtins.pathExists (./machines + "/${hostname}.nix"))
            (./machines + "/${hostname}.nix")
          ++ [

            {
              networking.hostName = hostname;

              # What this machine was built from. "dirty" means it was built
              # from an uncommitted tree and cannot be traced to a source
              # state — that is the signal, not a curiosity (D8, D17).
              system.configurationRevision =
                self.rev or self.dirtyRev or "dirty";
            }
          ];
        };

      # One darwinConfiguration per Mac in the inventory. A spike (D45):
      # existing here puts nothing on a Mac. A configuration reaches one only
      # when someone installs Nix on it and runs darwin-rebuild, which has
      # been done on one test machine.
      mkMac = hostname: mac:
        nix-darwin.lib.darwinSystem {
          specialArgs = inputs // { inherit inventory hostname mac; };

          modules = [
            home-manager.darwinModules.home-manager
            ./modules/darwin
          ];
        };
    in
    {
      darwinConfigurations = lib.mapAttrs mkMac inventory.macs;

      nixosConfigurations = lib.mapAttrs mkDevice inventory.devices // {
        # One generic installer for the whole fleet: the machine's real
        # configuration is fetched during nixos-install, so nothing
        # host-specific is baked into the image.
        installer = lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = inputs;
          modules = [ ./hosts/installer.nix ];
        };
      };

      packages.x86_64-linux = {
        # Built locally; there is no CI (D8). One image for the whole fleet.
        installer-iso =
          self.nixosConfigurations.installer.config.system.build.isoImage;

        # Run on an administrator workstation to create a machine's encrypted
        # provisioning secrets: nix run .#fleet-mksecrets -- <hostname>
        fleet-mksecrets = pkgs.writeShellApplication {
          name = "fleet-mksecrets";
          runtimeInputs = with pkgs; [ coreutils git gnugrep jq nix sops ];
          text = builtins.readFile ./scripts/fleet-mksecrets;
        };

        # Lives on the installer image, not on a workstation. Exposed so that
        # `nix flake check` builds it and shellcheck sees it.
        fleet-install = import ./modules/installer/package.nix pkgs;

        # Writes the installer image and an administrator key to one stick.
        fleet-mkstick = pkgs.writeShellApplication {
          name = "fleet-mkstick";
          runtimeInputs = with pkgs; [
            coreutils
            dosfstools
            git
            gnugrep
            util-linux
          ];
          text = builtins.readFile ./scripts/fleet-mkstick;
        };

        # What a Mac runs to take its inventory hostname (D44). It is a
        # macOS script and nothing here executes it; it is a package so that
        # shellcheck sees it, and so that fleet-macnames ships the checked
        # copy from this revision rather than whatever is in a working tree.
        fleet-macname = pkgs.runCommand "fleet-macname"
          { nativeBuildInputs = [ pkgs.shellcheck ]; }
          ''
            shellcheck --shell=sh ${./scripts/macos/fleet-macname}
            install -Dm755 ${./scripts/macos/fleet-macname} $out/fleet-macname
          '';

        # Run on an administrator workstation to record a Mac's serial and to
        # build the archive that names the Macs:
        #   nix run .#fleet-macnames -- add <hostname>
        #   nix run .#fleet-macnames -- build
        fleet-macnames = pkgs.writeShellApplication {
          name = "fleet-macnames";
          runtimeInputs = with pkgs; [ coreutils gawk git gnugrep jq nix sops zip ];
          text = ''
            FLEET_MACNAME_SCRIPT=''${FLEET_MACNAME_SCRIPT:-${self.packages.x86_64-linux.fleet-macname}/fleet-macname}
          '' + builtins.readFile ./scripts/fleet-macnames;
        };

        # Destroys the key partition afterwards. Manual, never automatic (D29).
        fleet-wipe-key = import ./modules/installer/wipe-key.nix pkgs;

        # Installed on every machine; exposed here without a device baked in
        # so it is shellchecked and can be tested against a loop container.
        fleet-rotate-recovery = import ./modules/fleet/recovery-package.nix pkgs null;
      };

      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixpkgs-fmt;
    };
}
