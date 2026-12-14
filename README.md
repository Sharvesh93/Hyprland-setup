# Linux Rice 🐧

A minimalist, keyboard-driven Arch Linux desktop environment built around **Hyprland**. Designed with simplicity, productivity, smooth animations, and a consistent visual experience in mind.

## Screenshots

### Desktop
![Desktop](screenshots/Desktop.png)

### Terminal
![Terminal](screenshots/Terminal.png)

### Notification Center
![Notification Center](screenshots/Notification-center.png)

## Features

- **Window Manager:** Hyprland
- **Shell:** Fish
- **Terminal:** Minimal developer-focused terminal setup
- **Status Bar:** Custom QuickShell interface
- **Application Launcher:** Minimal fuzzy-search launcher
- **Wallpaper Manager:** Dynamic wallpaper switching
- **Theme Manager:** Dynamic theming with Matugen
- **Notifications:** Custom notification center
- **Lock Screen:** Hyprlock
- **Animations:** Smooth window transitions and effects

## Keybindings

| Shortcut | Action |
|---|---|
| `SUPER + ENTER` | Open Terminal |
| `SUPER + W` | Close Window |
| `SUPER + SPACE` | Application Launcher |
| `SUPER + SHIFT + SPACE` | Theme Switcher |
| `SUPER + SHIFT + ENTER` | Open Browser |
| `SUPER + TAB` | Wallpaper Switcher |
| `SUPER + E` | File Manager |
| `SUPER + L` | Lock Screen |
| `SUPER + K` | Show Keybindings |
| `PRINT` | Screenshot |
| `SUPER + SHIFT + S` | Area Screenshot |

## Tech Stack

- Arch Linux
- Hyprland
- QuickShell
- Fish Shell
- Matugen
- Hyprlock
- Rofi / Custom Launcher
- Git

## Installation

Clone the repository:

```bash
git clone <repository-url>
cd Hyprland-Setup
```

Run the installation script:

```bash
chmod +x install.sh
./install.sh
```

Follow the installation instructions.

## Structure

```text
Hyprland-Setup/
├── config/
│   ├── hypr/
│   ├── quickshell/
│   └── ...
├── scripts/
├── wallpapers/
├── themes/
├── screenshots/
│   ├── Desktop.png
│   ├── Terminal.png
│   └── Notification-center.png
├── install.sh
├── uninstall.sh
└── README.md
```

## License

This project is open source. Feel free to explore, customize, and adapt it to your own workflow.
