if vim.fn.has("nvim-0.9.0") == 0 then
  vim.notify("claudecode.nvim requires Neovim >= 0.9.0", vim.log.levels.ERROR)
  return
end
