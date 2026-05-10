local M = {}

local defaults = {
  sidebar = {
    width = 40,
    position = "right",
  },
  float = {
    width = 0.85,
    height = 0.85,
  },
  claude_cmd = "claude",
  status_refresh_ms = 800,
  blink_interval_ms = 200,
  blink_count = 6,
}

function M.merge(opts)
  if not opts then
    return vim.deepcopy(defaults)
  end
  local cfg = vim.deepcopy(defaults)
  for k, v in pairs(opts) do
    if type(v) == "table" and type(cfg[k]) == "table" then
      cfg[k] = vim.tbl_extend("force", cfg[k], v)
    else
      cfg[k] = v
    end
  end
  return cfg
end

return M
