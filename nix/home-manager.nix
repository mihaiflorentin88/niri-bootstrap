{ config, lib, pkgs, inputs ? {}, ... }:
let
  cfg = config.programs.niri-bootstrap;
  root = ../.;
in {
  options.programs.niri-bootstrap = {
    enable = lib.mkEnableOption "Niri Bootstrap user configuration";
  };

  config = lib.mkIf cfg.enable {
    xdg.configFile."niri/config.kdl".source = root + "/config/niri/config.kdl";
    xdg.configFile."niri/cfg".source = root + "/config/niri/cfg";
    xdg.configFile."niri/noctalia.kdl".source = root + "/config/niri/noctalia.kdl";
    xdg.configFile."noctalia/10-base.toml".source = root + "/config/noctalia/10-base.toml";
    xdg.configFile."noctalia/20-theme.toml".source = root + "/config/noctalia/20-theme.toml";
    xdg.configFile."noctalia/30-bar.toml".source = root + "/config/noctalia/30-bar.toml";
    xdg.configFile."noctalia/40-plugins.toml".source = root + "/config/noctalia/40-plugins.toml";
    xdg.configFile."noctalia/50-session.toml".source = root + "/config/noctalia/50-session.toml";
    xdg.configFile."noctalia/palettes".source = root + "/config/noctalia/palettes";
    xdg.configFile."nvim/init.lua".source = root + "/config/nvim/init.lua";
    xdg.configFile."nvim/lazyvim.json".source = root + "/config/nvim/lazyvim.json";
    xdg.configFile."nvim/stylua.toml".source = root + "/config/nvim/stylua.toml";
    xdg.configFile."nvim/lua/config".source = root + "/config/nvim/lua/config";
    xdg.configFile."nvim/lua/plugins".source = root + "/config/nvim/lua/plugins";
    xdg.configFile."nvim/lua/theme.lua".source = root + "/config/nvim/lua/theme.lua";
    xdg.configFile."nvim/syntax".source = root + "/config/nvim/syntax";
    xdg.configFile."btop/themes/noctalia.theme".source = root + "/config/btop/themes/noctalia.theme";
    xdg.dataFile."niri-bootstrap/wallpapers".source = root + "/assets/wallpapers";

    # Mutable extension points are created once. They are deliberately not
    # Home Manager store links, so rebuilds and flake updates never replace them.
    home.activation.niriBootstrapUserConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      mkdir -p \
        "$HOME/.config/niri/user" \
        "$HOME/.config/nvim/lua/user" \
        "$HOME/.config/noctalia" \
        "$HOME/.config/btop"

      for file in input layout autostart display keybinds rules hot-rules misc; do
        if [ ! -e "$HOME/.config/niri/user/$file.kdl" ]; then
          touch "$HOME/.config/niri/user/$file.kdl"
        fi
      done
      for file in options keymaps autocmds plugins; do
        if [ ! -e "$HOME/.config/nvim/lua/user/$file.lua" ]; then
          printf '%s\n' 'return {}' >"$HOME/.config/nvim/lua/user/$file.lua"
        fi
      done
      if [ ! -e "$HOME/.config/noctalia/90-user.toml" ]; then
        touch "$HOME/.config/noctalia/90-user.toml"
      fi
      if [ ! -e "$HOME/.config/btop/btop.user.conf" ]; then
        touch "$HOME/.config/btop/btop.user.conf"
      fi
      if [ ! -e "$HOME/.config/btop/btop.conf" ]; then
        cp ${root + "/config/btop/btop.defaults.conf"} "$HOME/.config/btop/btop.conf"
      fi
    '';
    home.packages = [ pkgs.jq pkgs.wl-mirror pkgs.xdg-utils pkgs.yad ]
      ++ lib.optional (inputs ? noctalia) inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;
  };
}
