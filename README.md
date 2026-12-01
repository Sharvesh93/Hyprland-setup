# Minimal Arch

A clean, minimal Arch Linux desktop built around **Hyprland** and a **QuickShell Dynamic Island** interface with liquid-glass styling, dynamic **Matugen** themes, **Rofi**, **Zsh**, **Neovim** (LazyVim), **Hyprlock**, and **Hypridle**.

---

## Features

- **Hyprland**: Wayland tiling compositor with blur, window rules, and modular Lua config.
- **QuickShell Dynamic Island**: Centered floating status bar with Control Center, Wi-Fi, Bluetooth, Power, Theme, and Wallpaper panels.
- **Liquid-glass interface**: Translucent surfaces backed by Hyprland compositor blur across QuickShell, Rofi, SwayNC, Kitty, and Hyprlock.
- **Matugen themes**: Built-in presets (**Graphite**, **Minimal Monochrome**, **Nord**, **Catppuccin**, **Gruvbox Material**) and wallpaper-based color syncing.
- **Rofi**: Application launcher, clipboard history picker, and power menu.
- **Zsh**: Fast interactive shell setup with autosuggestions, syntax highlighting, and completions.
- **Neovim with LazyVim**: Preconfigured LazyVim editor with LSP, Treesitter, formatting, Telescope, and theme hot-reload.
- **Hyprlock**: Liquid-glass lock screen with battery status.
- **Hypridle**: Automatic screen dimming, locking, display sleep, and suspend.

---

## Installation

**Requirements**: Arch Linux (or an Arch-based distribution) with `git` and a regular non-root user with `sudo` access.

```bash
git clone https://github.com/Sharvesh93/Hyprland-setup.git
cd Hyprland-setup
./install.sh
```

Running `./install.sh` opens the interactive setup wizard:

1. **Fresh Installation**: Checks dependencies, backs up conflicting files, installs packages, configurations, wallpapers, and themes, and validates the setup.
2. **Install Configurations Only**: Deploys dotfiles and themes without installing system packages.
3. **Install Missing Dependencies**: Installs only missing packages and enables required services.
4. **Repair Installation**: Restores symlinks, fixes permissions, re-syncs configs, and re-runs validation.
5. **Exit**: Closes without making changes.

You can also run `./install.sh --non-interactive` (use `--help` to see all flags).

---

## Updating

To update your installed desktop:

```bash
cd Hyprland-setup
./update.sh
```

The updater checks your repository status, safely fetches remote updates without discarding uncommitted changes, previews affected components, backs up existing configs, installs newly added dependencies, updates configurations, runs migrations, and prints a completion summary.

---

## Uninstallation

To uninstall Minimal Arch safely:

```bash
cd Hyprland-setup
./uninstall.sh
```

Options in the uninstaller menu:

1. **Remove Desktop Configurations**: Backs up modified files and removes only Minimal Arch configs and hooks. Unrelated user configs and personal wallpapers are kept untouched.
2. **Remove Configurations and Installed Packages**: Optionally removes packages that Minimal Arch itself installed (never pre-existing user packages, shared dependencies, or protected system packages). Package removal is optional and requires confirmation after showing the exact package list.
3. **Remove Selected Components**: Removes only the components you choose.
4. **Restore Previous Configurations**: Restores a timestamped backup from `~/.config-backup/`.
5. **Exit**: Closes without making changes.

---

## Configurations

| Component | Purpose |
|---|---|
| Hyprland | Window manager |
| QuickShell | Desktop shell |
| Rofi | Application launcher |
| Zsh | Shell |
| Neovim | Editor |
| Matugen | Theme generation |
| Hyprlock | Lock screen |
| Hypridle | Idle management |

---

## Keybindings

Verified from `config/hypr/modules/keybindings.lua`:

- `SUPER + RETURN` — Terminal
- `SUPER + SHIFT + RETURN` — Browser
- `SUPER + E` — File manager
- `SUPER + SPACE` — Application launcher
- `SUPER + SHIFT + SPACE` — Theme switcher
- `SUPER + TAB` — Wallpaper switcher
- `SUPER + G` — Quick Settings (Control Center)
- `SUPER + O` — Notification center
- `SUPER + V` — Clipboard history
- `PRINTSCREEN` — Area screenshot
- `SUPER + SHIFT + S` — Area screenshot
- `SUPER + PRINTSCREEN` — Full-screen screenshot
- `SUPER + U` — Mirror laptop display to `HDMI-A-1`
- `SUPER + L` — Lock screen
- `SUPER + ESC` — Power menu
- `SUPER + M` — Exit Hyprland
- `SUPER + W` — Close window
- `SUPER + F` — Fullscreen
- `SUPER + Y` — Toggle floating
- `SUPER + P` — Toggle pseudo-tile
- `SUPER + J` — Toggle split layout
- `SUPER + Left / Right / Up / Down` — Move focus
- `SUPER + SHIFT + Left / Right / Up / Down` — Swap windows
- `SUPER + Left-Click / Right-Click` (drag) — Move / resize window
- `SUPER + 1..0` — Switch workspace (`1..10`)
- `SUPER + SHIFT + 1..0` — Move window to workspace (`1..10`)
- `SUPER + Scroll` — Cycle workspaces
- `XF86Audio*` / `XF86MonBrightness*` — Volume, mute, media playback, and screen brightness

---

## Troubleshooting

- **Status bar does not appear or looks unblurred**: Log out and back in cleanly so Hyprland loads all session rules and starts QuickShell.
- **No blur behind the Dynamic Island**: Ensure compositor blur is enabled and reload Hyprland with `hyprctl reload`.
- **Two status bars appear on Omarchy**: Re-run `./install.sh --only-configs --mode preserve` or run `omarchy toggle bar on` and reload Hyprland.
- **Fonts look condensed or icons are missing**: Install `inter-font` and `ttf-jetbrains-mono-nerd`, then run `fc-cache -f`.
- **Theme changes did not apply everywhere**: Run `~/.local/bin/theme-ctl init` and check the output for errors.
- **Need to undo a recent install or update**: Run `./uninstall.sh` and choose **Restore Previous Configurations**.
- **Check installation log**: View `~/.local/state/minimal-arch/install.log`.
