# Minimal Arch — LazyVim Neovim Configuration

A modular **LazyVim** development environment tailored to the Minimal Arch desktop: dark charcoal & muted sage green aesthetics, live Matugen color syncing (`SIGUSR1`), Zsh terminal integration, and targeted LSP/formatting/linting support.

---

## Architecture

```text
config/nvim/
├── init.lua                        # PATH setup & LazyVim bootstrap entry
├── lua/
│   ├── config/
│   │   ├── lazy.lua                # lazy.nvim + LazyVim + curated language extras
│   │   ├── options.lua             # Core options, Zsh shell, Telescope picker
│   │   ├── keymaps.lua             # Non-conflicting productivity keymaps
│   │   ├── autocmds.lua            # Yank highlight, SIGUSR1 / FocusGained Matugen sync
│   │   └── theme.lua               # Dark charcoal + sage green + glass transparency engine
│   ├── generated/
│   │   └── colors.lua              # Active Matugen palette (updated by theme-ctl)
│   └── plugins/
│       ├── colorscheme.lua         # TokyoNight Night + Minimal Arch & Matugen overrides
│       ├── ui.lua                  # Snacks (dashboard/scroll/terminal/lazygit), Noice, Lualine, Bufferline, Which-Key
│       ├── editor.lua              # Neo-tree, Gitsigns, Grug-far search & replace, Todo-comments
│       ├── telescope.lua           # Telescope fuzzy finder configuration
│       ├── lsp.lua                 # Mason & targeted LSP servers
│       ├── formatting.lua          # Conform formatters & nvim-lint linters
│       ├── treesitter.lua          # Treesitter parsers for supported languages
│       └── completion.lua          # blink.cmp completion & signature UI
└── README.md
```

---

## Installation

### Via Main Installer

```bash
# Fresh install or replace existing ~/.config/nvim (backs up existing config first):
./install.sh --with-nvim --sync-nvim-plugins

# Or install Neovim config standalone:
./scripts/install-nvim.sh --mode auto --sync-plugins
```

- Existing Neovim/LazyVim setups are never overwritten without confirmation (or explicit `--with-nvim` / `--mode replace`).
- Existing plugin/Mason/undo data (`~/.local/share/nvim`, `~/.local/state/nvim`) is always preserved.

---

## Language Support

| Language | LSP (`mason.nvim` / `nvim-lspconfig`) | Formatting (`conform.nvim`) | Linting (`nvim-lint`) |
|----------|---------------------------------------|-----------------------------|-----------------------|
| **Python** | `pyright`, `ruff` | `ruff_format`, `ruff_organize_imports` | `ruff` |
| **JavaScript / TypeScript** | `vtsls` | `prettier` | — |
| **HTML / CSS** | `html`, `cssls` | `prettier` | — |
| **Lua** | `lua_ls` | `stylua` | — |
| **Bash / Shell** | `bashls` | `shfmt` | `shellcheck` |
| **JSON / YAML** | `jsonls`, `yamlls` | `prettier` | — |
| **Markdown** | `marksman` | `prettier` | `markdownlint-cli2` |
| **Dockerfile / Compose** | `dockerls`, `docker_compose_language_service` | — | — |

---

## Keybindings (`<leader>` = `Space`)

### Files, Buffers & Windows
| Keybinding | Action |
|------------|--------|
| `<leader>w` / `<C-s>` | Save current file |
| `<leader>q` / `<leader>Q` | Quit window / Force quit all |
| `<leader>e` / `<leader>o` | Toggle / Focus Neo-tree explorer |
| `<Tab>` / `<S-Tab>` | Next / Previous buffer |
| `<C-h/j/k/l>` | Navigate splits |
| `<leader>sv` / `<leader>sh` / `<leader>sx` | Vertical split / Horizontal split / Close split |

### Search, Navigation & Code
| Keybinding | Action |
|------------|--------|
| `<leader>ff` / `<leader>fg` | Find files / Live grep (Telescope) |
| `<leader>fb` / `<leader>fr` | Open buffers / Recent files |
| `<leader>fs` / `<leader>ft` | Document symbols / Find TODOs |
| `<leader>sr` | Project-wide search & replace (`grug-far`) |
| `gd` / `gD` / `gi` / `gr` | Definition / Declaration / Implementation / References |
| `K` | Hover documentation |
| `<leader>ca` / `<leader>cr` | Code action / Rename symbol |
| `<leader>cf` | Format buffer (`conform.nvim`) |
| `[d` / `]d` / `<leader>ld` | Prev / Next diagnostic / Line diagnostic float |

### Git, Terminal & Theme
| Keybinding | Action |
|------------|--------|
| `<leader>gg` | LazyGit floating window |
| `]h` / `[h` | Next / Previous git hunk |
| `<leader>gp` / `<leader>gb` | Preview git hunk / Git blame line |
| `<C-\>` / `<leader>tt` | Toggle floating Zsh terminal |
| `<leader>uT` | Toggle glass transparency vs solid dark charcoal |

---

## Theme Integration & Customization

- Switching themes via the QuickShell Dynamic Island (`Super + T`) or `theme-ctl apply <id>` regenerates `~/.config/nvim/lua/generated/colors.lua` and sends `SIGUSR1` to running `nvim` processes so colors update immediately without restarting.
- Toggle transparent Kitty glass background vs solid `#121417` dark charcoal live with `<leader>uT` (or set `vim.g.minimal_arch_transparent = false` in `lua/config/options.lua`).
- Add extra plugins cleanly by dropping new files into `lua/plugins/*.lua`.

---

## Troubleshooting

- **Neovim version too old**: LazyVim requires Neovim `>= 0.11.0`. Run `nvim --version` and update via `sudo pacman -Syu neovim`.
- **Plugins didn't finish installing**: Open `nvim` and run `:Lazy sync`, or run `nvim --headless "+Lazy! sync" +qa`.
- **Missing LSP / formatter binaries**: Open `:Mason` inside Neovim or ensure `nodejs`, `npm`, `python`, `stylua`, `shfmt`, `shellcheck`, `tree-sitter-cli` are installed.
- **Health check**: Run `:checkhealth lazy` and `:checkhealth mason` inside Neovim.
