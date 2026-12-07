vim.pack.add({
  { src = "https://github.com/kdheepak/lazygit.nvim" },
  { src = "https://github.com/lewis6991/gitsigns.nvim" },
  { src = "https://github.com/tpope/vim-fugitive" },
  { src = "https://github.com/sindrets/diffview.nvim" },
})

-- Git helper

-- find default branch
local function default_branch()
  for _, b in ipairs({ "master", "main" }) do
    vim.fn.system({ "git", "rev-parse", "--verify", "--quiet", b })
    if vim.v.shell_error == 0 then
      return b
    end
  end
  return "master"
end

-- list all branches
local function branches()
  local out = vim.fn.systemlist({ "git", "branch", "--all", "--format=%(refname:short)" })
  return vim.tbl_filter(function(b)
    return b ~= "origin" and not b:match("/HEAD$")
  end, out)
end

-- LazyGit
vim.keymap.set("n", "<leader>lg", "<cmd>LazyGit<cr>")

-- Gitsigns
require("gitsigns").setup({
  signs = {
    add = { text = "+" },
    change = { text = "~" },
    delete = { text = "_" },
    topdelete = { text = "‾" },
    changedelete = { text = "~" },
  },
})

-- Fugitive
vim.keymap.set("n", "<leader>lb", "<cmd>Git blame<cr>")

-- Diffview
local dv = require("diffview.actions")
local diffview_keys = {
  { "n", "<leader>lq", "<cmd>DiffviewClose<cr>", { desc = "Diffview close" } },
  { "n", "<C-j>",      dv.select_next_entry,     { desc = "Next file" } },
  { "n", "<C-k>",      dv.select_prev_entry,     { desc = "Previous file" } },
  { "n", "<C-S-j>",    dv.select_next_commit,    { desc = "Next commit" } },
  { "n", "<C-S-k>",    dv.select_prev_commit,    { desc = "Previous commit" } },
}
vim.opt.fillchars:append({ diff = "╱" })
vim.opt.diffopt:append({ "algorithm:histogram", "indent-heuristic", "inline:char" })
require("diffview").setup({
  use_icons = false,
  enhanced_diff_hl = true,
  keymaps = {
    view = diffview_keys,
    file_panel = diffview_keys,
    file_history_panel = diffview_keys,
  },
})


local function diff_branch(base)
  vim.cmd("DiffviewOpen " .. base .. "...HEAD")
end

local function branch_commits(base)
  vim.cmd("DiffviewFileHistory --range=" .. base .. "...HEAD")
end

local function pick_base(action)
  local default = default_branch()
  local items = { default }
  for _, b in ipairs(branches()) do
    if b ~= default then
      table.insert(items, b)
    end
  end
  require("mini.pick").start({
    source = {
      items = items,
      name = "Diff HEAD against",
      choose = function(item)
        vim.schedule(function()
          action(item)
        end)
      end,
    },
  })
end

local function picker(action)
  return function()
    pick_base(action)
  end
end

vim.api.nvim_create_user_command("DiffBranch", function(opts)
  if opts.args ~= "" then
    diff_branch(opts.args)
  else
    pick_base(diff_branch)
  end
end, { nargs = "?", complete = branches })

vim.keymap.set("n", "<leader>ld", "<cmd>DiffviewOpen<cr>", { desc = "[D]iffview open" })
vim.keymap.set("n", "<leader>lh", "<cmd>DiffviewFileHistory %<cr>", { desc = "Diffview file [H]istory" })
vim.keymap.set("n", "<leader>lH", "<cmd>DiffviewFileHistory<cr>", { desc = "Diffview repo [H]istory" })
vim.keymap.set("n", "<leader>lm", picker(diff_branch), { desc = "Diff vs picked base branch" })
vim.keymap.set("n", "<leader>lM", picker(branch_commits), { desc = "Commits vs picked base branch" })
