-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
--

-- Ctrl+h/j/k/l: move between splits, then into the neighbouring Rex pane.
-- The Rex half is in ~/.config/rex/init.lua.
for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  vim.keymap.set("n", "<C-" .. key .. ">", function()
    local before = vim.api.nvim_get_current_win()
    vim.cmd.wincmd(key)
    if vim.api.nvim_get_current_win() == before and vim.env.REX_BLOCK then
      vim.system({ "rex", "focus", direction })
    end
  end, { desc = "Go to " .. direction .. " split or Rex pane" })
end
