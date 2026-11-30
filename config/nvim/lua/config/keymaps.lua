-- Custom keybindings layered cleanly on top of LazyVim defaults
local map = vim.keymap.set

-- Save & Quit
map({ "i", "x", "n", "s" }, "<C-s>", "<cmd>w<cr><esc>", { desc = "Save File" })
map("n", "<leader>w", "<cmd>w<cr>", { desc = "Save File" })
map("n", "<leader>q", "<cmd>confirm q<cr>", { desc = "Quit Window" })
map("n", "<leader>Q", "<cmd>qa!<cr>", { desc = "Force Quit All" })

-- Window splits & equalization (LazyVim preserves <C-h/j/k/l> and <C-Arrows>)
map("n", "<leader>sv", "<cmd>vsplit<cr>", { desc = "Split Vertical" })
map("n", "<leader>sh", "<cmd>split<cr>", { desc = "Split Horizontal" })
map("n", "<leader>se", "<C-w>=", { desc = "Equalize Splits" })
map("n", "<leader>sx", "<cmd>close<cr>", { desc = "Close Split" })

-- Buffer cycling
map("n", "<Tab>", "<cmd>bnext<cr>", { desc = "Next Buffer" })
map("n", "<S-Tab>", "<cmd>bprevious<cr>", { desc = "Previous Buffer" })

-- Centered scroll & search jumps
map("n", "<C-d>", "<C-d>zz", { desc = "Scroll Down Centered" })
map("n", "<C-u>", "<C-u>zz", { desc = "Scroll Up Centered" })
map("n", "n", "nzzzv", { desc = "Next Match Centered" })
map("n", "N", "Nzzzv", { desc = "Prev Match Centered" })

-- Move selected lines in Visual mode
map("v", "J", ":m '>+1<cr>gv=gv", { desc = "Move Selection Down" })
map("v", "K", ":m '<-2<cr>gv=gv", { desc = "Move Selection Up" })

-- Diagnostics quick-view
map("n", "<leader>ld", vim.diagnostic.open_float, { desc = "Line Diagnostics" })
map("n", "<leader>lq", vim.diagnostic.setloclist, { desc = "Diagnostics Location List" })

-- Toggle Minimal Arch glass transparency vs solid dark charcoal
map("n", "<leader>uT", function()
    require("config.theme").toggle_transparency()
end, { desc = "Toggle Glass Transparency" })

-- Floating terminal shortcut (uses Snacks.terminal provided by LazyVim)
map({ "n", "t" }, "<C-\\>", function()
    Snacks.terminal(nil, { border = "rounded" })
end, { desc = "Toggle Floating Terminal" })
map("n", "<leader>tt", function()
    Snacks.terminal(nil, { border = "rounded" })
end, { desc = "Floating Terminal" })
