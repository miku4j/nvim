return {
	"stevearc/conform.nvim",
	event = { "BufReadPre", "BufNewFile" },
	opts = {
		formatters_by_ft = {
			lua = { "stylua" },
			javascript = { "oxfmt", "rustywind" },
			javascriptreact = { "oxfmt", "rustywind" },
			typescript = { "oxfmt", "rustywind" },
			typescriptreact = { "oxfmt", "rustywind" },
			json = { "oxfmt" },
			jsonc = { "oxfmt" },
			yaml = { "oxfmt" },
			markdown = { "oxfmt" },
			html = { "oxfmt", "rustywind" },
			css = { "oxfmt" },
			go = { "goimports", "gofumpt" },
			sh = { "shfmt" },
			bash = { "shfmt" },
			python = { "ruff" },
			["*"] = { "trim_whitespace" },
		},
	},
}
