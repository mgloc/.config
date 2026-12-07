vim.pack.add({
  { src = "https://github.com/folke/tokyonight.nvim" },
})

local function set_theme(light)
  local is_light = light == "light"

  vim.o.background = light

  -- Tokyonight
  require("tokyonight").setup({
    transparent = not is_light, -- transparent background if dark
    on_highlights = function(hl, c)
      local blend = require("tokyonight.util").blend_bg
      hl.DiffAdd = { bg = blend(c.green, 0.15) }
      hl.DiffChange = { bg = blend(c.blue, 0.07) }
      hl.DiffText = { bg = blend(c.blue, 0.3) }
      hl.DiffTextAdd = { bg = blend(c.green, 0.35) }
      hl.DiffDelete = { bg = blend(c.red, 0.15) }
      hl.DiffviewDiffDeleteDim = { fg = c.fg_gutter, bg = c.none }
    end,
  })
  vim.cmd("colorscheme tokyonight" .. (is_light and "-day" or ""))
end

set_theme("dark")

vim.keymap.set("n", "<leader>tt", function()
  set_theme(vim.o.background == "dark" and "light" or "dark")
end, { desc = "Toggle light/dark theme" })
