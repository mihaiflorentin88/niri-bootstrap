vim.keymap.set("n", "<leader>mx", "<cmd>delmarks!<cr>", { desc = "Clear local marks" })
vim.keymap.set("n", "<leader>mX", function()
  vim.cmd("delmarks!")
  vim.cmd("delmarks A-Z")
end, { desc = "Clear all marks" })

vim.keymap.set("v", "<C-c>", '"+y', { desc = "Copy to system clipboard" })
vim.keymap.set({ "n", "v" }, "<C-v>", '"+p', { desc = "Paste from system clipboard" })
vim.keymap.set("i", "<C-v>", "<C-r>+", { desc = "Paste from system clipboard" })

pcall(require, "user.keymaps")
