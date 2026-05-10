local M = {
  sessions = {},
  sidebar = {
    buf = nil,
    win = nil,
    line_map = {},
    session_lines = {},
  },
  blink = {},
  config = {},
  poll_timer = nil,
  _next_id = 1,
}

return M
