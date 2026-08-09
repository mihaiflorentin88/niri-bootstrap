{ config, lib, pkgs, inputs ? {}, ... }:
let
  cfg = config.programs.niri-bootstrap;
  root = ../.;
  keybindCreator = pkgs.runCommand "niri-bootstrap-add-keybind" {} ''
    install -Dm755 ${root + "/assets/bin/niri-bootstrap-add-keybind"} $out/bin/niri-bootstrap-add-keybind
  '';
  steamShortcuts = pkgs.runCommand "create-steam-desktop-shortcuts" {} ''
    install -Dm755 ${root + "/assets/bin/create-steam-desktop-shortcuts"} $out/bin/create-steam-desktop-shortcuts
  '';
  toml = pkgs.formats.toml {};
  pluginConfig = toml.generate "40-plugins.toml" {
    plugins = {
      auto_update = false;
      enabled = cfg.plugins;
      source = [
        { name = "official"; kind = "git"; location = "https://github.com/noctalia-dev/official-plugins"; enabled = true; }
        { name = "community"; kind = "git"; location = "https://github.com/noctalia-dev/community-plugins"; enabled = true; }
      ];
    };
  };
  wallpaperConfig = toml.generate "42-wallpapers.toml" {
    wallpaper = {
      enabled = true;
      directory = "${config.xdg.dataHome}/niri-bootstrap/wallpapers";
      default.path = "${config.xdg.dataHome}/niri-bootstrap/wallpapers/veiled-ring.jpg";
    };
  };
  hasPlugin = id: builtins.elem id cfg.plugins;
  tools = lib.optional (hasPlugin "blackbartblues/keymap") "keymap"
    ++ lib.optional (hasPlugin "nightwatch75/todo") "todo"
    ++ lib.optional (hasPlugin "noctalia/notes") "notes";
  pluginLayout = toml.generate "45-plugin-layout.toml" {
    bar.default = {
      start = [ "cpu" "ram" "cpu_temp" "network_rx" "network_tx" ]
        ++ lib.optional (hasPlugin "salemsayed/codexbar-meter") "codex";
      center = [ "workspaces" "notifications" "output_volume" "temp" ]
        ++ lib.optional (hasPlugin "alexander/mimir") "mimir"
        ++ [ "group:clock_weather" "group:connectivity" "media" "privacy" ];
      end = lib.optional (hasPlugin "dotnetrob/cat") "cat"
        ++ lib.optional (hasPlugin "noctalia/bongocat") "bongocat"
        ++ [ "group:tray_window" ]
        ++ lib.optional (tools != []) "group:tools"
        ++ [ "group:controls" "session" ];
      capsule_group = lib.optional (tools != []) {
        id = "tools"; members = tools; enabled = true; fill = "surface_variant"; opacity = 1.0; padding = 6.0;
      } ++ [
        { id = "tray_window"; members = [ "tray" "active_window" ]; enabled = true; fill = "surface_variant"; opacity = 1.0; padding = 6.0; }
        { id = "clock_weather"; members = [ "clock" "weather" ]; enabled = true; fill = "on_primary"; opacity = 1.0; padding = 6.0; }
        { id = "connectivity"; members = [ "bluetooth" "network" ]; enabled = true; fill = "surface_variant"; opacity = 1.0; padding = 6.0; }
        { id = "controls"; members = [ "caffeine" ] ++ lib.optional (hasPlugin "nomadcxx/gamer-mode") "gamer-mode" ++ [ "control-center" ]; enabled = true; fill = "surface_variant"; opacity = 1.0; padding = 6.0; }
      ];
    };
    widget = lib.optionalAttrs (hasPlugin "dotnetrob/cat") { cat.type = "dotnetrob/cat:cat"; }
      // lib.optionalAttrs (hasPlugin "noctalia/bongocat") { bongocat.type = "noctalia/bongocat:cat"; }
      // lib.optionalAttrs (hasPlugin "nightwatch75/todo") { todo.type = "nightwatch75/todo:todo"; }
      // lib.optionalAttrs (hasPlugin "noctalia/notes") { notes.type = "noctalia/notes:notes"; }
      // lib.optionalAttrs (hasPlugin "nomadcxx/gamer-mode") { gamer-mode.type = "nomadcxx/gamer-mode:gamermode"; }
      // lib.optionalAttrs (hasPlugin "salemsayed/codexbar-meter") { codex.type = "salemsayed/codexbar-meter:bar"; }
      // lib.optionalAttrs (hasPlugin "alexander/mimir") { mimir.type = "alexander/mimir:status"; }
      // lib.optionalAttrs (hasPlugin "blackbartblues/keymap") { keymap.type = "blackbartblues/keymap:widget"; };
  };
