local M = {}

local defaults = {
  sidebar = {
    width = 40,
    position = "right",
  },
  float = {
    width  = 0.85,
    height = 0.85,
  },
  claude_cmd        = "claude",
  blink_interval_ms = 200,
  blink_count       = 6,
}

function M.merge(opts)
  return vim.tbl_deep_extend("force", defaults, opts or {})
end

return M
