{
  lib,
  pkgs,
  pkgs-latest,
  config,
  ...
}:
with lib;
let
  cfg = config.armanConfig.spotify;

  spotify-adblock = pkgs-latest.rustPlatform.buildRustPackage {
    pname = "spotify-adblock";
    version = "1.2.0-unstable-2026-08-14";
    src = pkgs-latest.fetchFromGitHub {
      owner = "abba23";
      repo = "spotify-adblock";
      rev = "0f1873638f5dd0ccd62741a518bbe4ccc7670cf9";
      hash = "sha256-zQiEByj/OjOMgy3JSjk3RyPAX//yYt/2s84f5Ok1uTI=";
    };
    patches = [ ./patches/spotify-adblock-config-env.patch ];
    cargoHash = "sha256-IZ1KCEV2tljCsdmNGZ53nE4PCxcVuGLL5sk9UYWZWK0=";
  };

  spotifyAdblockConfig = (pkgs.formats.toml { }).generate "spotify-adblock.toml" {
    denylist = [
      "https://.*-spclient\\.spotify\\.com/ads/.*"
      "https://.*-spclient\\.spotify\\.com/ad-logic/.*"
      "https://spclient\\.wg\\.spotify\\.com/ads/.*"
      "https://spclient\\.wg\\.spotify\\.com/ad-logic/.*"
      "https://spclient\\.wg\\.spotify\\.com/gabo-receiver-service/.*"
    ];
  };

  spotifyAdblocked = pkgs-latest.symlinkJoin {
    name = "spotify-adblocked";
    paths = [ pkgs-latest.spotify ];
    nativeBuildInputs = [ pkgs-latest.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/spotify \
        --prefix LD_PRELOAD : ${spotify-adblock}/lib/libspotifyadblock.so \
        --set SPOTIFY_ADBLOCK_CONFIG ${spotifyAdblockConfig} \
        --set-default RUST_LOG warn
    '';
  };
in
{
  options.armanConfig.spotify = {
    enable = mkEnableOption "Spotify with spotify-adblock preloaded";
  };

  config = mkIf cfg.enable {
    home.packages = [ spotifyAdblocked ];
  };
}
