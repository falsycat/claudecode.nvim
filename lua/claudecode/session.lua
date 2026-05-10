local M = {}

local state = require("claudecode.state")

local function find_session(id)
  for _, s in ipairs(state.sessions) do
    if s.id == id then
      return s
    end
  end
  return nil
end

local function remove_session(id)
  for i, s in ipairs(state.sessions) do
    if s.id == id then
      table.remove(state.sessions, i)
      return
    end
  end
end

local function is_visible_in_current_tab(buf)
  local tab = vim.api.nvim_get_current_tabpage()
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
    if vim.api.nvim_win_get_buf(win) == buf then
      return true
    end
  end
  return false
end

local function next_available_id()
  local used = {}
  for _, s in ipairs(state.sessions) do
    used[s.id] = true
  end
  local id = 1
  while used[id] do
    id = id + 1
  end
  return id
end

function M.create()
  local cfg = state.config
  local id = next_available_id()

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_option(buf, "bufhidden", "hide")

  local session = {
    id = id,
    buf = buf,
    job_id = nil,
    unread = false,
    summary = "(new session)",
    created_at = os.time(),
  }

  local function on_exit(_, _)
    vim.schedule(function()
      remove_session(id)
      local ok, sidebar = pcall(require, "claudecode.sidebar")
      if ok then sidebar.render() end
    end)
  end

  local job_id
  vim.api.nvim_buf_call(buf, function()
    job_id = vim.fn.termopen(cfg.claude_cmd, { on_exit = on_exit })
  end)
  session.job_id = job_id

  -- Collapse rapid on_lines events into a single scheduled check.
  local pending = false
  vim.api.nvim_buf_attach(buf, false, {
    on_lines = function()
      if pending then return end
      pending = true
      vim.schedule(function()
        pending = false
        local sess = find_session(id)
        if not sess or sess.unread then return end
        if not is_visible_in_current_tab(buf) then
          sess.unread = true
          local ok, sidebar = pcall(require, "claudecode.sidebar")
          if ok then
            sidebar.render()
            sidebar.blink(id)
          end
        end
      end)
    end,
  })

  -- Clear unread whenever the session buffer is entered.
  vim.api.nvim_create_autocmd("BufEnter", {
    buffer = buf,
    callback = function()
      local sess = find_session(id)
      if not sess or not sess.unread then return end
      sess.unread = false
      local ok, sidebar = pcall(require, "claudecode.sidebar")
      if ok then sidebar.render() end
    end,
  })

  table.insert(state.sessions, 1, session)

  local ok, sidebar = pcall(require, "claudecode.sidebar")
  if ok then sidebar.render() end

  return session
end

function M.stop(id)
  local session = find_session(id)
  if not session then return end
  if session.job_id then
    vim.fn.jobstop(session.job_id)
  end
end

return M
