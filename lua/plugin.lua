-- ================================== Plugins ==================================
-- nvim-surround sets ys/ds/cs and visual S from its plugin file, which runs as
-- soon as vim.pack.add loads it. This config spends those keys elsewhere and
-- binds the <Plug> mappings to the m object in lua/keymap.lua instead.
vim.g.nvim_surround_no_mappings = true

vim.pack.add({
	"https://github.com/nvim-mini/mini.pick",
	"https://github.com/nvim-mini/mini.snippets",
	"https://github.com/nvim-mini/mini.align",
	"https://github.com/kylechui/nvim-surround",
	"https://github.com/stevearc/conform.nvim.git",
	"https://github.com/tpope/vim-sleuth.git",
	"https://github.com/lukas-reineke/indent-blankline.nvim.git",
	"https://github.com/gbprod/substitute.nvim.git",
	"https://github.com/nvim-lualine/lualine.nvim.git",
	"https://github.com/nvim-tree/nvim-web-devicons.git",
	"https://github.com/nvim-tree/nvim-tree.lua.git",
	"https://github.com/smoka7/hop.nvim.git",
	"https://github.com/altermo/ultimate-autopair.nvim.git",
	"https://github.com/neovim/nvim-lspconfig.git",
	"https://github.com/nvim-treesitter/nvim-treesitter.git",
	{ src = "https://github.com/nvim-treesitter/nvim-treesitter-textobjects.git", version = "main" },
	"https://github.com/stevearc/quicker.nvim.git",
	"https://github.com/lewis6991/gitsigns.nvim.git",
	"https://github.com/nvim-lua/plenary.nvim.git",
	"https://github.com/NeogitOrg/neogit.git",
})

local mini_snippets = require("mini.snippets")
mini_snippets.setup({
	snippets = { mini_snippets.gen_loader.from_lang() },
	mappings = { expand = "", jump_next = "", jump_prev = "", stop = "" },
})
vim.snippet.expand = function(body)
	mini_snippets.default_insert({ body = body })
end
vim.api.nvim_create_autocmd("User", {
	pattern = "MiniSnippetsSessionJump",
	callback = function(event)
		if event.data.tabstop_to == "0" then
			mini_snippets.session.stop()
		end
	end,
})

local mini_align = require("mini.align")
mini_align.setup({
	-- only visual za starts it; the normal-mode operator would shadow the fold toggle
	mappings = { start = "za", start_with_preview = "" },
	modifiers = {
		-- u: align at the first gap before an uppercase letter, e.g. CLI help descriptions
		u = function(steps, opts)
			opts.split_pattern = "%s+%f[%u]"
			table.insert(steps.pre_justify, mini_align.gen_step.filter("n == 1"))
			table.insert(steps.pre_justify, mini_align.gen_step.trim())
			opts.merge_delimiter = " "
		end,
	},
})
vim.keymap.del("n", "za")

require("nvim-web-devicons").set_icon({
	go = { icon = "󰟓", color = "#00ADD8", cterm_color = "38", name = "Go" },
	["go.mod"] = { icon = "󰟓", color = "#00ADD8", cterm_color = "38", name = "GoMod" },
	["go.sum"] = { icon = "󰟓", color = "#00ADD8", cterm_color = "38", name = "GoSum" },
})
vim.api.nvim_set_hl(0, "NvimTreeHiddenCursor", { bg = "#000000", blend = 100 })

-- nvim-tree links its git icons to syntax groups by default, which says nothing
-- about git. Give every state its own colour from the theme palette instead.
for group, color in pairs({
	NvimTreeGitNewIcon = "#649f57",
	NvimTreeGitStagedIcon = "#5b79e3",
	NvimTreeGitDirtyIcon = "#dabb7e",
	NvimTreeGitDeletedIcon = "#d36151",
	NvimTreeGitRenamedIcon = "#a449ab",
	NvimTreeGitMergeIcon = "#ad6e25",
	NvimTreeGitIgnoredIcon = "#a2a3a7",
}) do
	vim.api.nvim_set_hl(0, group, { fg = color })
end

local tree_visual_ns = vim.api.nvim_create_namespace("nvim_tree_visual")

