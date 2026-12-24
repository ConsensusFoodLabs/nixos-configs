# The shared `admin` account, on every Mac.
#
# The Mac half of modules/fleet/admin.nix (D32, D46): an account that the
# SSH keys of every active administrator in the inventory open, and nothing
# else does. It is how an administrator gets into a Mac they are not sitting
# at.
#
# Where it differs from the NixOS one, and why:
#
#   - This module makes the account itself, after the switch, and nix-darwin
#     is not told to. macOS does not let a switch with no person behind it
#     create an account, and nix-darwin answers that by failing the whole
#     switch before it starts. Here it is said and skipped, and the account
#     arrives with the first fleet-update someone types.
#   - It has no password at all. There is no provisioned secret for a Mac to
#     derive one from, and an account made by sysadminctl is not to be
#     trusted to have none, so this module removes whatever it has and checks.
#   - Its sudo rule is a file this module writes itself, after the switch,
#     and only once the account is seen to have no password. It cannot go
#     through the switch's own /etc step: macOS refuses that under
#     /etc/sudoers.d when the switch has no person behind it, and a refusal
#     there fails the whole switch (see modules/darwin/default.nix).
#   - It is not a macOS administrator. It is in no group but the one that
#     Remote Login asks for, and root comes from the sudo rule alone.
#   - Nobody else gets in over SSH. On a Mac the person owns their account
#     and its password; a listening sshd that takes either is not what this
#     is for.
#
# Part of the nix-darwin spike (D45). It has worked on one Mac, applied by a
# fleet-update typed there, when nix-darwin still made the account. The
# unattended first switch then met it on a second Mac and was stopped, which
# is why the account is made here now. That has run on the second Mac: the
# unattended switch was refused the account and finished, and a fleet-update
# there made it (docs/macos.md).
{ lib, pkgs, inventory, hostname, ... }:

let
  admins = lib.filterAttrs (_: p: p.admin && p.active) inventory.people;

  # Public keys only, and the same list the NixOS laptops take, so that
  # being an administrator means the same machines everywhere.
  adminKeys = lib.concatMap (p: p.sshKeys or [ ]) (lib.attrValues admins);

  # Clear of the accounts macOS hands out, which count up from 501.
  uid = 600;

  # Not under /Users: it is nobody's home in the sense Finder means.
  home = "/var/fleet-admin";

  sudoRule = pkgs.writeText "fleet-admin-sudoers" ''
    # Written by the fleet configuration (modules/darwin/admin.nix in
    # nixos-configs), not by hand. The `admin` account has no password and
    # is reached only with an administrator's SSH key.
    admin ALL=(ALL) NOPASSWD: ALL
  '';
