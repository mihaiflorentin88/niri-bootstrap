local function set_autoformat(pattern, enabled)
  vim.api.nvim_create_autocmd("FileType", {
    pattern = pattern,
    callback = function() vim.b.autoformat = enabled end,
  })
end

set_autoformat({ "cpp", "java", "fish", "lua", "perl", "yaml" }, false)

vim.api.nvim_create_autocmd("FileType", {
  pattern = "*",
  callback = function() vim.opt_local.expandtab = false end,
})

pcall(require, "user.autocmds")
