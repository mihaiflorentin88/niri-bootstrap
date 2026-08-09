return {
  "nvim-mini/mini.map",
  event = "VeryLazy",
  version = false,
  keys = {
    { "<leader>mc", function() MiniMap.close() end, desc = "Close minimap" },
    { "<leader>mo", function() MiniMap.open() end, desc = "Open minimap" },
    { "<leader>mm", function() MiniMap.toggle() end, desc = "Toggle minimap" },
    { "<leader>mf", function() MiniMap.toggle_focus() end, desc = "Focus minimap" },
    { "<leader>mr", function() MiniMap.refresh() end, desc = "Refresh minimap" },
    { "<leader>ms", function() MiniMap.toggle_side() end, desc = "Move minimap" },
  },
  opts = function()
    local map = require("mini.map")
    return {
      integrations = {
        map.gen_integration.builtin_search(), map.gen_integration.diff(), map.gen_integration.diagnostic(),
      },
      symbols = { encode = map.gen_encode_symbols.dot("4x2") },
    }
  end,
}
