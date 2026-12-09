# Minimal Arch

A minimal Arch Linux desktop setup built for vanilla Arch Linux with Hyprland and QuickShell.

## Installation

```bash
git clone https://github.com/Sharvesh93/Hyprland-setup.git
cd Hyprland-setup
./install.sh
```

Follow the interactive installation menu, or pass `--non-interactive` (optionally `--mode preserve` or `--mode replace`) for unattended setups.

## Updating

```bash
cd Hyprland-setup
./update.sh
```

Run `./update.sh` whenever you want to pull upstream changes, apply migrations, and update managed components. Use `--components <id1,id2>` to install or update specific components manually.

## Uninstallation

```bash
cd Hyprland-setup
./uninstall.sh
```

Choose whether to remove Minimal Arch configurations only, selected components (`--component <id1,id2>`), configurations and unused project-installed packages (`--with-packages`), or restore a saved snapshot (`--restore <dir>`). Pre-existing files and user-modified files are preserved.

## Keybindings

| Shortcut | Action |
| --- | --- |
| `SUPER + Return` | Open terminal |
| `SUPER + SHIFT + Return` | Open browser |
| `SUPER + E` | Open file manager |
| `SUPER + Space` | Application launcher |
| `SUPER + SHIFT + Space` | Theme switcher |
| `SUPER + CTRL + Space` | Toggle Dynamic Island / Waybar mode |
| `SUPER + Tab` | Wallpaper switcher |
| `SUPER + G` | Quick settings |
| `SUPER + O` | Notification center |
| `SUPER + V` | Clipboard history |
| `SUPER + L` | Lock screen |
| `SUPER + Escape` | Power menu |
| `SUPER + M` | Exit Hyprland session |
| `SUPER + W` | Close window |
| `SUPER + F` | Toggle fullscreen |
| `SUPER + Y` | Toggle floating window |
| `SUPER + P` | Pseudo-tile window |
| `SUPER + J` | Toggle layout split |
| `SUPER + Left / Right / Up / Down` | Move focus |
| `SUPER + SHIFT + Left / Right / Up / Down` | Swap windows |
| `SUPER + Left / Right Mouse Drag` | Move / resize window |
| `SUPER + 1..0` | Switch workspace |
| `SUPER + SHIFT + 1..0` | Move window to workspace |
| `SUPER + Scroll Up / Down` | Switch to previous / next workspace |
| `SUPER + U` | Mirror `HDMI-A-1` to `eDP-1` |
| `Print` / `SUPER + SHIFT + S` | Area screenshot |
| `SUPER + Print` | Full-screen screenshot |
| `XF86Audio*` | Volume, mute, mic mute, and media playback |
| `XF86MonBrightness*` | Screen brightness |
