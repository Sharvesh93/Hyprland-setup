-- Options loaded automatically before LazyVim plugins

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- Use Telescope as LazyVim's picker
vim.g.lazyvim_picker = "telescope"

-- Keep subtle animations responsive
vim.g.snacks_animate = true

-- Default to transparent liquid-glass background (toggleable with <leader>uT)
vim.g.minimal_arch_transparent = true

local opt = vim.opt

-- Typography & UI
opt.guifont = "JetBrainsMono Nerd Font:h11"
opt.termguicolors = true
opt.number = true
opt.relativenumber = true
opt.cursorline = true
opt.signcolumn = "yes"
opt.scrolloff = 8
opt.sidescrolloff = 8
opt.fillchars = { eob = " ", vert = "│", horiz = "─", diff = "╱" }
opt.conceallevel = 2
opt.pumheight = 10
opt.pumblend = 0
opt.winblend = 0

-- Indentation
opt.tabstop = 4
opt.softtabstop = 4
opt.shiftwidth = 4
opt.expandtab = true
opt.smartindent = true
opt.wrap = false

-- Search
opt.ignorecase = true
opt.smartcase = true

-- Splits & Clipboard
opt.splitright = true
opt.splitbelow = true
opt.clipboard = "unnamedplus"
opt.mouse = "a"

-- Persistence & Responsiveness
opt.swapfile = false
opt.backup = false
opt.undofile = true
opt.updatetime = 200
opt.timeoutlen = 300

-- Integrated Zsh shell when available
if vim.fn.executable("zsh") == 1 then
    opt.shell = vim.fn.exepath("zsh")
end

-- Disable unused remote providers for faster startup
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_python3_provider = 0
