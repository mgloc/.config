vim.pack.add({
  { src = "https://github.com/folke/tokyonight.nvim" },
  { src = "https://github.com/catppuccin/nvim", name = "catppuccin" },
  { src = "https://github.com/rebelot/kanagawa.nvim" },
  { src = "https://github.com/rose-pine/neovim", name = "rose-pine" },
  { src = "https://github.com/ellisonleao/gruvbox.nvim" },
  { src = "https://github.com/EdenEast/nightfox.nvim" },
  { src = "https://github.com/navarasu/onedark.nvim" },
  { src = "https://github.com/sainnhe/everforest" },
})

local default_mode = "dark"

local function set_theme(light)
  local is_light = light == "light"
  default_mode = light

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

local default_name = "tokyonight (default)"
local state_file = vim.fn.stdpath("state") .. "/theme"
local current_name = default_name

local function save_theme()
  vim.fn.writefile({ current_name, default_mode }, state_file)
end

local function apply_theme(name)
  if name == default_name or name == "default" then
    set_theme(default_mode)
    return true
  end
  return pcall(vim.cmd.colorscheme, name)
end

local function select_theme(name)
  if name == "default" then
    name = default_name
  end
  if apply_theme(name) then
    current_name = name
    save_theme()
  else
    vim.notify("Unknown theme: " .. name, vim.log.levels.ERROR)
  end
end

local saved = vim.fn.filereadable(state_file) == 1 and vim.fn.readfile(state_file) or {}
default_mode = saved[2] == "light" and "light" or "dark"
if saved[1] and saved[1] ~= default_name and apply_theme(saved[1]) then
  current_name = saved[1]
else
  set_theme(default_mode)
end

vim.keymap.set("n", "<leader>tt", function()
  set_theme(vim.o.background == "dark" and "light" or "dark")
  current_name = default_name
  save_theme()
end, { desc = "Toggle light/dark theme" })

local function theme_names()
  local names = vim.fn.getcompletion("", "color")
  table.insert(names, 1, default_name)
  return names
end

local function pick_theme()
  local pick = require("mini.pick")
  local names = theme_names()
  local previewed, chosen, ready = nil, false, false

  vim.api.nvim_create_autocmd("User", {
    pattern = "MiniPickStart",
    once = true,
    callback = function()
      previewed, ready = current_name, true
      local idx = vim.fn.index(names, current_name) + 1
      if idx > 0 then
        pick.set_picker_match_inds({ idx }, "current")
      end
    end,
  })

  vim.api.nvim_create_autocmd("User", {
    pattern = "MiniPickStop",
    once = true,
    callback = function()
      if not chosen and previewed and previewed ~= current_name then
        vim.schedule(function()
          apply_theme(current_name)
        end)
      end
    end,
  })

  pick.start({
    source = {
      name = "Colorschemes",
      items = names,
      show = function(buf_id, items, query)
        pick.default_show(buf_id, items, query)
        local item = (pick.get_picker_matches() or {}).current
        if ready and item and item ~= previewed then
          previewed = item
          vim.schedule(function()
            if not chosen then
              apply_theme(item)
            end
          end)
        end
      end,
      choose = function(item)
        chosen = true
        select_theme(item)
      end,
    },
  })
end

vim.api.nvim_create_user_command("Theme", function(opts)
  if opts.args ~= "" then
    select_theme(opts.args)
  else
    pick_theme()
  end
end, {
  nargs = "?",
  desc = "Pick colorscheme",
  complete = function(arg_lead)
    return vim.tbl_filter(function(name)
      return vim.startswith(name, arg_lead)
    end, theme_names())
  end,
})
