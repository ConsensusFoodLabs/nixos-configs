# The shared developer baseline: what is on a machine before anyone installs
# anything.
#
# Not a restriction. Developers install what they need
# (docs/software-policy.md, D15); this is the set everyone gets so that nobody
# has to, and the place to add something that turns out to be broadly useful.
#
# A module rather than part of profiles/engineering.nix because a second
# profile would start by wanting exactly this list.
{ pkgs, ... }:

{
  # A dynamic loader at the path everything else on Linux expects.
  #
  # NixOS has no /lib64/ld-linux-x86-64.so.2, so a prebuilt binary that
  # was not built for Nix dies with "No such file or directory" — which is
  # about the least helpful error the kernel produces, since the file it
  # cannot find is the loader, not the binary you named. VS Code's
  # Remote-SSH server and a good number of extensions ship exactly such
  # binaries, as do language toolchains that download their own.
  #
  # This grants no privilege and forbids nothing: it makes something work
  # that developers can already do the long way round. D15 is explicit
  # that we do not try to prevent software being installed, so making the
  # normal case work is consistent with it rather than a retreat from it
  # (D35).
  #
  # The loader alone isn't enough: a prebuilt binary that finds it still
  # needs the shared libraries it links against, which NixOS doesn't put
  # anywhere the dynamic linker looks by default. This list is the
  # wiki.nixos.org/wiki/Python baseline — the libraries compiled Python
  # extensions (numpy, etc.) most often pull in.
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      zlib
      zstd
      stdenv.cc.cc
      curl
      openssl
      attr
      libssh
      bzip2
      libxml2
      acl
      libsodium
      util-linux
      xz
      systemd
    ];
  };

  # uv installs Python tools (`uv tool install`) under ~/.local/bin.
  environment.localBinInPath = true;

  # go installs binaries built with `go install` under $GOPATH/bin, which
  # defaults to ~/go/bin, and nothing else here adds that directory to PATH.
  # This mirrors environment.localBinInPath above (append, not replace)
  # rather than environment.sessionVariables.PATH, which would replace
  # PATH outright instead of appending to it.
  environment.extraInit = ''
    export PATH="$HOME/go/bin:$PATH"
  '';

  # See the `icu` comment below: its cgo bindings hardcode `-I`/`-l` flags
  # instead of using pkg-config, so the compiler/linker need to be pointed
  # at it explicitly.
  environment.variables = {
    CGO_CFLAGS = "-I${pkgs.icu.dev}/include";
    # cgo reads CXXFLAGS separately from CFLAGS for its .cpp files — without
    # this, C++ translation units in the same package still can't find the
    # headers CGO_CFLAGS above already points C files at.
    CGO_CXXFLAGS = "-I${pkgs.icu.dev}/include";
    CGO_LDFLAGS = "-L${pkgs.icu}/lib";

    # nixpkgs' own python3 has this patched in at build time, but uv's
    # standalone interpreters (`uv python install`) are unmodified
    # upstream builds: they look for a CA bundle at /etc/ssl/cert.pem,
    # which doesn't exist on NixOS, and their capath fallback
    # (/etc/ssl/certs) needs per-cert hashed symlinks NixOS doesn't
    # provide — only the single bundle file below. Without this, TLS
    # verification fails with "unable to get local issuer certificate".
    SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
  };

  environment.systemPackages = with pkgs; [
    # Two browsers on purpose. Firefox is the free default; Chrome is here
    # because web work needs testing against Blink and because several
    # things the team depends on are only supported there. Chrome is
    # unfree, so it also needs its allowlist entry in profiles/base.nix
    # (D20) — the two have to move together.
    firefox
    # --password-store is not cosmetic. Chrome picks its credential store
    # by sniffing the desktop environment, and under i3 it recognises
    # nothing and chooses "basic", which writes passwords in plaintext.
    # Naming the store explicitly is what makes gnome-keyring get used.
    # Correct under GNOME too, where it is what would be chosen anyway.
    (google-chrome.override {
      commandLineArgs = "--password-store=gnome-libsecret";
    })
    # Where the team actually talks. Unfree, so it also needs its
    # allowlist entry in profiles/base.nix (D20).
    slack
    # Microsoft's build, not vscodium: it is what people expect, and the
    # extension marketplace is the reason to use it. Also unfree (D20).
    vscode
    ripgrep
    fd
    jq
    bat
    btop
    tmux
    gnumake
    gh
    just
    just-lsp
    google-cloud-sdk

    # The AWS account is applied as code from the monorepo's infra/aws tree
    # (its flake pins the same three for the people who need exact versions).
    # OpenTofu rather than HashiCorp Terraform: same HCL, MPL rather than BSL,
    # so no allowlist entry in profiles/base.nix (D20).
    opentofu
    awscli2
    tflint

    # Pinned rather than plain `python3` because this nixpkgs's `python3`
    # still resolves to 3.13; naming the version gets us 3.14 explicitly.
    python314
    uv
    texliveFull

    # cgo shells out to a C compiler at build time — nix-ld above only helps
    # *running* prebuilt binaries, not compiling. Without this, `go build`/
    # `go install` on anything that pulls in a cgo dependency (clipboard
    # access, sqlite drivers, etc.) fails with "gcc: executable file not
    # found in $PATH".
    gcc
    go

    # go-icu-regex (a transitive dep of dolthub's go-mysql-server, used by
    # some of our tooling) cgo's straight against libicu with hardcoded
    # `-licuuc` etc. and no pkg-config, so — unlike the sqlite/clipboard
    # cgo deps gcc above already covers — it needs its headers and libs on
    # the compiler's/linker's default search paths, set via CGO_CFLAGS/
    # CGO_LDFLAGS below.
    icu

    # npm ships bundled with nodejs; there is no standalone npm package.
    nodejs

    # jujutsu is Apache-2.0; claude-code is unfree and has its allowlist
    # entry in profiles/base.nix (D20). Identity for both comes from the
    # inventory via modules/home-common.nix — shipping the binary without
    # it would leave jj refusing to commit until each person configured a
    # name by hand.
    jujutsu
    claude-code
  ];
}
