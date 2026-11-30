-- Minimal Arch Theme & Matugen Highlight Engine for LazyVim
local M = {}

-- Default Minimal Arch charcoal + muted sage green palette
M.defaults = {
    background = "#121417",
    surface = "#16191d",
    surface_container = "#1c2026",
    surface_container_low = "#181b20",
    surface_container_high = "#232830",
    surface_container_highest = "#2c323c",
    primary = "#8fb996",       -- Muted sage green accent
    primary_container = "#283b2c",
    on_primary = "#101612",
    secondary = "#9db4c0",
    tertiary = "#b5c9b8",
    text = "#dfe4e0",
    text_secondary = "#9aa59d",
    outline = "#5e6861",
    outline_variant = "#31373d",
    error = "#d98a82",
}

function M.palette()
    package.loaded["generated.colors"] = nil
    local ok, matugen = pcall(require, "generated.colors")
    if ok and type(matugen) == "table" then
        return vim.tbl_extend("force", M.defaults, matugen)
    end
    return M.defaults
end

local transparent_groups = {
    "Normal",
    "NormalNC",
    "NormalSB",
    "EndOfBuffer",
    "SignColumn",
    "LineNr",
    "FoldColumn",
    "Folded",
    "StatusLine",
    "StatusLineNC",
    "TabLine",
    "TabLineFill",
    "NeoTreeNormal",
    "NeoTreeNormalNC",
    "NeoTreeEndOfBuffer",
    "TelescopeNormal",
    "TelescopePromptNormal",
    "TelescopeResultsNormal",
    "TelescopePreviewNormal",
    "WhichKeyNormal",
    "WhichKeyFloat",
    "LazyNormal",
    "MasonNormal",
    "SnacksNormal",
    "SnacksDashboardNormal",
}

function M.apply()
    local c = M.palette()
    local transparent = vim.g.minimal_arch_transparent ~= false
    local bg = transparent and "none" or c.background
    local float_bg = transparent and "none" or c.surface_container

    if transparent then
        for _, grp in ipairs(transparent_groups) do
            local ok, hl = pcall(vim.api.nvim_get_hl, 0, { name = grp, link = false })
            if ok and hl then
                hl.bg = "none"
                hl.ctermbg = "none"
                vim.api.nvim_set_hl(0, grp, hl)
            else
                vim.api.nvim_set_hl(0, grp, { bg = "none", ctermbg = "none" })
            end
        end
    else
        vim.api.nvim_set_hl(0, "Normal", { fg = c.text, bg = c.background })
        vim.api.nvim_set_hl(0, "NormalNC", { fg = c.text_secondary, bg = c.surface })
        vim.api.nvim_set_hl(0, "SignColumn", { bg = c.background })
        vim.api.nvim_set_hl(0, "NeoTreeNormal", { fg = c.text, bg = c.surface_container_low })
        vim.api.nvim_set_hl(0, "NeoTreeNormalNC", { fg = c.text_secondary, bg = c.surface_container_low })
    end

    -- Minimal restrained borders & subtle active accents
    vim.api.nvim_set_hl(0, "NormalFloat", { fg = c.text, bg = float_bg })
    vim.api.nvim_set_hl(0, "FloatBorder", { fg = c.outline_variant, bg = float_bg })
    vim.api.nvim_set_hl(0, "FloatTitle", { fg = c.primary, bg = float_bg, bold = true })
    vim.api.nvim_set_hl(0, "WinSeparator", { fg = c.outline_variant, bg = bg })
    vim.api.nvim_set_hl(0, "VertSplit", { fg = c.outline_variant, bg = bg })
    vim.api.nvim_set_hl(0, "CursorLine", { bg = c.surface_container_high })
    vim.api.nvim_set_hl(0, "CursorLineNr", { fg = c.primary, bg = bg, bold = true })
    vim.api.nvim_set_hl(0, "LineNr", { fg = c.outline, bg = bg })

    -- Telescope clean borders
    vim.api.nvim_set_hl(0, "TelescopeBorder", { fg = c.outline_variant, bg = float_bg })
    vim.api.nvim_set_hl(0, "TelescopePromptBorder", { fg = c.primary, bg = float_bg })
    vim.api.nvim_set_hl(0, "TelescopeTitle", { fg = c.primary, bg = float_bg, bold = true })
    vim.api.nvim_set_hl(0, "TelescopeSelection", { fg = c.text, bg = c.surface_container_high, bold = true })

    -- Which-key & Neo-tree separators
    vim.api.nvim_set_hl(0, "WhichKeyBorder", { fg = c.outline_variant, bg = float_bg })
    vim.api.nvim_set_hl(0, "NeoTreeWinSeparator", { fg = c.outline_variant, bg = bg })

    -- Snacks dashboard & terminal accents
    vim.api.nvim_set_hl(0, "SnacksDashboardHeader", { fg = c.primary, bold = true })
    vim.api.nvim_set_hl(0, "SnacksDashboardIcon", { fg = c.primary })
    vim.api.nvim_set_hl(0, "SnacksDashboardKey", { fg = c.secondary, bold = true })
    vim.api.nvim_set_hl(0, "SnacksDashboardDesc", { fg = c.text_secondary })
    vim.api.nvim_set_hl(0, "SnacksDashboardFooter", { fg = c.outline, italic = true })
end

function M.reload()
    local ok, tn = pcall(require, "tokyonight")
    if ok and tn then
        vim.cmd.colorscheme("tokyonight-night")
    end
    M.apply()
    local ll_ok, lualine = pcall(require, "lualine")
    if ll_ok and lualine then
        pcall(lualine.refresh)
    end
end

function M.toggle_transparency()
    vim.g.minimal_arch_transparent = not (vim.g.minimal_arch_transparent ~= false)
    M.reload()
    vim.notify(
        "Glass transparency " .. (vim.g.minimal_arch_transparent and "enabled" or "disabled"),
        vim.log.levels.INFO,
        { title = "Theme" }
    )
end

return M
