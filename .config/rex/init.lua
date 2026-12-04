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

-- =============================================================================
-- Git worktrees (ported from wtree-* in ~/.aliases)
-- =============================================================================

-- The Rex server runs with launchd's PATH (/usr/bin:/bin:…), which misses Nix and Homebrew,
-- so git would be Apple's and git-lfs wouldn't be found. Put the user's tool dirs first.
local user_path = (function()
  local home, user = os.getenv("HOME") or "", os.getenv("USER") or ""
  return table.concat({
    "/etc/profiles/per-user/" .. user .. "/bin", home .. "/.nix-profile/bin",
    "/run/current-system/sw/bin", "/nix/var/nix/profiles/default/bin",
    "/opt/homebrew/bin", "/opt/homebrew/sbin", "/usr/local/bin",
    os.getenv("PATH") or "/usr/bin:/bin:/usr/sbin:/sbin",
  }, ":")
end)()

-- Run git in dir. Returns trimmed stdout, or nil and stderr.
local function git(dir, ...)
  local r, err = rex.exec({ "git", ... }, { cwd = dir, timeout = 30, env = { PATH = user_path } })
  if r == nil then return nil, err end
  if not r.ok then return nil, (r.stderr ~= "" and r.stderr or r.stdout):gsub("%s+$", "") end
  return (r.stdout:gsub("%s+$", ""))
end

-- The bare repo that holds the worktrees, found from the focused pane's directory.
local function worktree_root(ctx)
  local cwd = focused_cwd(ctx)
  local common = git(cwd, "rev-parse", "--path-format=absolute", "--git-common-dir")
  if common == nil then error("Not in a git repository: " .. cwd, 0) end
  return common
end

local function find_session(label)
  local list, err = rex.call("session.list", {})
  if list == nil then error(err, 0) end
  for _, s in ipairs(list.sessions or {}) do
    if s.label == label then return s.session_id end
  end
end

-- Open (or switch to) a session for a worktree: claude on the left, a shell on the right.
-- Same layout as ~/.config/workmux/config.yaml. setup = true types the install command
-- into the right pane (only for freshly created worktrees).
local function open_worktree_session(name, path, setup)
  local session_id = find_session(name)
  if session_id == nil then
    local shell = "com.superlogical.terminal.shell"
    local created, e = rex.call("session.create", {
      label = name,
      initial_windows = { { layout = rex.layout.horizontal(0.5,
        rex.layout.block{ flavor = shell, options = { cwd = path, initial_input = "claude\r" } },
        rex.layout.block{ flavor = shell, options = { cwd = path,
          initial_input = setup and "npm ci && npm run prepare && dotnet restore\r" or nil } }) } },
    })
    if created == nil then error(e, 0) end
    session_id = created.session_id
    local first = created.initial_windows[1]
    rex.call("session.focus_block", { session_id = session_id, block_id = first.block_ids[1] })
  end
  rex.client.queue("session.select", { session_id = session_id })
end

-- Repo name for session labels, from the bare repo path:
-- ~/source/nhn/sb-worktree -> sb, ~/x/app.git -> app, ~/x/app/.bare -> app.
local function repo_name(root)
  local name = root:match("([^/]+)/*$") or root
  if name == ".bare" or name == ".git" then
    name = root:match("([^/]+)/+[^/]+/*$") or name
  end
  name = name:gsub("%.git$", ""):gsub("%-worktrees?$", "")
  return name
end

-- Session label for a worktree: <repo>/<folder>.
local function worktree_label(root, path)
  return repo_name(root) .. "/" .. (path:match("([^/]+)/*$") or path)
end

-- Branch name -> folder name: last path component, dots become hyphens.
local function folder_for(branch)
  return ((branch:match("([^/]+)$") or ""):gsub("%.", "-"))
end

