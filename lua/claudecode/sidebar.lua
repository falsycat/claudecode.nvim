local M = {}

local state = require("claudecode.state")

local SIDEBAR_NS = vim.api.nvim_create_namespace("claudecode_sidebar")
local blink_ns_cache = {}

local function get_blink_ns(id)
  if not blink_ns_cache[id] then
    blink_ns_cache[id] = vim.api.nvim_create_namespace("claudecode_blink_" .. id)
  end
  return blink_ns_cache[id]
end

local function time_ago(epoch)
  local diff = os.time() - epoch
  if diff < 60 then
    return "just now"
  elseif diff < 3600 then
    return math.floor(diff / 60) .. "m ago"
  else
    return math.floor(diff / 3600) .. "h ago"
  end
end

local function current_tab_win()
  local tab = vim.api.nvim_get_current_tabpage()
  local win = state.sidebar.wins[tab]
  return (win and vim.api.nvim_win_is_valid(win)) and win or nil
end

local function cursor_session_id()
  local line = vim.fn.line(".")
  return state.sidebar.line_map[line]
end

local function lines_for_session(id)
  local result = {}
  for line_num, sid in pairs(state.sidebar.line_map) do
    if sid == id then
      table.insert(result, line_num)
    end
  end
  table.sort(result)
  return result
end

-- Returns {tab, win} for the first window across all tabpages showing the session buffer, or nil.
local function find_win_for_session(id)
  local sess = nil
  for _, s in ipairs(state.sessions) do
    if s.id == id then sess = s; break end
  end
  if not sess or not vim.api.nvim_buf_is_valid(sess.buf) then return nil end
  for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
      if vim.api.nvim_win_get_buf(win) == sess.buf then
        return { tab = tab, win = win }
      end
    end
  end
  return nil
end

local HELP_LINES = {
  "",
  " a new  d/q stop",
  " CR/o float  ^v vsplit",
  " 1-9 jump to session #n",
}

function M.render()
  local buf = state.sidebar.buf
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return end

  local width = (state.config.sidebar and state.config.sidebar.width or 40)
  local lines = {}
  local line_map = {}
  local id_line_map = {}
  local highlights = {}

  table.insert(lines, " Claude Code Sessions")
  table.insert(lines, " " .. string.rep("─", width - 2))

  table.insert(highlights, { hl = "ClaudeCodeHeader", row = 0, col_start = 0, col_end = -1 })
  table.insert(highlights, { hl = "ClaudeCodeSep",    row = 1, col_start = 0, col_end = -1 })

  local current_line = 3

  for _, session in ipairs(state.sessions) do
    local icon = session.unread and "●" or "·"
    local hl   = session.unread and "ClaudeCodeUnread" or "ClaudeCodeRead"
    local label = session.unread and "unread" or "read"

    local id_line      = string.format(" %s #%d  [%s]", icon, session.id, label)
    local summary_line = "   " .. session.summary
    local time_line    = "   " .. time_ago(session.created_at)

    table.insert(lines, id_line)
    table.insert(lines, summary_line)
    table.insert(lines, time_line)

    local base = current_line - 1
    line_map[current_line]     = session.id
    line_map[current_line + 1] = session.id
    line_map[current_line + 2] = session.id
    id_line_map[session.id]    = current_line

    table.insert(highlights, { hl = hl, row = base, col_start = 0, col_end = -1 })

    current_line = current_line + 3

    table.insert(lines, " " .. string.rep("─", width - 2))
    table.insert(highlights, { hl = "ClaudeCodeSep", row = current_line - 1, col_start = 0, col_end = -1 })
    current_line = current_line + 1
  end

  state.sidebar.line_map   = line_map
  state.sidebar.id_line_map = id_line_map

  local win = current_tab_win()
  local win_height = win and vim.api.nvim_win_get_height(win) or 0
  local content_used = current_line - 1

  if win_height > 0 and content_used + #HELP_LINES <= win_height then
    local pad = win_height - content_used - #HELP_LINES
    for _ = 1, pad do
      table.insert(lines, "")
    end
    for i, help_line in ipairs(HELP_LINES) do
      local row = #lines
      table.insert(lines, help_line)
      if i > 1 then
        table.insert(highlights, { hl = "Comment", row = row, col_start = 0, col_end = -1 })
      end
    end
  end

  vim.api.nvim_buf_set_option(buf, "modifiable", true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.api.nvim_buf_set_option(buf, "modifiable", false)

  vim.api.nvim_buf_clear_namespace(buf, SIDEBAR_NS, 0, -1)
  for _, h in ipairs(highlights) do
    vim.api.nvim_buf_add_highlight(buf, SIDEBAR_NS, h.hl, h.row, h.col_start, h.col_end)
  end
end

function M.blink(id)
  local existing = state.blink[id]
  if existing then
    existing.timer:stop()
    state.blink[id] = nil
  end

  local timer = vim.loop.new_timer()
  local count = 0
  local cfg = state.config
  local ns = get_blink_ns(id)
  state.blink[id] = { timer = timer }

  timer:start(0, cfg.blink_interval_ms, vim.schedule_wrap(function()
    local buf = state.sidebar.buf
    if not buf or not vim.api.nvim_buf_is_valid(buf) then
      timer:stop()
      state.blink[id] = nil
      return
    end

    count = count + 1
    local session_line_nums = lines_for_session(id)

    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)

    if count % 2 == 1 then
      for _, ln in ipairs(session_line_nums) do
        vim.api.nvim_buf_add_highlight(buf, ns, "ClaudeCodeBlink", ln - 1, 0, -1)
      end
    end

    if count >= cfg.blink_count then
      timer:stop()
      state.blink[id] = nil
    end
  end))
