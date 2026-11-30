return {
    -- Configure LazyVim to use TokyoNight Night customized with Minimal Arch
    -- dark charcoal + muted sage green + live Matugen colors.
    {
        "LazyVim/LazyVim",
        opts = {
            colorscheme = "tokyonight-night",
        },
    },
    {
        "folke/tokyonight.nvim",
        lazy = false,
        priority = 1000,
        opts = function()
            local theme_mod = require("config.theme")
            local p = theme_mod.palette()

            return {
                style = "night",
                transparent = vim.g.minimal_arch_transparent ~= false,
                styles = {
                    sidebars = "transparent",
                    floats = "transparent",
                    comments = { italic = true },
                    keywords = { italic = false },
                },
                on_colors = function(colors)
                    local cur = theme_mod.palette()
                    colors.bg = cur.background
                    colors.bg_dark = cur.surface_container_low
                    colors.bg_float = cur.surface_container
                    colors.bg_sidebar = cur.surface_container_low
                    colors.bg_highlight = cur.surface_container_high
                    colors.fg = cur.text
                    colors.fg_dark = cur.text_secondary
                    colors.comment = cur.outline
                    colors.blue = cur.primary
                    colors.cyan = cur.secondary
                    colors.green = cur.primary
                    colors.teal = cur.tertiary
                    colors.red = cur.error
                    colors.border = cur.outline_variant
                    colors.border_highlight = cur.primary
                end,
                on_highlights = function(hl)
                    local cur = theme_mod.palette()
                    hl.DiagnosticVirtualTextError = { fg = cur.error, bg = "none" }
                    hl.DiagnosticVirtualTextWarn = { fg = cur.tertiary, bg = "none" }
                    hl.DiagnosticVirtualTextInfo = { fg = cur.secondary, bg = "none" }
                    hl.DiagnosticVirtualTextHint = { fg = cur.primary, bg = "none" }
                end,
            }
        end,
    },
}
