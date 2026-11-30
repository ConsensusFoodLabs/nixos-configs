# The i3 session, at the system level.
#
# i3 is a window manager and nothing else: everything a desktop environment
# would have brought with it has to be declared somewhere. The parts that are
# preference — bar, launcher, compositor, dotfiles — are in modules/home-i3,
# where a personal file overrides them. The parts that are not are here, split
# by what they do:
#
#   locking.nix    the screen locker, in the three halves it takes
#   displays.nix   monitors on hotplug, and the touchscreen that follows them
#   session.nix    the daemons a session needs in order to behave
#
# This file holds what is left: the window manager itself, the packages the
# session's own tools call, and the hardware knobs GNOME would have driven.
{ config, lib, pkgs, ... }:

let
  mapTouchscreen = pkgs.callPackage ./map-touch-to-panel.nix { };
in
{
  imports = [
    ./locking.nix
    ./displays.nix
    ./session.nix
  ];

  config = lib.mkIf (config.fleet.desktop == "i3") {
    services.displayManager.defaultSession = "none+i3";

    services.xserver.windowManager.i3 = {
      enable = true;
      # i3blocks, not i3status: the bar is configured in the owner's home
      # directory and its blocks are shipped from users/<name>/etc.
      extraPackages = with pkgs; [ i3blocks ];
    };

    environment.systemPackages = [
      mapTouchscreen
      pkgs.xinput
      # notify-send, so anything in the session can raise a notification.
      pkgs.dunst
      pkgs.libnotify
      # nm-applet's tray icon comes from the unit above, but the package
      # also carries nm-connection-editor, which the bar's network block
      # opens on click. Moving the unit here without the package took that
      # off PATH.
      pkgs.networkmanagerapplet
    ];

    # Brightness keys. acpilight provides an xbacklight-compatible command
    # that writes sysfs, which works on hardware where the X RANDR backlight
    # property does not exist. Users in `video` may use it.
    hardware.acpilight.enable = true;

    # Bluetooth tray applet. GNOME has its own; i3 has nothing.
    services.blueman.enable = true;

    # Pointing devices. On GNOME, mutter applies its own input settings and
    # ignores all of this. On i3 nothing does, so a touchpad behaves however
    # the X config generated from these options says — and where an option
    # is not set here, that is NixOS's default rather than libinput's. The
    # two disagree, and NixOS writes its own out explicitly, so libinput's
    # never gets a say.
    services.libinput = {
      enable = true;

      # Ignore the touchpad while the built-in keyboard is being typed on.
      # NixOS defaults this to off; libinput and GNOME both default it to on.
      # With it off and tap-to-click on (NixOS's default, left alone), a palm
      # or thumb brushing the pad mid-sentence is a click wherever the pointer
      # happens to be, and focus goes with it.
      #
      # libinput holds the pad off for 200 ms after a single keystroke and
      # 500 ms after several, and a touch that began inside that window stays
      # ignored until it lifts, so a resting palm does not wake up when the
      # typing stops. A key pressed while Ctrl, Alt or Super is held does not
      # count, which keeps Ctrl+click, Ctrl+scroll and window-manager
      # bindings immediate; pressing the pad down to click works throughout.
      # Only the built-in keyboard triggers it, never an external one.
      touchpad.disableWhileTyping = true;

      # No left+right = middle emulation on mice, the TrackPoint included.
      # NixOS defaults this to on; libinput defaults it to off for anything
      # with a real middle button, because emulation holds back every left or
      # right press by up to 50 ms while it waits to see whether the other
      # button follows. A mouse with no middle button keeps its emulation
      # regardless: libinput does not offer the switch there.
      #
      # Deliberately not set for the touchpad. There, turning emulation off
      # makes libinput carve a middle-click zone out of the bottom edge of
      # the pad, and a stray middle click on X11 is a paste.
      mouse.middleEmulation = false;
    };

    # The settings backend GTK and GNOME applications store their
    # preferences in. GNOME enables it; without it every such application
    # (gnome-screenshot, the file chooser, ...) runs on an in-memory
    # backend, warns about it on every start and forgets its settings on
    # exit.
    programs.dconf.enable = true;

    fonts.packages = with pkgs; [
      noto-fonts
      noto-fonts-color-emoji
      fira-code
      # Named by oleg's rofi themes and i3 bar. A Nerd Font, so the glyphs
      # the upstream themes use render instead of showing as boxes.
      nerd-fonts.jetbrains-mono
    ];
  };
}