end

function M.set_keymaps(buf)
  local session_mod  = require("claudecode.session")
  local terminal_mod = require("claudecode.terminal")

  local function map(key, fn)
    vim.keymap.set("n", key, fn, { buffer = buf, noremap = true, silent = true })
  end

  map("a", function()
    session_mod.create()
  end)

  map("q", function()
    local id = cursor_session_id()
    if id then session_mod.stop(id) end
  end)

  map("d", function()
    local id = cursor_session_id()
    if id then session_mod.stop(id) end
  end)

  local function focus_existing(found)
    vim.api.nvim_set_current_tabpage(found.tab)
    vim.api.nvim_set_current_win(found.win)
  end

  local function focus_or_float()
    local id = cursor_session_id()
    if not id then return end
    local found = find_win_for_session(id)
    if found then
      focus_existing(found)
    else
      terminal_mod.open_float(id)
    end
  end

  map("<CR>", focus_or_float)
  map("o",    focus_or_float)

  map("<C-v>", function()
    local id = cursor_session_id()
    if not id then return end
    local found = find_win_for_session(id)
    if found then
      focus_existing(found)
    else
      terminal_mod.open_vsplit(id)
    end
  end)

  for i = 1, 9 do
    local n = i
    map(tostring(n), function()
      local line = state.sidebar.id_line_map[n]
      local w = current_tab_win()
      if line and w then
        vim.api.nvim_win_set_cursor(w, { line, 0 })
      end
    end)
  end
end

function M.open()
  local cfg = state.config
  local position = cfg.sidebar and cfg.sidebar.position or "right"
  local width    = cfg.sidebar and cfg.sidebar.width    or 40
  local cmd = (position == "right") and "botright" or "topleft"

  -- バッファは全タブで共有。無効になっていれば作り直す。
  if not state.sidebar.buf or not vim.api.nvim_buf_is_valid(state.sidebar.buf) then
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_option(buf, "buftype",   "nofile")
    vim.api.nvim_buf_set_option(buf, "bufhidden", "wipe")
    vim.api.nvim_buf_set_option(buf, "buflisted", false)
    vim.api.nvim_buf_set_option(buf, "modifiable", false)
    vim.api.nvim_buf_set_option(buf, "filetype",  "claudecode-sidebar")
    state.sidebar.buf = buf
    M.set_keymaps(buf)
  end

  vim.cmd(cmd .. " " .. width .. "vsplit")
  vim.api.nvim_win_set_buf(0, state.sidebar.buf)

  local win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_option(win, "wrap",           false)
  vim.api.nvim_win_set_option(win, "number",         false)
  vim.api.nvim_win_set_option(win, "relativenumber", false)
  vim.api.nvim_win_set_option(win, "signcolumn",     "no")
  vim.api.nvim_win_set_option(win, "cursorline",     true)
  vim.api.nvim_win_set_option(win, "winfixwidth",    true)

  local tab = vim.api.nvim_get_current_tabpage()
  state.sidebar.wins[tab] = win

  M.render()
end

function M.close()
  local tab = vim.api.nvim_get_current_tabpage()
  local win = state.sidebar.wins[tab]
  if win and vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_win_close(win, true)
  end
  state.sidebar.wins[tab] = nil

  -- 全タブのウィンドウが閉じられると bufhidden=wipe でバッファが消えるので参照をクリア
  if state.sidebar.buf and not vim.api.nvim_buf_is_valid(state.sidebar.buf) then
    state.sidebar.buf = nil
  end
end

function M.toggle()
  if current_tab_win() then
    M.close()
  else
    M.open()
  end
end

return M
