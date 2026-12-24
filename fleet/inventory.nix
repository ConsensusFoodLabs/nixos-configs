# Fleet inventory — the source of truth for who exists and what they hold.
#
# Plain data, no module logic. Everything derives from this file: accounts,
# administrator rights, home-manager wiring, and which nixosConfigurations
# exist at all (docs/decisions.md D3, D13). The exception is `macs` at the
# bottom, which is a record first: Apple Business manages those machines, not
# this repository (D43).
#
# Tight review applies here. In particular `admin` grants root: it is set in
# this file, never in a developer's own file (D12).
#
# No hardware serial numbers. Those live in the private asset register, joined
# to this repository by hostname (D13).
#
# sshKeys are PUBLIC keys. Public keys are not secret and belong in a public
# repository; they are what lets an administrator reach the shared `admin`
# account on any machine, NixOS laptop (D32) or Mac (D46). The matching
# private keys are held by each administrator and exist nowhere here.
{
  people = {
    oleg = {
      fullName = "Oleg Mingalev";
      email = "oleg@consensusfoods.com";
      admin = true;
      active = true;
      sshKeys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILeHE4zujO3NvY/N8kVjXE2BigvMuWdfHHtOb6n2dPDI oleg@consensusfoods.com fleet admin"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOoyf99zPK+J8iUYWQYlmfEpPCYRDGEQ+66p1LX59p7K oleg fleet-access"
      ];
    };

    # `admin` means fleet administrator: root on every NixOS laptop (D12),
    # and on every Mac that has its configuration applied (D46). It says
    # nothing about a person's rights on their own Mac, where whoever is at
    # the keyboard is a local administrator of that one machine either way
    # (D43).
    wan = {
      fullName = "Wan Chen";
      email = "wan@consensusfoods.com";
      admin = false;
      active = true;
    };

    igor = {
      fullName = "Igor Grigoriev";
      email = "igor@consensusfoods.com";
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

  # Macs, recorded here and managed elsewhere: by Apple Business, which is
  # where their security baseline lives. The entry exists so that "who holds
  # which laptop" has one answer for the whole fleet rather than one per
  # platform (D43, docs/macos.md).
  #
  # Two things read this set. fleet-macnames takes the hostnames from it
  # (D44). And each entry becomes a darwinConfiguration, which is a spike: it
  # reaches a Mac only if Apple Business has been told to install Nix for its
  # person, or someone does that by hand (D45, docs/macos.md).
  #
  # It is a separate set rather than a flag on `devices` so that nothing which
  # walks `devices` can mistake a Mac for a machine it should build, install
  # or mint disk credentials for.
  #
  # hostname = { model; assignedTo; localUser ? assignedTo; }
  #
  # `localUser` is the short name of the person's account on the Mac. Leave it
  # out: the account is to be created with the person's name from `people`,
  # and then there is nothing to say. It exists for a Mac whose account was
  # made under another name, since nothing here can rename one.
  macs = {
    # With oleg for testing through December 2026, under an account named
    # `mingaleg`, which is what `localUser` was first needed for. An erase was
    # sent to it on 2026-12-24, ahead of its going to Igor (docs/macos.md).
    "mba-igor" = {
      model = "macbook-air-13-m5";
      assignedTo = "igor";
    };

    "mba-oleg" = {
      model = "macbook-air-13-m5";
      assignedTo = "oleg";
    };

    "mba-wan" = {
      model = "macbook-air-13-m5";
      assignedTo = "wan";
    };
  };
}
