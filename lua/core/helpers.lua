local M = {}

function M.root(buf)
	buf = buf or 0
	if vim.api.nvim_buf_get_name(buf) == "" then
		return vim.fn.getcwd()
	end
	local dir = vim.fs.dirname(vim.api.nvim_buf_get_name(buf))
	local found = vim.fs.find(
		{ ".git", "lua", "package.json", "go.mod", "Cargo.toml", "Makefile", "setup.py", "pyproject.toml" },
		{ upward = true, path = dir }
	)
	if #found > 0 then
		return vim.fs.dirname(found[1])
	end
	return vim.fn.getcwd()
end

function M.git_root()
	local root = vim.fn.system("git rev-parse --show-toplevel 2>/dev/null"):gsub("%s+", "")
	if root ~= "" then
		return root
	end
	return M.root()
end

function M.format(opts)
	opts = opts or {}
	require("conform").format(vim.tbl_extend("force", { async = true, lsp_fallback = true }, opts))
end

function M.bufdelete()
	vim.cmd("bdelete")
end

function M.bufdelete_other()
	local cur = vim.api.nvim_get_current_buf()
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if buf ~= cur and vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buflisted then
			vim.api.nvim_buf_delete(buf, { force = not vim.bo[buf].modified })
		end
	end
end

function M.bufdelete_invisible()
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buflisted then
			local wins = vim.fn.win_findbuf(buf)
			if #wins == 0 then
				vim.api.nvim_buf_delete(buf, { force = not vim.bo[buf].modified })
			end
		end
	end
end

function M.zoom()
	if vim.g.zoomed then
		vim.cmd("wincmd =")
		vim.g.zoomed = false
	else
		local win = vim.api.nvim_get_current_win()
		vim.api.nvim_win_set_width(win, 999)
		vim.api.nvim_win_set_height(win, 999)
		vim.g.zoomed = true
	end
end

function M.toggle_diagnostics()
	local enabled = vim.g.diagnostics_enabled
	if enabled == nil then
		enabled = vim.diagnostic.is_enabled()
		vim.g.diagnostics_enabled = enabled
	end
	vim.g.diagnostics_enabled = not vim.g.diagnostics_enabled
	vim.diagnostic.enable(vim.g.diagnostics_enabled)
end

local terms = {}

local function term(name, cmd, direction)
	if not terms[name] then
		local Terminal = require("toggleterm.terminal").Terminal
		terms[name] = Terminal:new({
			cmd = cmd,
			direction = direction,
			float_opts = { border = "curved" },
			on_create = name == "codex" and function(terminal)
				vim.keymap.set("t", "<C-h>", [[<C-\><C-n><C-w>h]], {
					buffer = terminal.bufnr,
					desc = "Go to Left Window",
				})
			end or nil,
		})
	end
	return terms[name]
end

local persistence_group = vim.api.nvim_create_augroup("persistence_helpers", { clear = true })
vim.api.nvim_create_autocmd("User", {
	group = persistence_group,
	pattern = "PersistenceLoadPre",
	callback = function()
		for name, t in pairs(terms) do
			t:shutdown()
			terms[name] = nil
		end
	end,
})

function M.lazygit_toggle(cwd)
	local t = term("lazygit", "lazygit", "float")
	t.dir = cwd or M.git_root()
	t:toggle()
end

local codex_width = 50

function M.codex_toggle(cwd)
	local t = term("codex", "codex", "vertical")
	t.dir = cwd or M.git_root()
	t:toggle(codex_width)
end

local function codex_send(text)
	local t = term("codex", "codex", "vertical")
	if not t:is_open() then
		t.dir = M.git_root()
		t:toggle(codex_width)
	end
	if t.job_id then
		vim.fn.chansend(t.job_id, text .. " ")
		t:focus()
	end
end

local function codex_path(buf)
	local path = vim.api.nvim_buf_get_name(buf)
	if path == "" then
		return nil
	end
	local relative = vim.fs.relpath(M.root(buf), path)
	if relative and not relative:match("^%.%.[/\\]") then
		return relative
	end
	return path
end

function M.codex_line()
	local path = codex_path(0)
	if path then
		codex_send(path .. ":" .. vim.fn.line("."))
	end
end

function M.codex_selection()
	local start = vim.fn.getpos("v")[2]
	local finish = vim.fn.getpos(".")[2]
	local path = codex_path(0)
	if path and start > 0 and finish > 0 then
		codex_send(path .. ":" .. math.min(start, finish) .. "-" .. math.max(start, finish))
	end
end

local function format_diagnostic(path, diagnostic)
	local severity = vim.diagnostic.severity[diagnostic.severity] or "INFO"
	local message = diagnostic.message:gsub("%s+", " ")
	return string.format("%s:%d [%s] %s", path, diagnostic.lnum + 1, severity, message)
end

local function diagnostic_context(buf)
	local path = codex_path(buf)
	if not path then
		return {}
	end
	local lines = {}
	for _, diagnostic in ipairs(vim.diagnostic.get(buf)) do
		lines[#lines + 1] = format_diagnostic(path, diagnostic)
	end
	return lines
end

function M.codex_diagnostic()
	local line = vim.fn.line(".") - 1
	local col = vim.fn.col(".") - 1
	local diagnostics = vim.diagnostic.get(0, { lnum = line })
	if #diagnostics == 0 then
		return
	end
	local selected = diagnostics[1]
	local distance = math.huge
	for _, diagnostic in ipairs(diagnostics) do
		local start_col = diagnostic.col or 0
		local end_col = diagnostic.end_col or start_col
		if col >= start_col and col <= end_col then
			selected = diagnostic
			break
		end
		local current_distance = math.abs(col - start_col)
		if current_distance < distance then
			selected = diagnostic
			distance = current_distance
		end
	end
	local path = codex_path(0)
	if path then
		codex_send("Diagnostic: " .. format_diagnostic(path, selected))
	end
end

function M.codex_diagnostics(all_buffers)
	local lines = {}
	if all_buffers then
		for _, buf in ipairs(vim.api.nvim_list_bufs()) do
			if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buflisted then
				vim.list_extend(lines, diagnostic_context(buf))
			end
		end
	else
		lines = diagnostic_context(0)
	end
	if #lines > 0 then
		codex_send("Diagnostics: " .. table.concat(lines, " | "))
	end
end

function M.git_browse()
	local url = vim.fn.system("git remote get-url origin 2>/dev/null"):gsub("%s+", "")
	local file = vim.fn.expand("%")
	local line = vim.fn.line(".")
	local remote_url = url:gsub("git@", "https://"):gsub("%.git$", ""):gsub(":", "/")
	local browse_url = remote_url .. "/blob/main/" .. file .. "#L" .. line
	vim.fn.system({ "xdg-open", browse_url })
end

return M
