-- Ensure ~/.local/bin is in PATH for Mason/LSP/CLI tools
local user_bin = vim.fn.expand("~/.local/bin")
if not string.find(vim.env.PATH or "", user_bin, 1, true) then
    vim.env.PATH = user_bin .. ":" .. (vim.env.PATH or "")
end

-- Bootstrap lazy.nvim and load LazyVim
require("config.lazy")