in {
  options.programs.niri-bootstrap = {
    enable = lib.mkEnableOption "Niri Bootstrap user configuration";
    keybindCreator = lib.mkEnableOption "the launcher-accessible protected Niri keybind creator";
    steamShortcuts = lib.mkEnableOption "the Steam desktop-shortcut generator";
    wallpapers = lib.mkOption { type = lib.types.bool; default = true; description = "Install the bundled wallpaper collection."; };
    plugins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "nomadcxx/gamer-mode" "blackbartblues/keymap" "nightwatch75/todo" "alexander/mimir"
        "dotnetrob/cat" "noctalia/bongocat" "8bury/mini-docker" "noctalia/notes"
        "salemsayed/codexbar-meter"
      ];
      description = "Noctalia v5 plugin ids to enable independently.";
    };
  };

  config = lib.mkIf cfg.enable {
    xdg.configFile."niri/config.kdl".source = root + "/config/niri/config.kdl";
    xdg.configFile."niri/cfg".source = root + "/config/niri/cfg";
    xdg.configFile."niri/noctalia.kdl".source = root + "/config/niri/noctalia.kdl";
    xdg.configFile."noctalia/10-base.toml".source = root + "/config/noctalia/10-base.toml";
    xdg.configFile."noctalia/20-theme.toml".source = root + "/config/noctalia/20-theme.toml";
    xdg.configFile."noctalia/30-bar.toml".source = root + "/config/noctalia/30-bar.toml";
    xdg.configFile."noctalia/40-plugins.toml".source = pluginConfig;
    xdg.configFile."noctalia/42-wallpapers.toml" = lib.mkIf cfg.wallpapers { source = wallpaperConfig; };
    xdg.configFile."noctalia/45-plugin-layout.toml".source = pluginLayout;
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
    xdg.dataFile."niri-bootstrap/wallpapers" = lib.mkIf cfg.wallpapers { source = root + "/assets/wallpapers"; };
    xdg.desktopEntries.niri-bootstrap-add-keybind = lib.mkIf cfg.keybindCreator {
      name = "Add custom keybind";
      genericName = "Niri Shortcut Creator";
      comment = "Create a protected custom Niri shortcut";
      exec = "${keybindCreator}/bin/niri-bootstrap-add-keybind";
      icon = "input-keyboard";
      categories = [ "Settings" "Utility" ];
      settings.Keywords = "Add;Custom;Keybind;Shortcut;Niri;Keyboard;";
    };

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
    home.activation.niriBootstrapSteamShortcuts = lib.mkIf cfg.steamShortcuts (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        marker="${config.xdg.stateHome}/niri-bootstrap/steam-shortcuts-initialized"
        if [ ! -e "$marker" ]; then
          mkdir -p "$(dirname "$marker")"
          ${pkgs.python3}/bin/python ${steamShortcuts}/bin/create-steam-desktop-shortcuts
          touch "$marker"
        fi
      ''
    );
    home.packages = [ pkgs.jq pkgs.wl-mirror pkgs.xdg-utils pkgs.yad ]
      ++ lib.optionals (cfg.keybindCreator || cfg.steamShortcuts) [ pkgs.python3 ]
      ++ lib.optional cfg.keybindCreator keybindCreator
      ++ lib.optional cfg.steamShortcuts steamShortcuts
      ++ lib.optional (inputs ? noctalia) inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;
  };
}
