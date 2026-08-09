# Keybinds

> **The shortcut to remember:** Press **`Mod+Shift+?`** anywhere to open the searchable keybind menu. Search by application, action, or key instead of memorizing this page.

`Mod` means the Super/Windows key. The searchable menu uses YAD when available and falls back to a browser or Niri's built-in overlay. Press `Mod+Ctrl+Shift+?` to open the built-in overlay directly. Niri names the physical `?` key `Slash` in its KDL configuration, so the underlying bindings are `Mod+Shift+Slash` and `Mod+Ctrl+Shift+Slash`.

## Discover keybinds

| Binding | Action |
|---|---|
| **`Mod+Shift+?`** | **Open the searchable keybind menu** |
| `Mod+Ctrl+Shift+?` | Open Niri's built-in keybind overlay |

With the optional keybind creator installed, press `Mod+Space` and search for **Add custom keybind**. Choose a chord, then select a Niri action, Noctalia command, installed application, or custom command. The utility backs up and writes only `~/.config/niri/user/keybinds.kdl`, validates the complete configuration, and reloads Niri.

## Noctalia and applications

| Binding | Action |
|---|---|
| `Mod+Space` | Toggle launcher |
| `Mod+S` | Toggle settings |
| `Mod+,` | Notifications |
| `Mod+Ctrl+,` | Dismiss active notifications |
| `Mod+Shift+,` | Clear notification history |
| `Mod+Shift+Space` | Toggle bar |
| `Mod+Shift+N` | Night light |
| `Mod+Esc` | Session menu |
| `Mod+Shift+O` | Lock |
| `Mod+P` | Cycle power profile |
| `Mod+Shift+W` | Wallpaper picker |
| `Mod+Ctrl+Space` | Random wallpaper |
| `Mod+Return` | Terminal |
| `Mod+B` | Default browser |
| `Mod+E` | File manager through `xdg-open` |
| `Mod+N` | LazyVim |
| `Mod+Shift+C` | btop |
| `Mod+Shift+Ctrl+Q` | Restart Noctalia |

Media and brightness hardware keys are routed through Noctalia.

## Windows, layout, and workspaces

| Binding | Action |
|---|---|
| `Mod+W` | Close |
| `Mod+O` | Overview |
| `Mod+H/J/K/L` or arrows | Focus direction |
| `Mod+Ctrl+H/J/K/L` or arrows | Move direction |
| `Mod+[` / `Mod+]` | Consume or expel |
| `Mod+\` / `Mod+Shift+\` | Consume into or expel from column |
| `Mod+Ctrl+T` | Toggle floating |
| `Mod+T` | Switch floating/tiling focus |
| `Mod+F` | Maximize column |
| `Mod+Shift+F` | Fullscreen |
| `Mod+R` | Cycle column width |
| `Mod+Shift+R` | Cycle window height |
| `Mod+C` | Center column |
| `Mod+-` / `Mod+=` | Adjust width |
| `Mod+Shift+-` / `Mod+Shift+=` | Adjust height |
| `Mod+1` … `Mod+9` | Focus numbered workspace |
| `Mod+Ctrl+1` … `Mod+Ctrl+9` | Move column to workspace |
| `Mod+Tab` | Previous workspace |
| `Mod+Shift+arrows` | Focus monitor |
| `Mod+Shift+Ctrl+arrows` | Move column to monitor |
| `Mod+Shift+H/J/K/L` | Focus monitor |
| `Mod+Shift+Ctrl+H/J/K/L` | Move column to monitor |
| `Mod+Shift+Ctrl+Alt+arrows` or H/J/K/L | Move workspace to monitor |
| `Mod+Home` / `Mod+End` | Focus first / last column |
| `Mod+Ctrl+Home` / `Mod+Ctrl+End` | Move column first / last |
| `Mod+Alt+arrows` | Adjust column width / window height |
| `Mod+horizontal wheel` | Focus column horizontally |
| `Mod+Ctrl+horizontal wheel` | Move column horizontally |
| `Print`, `Ctrl+Print`, `Alt+Print` | Area, screen, or window screenshot |
| `Ctrl+Alt+Delete` | Quit Niri |

`Mod+Alt+T` toggles the optional transparency fragment. `Mod+Alt+C` toggles rapid screenshot mode; while enabled, `Mod+MouseRight` starts an area screenshot that is not saved to disk. Toggle state is kept in the protected user layer.
