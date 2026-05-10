local M = {}

local function define_highlights()
  vim.api.nvim_set_hl(0, "ClaudeCodeUnread", { default = true, fg = "#e5c07b", bold = true })
  vim.api.nvim_set_hl(0, "ClaudeCodeRead",   { default = true, link = "Comment" })
  vim.api.nvim_set_hl(0, "ClaudeCodeBlink",  { default = true, bg = "#3e4451" })
  vim.api.nvim_set_hl(0, "ClaudeCodeHeader", { default = true, link = "Title" })
  vim.api.nvim_set_hl(0, "ClaudeCodeSep",    { default = true, link = "NonText" })
end

function M.setup(opts)
  local cfg = require("claudecode.config").merge(opts)
  local state = require("claudecode.state")
  state.config = cfg

  define_highlights()

  vim.api.nvim_create_user_command("ClaudeCodeToggle", function()
    require("claudecode.sidebar").toggle()
  end, {})
end

return M
