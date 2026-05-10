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

local function setup_terminal_keymaps(buf, mode, job_id)
  local send_esc = function()
    if job_id then
      vim.fn.chansend(job_id, "\027")
    end
  end

  if mode == "float" then
    local close = function()
      local win = vim.api.nvim_get_current_win()
      if vim.api.nvim_win_is_valid(win) then
        vim.api.nvim_win_close(win, true)
      end
    end
    pcall(vim.keymap.set, "t", "<C-c>", "<C-\\><C-n>", { buffer = buf, noremap = true })
    pcall(vim.keymap.set, "t", "<Esc>", send_esc, { buffer = buf, noremap = true })
    pcall(vim.keymap.set, "n", "<Esc>", close, { buffer = buf, noremap = true })
    pcall(vim.keymap.set, "n", "q", close, { buffer = buf, noremap = true })
  else
    pcall(vim.keymap.set, "t", "<C-c>", "<C-\\><C-n>", { buffer = buf, noremap = true })
    pcall(vim.keymap.set, "t", "<Esc>", send_esc, { buffer = buf, noremap = true })
  end
end

function M.open_float(session_id)
  local s = find_session(session_id)
  if not s or not vim.api.nvim_buf_is_valid(s.buf) then
    return
  end

  -- Capture pre-float PTY size from any non-floating window showing this buffer.
  local pre_w, pre_h
  for _, win in ipairs(vim.fn.win_findbuf(s.buf)) do
    local wcfg = vim.api.nvim_win_get_config(win)
    if not wcfg.relative or wcfg.relative == "" then
      pre_w = vim.api.nvim_win_get_width(win)
      pre_h = vim.api.nvim_win_get_height(win)
      break
    end
  end

  local cfg = state.config
  local cols = vim.o.columns
  local lines_n = vim.o.lines
  local w = math.floor(cols * cfg.float.width)
  local h = math.floor(lines_n * cfg.float.height)
  local row = math.floor((lines_n - h) / 2)
  local col = math.floor((cols - w) / 2)

  local float_win = vim.api.nvim_open_win(s.buf, true, {
    relative = "editor",
    style = "minimal",
    width = w,
    height = h,
    row = row,
    col = col,
    border = "rounded",
  })

  vim.api.nvim_create_autocmd("WinClosed", {
    pattern = tostring(float_win),
    once = true,
    callback = function()
      vim.defer_fn(function()
        local sess = find_session(session_id)
        if not sess then return end
        sess.last_change_at = 0
        if not sess.job_id then return end
        -- Restore PTY to pre-float size if a normal window had it,
        -- otherwise keep it at float dimensions (better than shrinking to 1×1).
        local restore_w = pre_w or w
        local restore_h = pre_h or h
        -- Only restore if no non-floating window is currently showing the buffer
        -- (if one exists, it will drive the PTY size naturally).
        local has_normal_win = false
        for _, win in ipairs(vim.fn.win_findbuf(sess.buf)) do
          local wcfg = vim.api.nvim_win_get_config(win)
          if not wcfg.relative or wcfg.relative == "" then
            has_normal_win = true
            break
          end
        end
        if not has_normal_win then
          vim.fn.jobresize(sess.job_id, restore_w, restore_h)
        end
      end, 100)
    end,
  })

  vim.cmd("startinsert")
  setup_terminal_keymaps(s.buf, "float", s.job_id)
end

function M.open_vsplit(session_id)
  local s = find_session(session_id)
  if not s or not vim.api.nvim_buf_is_valid(s.buf) then
    return
  end

  vim.cmd("vsplit")
  vim.api.nvim_win_set_buf(0, s.buf)
  vim.cmd("startinsert")
  setup_terminal_keymaps(s.buf, "vsplit", s.job_id)
end

return M
