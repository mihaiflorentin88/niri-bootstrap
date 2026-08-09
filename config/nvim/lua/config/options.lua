local opt = vim.opt
opt.expandtab = false
vim.filetype.add({ extension = { scajl = "scajl" } })
pcall(require, "user.options")
