vim.g.mapleader = profile.leader
vim.opt.rtp:prepend(profile.plugins .. "/lazy.nvim")

require("lazy").setup({
  {
    "AstroNvim/AstroNvim",
    import = "astronvim.plugins",
    opts = { pin_plugins = false },
  },
  { "catppuccin/nvim", name = "catppuccin", lazy = false, opts = {} },
  { "AstroNvim/astroui", opts = { colorscheme = profile.palette } },
  { "AstroNvim/astrolsp", opts = { servers = { "pyright", "ruff", "ts_ls", "bashls" } } },
  { "nvim-treesitter/nvim-treesitter", lazy = false },
  { "max397574/better-escape.nvim", enabled = false },
  { "mason-org/mason.nvim", enabled = false },
  { "mason-org/mason-lspconfig.nvim", enabled = false },
  { "jay-babu/mason-null-ls.nvim", enabled = false },
  { "jay-babu/mason-nvim-dap.nvim", enabled = false },
  { "WhoIsSethDaniel/mason-tool-installer.nvim", enabled = false },
}, {
  -- Nix provides all the plugins, parsers, and language servers.
  dev = { path = profile.plugins, patterns = { "" }, fallback = false },
  install = { missing = false },
  pkg = { enabled = false },
  rocks = { enabled = false },
  lockfile = vim.fn.stdpath("state") .. "/lazy-lock.json",
})

vim.treesitter.language.register("javascript", "javascriptreact")
vim.treesitter.language.register("tsx", "typescriptreact")
vim.treesitter.language.register("bash", "sh")
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "python", "javascript", "javascriptreact", "typescript", "typescriptreact", "sh", "bash" },
  callback = function(event) vim.treesitter.start(event.buf) end,
})
vim.cmd.source(profile.vimrc)
