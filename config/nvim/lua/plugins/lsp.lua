return {
    -- Mason UI & targeted developer tooling (only requested languages)
    {
        "mason-org/mason.nvim",
        opts = {
            ui = {
                border = "rounded",
            },
            ensure_installed = {
                "stylua",
                "shfmt",
                "prettier",
                "ruff",
                "shellcheck",
                "markdownlint-cli2",
            },
        },
    },

    -- LSP servers for Python, JS/TS, HTML, CSS, Lua, Bash, JSON, YAML, Markdown, Dockerfile
    {
        "neovim/nvim-lspconfig",
        opts = {
            diagnostics = {
                underline = true,
                update_in_insert = false,
                virtual_text = {
                    spacing = 4,
                    source = "if_many",
                    prefix = "●",
                },
                severity_sort = true,
                float = {
                    border = "rounded",
                    source = "always",
                },
            },
            servers = {
                pyright = {},
                ruff = {},
                vtsls = {},
                html = {},
                cssls = {},
                bashls = {},
                jsonls = {},
                yamlls = {},
                marksman = {},
                dockerls = {},
                docker_compose_language_service = {},
                lua_ls = {
                    settings = {
                        Lua = {
                            workspace = { checkThirdParty = false },
                            telemetry = { enable = false },
                            hint = { enable = true },
                        },
                    },
                },
            },
        },
    },
}
