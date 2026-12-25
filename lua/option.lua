-- ================================== Options ==================================
local opt = vim.opt

-- Indentation
opt.tabstop = 4 -- personal prefer
opt.expandtab = true -- default space
opt.shiftwidth = 4 -- default space sw
opt.softtabstop = -1 -- follow sw
opt.autoindent = true -- inherit indent from last line. this has no confict to si / ci / inde
-- si / ci / inde is dumb and should not be used here

-- Line numbers
opt.number = true
opt.relativenumber = true
opt.signcolumn = "yes" -- always reserve space so git signs don't shift text
opt.foldcolumn = "1"
opt.foldtext = "" -- closed fold shows its first line with normal highlighting
opt.fillchars:append({ fold = " ", foldsep = " ", foldinner = " " })
opt.statuscolumn = "%s%l %C " -- fold column after the line number, like zed

-- Behavior
opt.hidden = true -- allow vim make a dirty buffer hidden, but not unloaded (not so clear)
opt.jumpoptions:remove("clean") -- keep jumps to closed files; wiped virtual buffers still lose their marks
opt.jumpoptions:append("view") -- <C-o>/<C-i> restore the scroll position, not just the cursor
opt.splitbelow = true -- sp default bellow
opt.splitright = true -- vsp default right
opt.laststatus = 3 -- one global statusline for the current window
opt.wrap = false -- zw toggles per window
opt.linebreak = true -- line warp
opt.virtualedit = "block" -- vblock mode
opt.autoread = true -- re-read when focus
opt.ttimeoutlen = 50 -- timeout before escape string
opt.wildmode = "longest:full,full" -- command complete mode
opt.completeopt = "menuone,noinsert,popup"
opt.pumborder = "single"
opt.pummaxwidth = 48
opt.winborder = "single"

vim.api.nvim_create_autocmd("CompleteChanged", {
	callback = function()
		vim.schedule(function()
			local winid = vim.fn.complete_info().preview_winid
			if winid and vim.api.nvim_win_is_valid(winid) then
				vim.api.nvim_win_set_config(winid, { border = "single" })
			end
		end)
	end,
})

local complete_set = vim.api.nvim__complete_set
vim.api.nvim__complete_set = function(...)
	local result = complete_set(...)
	if result.winid and vim.api.nvim_win_is_valid(result.winid) then
		vim.api.nvim_win_set_config(result.winid, { border = "single" })
	end
	return result
end

