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
}

function M.find_session(id)
  for _, s in ipairs(M.sessions) do
    if s.id == id then return s end
  end
end

function M.remove_session(id)
  for i, s in ipairs(M.sessions) do
    if s.id == id then
      table.remove(M.sessions, i)
      return
    end
  end
end

return M
