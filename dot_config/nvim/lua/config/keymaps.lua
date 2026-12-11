-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
--

-- Ctrl+h/j/k/l: move between splits, then into the neighbouring Rex pane.
-- The Rex half is in ~/.config/rex/init.lua.
local function nav(key, direction)
  -- `wincmd h/l` from a floating window (e.g. the Snacks explorer list) jumps
  -- back to the editor instead of moving by direction, so resolve floats to the
  -- split they sit on.
  local win = vim.api.nvim_get_current_win()
  local cfg = vim.api.nvim_win_get_config(win)
  while cfg.relative == "win" and cfg.win do
    win = cfg.win
    cfg = vim.api.nvim_win_get_config(win)
  end
  -- A free-floating window (lazy, noice, ...) goes straight to Rex.
  if cfg.relative == "" then
    local target = vim.api.nvim_win_call(win, function()
      local nr = vim.fn.winnr(key)
      return nr ~= vim.fn.winnr() and vim.fn.win_getid(nr) or nil
    end)
    if target then
      vim.api.nvim_set_current_win(target)
      return
    end
  end
  if vim.env.REX_BLOCK then
    vim.system({ "rex", "do", "nav", "direction=" .. direction, "-b", vim.env.REX_BLOCK })
  end
end

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  vim.keymap.set("n", "<C-" .. key .. ">", function()
    nav(key, direction)
  end, { desc = "Go to " .. direction .. " split or Rex pane" })
end