-- Size markdown floats by rendered text: link URLs are concealed but counted by the default width.
-- Hover floats start at the hover target, prefer above it, and shift left to stay on screen.
local hover_ns = vim.api.nvim_create_namespace("nvim.lsp.hover_range")
local open_floating_preview = vim.lsp.util.open_floating_preview
vim.lsp.util.open_floating_preview = function(contents, syntax, opts)
	opts = opts or {}
	opts.max_width = opts.max_width or 80
	if syntax == "markdown" then
		-- Join hard-wrapped paragraph lines (a soft break in markdown) so the float wraps them once.
		local lines, fence, para = {}, false, false
		for _, line in ipairs(vim.split(table.concat(contents, "\n"), "\n")) do
			if line:match("^%s*```") then
				fence, para = not fence, false
				lines[#lines + 1] = line
			elseif fence or line:match("^%s*$") or line:match("^    ") then
				para = false
				lines[#lines + 1] = line
			else
				line = line:gsub("^%s+", "")
				local block = line:match("^[-*+]%s") or line:match("^%d+[.)]%s") or line:match("^[#>|]")
				if para and not block then
					lines[#lines] = lines[#lines] .. " " .. line
				else
					lines[#lines + 1] = line
				end
				para = not line:match("^[#|]") and not line:match("^[-*_=]+$") and not line:match("  $") and not line:match("\\$")
			end
		end
		contents = lines
	end
	local bufnr, winid = open_floating_preview(contents, syntax, opts)
	if not vim.api.nvim_win_is_valid(winid) then
		return bufnr, winid
	end
	local config = vim.api.nvim_win_get_config(winid)
	if config.relative == "" or winid == vim.api.nvim_get_current_win() then
		return bufnr, winid
	end
	local hover = opts.focus_id == "textDocument/hover"
	local width = config.width
	if syntax == "markdown" then
		-- Keep the cursor line rendered after focusing the float.
		vim.wo[winid].concealcursor = "nvc"
		local text_width = 0
		for _, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)) do
			text_width = math.max(text_width, vim.fn.strdisplaywidth((line:gsub("%[([^%]]*)%]%b()", "%1"))))
		end
		for _, chunk in ipairs(config.title or {}) do
			text_width = math.max(text_width, vim.fn.strdisplaywidth(chunk[1]))
		end
		if text_width > 0 and text_width < width then
			-- Every rendered line fits now; wrap would still count the concealed URLs.
			width = text_width
			vim.wo[winid].wrap = false
			vim.api.nvim_win_set_config(winid, { width = width })
		elseif not hover then
			return bufnr, winid
		end
	elseif not hover then
		return bufnr, winid
	end
	local height = vim.api.nvim_win_text_height(winid, {}).all
	height = math.min(height, opts.max_height or height)
	if not hover then
		-- Re-anchor: the popup side was chosen for the original width.
		vim.api.nvim_win_set_config(winid, vim.lsp.util.make_floating_popup_options(width, height, opts))
		return bufnr, winid
	end
	local cursor = vim.api.nvim_win_get_cursor(0)
	local mark = vim.api.nvim_buf_get_extmarks(0, hover_ns, { cursor[1] - 1, 0 }, { cursor[1] - 1, -1 }, {
		overlap = true,
		limit = 1,
	})[1]
	local start_col = mark and mark[3] + 1 or vim.fn.searchpos([[\<]], "bcnW", cursor[1])[2]
	local pos = vim.fn.screenpos(0, cursor[1], start_col > 0 and start_col or cursor[2] + 1)
	if pos.row == 0 then
		pos = vim.fn.screenpos(0, cursor[1], cursor[2] + 1)
	end
	local edge = config.border and config.border[2] ~= "" and 1 or 0
	local win_top = vim.fn.win_screenpos(0)[1]
	local above = pos.row - win_top
	local below = win_top + vim.fn.winheight(0) - 1 - pos.row
	local anchor, row = "SW", pos.row - 1
	if height + 2 * edge > above then
		anchor, row = "NW", pos.row
		height = math.max(1, math.min(height, below - 2 * edge))
	end
	vim.api.nvim_win_set_config(winid, {
		relative = "editor",
		anchor = anchor,
		row = row,
		col = math.max(0, math.min(pos.col - 1 - edge, vim.o.columns - width - 2 * edge)),
		width = width,
		height = height,
	})
	return bufnr, winid
end

local diagnostic_set = vim.diagnostic.set
local pending_diagnostics = {}

vim.diagnostic.set = function(namespace, bufnr, diagnostics, opts)
	local current_buf = vim.api.nvim_get_current_buf()
	local mode = vim.api.nvim_get_mode().mode:sub(1, 1)
	if (mode == "i" or mode == "s") and (bufnr == 0 or bufnr == current_buf) then
		pending_diagnostics[current_buf] = pending_diagnostics[current_buf] or {}
		pending_diagnostics[current_buf][namespace] = { diagnostics = diagnostics, opts = opts }
		return
	end
	diagnostic_set(namespace, bufnr, diagnostics, opts)
end

vim.api.nvim_create_autocmd("ModeChanged", {
	pattern = "*:n",
	callback = function(event)
		vim.schedule(function()
			if vim.api.nvim_get_mode().mode:sub(1, 1) ~= "n" then
				return
			end
			local pending = pending_diagnostics[event.buf]
			pending_diagnostics[event.buf] = nil
			if not pending then
				return
			end
			for namespace, update in pairs(pending) do
				diagnostic_set(namespace, event.buf, update.diagnostics, update.opts)
			end
		end)
	end,
})

vim.diagnostic.config({
	float = {
		border = { "┌", "─", "┐", "│", "┘", "─", "└", "│" },
		header = "",
		title = " Diagnostic ",
		title_pos = "left",
		max_width = 60,
		prefix = function(diagnostic)
			local name = vim.diagnostic.severity[diagnostic.severity]:lower()
			return name:sub(1, 1):upper() .. "  ", "DiagnosticFloating" .. name:sub(1, 1):upper() .. name:sub(2)
		end,
		suffix = function(diagnostic)
			return diagnostic.code and "  · " .. diagnostic.code or "", "Comment"
		end,
	},
	jump = {
		on_jump = function(diagnostic, bufnr)
			if diagnostic then
				vim.diagnostic.open_float({
					bufnr = bufnr,
					scope = "cursor",
					focus = false,
					title = diagnostic.source and " " .. diagnostic.source .. " " or " Diagnostic ",
				})
			end
		end,
	},
})

-- Search
opt.ignorecase = true
opt.smartcase = true
opt.hlsearch = true
opt.incsearch = true

-- Fold: files open unfolded
opt.foldlevelstart = 99

-- Session
opt.sessionoptions = "blank,buffers,curdir,folds,help,tabpages,winsize,terminal"

-- UI
opt.termguicolors = true
opt.guicursor = "n-v-c:block,i-ci-ve:ver25,r-cr:hor20,o:hor50,a:Cursor"
vim.api.nvim_create_autocmd("ModeChanged", {
	callback = function()
		local mode = vim.api.nvim_get_mode().mode
		if mode == "s" or mode == "S" or mode == "\19" then
			vim.o.guicursor = "n-c:block,v:ver25,i-ci-ve:ver25,r-cr:hor20,o:hor50,a:Cursor"
		elseif vim.v.event.old_mode == "s" or vim.v.event.old_mode == "S" or vim.v.event.old_mode == "\19" then
			vim.o.guicursor = "n-v-c:block,i-ci-ve:ver25,r-cr:hor20,o:hor50,a:Cursor"
		end
	end,
})
vim.api.nvim_command("colorscheme zed_onelight")

local function highlight_enclosing_pair()
	if vim.w.enclosing_matchparen_id then
		pcall(vim.fn.matchdelete, vim.w.enclosing_matchparen_id)
		vim.w.enclosing_matchparen_id = nil
	end

	local mode = vim.api.nvim_get_mode().mode:sub(1, 1)
	if (mode ~= "n" and mode ~= "i" and mode ~= "R") or vim.bo.matchpairs == "" or vim.fn.pumvisible() == 1 then
		return
	end

	local cursor = vim.api.nvim_win_get_cursor(0)
	local line = vim.api.nvim_get_current_line()
	local char = line:sub(cursor[2] + 1, cursor[2] + 1)
	local before = line:sub(cursor[2], cursor[2])
	if char:find("[(){}%[%]]") or ((mode == "i" or mode == "R") and before:find("[(){}%[%]]")) then
		return
	end

	local ok, node = pcall(vim.treesitter.get_node, { bufnr = 0, ignore_injections = false })
	if not ok then
		return
	end
	local pairs = { ["("] = ")", ["["] = "]", ["{"] = "}" }
	while node do
		local child_count = node:child_count()
		if child_count >= 2 then
			local open = node:child(0)
			local close = node:child(child_count - 1)
			if pairs[open:type()] == close:type() then
				local open_row, open_col = open:start()
				local close_row, close_col = close:start()
				vim.w.enclosing_matchparen_id = vim.fn.matchaddpos("MatchParen", {
					{ open_row + 1, open_col + 1, 1 },
					{ close_row + 1, close_col + 1, 1 },
				}, 10)
				return
			end
		end
		node = node:parent()
	end
end

vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "WinEnter", "BufWinEnter", "TextChanged", "TextChangedI" }, {
	callback = highlight_enclosing_pair,
})

