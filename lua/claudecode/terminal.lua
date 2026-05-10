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

local function setup_terminal_keymaps(buf, mode)
  if mode == "float" then
    local close = function()
      local win = vim.api.nvim_get_current_win()
      if vim.api.nvim_win_is_valid(win) then
        vim.api.nvim_win_close(win, true)
      end
    end
    pcall(vim.keymap.set, "t", "<C-c>", close, { buffer = buf, noremap = true })
    pcall(vim.keymap.set, "t", "<Esc>", close, { buffer = buf, noremap = true })
  else
    pcall(vim.keymap.set, "t", "<C-c>", "<C-\\><C-n>", { buffer = buf, noremap = true })
    pcall(vim.keymap.set, "t", "<Esc>", "<C-\\><C-n>", { buffer = buf, noremap = true })
  end
end

function M.open_float(session_id)
  local s = find_session(session_id)
  if not s or not vim.api.nvim_buf_is_valid(s.buf) then
    return
  end

  local cfg = state.config
  local cols = vim.o.columns
  local lines_n = vim.o.lines
  local w = math.floor(cols * cfg.float.width)
  local h = math.floor(lines_n * cfg.float.height)
  local row = math.floor((lines_n - h) / 2)
  local col = math.floor((cols - w) / 2)

  vim.api.nvim_open_win(s.buf, true, {
    relative = "editor",
    style = "minimal",
    width = w,
    height = h,
    row = row,
    col = col,
    border = "rounded",
  })

  vim.cmd("startinsert")
  setup_terminal_keymaps(s.buf, "float")
end

function M.open_vsplit(session_id)
  local s = find_session(session_id)
  if not s or not vim.api.nvim_buf_is_valid(s.buf) then
    return
  end

  vim.cmd("vsplit")
  vim.api.nvim_win_set_buf(0, s.buf)
  vim.cmd("startinsert")
  setup_terminal_keymaps(s.buf, "vsplit")
end

return M
