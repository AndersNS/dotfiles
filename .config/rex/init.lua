-- Rex configuration, migrated from tmux, Herdr, Ghostty, kitty, WezTerm and Alacritty.

-- tmux (~/.tmux.conf), prefix ctrl+a
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })                     -- :28
rex.bind("ctrl+a>r", "client.config.reload")                                        -- :31
rex.bind("ctrl+a>h", "pane.focus", { direction = "left" })                          -- :59
rex.bind("ctrl+a>j", "pane.focus", { direction = "down" })                          -- :60
rex.bind("ctrl+a>k", "pane.focus", { direction = "up" })                            -- :61
rex.bind("ctrl+a>l", "pane.focus", { direction = "right" })                         -- :62
rex.bind("ctrl+a>shift+v", "pane.split", { direction = "right" })                   -- :64
rex.bind("ctrl+a>shift+s", "pane.split", { direction = "down" })                    -- :65
rex.bind("ctrl+a>c", "client.tab.new")                                              -- :66
rex.bind("ctrl+a>shift+h", "pane.resize", { amount = 20, direction = "left" })      -- :68
rex.bind("ctrl+a>shift+j", "pane.resize", { amount = 20, direction = "down" })      -- :69
rex.bind("ctrl+a>shift+k", "pane.resize", { amount = 20, direction = "up" })        -- :70
rex.bind("ctrl+a>shift+l", "pane.resize", { amount = 20, direction = "right" })     -- :71
rex.bind("ctrl+a>ctrl+l", "com.superlogical.terminal.clear")                    -- :87
rex.bind("ctrl+a>esc", "pane.copy_mode.enter")                                      -- :77

-- tmux repeatable bindings (bind -r): ctrl+a ctrl+r enters, enter or escape leaves
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+a>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/shift+h", "pane.resize", { amount = 20, direction = "left" })      -- :68
rex.bind("repeat/shift+j", "pane.resize", { amount = 20, direction = "down" })      -- :69
rex.bind("repeat/shift+k", "pane.resize", { amount = 20, direction = "up" })        -- :70
rex.bind("repeat/shift+l", "pane.resize", { amount = 20, direction = "right" })     -- :71

-- Herdr (~/.config/herdr/config.toml), prefix ctrl+a
rex.bind("ctrl+a>n", "client.tab.next")                                             -- :5
rex.bind("ctrl+a>a", "client.tab.previous")                                         -- :6
-- ctrl+h/j/k/l (:7-:10): vim-tmux-navigator style. When vim/nvim/fzf runs in the focused
-- pane, the key goes to it (Neovim hands off to Rex at the edge of its splits, see
-- ~/.config/nvim/lua/config/keymaps.lua); otherwise Rex moves pane focus.
local vim_like = { vim = true, nvim = true, view = true, vimdiff = true, nvimdiff = true,
                   lvim = true, gvim = true, fzf = true }

local function runs_vim(ctx)
  if not ctx.block_id then return false end
  local p = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
  local fg = p and p.foreground
  if not fg then return false end
  local name = (fg.argv0 or fg.name or ""):match("([^/]+)$") or ""
  return vim_like[name] or vim_like[fg.name or ""] or false
end

local function navigate(direction)
  return function(ctx, ev)
    if runs_vim(ctx) then return false end  -- send the key to vim
    rex.session.focus_direction{ direction = direction }
    return true
  end
end

rex.bind("ctrl+h", navigate("left"))
rex.bind("ctrl+l", navigate("right"))
rex.bind("ctrl+j", navigate("down"))
rex.bind("ctrl+k", navigate("up"))
rex.bind("ctrl+a>-", "pane.split", { direction = "down" })                          -- :11

-- Alacritty (~/.config/alacritty/alacritty.toml)
rex.bind("ctrl+0", "client.font.reset")                                             -- :36
rex.bind("ctrl+=", "client.font.increase")                                          -- :41
rex.bind("ctrl+-", "client.font.decrease")                                          -- :46

