return {
    -- File Explorer (Neo-Tree)
    {
        "nvim-neo-tree/neo-tree.nvim",
        cmd = "Neotree",
        keys = {
            { "<leader>e", "<cmd>Neotree toggle<cr>", desc = "Explorer (Neo-tree)" },
            { "<leader>o", "<cmd>Neotree focus<cr>", desc = "Focus Explorer" },
        },
        opts = {
            close_if_last_window = true,
            popup_border_style = "rounded",
            filesystem = {
                follow_current_file = { enabled = true },
                use_libuv_file_watcher = true,
                filtered_items = {
                    hide_dotfiles = false,
                    hide_gitignored = false,
                },
            },
            window = {
                width = 30,
                mappings = {
                    ["<space>"] = "none",
                    ["l"] = "open",
                    ["h"] = "close_node",
                },
            },
            default_component_configs = {
                indent = {
                    indent_size = 2,
                    padding = 1,
                    with_markers = true,
                    indent_marker = "│",
                    last_indent_marker = "└",
                },
            },
        },
    },

    -- GitSigns hunk previews & blame
    {
        "lewis6991/gitsigns.nvim",
        opts = {
            signs = {
                add = { text = "▎" },
                change = { text = "▎" },
                delete = { text = "" },
                topdelete = { text = "" },
                changedelete = { text = "▎" },
            },
            current_line_blame = false,
        },
        keys = {
            { "<leader>gp", "<cmd>Gitsigns preview_hunk<cr>", desc = "Preview Git Hunk" },
            { "<leader>gb", "<cmd>Gitsigns blame_line<cr>", desc = "Git Blame Line" },
        },
    },

    -- Project-wide search and replace
    {
        "MagicDuck/grug-far.nvim",
        opts = {
            windowCreationCommand = "vsplit",
        },
        keys = {
            {
                "<leader>sr",
                function()
                    require("grug-far").open({ transient = true })
                end,
                mode = { "n", "v" },
                desc = "Search and Replace",
            },
        },
    },

    -- Todo Comments highlighting & picker
    {
        "folke/todo-comments.nvim",
        keys = {
            { "<leader>ft", "<cmd>TodoTelescope<cr>", desc = "Find Todos" },
        },
    },
}
