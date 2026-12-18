-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- options.lua turns format-on-save off globally; re-enable it for Rust buffers only.
-- LazyVim formats through the LSP (rust-analyzer runs rustfmt), so no extra formatter is needed.
vim.api.nvim_create_autocmd("FileType", {
  pattern = "rust",
  callback = function(args)
    vim.b[args.buf].autoformat = true
  end,
})

-- Disable the default right-click popup menu
vim.cmd([[aunmenu PopUp]])
pcall(vim.api.nvim_del_augroup_by_name, "nvim.popupmenu")

-- Markdown: hard-wrap as you type at 80 columns.
vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function()
    vim.opt_local.textwidth = 80
    vim.opt_local.formatoptions:append("t")
  end,
})

-- Markdown: diagnostics off by default for the buffer (toggle back on with <leader>ud).
vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function(args)
    vim.diagnostic.enable(false, { bufnr = args.buf })
  end,
})
