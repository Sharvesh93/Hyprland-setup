<div align="center">

# Minimal Arch — Liquid Glass Edition

A cohesive, minimal **Arch Linux + Hyprland** desktop built around a **QuickShell Dynamic Island** interface, layered liquid-glass surfaces, **Matugen** dynamic theming, **LazyVim**, **Zsh**, **Kitty**, **Rofi**, **SwayNC**, **Hyprlock**, and **Hypridle**.

![Arch Linux](https://img.shields.io/badge/Arch%20Linux-1793D1?style=for-the-badge&logo=arch-linux&logoColor=white)
![Hyprland](https://img.shields.io/badge/Hyprland-Wayland-58E1FF?style=for-the-badge&logo=wayland&logoColor=white)
![QuickShell](https://img.shields.io/badge/QuickShell-Dynamic%20Island-b59790?style=for-the-badge)

</div>

---

## Features

- **Centered Floating Status Bar & Dynamic Island (QuickShell)** — Compact centered top pill containing only: Spider-Man vector launcher emblem, clock & date, Wi-Fi status, Bluetooth status, and battery status/percentage (no workspace clutter, no theme/wallpaper buttons in the visible bar). Clicking segments smoothly morphs the pill into **Quick Settings** (audio output, microphone, brightness, Wi-Fi, Bluetooth, DND, Night Light, Power Mode), **Wi-Fi**, **Bluetooth**, or **Power** panels with click-outside (`HyprlandFocusGrab`) and `Escape` dismissal.
- **Single-Bar Guarantee (Omarchy & Waybar Safe)** — On Omarchy systems, the installer and Hyprland autostart persistently enable Omarchy's `bar-off` toggle (`~/.local/state/omarchy/toggles/bar-off` + `omarchy-shell -q omarchy.bar syncHidden`), disable any legacy `waybar.service`, and launch our shell via `qs -n -p ~/.config/quickshell/shell.qml` so only one centered bar runs across reboots and installer reruns.
- **Liquid-Glass Visual System** — Multi-layered translucent surfaces (`GlassSurface.qml` at `0.30–0.42` alpha) with diagonal tonal transmission, convex top & bottom lens specular reflections, illuminated inner hairline rims, hollow outer shadow rings (unoccluded center), and Hyprland compositor backdrop blur (`BackgroundEffect.blurRegion`, `ignore_alpha = 0.08`, `vibrancy = 0.50`).
- **Atomic Theme Architecture (`theme-ctl`)** — Five built-in presets (**Horizon**, **Gruvbox Material**, **Nord**, **Catppuccin**, **Minimal Monochrome**), accessible via `Super + Shift + Space` or CLI. Switching themes atomically stages and applies wallpaper (via `awww` and `omarchy-theme-bg-set` when Omarchy shell is running), Matugen palette generation, QuickShell colors, Kitty, Rofi, SwayNC, GTK 3/4, Hyprland borders, Hyprlock, Neovim (`SIGUSR1`), and Zsh tokens. `ThemeService.qml` resolves `~/.local/bin/theme-ctl`, `PATH`, or repo `scripts/theme-ctl.sh`.
- **Modular Hyprland Lua Config** — Clean split across `config/hypr/modules/` (`monitor`, `env`, `input`, `look`, `animations`, `misc`, `window`, `window_rule`, `keybindings`, `autostart`).
- **Zsh + Kitty** — Lightweight native Zsh setup (cached `compinit`, `zsh-autosuggestions`, `zsh-syntax-highlighting`, `vcs_info` git prompt, `fzf`/`eza`/`zoxide` integration, live theme accent colors) without plugin-manager overhead.
- **Rofi & SwayNC** — Compact fuzzy-matching launcher, clipboard history picker (`cliphist`), power menu, and minimal notification center.
- **Hyprlock & Hypridle** — Theme-matched lock screen with battery indicator and configurable idle timeouts (dim, lock, DPMS off, suspend) respecting Wayland/DBus/systemd inhibitors.
- **Multi-Scenario Idempotent Installer** — Supports fresh Arch installs, existing Hyprland setups, customized setups (`--mode preserve`), repeated runs, dry-runs, and backup rollbacks.

---

## Repository Structure

```text
Hyprland-setup/
├── config/
│   ├── fastfetch/          # Fastfetch config
│   ├── fontconfig/         # Font aliases & subpixel rendering
│   ├── gtk-3.0/            # GTK3 settings & dynamic colors.css
│   ├── gtk-4.0/            # GTK4 settings & dynamic colors.css
│   ├── hypr/               # Modular Hyprland Lua config, hyprlock, hypridle
│   ├── kitty/              # Kitty terminal config
│   ├── matugen/            # Matugen config.toml & templates
│   ├── nvim/               # Neovim Lua config
│   ├── quickshell/         # Dynamic Island shell, services, components, panels
│   ├── rofi/               # Rofi config, clipboard & powermenu scripts
│   ├── swaync/             # Notification daemon config & liquid-glass CSS
│   ├── themes/             # Theme presets (Horizon, Gruvbox Material, Nord, Catppuccin, Minimal Monochrome) & wallpapers.json
│   └── zsh/                # Modular Zsh configuration & active theme colors
├── scripts/
│   ├── lib.sh              # Shared logging, OS & environment detection
│   ├── install-packages.sh # Pacman/AUR package & systemd service setup
│   ├── backup.sh           # Diff-aware backups & manifest restore
│   ├── install-configs.sh  # Scenario-aware config deployment
│   ├── install-nvim.sh     # Neovim/LazyVim detection, backup & installation
│   ├── install-wallpapers.sh # Non-destructive wallpaper install & theme init
│   ├── validate.sh         # Post-install validation checks
│   ├── theme-ctl.sh        # Centralized atomic theme & Matugen manager
│   └── wallpaper.sh        # Wallpaper switcher wrapper
├── Wallpapers/             # Curated wallpapers for presets & picker
├── install.sh              # Main multi-scenario installer
└── README.md
```

---

## Dependencies

Core packages managed by `scripts/install-packages.sh` (automatically split between `pacman` and AUR helper `paru`/`yay`):

- **Compositor & Session**: `hyprland`, `hyprlock`, `hypridle`, `hyprpolkitagent`, `hyprsunset`, `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk`, `xdg-utils`
- **Shell & Theming**: `quickshell`, `matugen`, `awww`, `rofi`, `swaync`, `libnotify`, `jq`, `python`
- **Terminal, Editor & CLI**: `kitty`, `zsh`, `zsh-autosuggestions`, `zsh-syntax-highlighting`, `neovim` (>= 0.11), `ripgrep`, `lazygit`, `tree-sitter-cli`, `nodejs`, `npm`, `unzip`, `curl`, `stylua`, `shfmt`, `shellcheck`, `eza`, `fzf`, `fd`, `zoxide`
- **Audio, Network, Power & Utilities**: `pipewire`, `pipewire-pulse`, `pipewire-alsa`, `wireplumber`, `networkmanager`, `nm-connection-editor`, `bluez`, `bluez-utils`, `blueman`, `power-profiles-daemon`, `brightnessctl`, `playerctl`, `grim`, `slurp`, `wl-clipboard`, `cliphist`
- **Fonts & GTK**: `ttf-iosevka-nerd`, `ttf-jetbrains-mono-nerd`, `noto-fonts`, `noto-fonts-emoji`, `nautilus`, `nwg-look`, `adwaita-icon-theme`, `adwaita-cursors`, `gnome-themes-extra`

---

## Installation

```bash
git clone https://github.com/Sharvesh93/Hyprland-setup.git
cd Hyprland-setup
chmod +x install.sh
./install.sh
```

### Supported Scenarios

| Scenario | Behavior |
|----------|----------|
| **Fresh Arch Linux** | Checks `/etc/arch-release`, installs missing `pacman`/AUR packages, enables `NetworkManager`, `bluetooth`, `power-profiles-daemon`, offers `chsh` to Zsh, installs configs & wallpapers, initializes **Horizon** theme, validates install. |
| **Existing Hyprland** | Detects existing configs, backs up modified directories to `~/.config-backup/<timestamp>/`, installs only missing packages, preserves unrelated user configs (including existing `~/.config/nvim` unless `--with-nvim` is passed). |
| **Customized / Riced Arch** | Use `--mode preserve` (or choose `[2]` at prompt) to keep existing config files untouched while adding missing files and appending an idempotent fenced source block to `~/.zshrc`. |
| **Repeated Runs** | Idempotent: skips already-installed packages, already-enabled services, unchanged config backups, and preserves your active theme selection. |

### Installer Options

```text
./install.sh [OPTIONS]
  --non-interactive     Run without prompts (safe defaults)
  --mode <mode>         auto | replace | preserve
  --nvim-mode <mode>    Neovim/LazyVim handling: auto | replace | preserve | skip
  --skip-packages       Skip package & service installation
  --only-configs        Install configs, wallpapers, and run validation only
  --with-nvim           Replace ~/.config/nvim with Minimal Arch LazyVim (after backup)
  --sync-nvim-plugins   Run headless LazyVim plugin sync after install
  --dry-run             Preview actions without modifying anything
  --no-reboot           Skip final reboot prompt
  --rollback <dir>      Restore a backup from ~/.config-backup/<timestamp>
```

---

## Keybindings

Defined in [keybindings.lua](config/hypr/modules/keybindings.lua) (terminal, browser, and file manager are auto-detected via [launch-app.sh](config/hypr/scripts/launch-app.sh); area screenshots via [screenshot.sh](config/hypr/scripts/screenshot.sh)):

| Keys | Action |
|------|--------|
| `Super + Return` | Open detected terminal (`kitty`, `ghostty`, `alacritty`, `foot`, etc.) |
| `Super + Shift + Return` | Open default web browser |
| `Super + E` | Open detected file manager (`nautilus`, `thunar`, `dolphin`, etc.) |
| `Super + W` | Close active window |
| `Super + Space` | Open Rofi application launcher |
| `Super + Shift + Space` | Toggle Dynamic Island **Theme Switcher** |
| `Super + Tab` | Toggle Dynamic Island **Wallpaper Switcher** |
| `Super + G` | Toggle Dynamic Island **Quick Settings** |
| `Print` / `Super + Shift + S` | Area screenshot to `~/Pictures/Screenshots` + clipboard |
| `Super + Print` | Fullscreen screenshot |
| `Super + L` | Lock screen (`hyprlock`) |
| `Super + Escape` | Rofi power menu |
| `Super + O` | Toggle SwayNC notification center |
| `Super + V` | Clipboard history (`cliphist` + Rofi) |
| `Super + F / Y / P` | Fullscreen / Toggle floating / Pseudo mode |

---

## Theme & Wallpaper Customization

### Switching Themes via CLI

```bash
~/.local/bin/theme-ctl list [--json]
~/.local/bin/theme-ctl apply nord
~/.local/bin/theme-ctl wallpaper ~/Pictures/Wallpapers/horizon.jpg
~/.local/bin/theme-ctl random-wallpaper
~/.local/bin/theme-ctl wallpapers-json
```

### Adding or Customizing a Theme

1. Create `config/themes/presets/<my-theme>/theme.json` (installed to `~/.config/themes/presets/<my-theme>/theme.json`) following any existing preset.
2. Add `<my-theme>` to `config/themes/presets.json`.
3. Place its wallpaper inside `~/Pictures/Wallpapers/`.
4. Apply with `theme-ctl apply <my-theme>` or click it in the Dynamic Island Theme Switcher (`Super + Shift + Space`).

### Adding Wallpapers (No QML Edits Required)

Drop any `.jpg`, `.jpeg`, `.png`, `.webp`, or `.bmp` image into `~/Pictures/Wallpapers/`. It is automatically discovered by `theme-ctl wallpapers-json` and appears in the QuickShell Wallpaper Switcher (`Super + Tab`). Optionally add a friendly title in `~/.config/themes/wallpapers.json`.

---

## Neovim (LazyVim)

Built on the official **LazyVim** distribution (`config/nvim/`) with modular specs in `lua/config/` and `lua/plugins/`. See [config/nvim/README.md](config/nvim/README.md) for the complete guide.

- **Visual Theme**: Dark charcoal & muted sage green defaults synced live with Matugen via `lua/generated/colors.lua` (`SIGUSR1` + `FocusGained` hot-reload, `<leader>uT` glass toggle).
- **UI & Productivity**: `snacks.nvim` (dashboard, smooth scroll, floating terminal `<C-\>` / `<leader>tt`, LazyGit `<leader>gg`), `lualine.nvim`, `bufferline.nvim`, `neo-tree.nvim` (`<leader>e`), `telescope.nvim` (`<leader>ff` / `<leader>fg`), `noice.nvim`, `which-key.nvim`, `gitsigns.nvim`, `grug-far.nvim` (`<leader>sr`), `todo-comments.nvim` (`<leader>ft`), `persistence.nvim`.
- **Languages & Tooling**: Python (`pyright`, `ruff`), JS/TS (`vtsls`, `prettier`), HTML (`html`), CSS (`cssls`), Lua (`lua_ls`, `stylua`), Bash (`bashls`, `shfmt`, `shellcheck`), JSON (`jsonls`), YAML (`yamlls`), Markdown (`marksman`, `markdownlint-cli2`), Dockerfile (`dockerls`, `docker_compose_language_service`), managed via `mason.nvim`, `conform.nvim`, `nvim-lint`, `nvim-treesitter`, and `blink.cmp`.
- **Installer Behavior**: Existing custom or LazyVim configs in `~/.config/nvim` are preserved by default in `--non-interactive` mode (or prompted interactively), and `~/.local/share/nvim` + `~/.local/state/nvim` plugin/Mason state are always preserved. Use `--with-nvim` to back up and deploy the Minimal Arch LazyVim config.

---

## Troubleshooting & Recovery

- **Check install log**: `~/.local/state/minimal-arch/install.log`
- **Re-run post-install validation**: `./scripts/validate.sh`
- **Theme switch failed / stuck**: `theme-ctl` stages outputs in a temporary directory and validates before committing, so failures leave the previous theme intact. Check error output by running `~/.local/bin/theme-ctl apply <id>` in a terminal.
- **No blur or transparency**: Ensure you are running inside Hyprland (`decoration.blur.enabled = true` in `config/hypr/modules/look.lua`). Without compositor blur (e.g., nested/software compositors), surfaces fall back to dark translucent fills (`0.30–0.42` alpha).
- **Known limitations**: Wayland backdrop refraction relies on Hyprland compositor blur (`ignore_alpha = 0.08`, `vibrancy = 0.50`) and `BackgroundEffect.blurRegion` rather than hardware optical shader refraction; `QuickSettings` hides controls whose backend tools/hardware are absent (`brightnessctl`, `hyprsunset`, `swaync-client`, `powerprofilesctl`, Wi-Fi/Bluetooth adapters).
- **Duplicate Omarchy top bar**: Ensure `~/.local/state/omarchy/toggles/bar-off` exists (or run `omarchy toggle bar on`). Re-running `./install.sh --only-configs` sets this automatically.
- **Zsh plugins missing**: Ensure `zsh-autosuggestions` and `zsh-syntax-highlighting` packages are installed (`sudo pacman -S zsh-autosuggestions zsh-syntax-highlighting`).
- **Rollback to previous configuration**:
  ```bash
  ls ~/.config-backup
  ./install.sh --rollback ~/.config-backup/<timestamp>
  ```
- **Uninstall Minimal Arch configs**: Restore your backup with `--rollback` or remove `~/.config/{quickshell,themes,swaync}` and `~/.local/bin/{theme-ctl,wallpaper.sh}`.