in
{
  assertions = [
    {
      assertion = adminKeys != [ ];
      message = ''
        fleet/inventory.nix: no active administrator has an sshKeys entry, so
        '${hostname}' would have an admin account nobody can log into.
      '';
    }
  ];

  # Not in users.knownUsers, so nix-darwin neither creates this account nor
  # checks that it can (see the top of this file). What it still does with
  # this entry is write the keys to /etc/ssh/nix_authorized_keys.d/admin.
  users.users.admin = {
    inherit uid home;
    gid = 20; # staff
    openssh.authorizedKeys.keys = adminKeys;
  };

  # Remote Login, on. These laptops travel, so this is a listening service on
  # untrusted networks, with the cost D32 states for the NixOS ones. Keys
  # only, no root, and no account but this one.
  services.openssh.enable = true;
  services.openssh.extraConfig = ''
    PasswordAuthentication no
    KbdInteractiveAuthentication no
    PermitRootLogin no
    AllowUsers admin
  '';

  # Runs last in a switch. Written so that nothing in it can fail the switch:
  # every step it cannot take is said and skipped.
  system.activationScripts.postActivation.text = ''
    fleet_admin() {
      local rule=/etc/sudoers.d/fleet-admin
      local found pw aa nobody

      found=$(/usr/bin/id -u admin 2> /dev/null) || found=
      if [ -z "$found" ]; then
        # macOS guards account changes, and this harmless one is how
        # nix-darwin asks whether they are allowed. In a switch someone
        # typed, asking again makes macOS put the question to that person.
        # In one nobody started there is nobody to ask.
        nobody=$(/usr/bin/dscl . -read /Users/nobody NFSHomeDirectory 2> /dev/null) || nobody=
        nobody=''${nobody#NFSHomeDirectory: }
        may_edit() {
          [ -n "$nobody" ] &&
            /usr/bin/dscl . -change /Users/nobody NFSHomeDirectory "$nobody" "$nobody" > /dev/null 2>&1
        }
        if ! may_edit; then
          if [ "$(/bin/launchctl managername 2> /dev/null)" = Aqua ]; then
            /usr/bin/tccutil reset SystemPolicySysAdminFiles > /dev/null 2>&1 || true
          fi
          if ! may_edit; then
            echo "fleet admin: macOS does not let this switch create accounts, so there is no admin account yet." >&2
            echo "fleet admin: expected when nobody started this switch; fleet-update from a terminal makes it." >&2
            return 0
          fi
        fi

        echo "fleet admin: creating the admin account" >&2
        # Its exit status says nothing: it is 0 when it fails too.
        /usr/sbin/sysadminctl -addUser admin -UID ${toString uid} -GID 20 \
          -fullName "Fleet administrator" -home ${home} -shell /bin/zsh > /dev/null 2>&1 || true
        found=$(/usr/bin/id -u admin 2> /dev/null) || found=
        if [ "$found" = "${toString uid}" ]; then
          /usr/bin/dscl . -create /Users/admin IsHidden 1 ||
            echo "fleet admin: could not hide the account from the login window" >&2
        fi
      fi
      if [ "$found" != "${toString uid}" ]; then
        echo "fleet admin: no admin account with uid ${toString uid} (found: ''${found:-none}); leaving sudo alone" >&2
        return 0
      fi

      if ! { /bin/mkdir -p ${home} && /usr/sbin/chown admin:staff ${home} && /bin/chmod 700 ${home}; }; then
        echo "fleet admin: could not prepare ${home}" >&2
      fi

      # macOS lets into Remote Login only the members of this group, when it
      # exists, and it does: it holds the Administrators group, which this
      # account is deliberately not in. Without this the key is accepted
      # and the connection closed.
      if /usr/bin/dscl . -read /Groups/com.apple.access_ssh > /dev/null 2>&1; then
        # By what it prints ("yes admin is a member of ..."), not by its
        # exit status, which is not written down anywhere.
        case "$(/usr/sbin/dseditgroup -o checkmember -m admin com.apple.access_ssh 2> /dev/null)" in
          yes*) ;;
          *)
            if ! /usr/sbin/dseditgroup -o edit -a admin -t user com.apple.access_ssh; then
              echo "fleet admin: could not add admin to com.apple.access_ssh; SSH will refuse it" >&2
            fi
            ;;
        esac
      fi

      # No password. An account made by sysadminctl without one is not
      # documented to have none, so take away whatever it was given: this is
      # the shape of macOS's own role accounts, and of root.
      /usr/bin/dscl . -create /Users/admin Password '*' > /dev/null 2>&1 || true
      /usr/bin/dscl . -delete /Users/admin AuthenticationAuthority > /dev/null 2>&1 || true
      /usr/bin/dscl . -delete /Users/admin ShadowHashData > /dev/null 2>&1 || true

      # And look, because the sudo rule below is root for whoever can become
      # this account. If it has, or might have, a password, there is no rule.
      pw=$(/usr/bin/dscl . -read /Users/admin Password 2> /dev/null) || pw=
      aa=$(/usr/bin/dscl . -read /Users/admin AuthenticationAuthority 2> /dev/null) || aa=
      case "$aa" in
        AuthenticationAuthority:*) aa=present ;;
        *) aa= ;;
      esac
      if [ "$pw" != "Password: *" ] || [ -n "$aa" ]; then
        echo "fleet admin: the account may have a password ($pw, authority ''${aa:-absent}); removing its sudo rule" >&2
        /bin/rm -f "$rule" 2> /dev/null || echo "fleet admin: could not remove $rule" >&2
        return 0
      fi

      if /usr/bin/cmp -s ${sudoRule} "$rule"; then
        return 0
      fi
      if ! /usr/sbin/visudo -cf ${sudoRule} > /dev/null 2>&1; then
        echo "fleet admin: the sudo rule does not parse; not installing it" >&2
        return 0
      fi
      if ! /usr/bin/install -m 0440 -o root -g wheel ${sudoRule} "$rule" 2> /dev/null; then
        echo "fleet admin: could not write $rule, so admin has no sudo yet." >&2
        echo "fleet admin: expected when nobody started this switch; fleet-update from a terminal writes it." >&2
      fi
      return 0
    }
    fleet_admin || echo "fleet admin: setup did not finish" >&2
  '';
}
