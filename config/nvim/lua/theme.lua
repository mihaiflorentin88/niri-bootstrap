local M = {}

function M.setup()
  require("base16-colorscheme").setup({
    base00 = "#100f1e", base01 = "#21203c", base02 = "#282749", base03 = "#5c5c88",
    base04 = "#a6a7d4", base05 = "#ecf5c5", base06 = "#ecf5c5", base07 = "#ecf5c5",
    base08 = "#b057f6", base09 = "#4fbafb", base0A = "#ff3d81", base0B = "#ff431e",
    base0C = "#82cefc", base0D = "#ff9480", base0E = "#ff80ac", base0F = "#56009b",
  })
end

return M
