-- Autocmds loaded automatically by LazyVim
local autocmd = vim.api.nvim_create_autocmd
local augroup = vim.api.nvim_create_augroup

local minimal_group = augroup("MinimalArchAutocmds", { clear = true })

-- Re-apply Minimal Arch / Matugen highlights on colorscheme change
autocmd({ "ColorScheme", "UIEnter" }, {
    group = minimal_group,
    callback = function()
        require("config.theme").apply()
    end,
    desc = "Apply Minimal Arch theme highlights",
})

-- Live reload Matugen palette on SIGUSR1 (triggered by theme-ctl)
autocmd("Signal", {
    group = minimal_group,
    pattern = "SIGUSR1",
    callback = function()
        vim.schedule(function()
            require("config.theme").reload()
        end)
    end,
    desc = "Hot-reload Matugen colors on SIGUSR1",
})

-- Also reload if lua/generated/colors.lua mtime changed when returning focus
local colors_file = vim.fn.stdpath("config") .. "/lua/generated/colors.lua"
local last_mtime = nil
local function sync_colors_if_changed()
    local stat = (vim.uv or vim.loop).fs_stat(colors_file)
    if not stat then
        return
    end
    local mtime = stat.mtime.sec
    if last_mtime == nil then
        last_mtime = mtime
    elseif mtime ~= last_mtime then
        last_mtime = mtime
        require("config.theme").reload()
    end
end

autocmd("FocusGained", {
    group = minimal_group,
    callback = sync_colors_if_changed,
    desc = "Sync Matugen colors when terminal regains focus",
})

-- Auto-create parent directories before writing a file
autocmd("BufWritePre", {
    group = minimal_group,
    callback = function(event)
        if event.match:match("^%w%w+:[\\/][\\/]") then
            return
        end
        local file = (vim.uv or vim.loop).fs_realpath(event.match) or event.match
        vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
    end,
    desc = "Auto-create missing parent directories",
})

-- Use 2-space indentation for web/config filetypes
autocmd("FileType", {
    group = minimal_group,
    pattern = { "javascript", "typescript", "javascriptreact", "typescriptreact", "html", "css", "json", "yaml", "markdown" },
    callback = function()
        vim.opt_local.tabstop = 2
        vim.opt_local.shiftwidth = 2
        vim.opt_local.softtabstop = 2
    end,
    desc = "Use 2-space indent for web and markup filetypes",
})
