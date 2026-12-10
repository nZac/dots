-- Ctrl+h/j/k/l moves between Rex panes. Neovim gets the key instead and
-- calls `rex focus` itself once it reaches the edge of its splits.
local function runs_vim(block_id)
  local info = rex.block.call("com.superlogical.terminal", "process", { block_id = block_id })
  local name = info and info.foreground and info.foreground.name
  return name == "nvim" or name == "vim"
end

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("ctrl+" .. key, function(ctx)
    if runs_vim(ctx.block_id) then
      return false -- pass the key through
    end
    rex.session.focus_direction({ session_id = ctx.session_id, direction = direction })
    return true
  end)
end
