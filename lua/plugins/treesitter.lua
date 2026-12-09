return {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	lazy = false,
	config = function()
		require("nvim-treesitter").setup()

		local function start_highlighter(bufnr)
			if vim.bo[bufnr].filetype == "" then
				return
			end

			pcall(vim.treesitter.start, bufnr)
		end

		vim.api.nvim_create_autocmd({ "BufEnter", "FileType" }, {
			group = vim.api.nvim_create_augroup("treesitter_highlight", { clear = true }),
			callback = function(args)
				start_highlighter(args.buf)
			end,
		})

		start_highlighter(vim.api.nvim_get_current_buf())
	end,
}
