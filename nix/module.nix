{ config, lib, pkgs, inputs ? {}, ... }:
let
  cfg = config.programs.niri-bootstrap;
in {
  options.programs.niri-bootstrap = {
    enable = lib.mkEnableOption "the Niri Bootstrap system integration";
    user = lib.mkOption { type = lib.types.str; description = "Regular desktop user."; };
    autologin = lib.mkEnableOption "Niri autologin (reduces physical-login security)";
  };

  config = lib.mkIf cfg.enable {
    programs.niri.enable = true;
    networking.networkmanager.enable = true;
    hardware.bluetooth.enable = true;
    services.upower.enable = true;
    services.power-profiles-daemon.enable = true;
    security.polkit.enable = true;
    services.greetd = lib.mkIf cfg.autologin {
      enable = true;
      settings.initial_session = {
        user = cfg.user;
        command = "${pkgs.niri}/bin/niri-session";
      };
    };
    environment.systemPackages = with pkgs; [
      alacritty btop curl ddcutil fd git jq neovim ripgrep unzip wl-clipboard wl-mirror xdg-utils yad
    ] ++ lib.optional (inputs ? noctalia) inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;
  };
}
