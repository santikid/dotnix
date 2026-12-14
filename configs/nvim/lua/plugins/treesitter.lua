local parsers = {
	"astro",
	"bash",
	"css",
	"diff",
	"git_rebase",
	"gitcommit",
	"html",
	"javascript",
	"json",
	"json5",
	"lua",
	"make",
	"markdown",
	"markdown_inline",
	"nix",
	"python",
	"regex",
	"rust",
	"scss",
	"svelte",
	"swift",
	"toml",
	"tsx",
	"typescript",
	"yaml",
}

return {
	{
		"nvim-treesitter/nvim-treesitter",
		branch = "main",
		build = ":TSUpdate",
		lazy = false,
		config = function()
			-- The installer skips existing languages and also installs inherited
			-- queries (ecma, jsx, html_tags), which do not have parser binaries.
			local install = require("nvim-treesitter").install(parsers)
			if #vim.api.nvim_list_uis() == 0 and not install:wait() then
				vim.cmd.cquit()
			end
		end,
	},
	{
		"nvim-mini/mini.pairs",
		version = false,
		event = "InsertEnter",
		opts = {},
	},
	{
		"windwp/nvim-ts-autotag",
		config = function()
			require("nvim-ts-autotag").setup()
		end,
	},
}