-- Extra prefix shortcuts
rex.bind("ctrl+a>shift+p", "session.previous")
-- ctrl+a>s: centered session picker, the "switch_session" action below
rex.bind("ctrl+a>x", "pane.close")
rex.bind("ctrl+a>z", "pane.zoom")
rex.bind("ctrl+a>shift+7", "client.tab.close")  -- prefix + &

-- Persistent floating windows (like tmux popups).
-- First press opens one; while it has focus, the key hides it (the program keeps running);
-- from anywhere else in the session, the key shows and focuses it again.
local terminal = "com.superlogical.terminal"

local function focused_cwd(ctx)
  if ctx.block_id then
    local p = rex.block.call(terminal, "process", { block_id = ctx.block_id })
    if p then
      if p.foreground and p.foreground.cwd then return p.foreground.cwd end
      if p.child and p.child.cwd then return p.child.cwd end
    end
  end
  return os.getenv("HOME")
end

local function set_layer_state(ctx, layer, state)
  local _, e = rex.call("session.set_layer_state", {
    session_id = ctx.session_id, layer_id = layer.layer_id, state = state,
    focus = state == "normal" or nil })
  if e ~= nil then error(e, 0) end
end

-- opts: label (unique per window), kind (label prefix shared by all windows of this kind),
-- bounds, command, cwd
local function toggle_float(ctx, opts)
  local view, err = rex.session.view{}
  if view == nil then error(err, 0) end

  local found, found_block, found_window, current_window
  for _, w in ipairs(view.windows or {}) do
    for _, layer in ipairs(w.layers or {}) do
      for _, b in ipairs(layer.blocks or {}) do
        local label = b.label or ""
        if b.block_id == ctx.block_id then
          current_window = w
          -- Pressed inside a window of this kind: hide it.
          if layer.kind ~= "tiled" and label:sub(1, #opts.kind) == opts.kind then
            return set_layer_state(ctx, layer, "minimized")
          end
        end
        if layer.kind ~= "tiled" and label == opts.label then
          found, found_block, found_window = layer, b.block_id, w
        end
      end
    end
  end
  if current_window == nil then
    for _, w in ipairs(view.windows or {}) do
      if w.window_id == view.active_window_id then current_window = w end
    end
  end
  if current_window == nil then error("No active tab", 0) end

  -- Open in this tab: show and focus it.
  if found and found_window.window_id == current_window.window_id then
    return set_layer_state(ctx, found, "normal")
  end

  -- Open in another tab: bring it over to this tab (the program keeps running).
  if found then
    local tiled = current_window.layers and current_window.layers[1]
    local anchor = tiled and tiled.blocks and tiled.blocks[1] and tiled.blocks[1].block_id
    if anchor then
      local _, e = rex.session.move_block{ block_id = found_block, anchor_block_id = anchor }
      if e ~= nil then error(e, 0) end
      _, e = rex.session.float_block{ block_id = found_block, bounds = opts.bounds }
      if e ~= nil then error(e, 0) end
      _, e = rex.session.focus_block{ block_id = found_block }
      if e ~= nil then error(e, 0) end
      return
    end
  end

  local created, e = rex.session.new_layer{
    bounds    = opts.bounds,
    focus     = true,
    window_id = current_window and current_window.window_id,
    layout = rex.layout.block{
      flavor  = "com.superlogical.terminal.shell",
      options = { command = opts.command, cwd = opts.cwd },
    },
  }
  if created == nil then error(e, 0) end
  local block_id = created.block_ids and created.block_ids[1]
  if block_id then
    rex.session.set_block_label{ block_id = block_id, label = opts.label }
  end
end

-- prefix + g: lazygit for the focused pane's directory, one window per directory.
rex.action{
  name  = "lazygit",
  title = "Toggle Lazygit",
  run   = function(ctx, args)
    local cwd = focused_cwd(ctx)
    toggle_float(ctx, { kind = "lazygit ", label = "lazygit " .. cwd, cwd = cwd,
                        bounds = { 0.05, 0.05, 0.9, 0.9 }, command = { "lazygit" } })
  end,
}
rex.bind("ctrl+a>g", "lazygit")

-- prefix + w: this week's note in Neovim (open_weekly_note from the nvim config),
-- centered at 50% x 80% like the old tmux popup.
rex.action{
  name  = "weekly_note",
  title = "Toggle Weekly Note",
  run   = function(ctx, args)
    toggle_float(ctx, { kind = "weekly note", label = "weekly note", cwd = os.getenv("HOME"),
                        bounds = { 0.25, 0.1, 0.5, 0.8 },
                        command = { "nvim", "-c", "lua vim.defer_fn(open_weekly_note, 0)" } })
  end,
}
rex.bind("ctrl+a>w", "weekly_note")

-- prefix + T: pick a zoxide directory (or an open session) and switch to its session,
-- creating one named after the folder if none exists. Like tmux-sessionx / sesh connect.
local function zoxide_dirs()
  local home = os.getenv("HOME") or ""
  for _, bin in ipairs({ "zoxide", home .. "/.nix-profile/bin/zoxide",
                         "/etc/profiles/per-user/" .. (os.getenv("USER") or "") .. "/bin/zoxide",
                         "/opt/homebrew/bin/zoxide" }) do
    local r = rex.exec({ bin, "query", "-l" }, { timeout = 5 })
    if r and r.ok then
      local dirs = {}
      for line in r.stdout:gmatch("[^\n]+") do dirs[#dirs + 1] = line end
      return dirs
    end
  end
  error("zoxide not found", 0)
end

rex.action{
  name  = "sessionizer",
  title = "Open Session for Directory…",
  keywords = "zoxide sesh sessionx project",
  run   = function(ctx, args)
    local home = os.getenv("HOME") or ""
    local list, err = rex.call("session.list", {})
    if list == nil then error(err, 0) end

    local by_label, items = {}, {}
    for _, s in ipairs(list.sessions or {}) do
      by_label[s.label] = s.session_id
      if s.session_id ~= ctx.session_id then
        items[#items + 1] = { id = "s:" .. s.session_id, title = s.label,
                              icon = "terminal", detail = "session" }
      end
    end
    for _, dir in ipairs(zoxide_dirs()) do
      if #items >= 2000 then break end
      local name = dir:match("([^/]+)/*$") or dir
      local short = (home ~= "" and dir:sub(1, #home) == home) and ("~" .. dir:sub(#home + 1)) or dir
      items[#items + 1] = { id = "d:" .. dir, title = name, subtitle = short, icon = "folder",
                            detail = by_label[name] and "session" or nil }
    end

    local choice = rex.ui.pick{ title = "Open session", placeholder = "Filter sessions and directories",
                                items = items }
    if choice == nil then return end

    local session_id
    if choice:sub(1, 2) == "s:" then
      session_id = choice:sub(3)
    else
      local dir = choice:sub(3)
      local name = dir:match("([^/]+)/*$") or dir
      session_id = by_label[name]
      if session_id == nil then
        local created, e = rex.call("session.create", {
          label = name,
          initial_windows = { { layout = rex.layout.block{
            flavor = "com.superlogical.terminal.shell", options = { cwd = dir } } } },
        })
        if created == nil then error(e, 0) end
        session_id = created.session_id
      end
    end
    rex.client.queue("session.select", { session_id = session_id })
  end,
}
rex.bind("ctrl+a>shift+t", "sessionizer")

-- prefix + s: pick an open session in the command palette (centered) and switch to it.
rex.action{
  name  = "switch_session",
  title = "Switch Session…",
  run   = function(ctx, args)
    local list, err = rex.call("session.list", {})
    if list == nil then error(err, 0) end
    local items = {}
    for _, s in ipairs(list.sessions or {}) do
      if s.session_id ~= ctx.session_id then
        items[#items + 1] = { id = s.session_id, title = s.label, icon = "terminal" }
      end
    end
    if #items == 0 then error("No other sessions are open", 0) end
    local choice = rex.ui.pick{ title = "Switch session", placeholder = "Filter sessions", items = items }
    if choice == nil then return end
    rex.client.queue("session.select", { session_id = choice })
  end,
}
rex.bind("ctrl+a>s", "switch_session")
