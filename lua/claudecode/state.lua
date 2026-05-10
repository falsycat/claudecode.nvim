local M = {
  sessions = {},
  sidebar = {
    buf  = nil,
    wins = {},   -- { [tabpage_handle] = win_handle }
    line_map = {},
    id_line_map = {},
  },
  blink = {},
  config = {},
  poll_timer = nil,
}

return M
