local M = {}

local state = require("claudecode.state")
local uv = vim.uv or vim.loop

local function is_visible_in_current_tab(buf)
  local tab = vim.api.nvim_get_current_tabpage()
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
    if vim.api.nvim_win_get_buf(win) == buf then return true end
  end
  return false
end

local function next_available_id()
  local used = {}
  for _, s in ipairs(state.sessions) do used[s.id] = true end
  local id = 1
  while used[id] do id = id + 1 end
  return id
end

function M.create(opts)
  opts = opts or {}
  local cfg = state.config
  local id = next_available_id()

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_set_option_value("bufhidden", "hide", { buf = buf })

  local session = {
    id = id,
    buf = buf,
    job_id = nil,
    unread = false,
    summary = opts.resume and "(resumed session)" or "(new session)",
    created_at = os.time(),
  }

  local cmd
  if opts.resume then
    if type(cfg.claude_cmd) == "table" then
      cmd = vim.list_extend(vim.deepcopy(cfg.claude_cmd), { "--resume" })
    else
      cmd = cfg.claude_cmd .. " --resume"
    end
  else
    cmd = cfg.claude_cmd
  end

  local function on_exit()
    vim.schedule(function()
      if vim.api.nvim_buf_is_valid(buf) then
        for _, win in ipairs(vim.fn.win_findbuf(buf)) do
          if vim.api.nvim_win_is_valid(win) then
            pcall(vim.api.nvim_win_close, win, true)
          end
        end
      end
      state.remove_session(id)
      require("claudecode.sidebar").render()
    end)
  end

  local job_id
  vim.api.nvim_buf_call(buf, function()
    job_id = vim.fn.termopen(cmd, { on_exit = on_exit })
  end)
  session.job_id = job_id

  -- Poll term_title every 200 ms so the sidebar stays in sync even when
  -- the terminal window is hidden (OSC sequences don't fire on_lines).
  local last_title = ""
  local title_timer = uv.new_timer()
  title_timer:start(200, 200, vim.schedule_wrap(function()
    if not state.find_session(id) then
      title_timer:stop()
      title_timer:close()
      return
    end
    local ok, title = pcall(vim.api.nvim_buf_get_var, buf, "term_title")
    local current = (ok and title and title ~= "") and title or ""
    if current ~= last_title then
      last_title = current
      require("claudecode.sidebar").render()
    end
  end))
  session.title_timer = title_timer

  -- Collapse rapid on_lines events into a single scheduled check.
  local pending = false
  vim.api.nvim_buf_attach(buf, false, {
    on_lines = function()
      if pending then return end
      pending = true
      vim.schedule(function()
        pending = false
        local sess = state.find_session(id)
        if not sess or sess.unread then return end
        if not is_visible_in_current_tab(buf) then
          sess.unread = true
          local sidebar = require("claudecode.sidebar")
          sidebar.render()
          sidebar.blink(id)
        end
      end)
    end,
  })

  vim.api.nvim_create_autocmd("BufEnter", {
    buffer = buf,
    callback = function()
      local sess = state.find_session(id)
      if not sess or not sess.unread then return end
      sess.unread = false
      require("claudecode.sidebar").render()
    end,
  })

  table.insert(state.sessions, 1, session)
  require("claudecode.sidebar").render()
  return session
end

function M.stop(id)
  local session = state.find_session(id)
  if not session then return end
  if session.title_timer then
    session.title_timer:stop()
    session.title_timer:close()
    session.title_timer = nil
  end
  if session.job_id then
    vim.fn.jobstop(session.job_id)
  end
end

return M
