-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
--

-- Ctrl+h/j/k/l: move between splits, then into the neighbouring Rex pane.
local nav = require("config.nav")

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  vim.keymap.set("n", "<C-" .. key .. ">", function()
    nav(key, direction)
  end, { desc = "Go to " .. direction .. " split or Rex pane" })
end
