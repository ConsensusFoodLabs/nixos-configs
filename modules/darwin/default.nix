# Turns an entry in the inventory's `macs` into a nix-darwin configuration.
#
# A SPIKE (D45). It reaches a Mac whose person has been given the Nix
# install task in Apple Business (docs/macos.md), or one where someone
# applies it by hand, and no other. It is here to find out what Nix on a Mac
# costs, not because that has been decided.
#
# What this can never be: the Mac's security baseline. Disk encryption, the
# screen lock, the firewall, update deadlines, lock and erase belong to Apple
# Business (D43, docs/macos.md), which enforces them whether or not Nix is
# installed, running, or still on the disk. This file delivers tooling to a
# Mac that is already managed. Do not set a security control here: one that
# holds only while nix-darwin is active is not a control.
#
# The counterpart of modules/fleet, and deliberately much less. That module
# creates the account, grants sudo and owns the password; on a Mac the
# person's account is made by Setup Assistant and all of those belong to
# macOS.
#
# The one account this does create is `admin`, for administrators to reach
# the Mac over SSH (./admin.nix, D46). That is access for us, not a control
# on the person, and it too lasts only while nix-darwin is applied.
{ config, lib, pkgs, self, inventory, hostname, mac, ... }:

let
  owner = mac.assignedTo;

  person = inventory.people.${owner} or
    (throw "inventory: Mac '${hostname}' is assigned to '${owner}', who is not in people");

  # The short name of the macOS account, which is typed by a human in Setup
  # Assistant and which nothing here creates or can rename. The rule is that
  # it equals the person's name in the inventory; `localUser` is for the Mac
  # where that did not happen.
  account = mac.localUser or owner;

  # The same repository the NixOS laptops follow, written a second time
  # because modules/fleet is a NixOS module and cannot be imported here. If
  # this outlives the spike, the URL moves somewhere both can read (D7).
  flakeRef = "git+https://github.com/ConsensusFoodLabs/nixos-configs";
  target = "${flakeRef}#${hostname}";

  # The privileged half, as on NixOS: no arguments, fixed target. It sets its
  # own PATH rather than trusting what sudo passes through, because fetching
  # git+https needs a git binary and macOS ships only a stub that offers to
  # install Xcode's tools.
  doUpdate = pkgs.writeShellApplication {
    name = "fleet-do-update";
    runtimeInputs = [ pkgs.git ];
    text = ''
      # Nix itself is not ours to name by store path (see nix.enable below).
      # This is where its installer links it.
      export PATH="/nix/var/nix/profiles/default/bin:$PATH"

      # --refresh for the reason given in modules/fleet/fleet-update.nix: a
      # cached resolution of the branch would apply a stale revision and
      # report success.
      exec /run/current-system/sw/bin/darwin-rebuild switch --refresh \
        --flake ${lib.escapeShellArg target}
    '';
  };

  # Same verb as on the NixOS laptops. Unlike there, it asks for a password:
  # the person is a local administrator of their Mac (D43), so there is no
  # sudoers rule to write and nothing gained by writing one.
  fleetUpdate = pkgs.writeShellApplication {
    name = "fleet-update";
    runtimeInputs = [ ];
    text = ''
      echo "Updating ${hostname} from ${flakeRef}"
      echo
      exec /usr/bin/sudo ${doUpdate}/bin/fleet-do-update
    '';
  };
in
{
  imports = [ ./admin.nix ];

  assertions = [
    {
      assertion = inventory.people ? ${owner};
      message = ''
        fleet/inventory.nix: Mac '${hostname}' is assigned to '${owner}',
        who is not listed in people.
      '';
    }
  ];

  nixpkgs.hostPlatform = "aarch64-darwin";

  # The hostname is not set here. Apple Business sets it, from the same
  # inventory, on every Mac including the ones with no Nix (D44) — and
  # darwin-rebuild finds this configuration by that name.

  # What this Mac was built from, as on NixOS (D8, D17).
  system.configurationRevision = self.rev or self.dirtyRev or "dirty";

  # nix-darwin's own compatibility marker, an integer; not a macOS version.
  system.stateVersion = 6;

  # nix-darwin applies per-user settings as this account.
  system.primaryUser = account;

  # Declares where the account lives, which home-manager needs. It does not
  # create or manage the account: that would take users.knownUsers, which is
  # deliberately not set.
  users.users.${account}.home = "/Users/${account}";

  # Nix on a Mac is Determinate Nix, installed from Apple Business, because
  # that is the Nix that comes as a signed package device management can
  # push (D45). It runs its own daemon and owns /etc/nix/nix.conf, and
  # nix-darwin must be told to keep its hands off both or the two fight.
  #
  # The consequence is that no nix.* option can be set here. Flakes are on by
  # default in Determinate Nix, which is the only setting the NixOS side has
  # that a Mac needs. Anything further goes in /etc/nix/nix.custom.conf.
  nix.enable = false;

  # Nothing here may write under /etc/pam.d or /etc/sudoers.d as part of the
  # switch itself, which is what any option that puts a file in /etc does.
  # (./admin.nix writes one sudo rule after the switch, and survives being
  # refused.) macOS guards them with its privacy controls, as it does
  # /etc/fstab: being root is not enough, and a switch started by the
  # fleet-nix-install background task has no person behind it to be allowed
  # on behalf of (docs/macos.md). The first such switch died creating
  # /etc/pam.d/sudo_local; /etc/sudoers.d is expected to be refused the same
  # way and has not been tried.
  #
  # nix-darwin puts one file in each by default: an empty include for sudo's
  # PAM stack, and two lines that keep TERMINFO through sudo. Neither is worth
  # a switch that only works with someone at the keyboard, and how sudo
  # authenticates is device management's to say here, not this module's.
  security.pam.services.sudo_local.enable = false;
  security.sudo.keepTerminfo = false;

  # macOS's default shell. This is what puts the system profile on PATH in a
  # new terminal.
  programs.zsh.enable = true;

  # zsh has a builtin called `log`, which shadows macOS's /usr/bin/log — the
  # command for reading the system log. Apple's own /etc/zshrc disables the
  # builtin for that reason; nix-darwin replaces that file and does not, so
  # `log show ...` fails with "too many arguments". Found the first time
  # someone tried to read a log on the test Mac.
  programs.zsh.interactiveShellInit = "disable log";

  environment.systemPackages = [ fleetUpdate ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    extraSpecialArgs = { inherit inventory person; };

    # The shared layer the NixOS laptops get, then the Mac one. No personal
    # file: users/<name>/home.nix is written for a Linux desktop.
    users.${account}.imports = [
      ../home-common.nix
      ../home-darwin.nix
    ];
  };
}
