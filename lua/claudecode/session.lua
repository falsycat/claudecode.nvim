local M = {}

local state = require("claudecode.state")

local SPINNERS = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }

local AWAITING_PATTERNS = {
  "%[y/n%]",
  "%(y/n%)",
  "%[yes/no%]",
  "%(yes/no%)",
  "Allow%s",
  "Deny%s",
  "Do you want",
  "Would you like",
}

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

function M.detect_status(session)
  if not vim.api.nvim_buf_is_valid(session.buf) then
    return "idle"
  end

  local now = vim.loop.now()
  if now - session.last_change_at < 600 then
    return "thinking"
  end

  local lines = vim.api.nvim_buf_get_lines(session.buf, -15, -1, false)

  for _, line in ipairs(lines) do
    for _, spinner in ipairs(SPINNERS) do
      if line:find(spinner, 1, true) then
        return "thinking"
      end
    end
  end

  local joined = table.concat(lines, "\n")
  for _, pat in ipairs(AWAITING_PATTERNS) do
    if joined:find(pat) then
      return "awaiting"
    end
  end

  return "idle"
end

function M.create()
  local cfg = state.config
  local id = state._next_id
  state._next_id = id + 1

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_option(buf, "bufhidden", "hide")

  local session = {
    id = id,
    buf = buf,
    job_id = nil,
    status = "idle",
    prev_status = nil,
    summary = "(new session)",
    created_at = os.time(),
    parent_id = nil,
    last_change_at = 0,
  }

  local function on_exit(_, _)
    vim.schedule(function()
      remove_session(id)
      local ok, sidebar = pcall(require, "claudecode.sidebar")
      if ok then
        sidebar.render()
      end
    end)
  end

  local job_id
  vim.api.nvim_buf_call(buf, function()
    job_id = vim.fn.termopen(cfg.claude_cmd, { on_exit = on_exit })
  end)
  session.job_id = job_id

  vim.api.nvim_buf_attach(buf, false, {
    on_lines = function()
      session.last_change_at = vim.loop.now()
    end,
  })

  table.insert(state.sessions, 1, session)

  local ok, sidebar = pcall(require, "claudecode.sidebar")
  if ok then
    sidebar.render()
  end

  return session
end

function M.branch(id)
  local parent = find_session(id)
  local session = M.create()
  if parent then
    session.parent_id = parent.id
    local ok, sidebar = pcall(require, "claudecode.sidebar")
    if ok then
      sidebar.render()
    end
  end
  return session
end

function M.stop(id)
  local session = find_session(id)
  if not session then
    return
  end
  if session.job_id then
    vim.fn.jobstop(session.job_id)
  end
end

function M.update_all_statuses()
  local changed_ids = {}
  for _, session in ipairs(state.sessions) do
    local new_status = M.detect_status(session)
    if new_status ~= session.status then
      session.prev_status = session.status
      session.status = new_status
      table.insert(changed_ids, session.id)
    end
  end

  local ok, sidebar = pcall(require, "claudecode.sidebar")
  if not ok then
    return
  end

  sidebar.render()

  for _, id in ipairs(changed_ids) do
    sidebar.blink(id)
  end
end

return M
