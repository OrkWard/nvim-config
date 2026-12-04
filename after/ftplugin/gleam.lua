-- runtime ftplugin falls back to 'smartindent'; indentation comes from nvim-treesitter's gleam indents.scm
vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
