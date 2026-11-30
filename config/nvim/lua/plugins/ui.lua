return {
    -- Snacks: Dashboard, Floating Terminal, LazyGit, Smooth Scroll, Notifier
    {
        "folke/snacks.nvim",
        opts = {
            bigfile = { enabled = true },
            quickfile = { enabled = true },
            scroll = {
                enabled = true,
                animate = {
                    duration = { step = 12, total = 150 },
                    easing = "outQuad",
                },
            },
            indent = {
                enabled = true,
                char = "│",
                scope = { enabled = true },
            },
            notifier = {
                enabled = true,
                timeout = 2500,
                style = "compact",
            },
            terminal = {
                win = {
                    style = "float",
                    border = "rounded",
                    width = 0.82,
                    height = 0.78,
                },
            },
            dashboard = {
                preset = {
                    header = table.concat({
                        "   __  __ _       _                 _   ___              _     ",
                        "  |  \\/  (_)_ __ (_)_ __ ___   __ _| | / _ \\ _ __ ___  _| |__  ",
                        "  | |\\/| | | '_ \\| | '_ ` _ \\ / _` | || | | | '__/ __|/ | '_ \\ ",
                        "  | |  | | | | | | | | | | | | (_| | || |_| | | | (__| | | | |",
                        "  |_|  |_|_|_| |_|_|_| |_| |_|\\__,_|_| \\___/|_|  \\___|_|_| |_|",
                    }, "\n"),
                    keys = {
                        { icon = " ", key = "f", desc = "Find File", action = ":lua Snacks.dashboard.pick('files')" },
                        { icon = " ", key = "n", desc = "New File", action = ":ene | startinsert" },
                        { icon = " ", key = "g", desc = "Find Text", action = ":lua Snacks.dashboard.pick('live_grep')" },
                        { icon = " ", key = "r", desc = "Recent Files", action = ":lua Snacks.dashboard.pick('oldfiles')" },
                        { icon = " ", key = "s", desc = "Restore Session", section = "session" },
                        { icon = "󰒲 ", key = "l", desc = "Lazy", action = ":Lazy" },
                        { icon = " ", key = "q", desc = "Quit", action = ":qa" },
                    },
                },
                sections = {
                    { section = "header" },
                    { section = "keys", gap = 1, padding = 1 },
                    { section = "startup" },
                },
            },
        },
        keys = {
            { "<leader>gg", function() Snacks.lazygit() end, desc = "LazyGit" },
        },
    },

    -- Noice: Minimal command-line & notification UI
    {
        "folke/noice.nvim",
        opts = {
            cmdline = {
                view = "cmdline_popup",
            },
            presets = {
                bottom_search = true,
                command_palette = true,
                long_message_to_split = true,
                lsp_doc_border = true,
            },
            views = {
                cmdline_popup = {
                    border = { style = "rounded" },
                },
                popupmenu = {
                    border = { style = "rounded" },
                },
            },
        },
    },

    -- Compact statusline synced with Minimal Arch / Matugen palette
    {
        "nvim-lualine/lualine.nvim",
        opts = function()
            local c = require("config.theme").palette()
            local minimal_theme = {
                normal = {
                    a = { fg = c.on_primary, bg = c.primary, gui = "bold" },
                    b = { fg = c.primary, bg = "none" },
                    c = { fg = c.text_secondary, bg = "none" },
                },
                insert = {
                    a = { fg = c.on_primary, bg = c.tertiary, gui = "bold" },
                    b = { fg = c.tertiary, bg = "none" },
                    c = { fg = c.text_secondary, bg = "none" },
                },
                visual = {
                    a = { fg = c.on_primary, bg = c.secondary, gui = "bold" },
                    b = { fg = c.secondary, bg = "none" },
                    c = { fg = c.text_secondary, bg = "none" },
                },
                replace = {
                    a = { fg = c.on_primary, bg = c.error, gui = "bold" },
                    b = { fg = c.error, bg = "none" },
                    c = { fg = c.text_secondary, bg = "none" },
                },
                command = {
                    a = { fg = c.on_primary, bg = c.primary, gui = "bold" },
                    b = { fg = c.primary, bg = "none" },
                    c = { fg = c.text_secondary, bg = "none" },
                },
                inactive = {
                    a = { fg = c.outline, bg = "none" },
                    b = { fg = c.outline, bg = "none" },
                    c = { fg = c.outline, bg = "none" },
                },
            }

            return {
                options = {
                    theme = minimal_theme,
                    globalstatus = true,
                    component_separators = { left = "│", right = "│" },
                    section_separators = { left = "", right = "" },
                    disabled_filetypes = { statusline = { "snacks_dashboard", "neo-tree" } },
                },
                sections = {
                    lualine_a = { { "mode", fmt = function(str) return str:sub(1, 3) end } },
                    lualine_b = { { "branch", icon = "󰊢" } },
                    lualine_c = {
                        { "filename", path = 1, symbols = { modified = " ●", readonly = " 󰌾", unnamed = "[No Name]" } },
                    },
                    lualine_x = {
                        {
                            "diagnostics",
                            sources = { "nvim_diagnostic" },
                            symbols = { error = "󰅚 ", warn = "󰀪 ", info = "󰋽 ", hint = "󰌶 " },
                        },
                        "filetype",
                    },
                    lualine_y = { "progress" },
                    lualine_z = { "location" },
                },
            }
        end,
    },

    -- Minimal buffer tabs
    {
        "akinsho/bufferline.nvim",
        opts = function(_, opts)
            local c = require("config.theme").palette()
            opts.options = vim.tbl_deep_extend("force", opts.options or {}, {
                separator_style = "thin",
                always_show_bufferline = false,
                show_buffer_close_icons = false,
                show_close_icon = false,
            })
            opts.highlights = {
                fill = { bg = "none" },
                background = { bg = "none", fg = c.outline },
                buffer_selected = { fg = c.primary, bg = "none", bold = true, italic = false },
                buffer_visible = { bg = "none", fg = c.text_secondary },
                separator = { fg = c.outline_variant, bg = "none" },
                separator_selected = { fg = c.outline_variant, bg = "none" },
                separator_visible = { fg = c.outline_variant, bg = "none" },
                indicator_selected = { fg = c.primary, bg = "none" },
            }
        end,
    },

    -- Which-key clean groups & rounded frame
    {
        "folke/which-key.nvim",
        opts = {
            preset = "modern",
            win = {
                border = "rounded",
                padding = { 1, 2 },
            },
            spec = {
                { "<leader>l", group = "LSP / Diagnostics" },
                { "<leader>s", group = "Search / Splits" },
                { "<leader>t", group = "Terminal" },
            },
        },
    },
}
