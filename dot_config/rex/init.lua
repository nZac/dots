-- Ctrl+h/j/k/l moves between Rex panes. Neovim gets the key instead and
-- calls `rex do nav` itself once it reaches the edge of its splits.
local function runs_vim(block_id)
  local info = rex.block.call("com.superlogical.terminal", "process", { block_id = block_id })
  local name = info and info.foreground and info.foreground.name
  return name == "nvim" or name == "vim"
end

local SHELL = "com.superlogical.terminal.shell"
-- The part of the window that arranged floating panes cover, centered.
local AREA = 0.9
local EDGE = (1 - AREA) / 2
-- Space between panes in grid mode, as a fraction of the window.
local GAP = 0.01

-- "stacked" or "grid", per window. Forgotten when the config is reloaded.
local modes = {}

-- The window holding the block: its ID, its floating layers (back to front)
-- and the layer the block is in.
local function locate(ctx)
  local view = rex.session.view({ session_id = ctx.session_id })
  for _, window in ipairs(view.windows or {}) do
    local own, floating = nil, {}
    for _, layer in ipairs(window.layers or {}) do
      for _, block in ipairs(layer.blocks or {}) do
        if block.block_id == ctx.block_id then
          own = layer
        end
      end
      if layer.kind ~= "tiled" then
        table.insert(floating, layer)
      end
    end
    if own then
      return window.window_id, floating, own
    end
  end
  return nil, {}, nil
end

local function any_showing(layers)
  for _, layer in ipairs(layers) do
    if layer.state ~= "minimized" then
      return true
    end
  end
  return false
end

-- Stacked: all centered, each peeking out above the one in front of it.
local function stacked_bounds(i, n)
  local peek = n > 1 and math.min(0.05, 0.3 / (n - 1)) or 0
  return { EDGE, EDGE + peek * (i - 1), AREA, AREA - peek * (n - 1) }
end

-- Grid: side by side, with the last row stretched to fill the width.
local function grid_bounds(i, n)
  local cols = math.ceil(math.sqrt(n))
  local rows = math.ceil(n / cols)
  local row = math.floor((i - 1) / cols)
  local in_row = row == rows - 1 and n - row * cols or cols
  local w, h = AREA / in_row, AREA / rows
  -- Each cell is inset by half the gap on every side, so neighbours end up GAP apart.
  return { EDGE + w * ((i - 1) % cols) + GAP / 2, EDGE + h * row + GAP / 2, w - GAP, h - GAP }
end