require("nvim-tree").setup({
	disable_netrw = false,
	hijack_netrw = false,
	hijack_directories = { enable = false },
	on_attach = function(bufnr)
		local api = require("nvim-tree.api")
		vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, {
			buffer = bufnr,
			command = "set guicursor=a:block-NvimTreeHiddenCursor | setlocal sidescrolloff=0",
		})
		vim.api.nvim_create_autocmd({ "BufLeave", "WinLeave", "CmdlineEnter" }, {
			buffer = bufnr,
			command = "set guicursor=n-v-c:block,i-ci-ve:ver25,r-cr:hor20,o:hor50,a:Cursor",
		})
		vim.api.nvim_create_autocmd("CmdlineLeave", {
			buffer = bufnr,
			command = "set guicursor=a:block-NvimTreeHiddenCursor",
		})
		vim.api.nvim_create_autocmd({ "ModeChanged", "CursorMoved" }, {
			buffer = bufnr,
			callback = function()
				vim.api.nvim_buf_clear_namespace(bufnr, tree_visual_ns, 0, -1)
				local mode = vim.api.nvim_get_mode().mode
				if mode ~= "v" and mode ~= "V" and mode ~= "\22" then
					return
				end
				local first, last = vim.fn.line("v"), vim.fn.line(".")
				if first > last then
					first, last = last, first
				end
				for line = first, last do
					vim.api.nvim_buf_set_extmark(bufnr, tree_visual_ns, line - 1, 0, { line_hl_group = "Visual" })
				end
			end,
		})
		vim.keymap.set("n", "v", "V", { buffer = bufnr, nowait = true })
		vim.keymap.set("n", "<C-h>", "zh", { buffer = bufnr })
		vim.keymap.set("n", "<C-l>", "zl", { buffer = bufnr })
		if vim.api.nvim_get_current_buf() == bufnr then
			vim.o.guicursor = "a:block-NvimTreeHiddenCursor"
			vim.wo.sidescrolloff = 0
		end
		vim.keymap.set("n", "<CR>", function()
			local node = api.tree.get_node_under_cursor()
			if node and node.parent then
				api.node.open.edit(node)
			end
		end, { buffer = bufnr })
		-- <Space>: toggle on a folder, open on a file
		vim.keymap.set("n", "<Space>", function()
			local node = api.tree.get_node_under_cursor()
			if node and node.parent then
				api.node.open.edit(node)
			end
		end, { buffer = bufnr, nowait = true })
		vim.keymap.set("n", "<2-LeftMouse>", api.node.open.edit, { buffer = bufnr })
		vim.keymap.set("n", "l", function()
			local node = api.tree.get_node_under_cursor()
			if node and node.parent then
				api.node.open.edit(node)
			end
		end, { buffer = bufnr })
		vim.keymap.set("n", "h", api.node.navigate.parent_close, { buffer = bufnr })
		vim.keymap.set("n", "%", api.fs.create, { buffer = bufnr })
		vim.keymap.set("n", "d", function()
			local node = api.tree.get_node_under_cursor()
			local directory = node.type == "directory" and node.absolute_path or node.parent.absolute_path
			vim.ui.input({ prompt = "Create directory: " }, function(name)
				if not name or name == "" then
					return
				end
				local ok, error = vim.uv.fs_mkdir(vim.fs.joinpath(directory, name), 493)
				if not ok then
					vim.notify(error, vim.log.levels.ERROR)
					return
				end
				api.tree.reload()
			end)
		end, { buffer = bufnr, nowait = true })
		vim.keymap.set("n", "x", function()
			local node = api.tree.get_node_under_cursor()
			if not node then
				return
			end

			if vim.fn.has("win32") == 1 then
				local path = node.absolute_path:gsub("/", "\\")
				vim.system({ "explorer.exe", "/select," .. path }, { detach = true })
			elseif vim.fn.has("macunix") == 1 then
				vim.system({ "open", "-R", node.absolute_path }, { detach = true })
			else
				vim.ui.open(vim.fs.dirname(node.absolute_path))
			end
		end, { buffer = bufnr })
		-- prompts y/N, and deletes the whole range when used from visual mode
		vim.keymap.set({ "n", "x" }, "D", api.fs.remove, { buffer = bufnr, nowait = true })
		vim.keymap.set("n", "R", api.tree.reload, { buffer = bufnr })
		vim.keymap.set("n", "/", function()
			local node = api.tree.get_node_under_cursor()
			vim.cmd("wincmd p")
			require("quickfix").search("", { node.absolute_path })
		end, { buffer = bufnr, nowait = true })
		vim.keymap.set("n", "q", api.tree.close, { buffer = bufnr })
	end,
	view = {
		cursorline = true,
		cursorlineopt = "line",
		side = "left",
		signcolumn = "no",
		width = 30,
	},
	renderer = {
		root_folder_label = ":t",
		indent_markers = { enable = true },
		icons = {
			-- same language as the editor: one solid bar on the right, the state
			-- is carried by the colour alone
			git_placement = "right_align",
			glyphs = {
				git = {
					unstaged = "\u{258e}",
					staged = "\u{258e}",
					unmerged = "\u{258e}",
					renamed = "\u{258e}",
					untracked = "\u{258e}",
					deleted = "\u{258e}",
					ignored = "\u{258e}",
				},
			},
			show = {
				file = true,
				folder = true,
				folder_arrow = true,
				git = true,
				modified = true,
				hidden = false,
				diagnostics = false,
				bookmarks = false,
			},
		},
	},
	filters = { git_ignored = true },
})

