# Personal configuration for oleg.
#
# Light review: this file is yours. Add tooling, change the shell, restyle the
# prompt, override anything the shared layers set.
#
# The layers underneath are chosen by the machine, not by this file (D38):
#   modules/home-common.nix   every developer
#   modules/home-i3           every user of a machine whose inventory entry
#                             says desktop = "i3"
#
# Both set their options with lib.mkDefault, so overriding one here is just
# setting it again — no mkForce needed. To use a different terminal, set
# home.sessionVariables.TERMINAL; to use a different i3 config, point
# home.file.".config/i3/config".source at your own.
#
# What does not belong here: anything security-relevant (screen locking,
# firewall, encryption, sudo, the polkit agent). Those live at the system
# level (D14), and administrator rights are granted in fleet/inventory.nix,
# not here (D12).
{ config, lib, pkgs, ... }:

let
  # An rclone FUSE mount as a user service.
  #
  # The remote itself is NOT configured here. `rclone config` writes OAuth
  # tokens to ~/.config/rclone/rclone.conf, which are credentials for a Google
  # account and so must never reach this repository — see the comment on
  # home.activation.rcloneMountpoints below.
  rcloneMount = { remote, dir, description }: {
    Unit = {
      Description = description;
      After = [ "network-online.target" ];
      Wants = [ "network-online.target" ];
    };
    Service = {
      Type = "notify";
      ExecStart = lib.concatStringsSep " " [
        "${pkgs.rclone}/bin/rclone mount"
        "${remote}: %h/cfoods/mnt/${dir}"
        "--vfs-cache-mode writes"
        "--vfs-cache-max-size 1G"
        # rclone shows every file as 0644 otherwise, and ssh refuses a
        # private key that anyone else could read — even here, where no
        # other user can reach the mount at all.
        "--file-perms 0600"
      ];
      # -z, lazy: a plain unmount fails while anything has a file or a
      # directory open in the mount, the process is then killed, and what is
      # left is a dead mountpoint that the restart refuses to mount over.
      ExecStop = "${pkgs.fuse3}/bin/fusermount3 -uz %h/cfoods/mnt/${dir}";
      Restart = "on-failure";
      RestartSec = "10s";
      # fusermount3 must be the setuid wrapper, not the store binary: an
      # unprivileged mount fails without it. programs.fuse installs it.
      Environment = "PATH=/run/wrappers/bin:${pkgs.fuse3}/bin";
    };
    Install.WantedBy = [ "default.target" ];
  };

  # i3blocks block for my desk lamp at home, through its web API. Built with
  # its tools rather than trusting PATH: nothing else here pulls in
  # xdg-open. See etc/i3blocks/dlight.sh.
  dlightBlock = pkgs.writeShellApplication {
    name = "dlight";
    runtimeInputs = with pkgs; [ curl jq xdg-utils util-linux ];
    text = builtins.readFile ./etc/i3blocks/dlight.sh;
  };
in
{
  # My own i3 configuration, replacing the conventional default from
  # modules/home-i3. That layer sets this with lib.mkDefault, so this plain
  # assignment wins with no mkForce (D38).
  #
  # What is different: named workspaces (web/code/term, an aux bank, plan and
  # social), a `go` mode on $mod+g for reaching them, non-standard focus keys,
  # and per-application workspace assignments.
  home.file.".config/i3/config".source = ./etc/i3/config;

  # The shared i3blocks bar plus my desk-lamp block, just before the clock.
  # Built from the shared config rather than copied, so it keeps following
  # it; the block itself joins the shared ones (that directory is linked file
  # by file).
  #
  # `.source`, not `.text`: home-manager turns `.text` into a `.source` set
  # with mkDefault, the same priority modules/home-i3 uses, and the two
  # conflict. A plain `.source` wins, like the i3 config above.
  home.file.".config/i3blocks/config".source = pkgs.writeText "i3blocks-config" (
    builtins.replaceStrings [ "[datetime]" ] [ "[dlight]\ninterval=10\n\n[datetime]" ]
      (builtins.readFile ../../modules/home-i3/etc/i3blocks/config)
  );
  home.file.".config/i3blocks/blocks/dlight".source = "${dlightBlock}/bin/dlight";

  # US as the base layout, Russian as a second one, switched by pressing both
  # Alt keys together (grp:alts_toggle).
  home.keyboard = {
    layout = "us,ru";
    options = [ "grp:alts_toggle" ];
  };

  # home.keyboard above is otherwise inert: home-manager only applies it via
  # a setxkbmap systemd user service defined in its xsession module, gated
  # behind this option. GDM starts the system-level "none+i3" session
  # (modules/desktop/i3), not home-manager's own — but that session already
  # runs graphical-session.target, which is the target that service is
  # WantedBy, so enabling this is enough to get it running without any
  # other effect (its ~/.xsession/~/.xprofile output is simply never
  # invoked, since nothing points GDM at them).
  xsession.enable = true;

  home.sessionVariables = {
    EDITOR = "vim";
    VISUAL = "vim";

    # The AWS CLI and OpenTofu pick their profile from this; without it every
    # call needs --profile. The profile itself (Google sign-in through IAM
    # Identity Center) is in ~/.aws/config, set up per monorepo/infra/aws/README.md.
    # A profile rather than [default] so that a second account later is an
    # explicit switch, never a bare call landing in the wrong one.
    AWS_PROFILE = "cfoods-sso";
  };

  home.packages = with pkgs; [
    # jujutsu and claude-code are not listed here: both are in the shared
    # baseline in modules/dev-toolchain.nix, so every machine gets them.
    telegram-desktop
    sox

    # A file manager. GNOME had Files; i3 has whatever you install. Terminal
    # rather than graphical, to match what this setup came from.
    yazi
    poppler-utils # PDF previews in yazi

    rclone

    # mpv already carries its own yt-dlp for playing a URL; the second entry
    # is for the command on its own.
    mpv
    yt-dlp
  ];

  # Lets mpv play what needs a login, with the cookies of the Chrome profile.
  # No cookie is in the file: it only says where yt-dlp should look.
  home.file.".config/mpv/mpv.conf".source = ./etc/mpv/mpv.conf;

  # Google Drive, mounted over FUSE.
  #
  # Both units fail until `rclone config` has created the remotes named here.
  # That step is deliberately manual and deliberately absent from this repo:
  # rclone stores OAuth refresh tokens in ~/.config/rclone/rclone.conf, and a
  # refresh token is a live credential for the whole Drive account. It stays
  # on the machine.
  home.activation.rcloneMountpoints =
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p "$HOME/cfoods/mnt/oleg" "$HOME/cfoods/mnt/shared"
    '';

  systemd.user.services.rclone-cfoods-oleg = rcloneMount {
    remote = "cfoods-oleg";
    dir = "oleg";
    description = "rclone mount: cfoods oleg Google Drive";
  };

  systemd.user.services.rclone-cfoods-shared = rcloneMount {
    remote = "cfoods-shared";
    dir = "shared";
    description = "rclone mount: cfoods shared Google Drive";
  };
}
