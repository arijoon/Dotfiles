{
  config,
  lib,
  pkgs,
  pkgs-latest,
  zmx,
  herdr,
  pkgs-chromium,
  ...
}:
let
  inherit (builtins) readFile;
in
{
  home.username = "dsk";
  home.homeDirectory = "/home/dsk";

  armanConfig.mpv.enable = true;
  armanConfig.opentrack.enable = true;
  armanConfig.spotify.enable = true;
  armanConfig.hostNvidia.enable = true;
  armanConfig.ai.ralph.enable = true;
  armanConfig.ai.nixProject.enable = true;
  armanConfig.ai.opencode.enable = true;
  armanConfig.mouseDpi.enable = true;
  armanConfig.rootNix.flavour = "determinate";

  services.flameshot = {
    enable = true;
    package = pkgs-latest.flameshot.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ../patches/flameshot-x11-shm-span-desktop.patch ];
      nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs-latest.pkg-config ];
      buildInputs = old.buildInputs ++ [ pkgs-latest.libxcb ];
    });
  };

  programs.git = {
    signing = {
      format = "openpgp";
      signByDefault = true;
      key = "91704E358EC0018E8AC9E5F312124962221E4036";
    };

    settings.user.email = "arman@yaraee.net";
  };

  programs.gpg.enable = true;
  services.gpg-agent = {
    enable = true;
    pinentry.package = pkgs.pinentry-qt;
    defaultCacheTtl = 14400;
    maxCacheTtl = 28800;
  };

  services.ssh-agent.enable = true;
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings."*".AddKeysToAgent = "yes";
  };

  # Additional packages only on this machine
  home.packages =
    let
      scriptswithDeps = [
        (pkgs.writeShellApplication {
          name = "towebm";
          text = readFile "${../scripts}/towebm";
          runtimeInputs = [ pkgs.ffmpeg ];
        })
        (pkgs.writeShellApplication {
          name = "towebmnoaudio";
          text = readFile "${../scripts}/towebmnoaudio";
          runtimeInputs = [ pkgs.ffmpeg ];
        })
      ];
      latest = with pkgs-latest; [
        btop
        (librewolf.override {
          nativeMessagingHosts = [ keepassxc ];
        })
        keepassxc
        magic-wormhole
        rclone
        samba
        veracrypt
        vscode
      ];
    in
    with pkgs;
    [
      duf
      lazydocker
      lshw
      mtr
      ncdu
      termshark
      # zoxide
    ]
    ++ scriptswithDeps
    ++ latest
    ++ [
      zmx
      herdr
      pkgs-chromium.chromium
    ];

  home.file.".config/herdr/config.toml".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/home-manager/home-files/herdr/config.toml";

  programs.zsh.initContent = lib.mkOrder 1000 ''
    if command -v zmx &> /dev/null; then
      eval "$(zmx completions zsh)"
    fi
  '';

  xdg.configFile."pipewire/pipewire-pulse.conf.d/discord-block-source-volume.conf".text = ''
    pulse.rules = [
      {
        matches = [ { application.process.binary = "Discord" } ]
        actions = { quirks = [ block-source-volume ] }
      }
    ]
  '';
}
