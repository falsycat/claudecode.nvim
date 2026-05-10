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

local STATUS_ICONS = {
  thinking = "⠋",
  awaiting = "❯",
  idle = "·",
}

local STATUS_HL = {
  thinking = "ClaudeCodeThinking",
  awaiting = "ClaudeCodeAwaiting",
  idle = "ClaudeCodeIdle",
}

local function time_ago(epoch)
  local diff = os.time() - epoch
  if diff < 60 then
    return diff .. "s ago"
  elseif diff < 3600 then
    return math.floor(diff / 60) .. "m ago"
  else
    return math.floor(diff / 3600) .. "h ago"
  end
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

function M.render()
  local buf = state.sidebar.buf
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return
  end

  local lines = {}
  local line_map = {}
  local session_lines = {}
  local highlights = {}

  table.insert(lines, " Claude Code Sessions")
  table.insert(lines, " " .. string.rep("─", (state.config.sidebar and state.config.sidebar.width or 40) - 2))

  local hl_row = 0
  table.insert(highlights, { hl = "ClaudeCodeHeader", row = hl_row, col_start = 0, col_end = -1 })
  hl_row = 1
  table.insert(highlights, { hl = "ClaudeCodeSep", row = hl_row, col_start = 0, col_end = -1 })

  local current_line = 3

  for n, session in ipairs(state.sessions) do
    local icon = STATUS_ICONS[session.status] or "·"
    local hl = STATUS_HL[session.status] or "ClaudeCodeIdle"
    local parent_info = ""
    if session.parent_id then
      parent_info = " (branched from #" .. session.parent_id .. ")"
    end

    local id_line = string.format(" %s #%d  [%s]%s", icon, session.id, session.status, parent_info)
    local summary_line = "   " .. session.summary
    local time_line = "   " .. time_ago(session.created_at)

    table.insert(lines, id_line)
    table.insert(lines, summary_line)
    table.insert(lines, time_line)

    local base = current_line - 1
    line_map[current_line] = session.id
    line_map[current_line + 1] = session.id
    line_map[current_line + 2] = session.id

    table.insert(highlights, { hl = hl, row = base, col_start = 0, col_end = -1 })

    if n <= 9 then
      session_lines[n] = current_line
    end

    current_line = current_line + 3

    table.insert(lines, " " .. string.rep("─", (state.config.sidebar and state.config.sidebar.width or 40) - 2))
    table.insert(highlights, { hl = "ClaudeCodeSep", row = current_line - 1, col_start = 0, col_end = -1 })
    current_line = current_line + 1
  end

  state.sidebar.line_map = line_map
  state.sidebar.session_lines = session_lines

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
  local session_mod = require("claudecode.session")
  local terminal_mod = require("claudecode.terminal")

  local function map(key, fn)
    vim.keymap.set("n", key, fn, { buffer = buf, noremap = true, silent = true })
  end

  map("a", function()
    session_mod.create()
  end)

  map("b", function()
    local id = cursor_session_id()
    if id then
      session_mod.branch(id)
    end
  end)

  map("q", function()
    local id = cursor_session_id()
    if id then
      session_mod.stop(id)
    end
  end)

  local function open_float()
    local id = cursor_session_id()
    if id then
      terminal_mod.open_float(id)
    end
  end

  map("<CR>", open_float)
  map("o", open_float)

  map("<C-v>", function()
    local id = cursor_session_id()
    if id then
      terminal_mod.open_vsplit(id)
    end
  end)

  for i = 1, 9 do
    local n = i
    map(tostring(n), function()
      local line = state.sidebar.session_lines[n]
      if line and vim.api.nvim_win_is_valid(state.sidebar.win) then
        vim.api.nvim_win_set_cursor(state.sidebar.win, { line, 0 })
      end
    end)
  end
end

function M.open()
  local cfg = state.config
  local position = cfg.sidebar and cfg.sidebar.position or "right"
  local width = cfg.sidebar and cfg.sidebar.width or 40
  local cmd = (position == "right") and "botright" or "topleft"

  vim.cmd(cmd .. " " .. width .. "vsplit")

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_win_set_buf(0, buf)

  vim.api.nvim_buf_set_option(buf, "buftype", "nofile")
  vim.api.nvim_buf_set_option(buf, "bufhidden", "wipe")
  vim.api.nvim_buf_set_option(buf, "buflisted", false)
  vim.api.nvim_buf_set_option(buf, "modifiable", false)
  vim.api.nvim_buf_set_option(buf, "filetype", "claudecode-sidebar")

  local win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_option(win, "wrap", false)
  vim.api.nvim_win_set_option(win, "number", false)
  vim.api.nvim_win_set_option(win, "relativenumber", false)
  vim.api.nvim_win_set_option(win, "signcolumn", "no")
  vim.api.nvim_win_set_option(win, "cursorline", true)

  state.sidebar.buf = buf
  state.sidebar.win = win

  M.set_keymaps(buf)
  M.render()
end

function M.close()
  if state.sidebar.win and vim.api.nvim_win_is_valid(state.sidebar.win) then
    vim.api.nvim_win_close(state.sidebar.win, true)
  end
  state.sidebar.win = nil
  state.sidebar.buf = nil
end

function M.toggle()
  if state.sidebar.win and vim.api.nvim_win_is_valid(state.sidebar.win) then
    M.close()
  else
    M.open()
  end
end

return M
