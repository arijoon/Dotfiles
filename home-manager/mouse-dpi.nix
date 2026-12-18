{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.armanConfig.mouseDpi;
  mouseDpid = pkgs.callPackage ./mouse-dpid { };
in
{
  options.armanConfig.mouseDpi.enable = lib.mkEnableOption "the mouse-dpi panel readout of /run/mouse-dpid/state";

  config = lib.mkIf cfg.enable {
    home.packages = [
      (pkgs.writeShellApplication {
        name = "mouse-dpi";
        text = builtins.readFile ./scripts/mouse-dpi;
      })
      (pkgs.writeShellApplication {
        name = "mouse-dpid-install";
        text = ''exec /usr/bin/sudo ${mouseDpid}/bin/mouse-dpid-install "$@"'';
      })
      pkgs.plasma-applet-commandoutput
    ];
  };
}