local function arrange(ctx, window_id)
  local _, layers = locate(ctx)
  local bounds = modes[window_id] == "grid" and grid_bounds or stacked_bounds
  for i, layer in ipairs(layers) do
    rex.session.resize_layer({
      session_id = ctx.session_id,
      layer_id = layer.layer_id,
      bounds = bounds(i, #layers),
    })
  end
end

local function focus_layer(ctx, layer)
  rex.session.set_layer_state({
    session_id = ctx.session_id,
    layer_id = layer.layer_id,
    state = "normal",
    focus = true,
  })
end

-- Every block in these layers, with where it sits in the window.
local function block_rects(layers)
  local found = {}
  local function walk(node)
    if not node then
      return
    elseif node.block_id then
      table.insert(found, { id = node.block_id, rect = node.rect })
    elseif node.split then
      walk(node.split.before)
      walk(node.split.after)
    end
  end
  for _, layer in ipairs(layers) do
    if layer.state ~= "minimized" then
      walk(layer.layout)
    end
  end
  return found
end

-- The closest block lying entirely to that side of the current one.
local function neighbour(blocks, block_id, direction)
  local current
  for _, block in ipairs(blocks) do
    if block.id == block_id then
      current = block.rect
    end
  end
  if not current then
    return nil
  end
  local axis = (direction == "left" or direction == "right") and 1 or 2
  local other = 3 - axis
  local sign = (direction == "right" or direction == "down") and 1 or -1
  local function middle(rect, a)
    return rect[a] + rect[a + 2] / 2
  end
  local best, best_score
  for _, block in ipairs(blocks) do
    local rect = block.rect
    local gap = sign == 1 and rect[axis] - (current[axis] + current[axis + 2])
      or current[axis] - (rect[axis] + rect[axis + 2])
    if block.id ~= block_id and gap > -0.001 then
      local score = gap + 2 * math.abs(middle(rect, other) - middle(current, other))
      if not best_score or score < best_score then
        best, best_score = block.id, score
      end
    end
  end
  return best
end

local function navigate(ctx, direction)
  local window_id, layers, own = locate(ctx)
  if not own or own.kind == "tiled" then
    rex.session.focus_direction({ session_id = ctx.session_id, direction = direction })
    return
  end
  local grid = modes[window_id] == "grid"
  local target = neighbour(block_rects(grid and layers or { own }), ctx.block_id, direction)
  if target then
    rex.session.focus_block({ session_id = ctx.session_id, block_id = target })
  elseif not grid and #layers > 1 then
    -- Rotate the stack: up/left takes the one peeking just above the front
    -- pane, down/right brings the one at the very back around.
    local next_front
    if direction == "up" or direction == "left" then
      rex.session.lower_layer({ session_id = ctx.session_id, layer_id = layers[#layers].layer_id })
      next_front = layers[#layers - 1]
    else
      next_front = layers[1]
      rex.session.raise_layer({ session_id = ctx.session_id, layer_id = next_front.layer_id })
    end
    arrange(ctx, window_id)
    focus_layer(ctx, next_front)
  end
end

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("ctrl+" .. key, function(ctx)
    if runs_vim(ctx.block_id) then
      return false -- pass the key through
    end
    navigate(ctx, direction)
    return true
  end)
end

-- Neovim runs this from the edge of its splits.
rex.action({
  name = "nav",
  title = "Move Focus (Neovim edge)",
  args = { direction = "string" },
  run = function(ctx, args)
    navigate(ctx, args.direction)
  end,
})

-- A new shell that starts in the focused pane's directory.
local function new_shell(ctx)
  local ok, info = pcall(rex.block.call, "com.superlogical.terminal", "process", { block_id = ctx.block_id })
  local cwd = ok and info and info.foreground and info.foreground.cwd or nil
  return { block = { flavor = SHELL, options = { cwd = cwd } } }
end

local function new_floating(ctx, window_id)
  rex.session.new_layer({
    session_id = ctx.session_id,
    window_id = window_id,
    bounds = stacked_bounds(1, 1),
    layout = new_shell(ctx),
    focus = true,
  })
  arrange(ctx, window_id)
end

local function new_split(ctx)
  -- Split along the longer side. A cell is about twice as tall as it is wide.
  local size = rex.block.call("com.superlogical.terminal", "size", { block_id = ctx.block_id })
  rex.session.new_split({
    session_id = ctx.session_id,
    anchor_id = ctx.block_id,
    direction = size.columns > size.rows * 2 and "horizontal" or "vertical",
    side = "after",
    layout = new_shell(ctx),
    focus = true,
  })
end

-- Rex leaves a marker on screen for a minimized pane, so hiding detaches the
-- blocks instead: they keep running, outside any window. Each one's label records
-- where it came from, which also survives a config reload.
local HIDDEN = "^hidden|([^|]+)|(%d+)|(.*)$"

-- This window's hidden blocks, back to front, along with any whose window has
-- since closed. Rex doesn't send the config file events, so those are picked up
-- here rather than when it happens.
local function hidden_blocks(ctx, window_id)
  local open = {}
  for _, other in ipairs(rex.session.view({ session_id = ctx.session_id }).windows or {}) do
    open[other.window_id] = true
  end
  local found = {}
  for _, block in ipairs(rex.session.list_blocks({ session_id = ctx.session_id }).blocks or {}) do
    local window, order, label = (block.label or ""):match(HIDDEN)
    if block.placement == "detached" and window and (window == window_id or not open[window]) then
      table.insert(found, { id = block.block_id, order = tonumber(order), label = label })
    end
  end
  table.sort(found, function(a, b)
    return a.order < b.order
  end)
  return found
end

local function hide_floating(ctx, window_id, layers)
  -- Detaching a window's last block closes the window, so something tiled has
  -- to stay behind.
  local view = rex.session.view({ session_id = ctx.session_id })
  local tiled = false
  for _, window in ipairs(view.windows or {}) do
    for _, layer in ipairs(window.window_id == window_id and window.layers or {}) do
      tiled = tiled or (layer.kind == "tiled" and #block_rects({ layer }) > 0)
    end
  end
  if not tiled then
    return
  end
  local labels = {}
  for _, block in ipairs(rex.session.list_blocks({ session_id = ctx.session_id }).blocks or {}) do
    labels[block.block_id] = block.label
  end
  -- Number on from any already hidden, so labels keep their order.
  local order = #hidden_blocks(ctx, window_id)
  for _, layer in ipairs(layers) do
    layer.state = "normal" -- so that block_rects walks it
    for _, block in ipairs(block_rects({ layer })) do
      order = order + 1
      local label = string.format("hidden|%s|%d|%s", window_id, order, labels[block.id] or "")
      rex.session.set_block_label({ session_id = ctx.session_id, block_id = block.id, label = label:sub(1, 128) })
      rex.session.detach_block({ session_id = ctx.session_id, block_id = block.id })
    end
  end
end

local function show_hidden(ctx, window_id, blocks)
  for _, block in ipairs(blocks) do
    -- A detached block can only be placed beside another, so open a layer with a
    -- placeholder shell, move the block in, and close the placeholder. This
    -- leaves the tiled panes untouched.
    local layer = rex.session.new_layer({
      session_id = ctx.session_id,
      window_id = window_id,
      bounds = stacked_bounds(1, 1),
      layout = { block = { flavor = SHELL } },
    })
    rex.session.move_block({ session_id = ctx.session_id, block_id = block.id, anchor_block_id = layer.block_ids[1] })
    rex.call("block.close", { session_id = ctx.session_id, block_id = layer.block_ids[1] })
    rex.session.set_block_label({ session_id = ctx.session_id, block_id = block.id, label = block.label })
  end
  arrange(ctx, window_id)
  local _, layers = locate({ session_id = ctx.session_id, block_id = blocks[#blocks].id })
  focus_layer(ctx, layers[#layers])
end

local function toggle_floating(ctx)
  local window_id, layers = locate(ctx)
  if any_showing(layers) then
    hide_floating(ctx, window_id, layers)
    return
  end
  local hidden = hidden_blocks(ctx, window_id)
  if #hidden > 0 then
    show_hidden(ctx, window_id, hidden)
  elseif #layers == 0 then
    new_floating(ctx, window_id)
  else
    -- Panes minimized some other way.
    for i, layer in ipairs(layers) do
      rex.session.set_layer_state({
        session_id = ctx.session_id,
        layer_id = layer.layer_id,
        state = "normal",
        focus = i == #layers, -- focus the front one
      })
    end
  end
end

-- Option+f shows or hides every floating pane. Option+n opens another floating
-- pane while they're showing, and a split in the tiled layout while they aren't.
-- Option+= switches the floating panes between stacked and grid.
-- The iPad types the Option character (ƒ, ˜, ≠) instead of sending Option+key,
-- so ctrl+alt works there.
rex.action({ name = "toggle_floating", title = "Show or Hide Floating Panes", run = toggle_floating })

local function toggle_floating_key(ctx)
  toggle_floating(ctx)
  return true
end

local function new_pane(ctx)
  local window_id, layers = locate(ctx)
  if any_showing(layers) then
    new_floating(ctx, window_id)
  else
    new_split(ctx)
  end
  return true
end

local function switch_layout(ctx)
  local window_id, layers, own = locate(ctx)
  if not any_showing(layers) then
    return true
  end
  modes[window_id] = modes[window_id] == "stacked" and "grid" or "stacked"
  if modes[window_id] == "stacked" and own and own.kind ~= "tiled" then
    -- Keep the focused pane in front.
    rex.session.raise_layer({ session_id = ctx.session_id, layer_id = own.layer_id })
  end
  arrange(ctx, window_id)
  return true
end

for _, key in ipairs({ "alt+f", "ctrl+alt+f" }) do
  rex.bind(key, toggle_floating_key)
end
for _, key in ipairs({ "alt+n", "ctrl+alt+n" }) do
  rex.bind(key, new_pane)
end
for _, key in ipairs({ "alt+=", "ctrl+alt+=" }) do
  rex.bind(key, switch_layout)
end

-- Option+Shift+f zooms the focused pane to fill its window, or restores it.
rex.action({
  name = "toggle_zoom",
  title = "Zoom or Restore Pane",
  run = function(ctx)
    rex.session.zoom_block({ session_id = ctx.session_id, block_id = ctx.block_id })
  end,
})

for _, key in ipairs({ "alt+shift+f", "ctrl+alt+shift+f" }) do
  rex.bind(key, function(ctx)
    rex.session.zoom_block({ session_id = ctx.session_id, block_id = ctx.block_id })
    return true
  end)
end