-- Worktrees other than the bare root. Returns { [branch] = path } and a list of
-- { path, branch } in git's order (branch is nil for a detached HEAD).
local function list_worktrees(root)
  local by_branch, list, current = {}, {}, nil
  for line in (git(root, "worktree", "list", "--porcelain") or ""):gmatch("[^\n]+") do
    if line:match("^worktree ") then
      local path = line:sub(10)
      current = nil
      if path ~= root then
        current = { path = path }
        list[#list + 1] = current
      end
    elseif line:match("^branch refs/heads/") and current then
      current.branch = line:sub(19)
      by_branch[current.branch] = current.path
    end
  end
  return by_branch, list
end

-- Branch names, newest first. Returns a list of { name, local = bool, remote = bool }.
local function list_branches(root)
  local list, index = {}, {}
  local function add(name, kind)
    if index[name] == nil then
      list[#list + 1] = { name = name }
      index[name] = list[#list]
    end
    index[name][kind] = true
  end
  for b in (git(root, "for-each-ref", "--sort=-committerdate", "--format=%(refname:short)",
                "refs/heads") or ""):gmatch("[^\n]+") do add(b, "local") end
  for b in (git(root, "for-each-ref", "--sort=-committerdate", "--format=%(refname:lstrip=3)",
                "refs/remotes/origin") or ""):gmatch("[^\n]+") do
    if b ~= "HEAD" and b ~= "" then add(b, "remote") end
  end
  return list, index
end

-- Ask for the base of a new branch: origin/main first, then remote and local branches.
local function pick_base(root, branch, branches)
  local default = git(root, "rev-parse", "--verify", "--quiet", "origin/main") and "origin/main" or "main"
  local items, seen = { { id = default, title = default, icon = "branch" } }, { [default] = true }
  for _, b in ipairs(branches) do
    for _, ref in ipairs({ b.remote and ("origin/" .. b.name), b["local"] and b.name }) do
      if ref and not seen[ref] then
        seen[ref] = true
        items[#items + 1] = { id = ref, title = ref, icon = "branch",
                              detail = ref:match("^origin/") and "remote" or nil }
      end
    end
  end
  local choice = rex.ui.pick{ title = "Base branch for " .. branch, placeholder = "Filter branches",
                              items = items, allow_other = true, confirm = "Create worktree" }
  if type(choice) == "table" then return choice.text end
  return choice
end

-- Open a worktree for a branch: jump to it if it exists, check out an existing local or
-- remote branch, or create a new branch from a base. Replaces wtree-new and wtree-existing.
rex.action{
  name  = "wtree",
  title = "Worktree: Open or New Branch…",
  keywords = "git worktree branch workmux checkout existing new",
  args  = { branch = "string?", from = "string?" },
  run   = function(ctx, args)
    local root = worktree_root(ctx)

    local _, fetch_err = git(root, "fetch", "origin", "--prune")
    if fetch_err then rex.log("warn", "wtree: git fetch failed: " .. fetch_err) end

    local worktrees = list_worktrees(root)
    local branches, by_name = list_branches(root)

    local branch = args.branch
    if branch == nil then
      local items = {}
      for _, b in ipairs(branches) do
        local wt = worktrees[b.name]
        items[#items + 1] = {
          id = b.name, title = b.name,
          icon = wt and "folder" or "branch",
          subtitle = wt and wt:gsub("^" .. root:gsub("%p", "%%%0") .. "/", "") or nil,
          detail = wt and "worktree" or (b["local"] and "local" or "remote"),
        }
      end
      -- Worktrees first, then the rest; each group keeps its recency order.
      local sorted = {}
      for _, it in ipairs(items) do if it.detail == "worktree" then sorted[#sorted + 1] = it end end
      for _, it in ipairs(items) do if it.detail ~= "worktree" then sorted[#sorted + 1] = it end end

      local choice = rex.ui.pick{ title = "Worktree branch",
                                  placeholder = "Pick a branch, or type a new name",
                                  value = "", items = sorted, allow_other = true, confirm = "Open" }
      if choice == nil then return end
      branch = type(choice) == "table" and choice.text or choice
    end
    branch = branch:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^origin/", "")
    if git(root, "check-ref-format", "--branch", branch) == nil then
      error("Invalid branch name: " .. branch, 0)
    end

    -- 1. Already checked out in a worktree: open its session.
    local existing = worktrees[branch]
    if existing then
      return open_worktree_session(worktree_label(root, existing), existing, false)
    end

    local folder = folder_for(branch)
    if not folder:match("^[%w_-]+$") then error("Invalid folder name: " .. folder, 0) end
    local path = root .. "/" .. folder
    local probe = io.open(path)
    if probe then
      probe:close()
      error("Path already exists and isn't a worktree for " .. branch .. ": " .. path, 0)
    end

    local b, e = by_name[branch], nil
    if b and b["local"] then
      -- 2. Existing local branch.
      _, e = git(root, "worktree", "add", path, branch)
    elseif b and b.remote then
      -- 3. Remote-only branch: local branch tracking origin.
      _, e = git(root, "worktree", "add", "--track", "-b", branch, path, "origin/" .. branch)
    else
      -- 4. New branch from a base. --no-track: the first push sets the real upstream.
      local from = args.from or pick_base(root, branch, branches)
      if from == nil then return end
      if git(root, "rev-parse", "--verify", "--quiet", from) == nil then
        error("Base branch '" .. from .. "' does not exist", 0)
      end
      _, e = git(root, "worktree", "add", "--no-track", "-b", branch, path, from)
    end
    if e then error("git worktree add failed: " .. e, 0) end
    rex.log("info", "wtree: created " .. path .. " (" .. branch .. ")")

    open_worktree_session(worktree_label(root, path), path, true)
  end,
}
rex.bind("ctrl+a>shift+n", "wtree")