require("buffers")

if vim.fn.has("nvim-0.13") == 0 then
	vim.api.nvim_create_autocmd("SessionWritePost", {
		callback = function()
			require("nvim-tree.session").save()
		end,
	})
	vim.api.nvim_create_autocmd("SessionLoadPost", {
		once = true,
		callback = function()
			if vim.v.startreason == "restart" then
				local api = require("nvim-tree.api")
				for _, window in ipairs(vim.api.nvim_list_wins()) do
					if api.tree.is_tree_buf(vim.api.nvim_win_get_buf(window)) then
						local pending = true
						api.events.subscribe(api.events.Event.TreeOpen, function()
							if pending then
								pending = false
								vim.schedule(function()
									if vim.bo.filetype == "NvimTree" then
										vim.cmd("wincmd p")
									end
									vim.o.guicursor = "n-v-c:block,i-ci-ve:ver25,r-cr:hor20,o:hor50,a:Cursor"
								end)
							end
						end)
						break
					end
				end
			end
			require("nvim-tree.session").restore()
			vim.schedule(function()
				if vim.bo.filetype == "NvimTree" then
					vim.o.guicursor = "a:block-NvimTreeHiddenCursor"
				else
					vim.o.guicursor = "n-v-c:block,i-ci-ve:ver25,r-cr:hor20,o:hor50,a:Cursor"
				end
			end)
		end,
	})
end

vim.api.nvim_create_autocmd("WinClosed", {
	callback = function()
		vim.schedule(function()
			local windows = {}
			for _, window in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
				if vim.api.nvim_win_get_config(window).relative == "" then
					table.insert(windows, window)
				end
			end
			if #windows == 1 and vim.bo[vim.api.nvim_win_get_buf(windows[1])].filetype == "NvimTree" then
				vim.api.nvim_set_current_win(windows[1])
				vim.cmd("quit")
			end
		end)
	end,
})

require("quicker").setup({
	constrain_cursor = false,
	edit = { enabled = false },
	follow = { enabled = false },
	highlight = { treesitter = false, lsp = false, load_buffers = false },
	keys = {},
	trim_leading_whitespace = false,
})

vim.api.nvim_create_autocmd("User", {
	pattern = "TSUpdate",
	callback = function()
		local parsers = require("nvim-treesitter.parsers")
		parsers.asciidoc = {
			install_info = {
				url = "https://github.com/cathaysia/tree-sitter-asciidoc",
				revision = "ade998931aeac0a10ca592b421cdb1f2f088f6c9",
				location = "tree-sitter-asciidoc",
				queries = "tree-sitter-asciidoc/queries",
			},
			requires = { "asciidoc_inline" },
		}
		parsers.asciidoc_inline = {
			install_info = {
				url = "https://github.com/cathaysia/tree-sitter-asciidoc",
				revision = "ade998931aeac0a10ca592b421cdb1f2f088f6c9",
				location = "tree-sitter-asciidoc_inline",
				queries = "tree-sitter-asciidoc_inline/queries",
			},
		}
	end,
})

