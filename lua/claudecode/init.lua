local M = {}

local function define_highlights()
  vim.api.nvim_set_hl(0, "ClaudeCodeThinking", { default = true, fg = "#e5c07b", bold = true })
  vim.api.nvim_set_hl(0, "ClaudeCodeAwaiting", { default = true, fg = "#98c379" })
  vim.api.nvim_set_hl(0, "ClaudeCodeIdle", { default = true, link = "Comment" })
  vim.api.nvim_set_hl(0, "ClaudeCodeBlink", { default = true, bg = "#3e4451" })
  vim.api.nvim_set_hl(0, "ClaudeCodeHeader", { default = true, link = "Title" })
  vim.api.nvim_set_hl(0, "ClaudeCodeSep", { default = true, link = "NonText" })
end

function M.setup(opts)
  local cfg = require("claudecode.config").merge(opts)
  local state = require("claudecode.state")
  state.config = cfg

  define_highlights()

  local timer = vim.loop.new_timer()
  state.poll_timer = timer
  timer:start(
    cfg.status_refresh_ms,
    cfg.status_refresh_ms,
    vim.schedule_wrap(function()
      require("claudecode.session").update_all_statuses()
    end)
  )

  vim.api.nvim_create_user_command("ClaudeCodeToggle", function()
    require("claudecode.sidebar").toggle()
  end, {})
end

return M
