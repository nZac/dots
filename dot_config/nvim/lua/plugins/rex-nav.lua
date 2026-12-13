-- LazyVim's terminal-mode Ctrl+h/j/k/l stops at the edge of Neovim's splits.
-- Carry on into the neighbouring Rex pane, as the normal-mode keymaps do.
local function term_nav(key, direction)
  return {
    "<C-" .. key .. ">",
    function(self)
      -- Floating terminals (lazygit, ...) keep the key for themselves.
      if self:is_floating() then
        return "<C-" .. key .. ">"
      end
      vim.schedule(function()
        require("config.nav")(key, direction)
      end)
      return ""
    end,
    desc = "Go to " .. direction .. " split or Rex pane",
    expr = true,
    mode = "t",
  }
end

return {
  "folke/snacks.nvim",
  opts = {
    terminal = {
      win = {
        keys = {
          nav_h = term_nav("h", "left"),
          nav_j = term_nav("j", "down"),
          nav_k = term_nav("k", "up"),
          nav_l = term_nav("l", "right"),
        },
      },
    },
  },
}