-- Keep cursor away from screen edges (scroll offset)
opt.scrolloff = 5 -- Keep 5 lines above/below cursor
opt.sidescrolloff = 10 -- Keep 10 columns left/right of cursor

-- Whitespace display: like Zed's show_whitespaces = "selection", draw
-- invisibles only inside the visual selection, clipped to the visible rows
local visual_whitespace = {}
local visual_whitespace_ns = vim.api.nvim_create_namespace("visual_whitespace")
vim.api.nvim_set_decoration_provider(visual_whitespace_ns, {
	on_win = function(_, winid, bufnr, toprow, botrow)
		visual_whitespace = {}
		if winid ~= vim.api.nvim_get_current_win() then
			return false
		end
		local mode = vim.api.nvim_get_mode().mode
		if mode ~= "v" and mode ~= "V" and mode ~= "\22" then
			return false
		end
		local from, to = vim.fn.getpos("v"), vim.fn.getpos(".")
		if from[2] > to[2] or (from[2] == to[2] and from[3] > to[3]) then
			from, to = to, from
		end
		-- Blockwise columns depend on both corners, so only clip charwise/linewise
		if mode ~= "\22" then
			if from[2] < toprow + 1 then
				from = { 0, toprow + 1, 1, 0 }
			end
			if to[2] > botrow + 1 then
				local line = vim.api.nvim_buf_get_lines(bufnr, botrow, botrow + 1, false)[1] or ""
				to = { 0, botrow + 1, math.max(#line, 1), 0 }
			end
			if from[2] > to[2] then
				return false
			end
		end
		for _, segment in ipairs(vim.fn.getregionpos(from, to, { type = mode })) do
			visual_whitespace[segment[1][2] - 1] = { segment[1][3], segment[2][3] }
		end
	end,
	on_line = function(_, _, bufnr, row)
		local range = visual_whitespace[row]
		if not range then
			return
		end
		local line = vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1]
		for col = range[1], math.min(range[2], #line) do
			local byte = line:byte(col)
			if byte == 32 or byte == 9 then
				vim.api.nvim_buf_set_extmark(bufnr, visual_whitespace_ns, row, col - 1, {
					virt_text = { { byte == 32 and "·" or "→", "VisualWhitespace" } },
					virt_text_pos = "overlay",
					hl_mode = "combine",
					ephemeral = true,
				})
			end
		end
	end,
})

-- Disable unused providers
vim.g.loaded_python3_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_node_provider = 0

-- babashka: runtime maps .bb to bitbake and knows no `bb` shebang
vim.filetype.add({
	extension = { bb = "clojure" },
	pattern = {
		[".*"] = {
			function(_, bufnr)
				local line = vim.api.nvim_buf_get_lines(bufnr, 0, 1, false)[1] or ""
				if line:match("^#!.*%f[%w]bb%f[%W]") then
					return "clojure"
				end
			end,
			{ priority = -math.huge },
		},
	},
})
