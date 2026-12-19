# home-manager additions for a Mac, on top of modules/home-common.nix.
#
# Part of the nix-darwin spike (D45).
{ lib, pkgs, ... }:

{
  # macOS opens zsh. home-common enables bash only, and the prompt and direnv
  # hook into whichever shells home-manager manages — so without this they
  # are installed and never loaded.
  programs.zsh.enable = lib.mkDefault true;

  # home-common sets this to null, because on NixOS the binary comes from the
  # system baseline. Here it has to be a package for two reasons: there is no
  # such baseline on a Mac, and home-manager's jujutsu module reads the
  # package's version on macOS to decide where the config file goes, and
  # fails to evaluate on null.
  programs.jujutsu.package = pkgs.jujutsu;
}