vim.api.nvim_create_autocmd("FileType", {
	callback = function(event)
		if vim.b[event.buf].bigfile then
			return
		end
		local start = function()
			if
				not vim.api.nvim_buf_is_valid(event.buf)
				or not vim.api.nvim_buf_is_loaded(event.buf)
				or vim.bo[event.buf].filetype ~= event.match
				or vim.b[event.buf].bigfile
			then
				return
			end
			-- a parser without highlights (e.g. a leftover .so) would clear 'syntax'
			-- and then fail, leaving no highlighting at all
			local lang = vim.treesitter.language.get_lang(event.match)
			if lang and vim.treesitter.query.get(lang, "highlights") then
				pcall(vim.treesitter.start, event.buf)
			end
			if lang and vim.treesitter.query.get(lang, "folds") then
				for _, win in ipairs(vim.fn.win_findbuf(event.buf)) do
					vim.wo[win].foldmethod = "expr"
					vim.wo[win].foldexpr = "v:lua.vim.treesitter.foldexpr()"
				end
			end
		end
		if vim.v.vim_did_enter == 1 then
			-- hidden buffers (gitsigns' removed-line sources) capture highlights right away;
			-- FileType on a non-current buffer runs it inside a temporary autocmd window
			local shown = vim.tbl_filter(function(win)
				return vim.fn.win_gettype(win) ~= "autocmd"
			end, vim.fn.win_findbuf(event.buf))
			if #shown == 0 then
				start()
				return
			end
			vim.defer_fn(start, 20)
		else
			vim.api.nvim_create_autocmd("VimEnter", {
				once = true,
				callback = function()
					vim.defer_fn(start, 100)
				end,
			})
		end
	end,
})

require("mini.pick").setup({
	window = {
		config = function()
			local height = math.floor(0.618 * vim.o.lines)
			local width = math.floor(0.618 * vim.o.columns)
			return {
				anchor = "NW",
				border = { "┌", "─", "┐", "│", "┘", "─", "└", "│" },
				height = height,
				width = width,
				row = math.floor(0.5 * (vim.o.lines - height)),
				col = math.floor(0.5 * (vim.o.columns - width)),
			}
		end,
		prompt_prefix = "",
	},
})
vim.api.nvim_create_autocmd("User", {
	pattern = "MiniPickStart",
	callback = function()
		vim.wo[MiniPick.get_picker_state().windows.main].scrolloff = 5
	end,
})
do
	local pick = require("mini.pick")

	local divider = vim.api.nvim_create_namespace("file_buffer_picker")

	pick.registry.files = function()
		local cwd = vim.fn.getcwd()
		local open, buffers = {}, {}
		for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
			local name = info.name ~= "" and vim.fn.fnamemodify(info.name, ":~:.") or "[No Name]"
			table.insert(buffers, { text = name, bufnr = info.bufnr, _lastused = info.lastused or 0 })
			if info.name ~= "" then
				open[vim.fs.normalize(info.name)] = true
			end
		end
		table.sort(buffers, function(a, b)
			return a._lastused > b._lastused
		end)
		for _, item in ipairs(buffers) do
			item._lastused = nil
		end

		return pick.builtin.cli({
			command = { "rg", "--files", "--color=never" },
			postprocess = function(paths)
				local items = vim.list_slice(buffers)
				for _, path in ipairs(paths) do
					if path ~= "" and not open[vim.fs.normalize(vim.fs.joinpath(cwd, path))] then
						table.insert(items, path)
					end
				end
				return items
			end,
		}, {
			source = {
				name = "Buffers / Files",
				match = function(stritems, inds, query)
					coroutine.wrap(function()
						local matches = pick.default_match(stritems, inds, query, { sync = true })
						if not matches then
							return
						end
						local buffer_matches, file_matches = {}, {}
						for _, index in ipairs(matches) do
							table.insert(index <= #buffers and buffer_matches or file_matches, index)
						end
						vim.list_extend(buffer_matches, file_matches)
						pick.set_picker_match_inds(buffer_matches)
					end)()
				end,
				show = function(buf_id, items, query)
					pick.default_show(buf_id, items, query, { show_icons = true })
					vim.api.nvim_buf_clear_namespace(buf_id, divider, 0, -1)
					for index = 2, #items do
						if type(items[index - 1]) == "table" and type(items[index]) == "string" then
							local width = vim.api.nvim_win_get_width(pick.get_picker_state().windows.main)
							vim.api.nvim_buf_set_extmark(buf_id, divider, index - 1, 0, {
								virt_lines = { { { string.rep("─", width), "Comment" } } },
								virt_lines_above = true,
								virt_lines_leftcol = true,
							})
							break
						end
					end
				end,
			},
		})
	end
end

require("nvim-surround").setup({})

do
	local prettier = { "prettierd", "prettier", stop_after_first = true }

	require("conform").setup({
		formatters_by_ft = {
			go = { "gofmt" },
			lua = { "stylua" },
			python = { "isort", "black" },
			rust = { "rustfmt", lsp_format = "fallback" },
			zig = { "zigfmt" },
			nim = { "nimpretty" },
			gleam = { "gleam" },
			javascript = prettier,
			javascriptreact = prettier,
			typescript = prettier,
			typescriptreact = prettier,
			json = prettier,
			jsonc = prettier,
			css = prettier,
			scss = prettier,
			less = prettier,
			html = prettier,
			yaml = prettier,
			markdown = prettier,
			["markdown.mdx"] = prettier,
			graphql = prettier,
		},
	})
end

require("ibl").setup({
	indent = { char = "│" },
})

require("substitute").setup()
do
	local colors = {
		yellow = "#dabb7e",
		red = "#d36151",
		orange = "#d3604f",
		blue = "#5b79e3",
		dark_blue = "#4a62db",
		purple = "#a449ab",
		violet = "#9294be",
		green = "#649f57",
		gold = "#ad6e25",
		cyan = "#3882b7",
		light_black = "#2e323a",
		gray = "#eaeaed",
		dark_gray = "#ebebec",
		light_gray = "#a2a3a7",
		blue_gray = "#d9dcea",
		faint_gray = "#efefef",
		linenr = "#b0b1b3",
		black = "#383a41",
		white = "#fafafa",
	}

	local zed_onelight = {
		normal = {
			a = { fg = colors.white, bg = colors.blue, gui = "bold" },
			b = { fg = colors.black, bg = colors.gray },
			c = { fg = colors.black, bg = colors.dark_gray },
		},
		insert = {
			a = { fg = colors.white, bg = colors.green, gui = "bold" },
			b = { fg = colors.black, bg = colors.gray },
			c = { fg = colors.black, bg = colors.dark_gray },
		},
		visual = {
			a = { fg = colors.white, bg = colors.purple, gui = "bold" },
			b = { fg = colors.black, bg = colors.gray },
			c = { fg = colors.black, bg = colors.dark_gray },
		},
		replace = {
			a = { fg = colors.white, bg = colors.red, gui = "bold" },
			b = { fg = colors.black, bg = colors.gray },
			c = { fg = colors.black, bg = colors.dark_gray },
		},
		command = {
			a = { fg = colors.white, bg = colors.orange, gui = "bold" },
			b = { fg = colors.black, bg = colors.gray },
			c = { fg = colors.black, bg = colors.dark_gray },
		},
		inactive = {
			a = { fg = colors.light_gray, bg = colors.faint_gray },
			b = { fg = colors.light_gray, bg = colors.faint_gray },
			c = { fg = colors.light_gray, bg = colors.faint_gray },
		},
	}

	require("lualine").setup({
		options = {
			theme = zed_onelight,
			component_separators = { left = "/", right = "/" },
			icons_enabled = false,
			globalstatus = true,
		},
		sections = {
			lualine_c = {
				{ "filename", path = 1, shorting_target = 0 },
				{
					function()
						return vim.b.format_error or ""
					end,
					color = { fg = colors.red },
				},
			},
			lualine_x = { { "lsp_status", ignore_lsp = { "mini.snippets" } }, "encoding", "fileformat", "filetype" },
		},
	})
end

local border = { "┌", "─", "┐", "│", "┘", "─", "└", "│" }

local git_bar = "\u{258e}"
local git_signs = {
	add = { text = git_bar },
	change = { text = git_bar },
	changedelete = { text = git_bar },
	untracked = { text = git_bar },
}

require("gitsigns").setup({
	signcolumn = true,
	signs = git_signs,
	signs_staged = git_signs,
	preview_config = { border = border },
	on_attach = function(bufnr)
		-- large buffers are already running without treesitter/LSP
		if vim.b[bufnr].bigfile then
			return false
		end

		local gitsigns = require("gitsigns")
		local function map(lhs, rhs)
			vim.keymap.set("n", lhs, rhs, { buffer = bufnr })
		end

		map("]h", function()
			gitsigns.nav_hunk("next")
		end)
		map("[h", function()
			gitsigns.nav_hunk("prev")
		end)
		map("]g", function()
			gitsigns.nav_hunk("next")
		end)
		map("[g", function()
			gitsigns.nav_hunk("prev")
		end)
		map("<M-'>", function()
			local preview = require("gitsigns.actions.preview")
			if preview.has_preview_inline(bufnr) then
				preview.clear_preview_inline(bufnr)
			else
				gitsigns.preview_hunk_inline()
			end
		end)
	end,
})

require("neogit").setup({
	disable_hint = true,
	graph_style = "unicode",
	signs = {
		hunk = { "", "" },
		item = { "", "" },
		section = { "", "" },
	},
})

require("hop").setup()

require("ultimate-autopair").setup({
	-- the split pair into three lines only triggers when no extra token between
	cr = {
		conf = {
			cond = function(fn, o)
				if fn.in_lisp() then
					return false
				end
				local prev = o.col > 1 and o.line:sub(o.col - 1, o.col - 1) or ""
				local nextc = o.line:sub(o.col, o.col)
				local pairs = { ["("] = ")", ["["] = "]", ["{"] = "}" }
				return pairs[prev] == nextc
			end,
		},
	},
	bs = {
		delete_from_end = false,
	},
})
