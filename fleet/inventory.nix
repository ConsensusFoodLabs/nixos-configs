# Fleet inventory — the source of truth for who exists and what they hold.
#
# Plain data, no module logic. Everything derives from this file: accounts,
# administrator rights, home-manager wiring, and which nixosConfigurations
# exist at all (docs/decisions.md D3, D13). The exception is `macs` at the
# bottom, which is a record and nothing else (D43).
#
# Tight review applies here. In particular `admin` grants root: it is set in
# this file, never in a developer's own file (D12).
#
# No hardware serial numbers. Those live in the private asset register, joined
# to this repository by hostname (D13).
#
# sshKeys are PUBLIC keys. Public keys are not secret and belong in a public
# repository; they are what lets an administrator reach the shared `admin`
# account on any machine (D32). The matching private keys are held by each
# administrator and exist nowhere here.
{
  people = {
    oleg = {
      fullName = "Oleg Mingalev";
      email = "oleg@consensusfoods.com";
      admin = true;
      active = true;
      sshKeys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILeHE4zujO3NvY/N8kVjXE2BigvMuWdfHHtOb6n2dPDI oleg@consensusfoods.com fleet admin"
      ];
    };

    # `admin` means fleet administrator: root on every NixOS laptop (D12). It
    # says nothing about rights on a Mac, where the person at the keyboard is
    # a local administrator of that one machine either way (D43).
    wan = {
      fullName = "Wan Chen";
      email = "wan@consensusfoods.com";
      admin = false;
      active = true;
    };
  };

  # NixOS laptops, built from this repository. Every entry here becomes a
  # nixosConfiguration (D3) and is offered by fleet-install and
  # fleet-mksecrets.
  devices = {
    # hostname = { model; assignedTo; profile; desktop ? "gnome"; }
    #
    # `desktop` picks the session the machine boots into. It is here rather
    # than in anyone's home configuration because a desktop brings its own
    # screen locking with it, and screen locking is a security control that
    # light review must not be able to remove (D14). Each value in
    # modules/desktop declares its own locking; adding a third means
    # declaring locking for it too.
    "x1c-oleg" = {
      model = "thinkpad-x1c-gen14";
      assignedTo = "oleg";
      profile = "engineering";
      desktop = "i3";
      timezone = "Europe/London";
    };
  };

  # Macs, recorded here and configured elsewhere. Nothing in this repository
  # reads this set: these machines are managed by Apple Business, and the
  # entry exists so that "who holds which laptop" has one answer for the whole
  # fleet rather than one per platform (D43, docs/macos.md).
  #
  # It is a separate set rather than a flag on `devices` so that nothing which
  # walks `devices` can mistake a Mac for a machine it should build, install
  # or mint disk credentials for.
  #
  # hostname = { model; assignedTo; }
  macs = {
    # Named for where it is going. It is with oleg while the Mac setup is
    # tested, until about mid-January 2027, and is then erased and handed to
    # Igor Grigoriev — who is added to `people` in the pull request that
    # changes `assignedTo`.
    "mba-igor" = {
      model = "macbook-air-13-m5";
      assignedTo = "oleg";
    };

    "mba-wan" = {
      model = "macbook-air-13-m5";
      assignedTo = "wan";
    };
  };
}
