return {
    -- Formatting via Conform (integrated with LazyVim)
    {
        "stevearc/conform.nvim",
        opts = {
            formatters_by_ft = {
                lua = { "stylua" },
                python = { "ruff_format", "ruff_organize_imports" },
                javascript = { "prettier" },
                typescript = { "prettier" },
                javascriptreact = { "prettier" },
                typescriptreact = { "prettier" },
                html = { "prettier" },
                css = { "prettier" },
                json = { "prettier" },
                jsonc = { "prettier" },
                yaml = { "prettier" },
                markdown = { "prettier" },
                bash = { "shfmt" },
                sh = { "shfmt" },
            },
        },
    },

    -- Linting via nvim-lint (only runs linters that exist on PATH/Mason)
    {
        "mfussenegger/nvim-lint",
        opts = {
            linters_by_ft = {
                python = { "ruff" },
                bash = { "shellcheck" },
                sh = { "shellcheck" },
                markdown = { "markdownlint-cli2" },
            },
        },
    },
}
