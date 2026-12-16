vim.pack.add({
  { src = "https://github.com/kdheepak/lazygit.nvim" },
  { src = "https://github.com/lewis6991/gitsigns.nvim" },
  { src = "https://github.com/tpope/vim-fugitive" },
  { src = "https://github.com/sindrets/diffview.nvim" },
})

local git = require("helpers.git")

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

local function diff_scope(view)
  local files, args
  if view.panel.ordered_file_list then
    files = view.panel:ordered_file_list()
    local l, r = view.left, view.right
    args = { "diff", "-U0" }
    if r.type == 1 and l.type ~= 3 then
      table.insert(args, l:object_name())
    elseif r.type == 3 then
      vim.list_extend(args, { "--cached", l:object_name() })
    elseif r.type ~= 1 then
      vim.list_extend(args, { l:object_name(), r:object_name() })
    end
  else
    local entry = view.panel.cur_item[1]
    if not entry then
      return {}, nil
    end
    files = entry.files
    args = { "show", "--format=", "-U0", entry.commit.hash }
  end
  table.insert(args, "--")
  for _, f in ipairs(files) do
    table.insert(args, f.path)
  end
  return files, args
end

local function open_in_diff(view, files, item)
  local file
  for _, f in ipairs(files) do
    if f.path == item.path then
      file = f
    end
  end
  if not file then
    return
  end
  view:set_file(file, false)
  if not item.lnum then
    return
  end
  local side = item.side
  local function win()
    local w = view.cur_entry == file and view.cur_layout[side]
    return w and w.id and vim.api.nvim_win_is_valid(w.id) and w.id
  end
  vim.wait(2000, function()
    local w = win()
    return w and vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(w)) >= item.lnum
  end, 20)
  local w = win()
  if w then
    vim.api.nvim_set_current_win(w)
    pcall(vim.api.nvim_win_set_cursor, w, { item.lnum, 0 })
    vim.cmd("normal! zz")
  end
end

local function diff_pick(kind)
  local view = require("diffview.lib").get_current_view()
  if not view then
    return
  end
  local files, args = diff_scope(view)
  local items = kind == "files" and vim.tbl_map(function(f)
    return { text = f.path, path = f.path }
  end, files) or (args and git.diff_lines(view.adapter.ctx.toplevel, args) or {})
  require("mini.pick").start({
    source = {
      items = items,
      name = kind == "files" and "Diff files" or "Diff grep",
      choose = function(item)
        vim.schedule(function()
          open_in_diff(view, files, item)
        end)
      end,
    },
  })
end

local function diff_picker(kind)
  return function()
    diff_pick(kind)
  end
end

local diffview_keys = {
  { "n", "<leader>sf", diff_picker("files"), { desc = "Search files in diff" } },
  { "n", "<leader>sg", diff_picker("grep"), { desc = "Grep changed lines in diff" } },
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
  require("mini.pick").start({
    source = {
      items = git.branches_default_first(),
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

local function pick_commit()
  require("mini.pick").start({
    source = {
      items = git.commits(),
      name = "Diff from commit",
      choose = function(item)
        vim.schedule(function()
          diff_branch(item.hash)
        end)
      end,
    },
  })
end

vim.api.nvim_create_user_command("DiffBranch", function(opts)
  if opts.args ~= "" then
    diff_branch(opts.args)
  else
    pick_base(diff_branch)
  end
end, { nargs = "?", complete = git.branches })

vim.keymap.set("n", "<leader>ld", "<cmd>DiffviewOpen<cr>", { desc = "[D]iffview open" })
vim.keymap.set("n", "<leader>lh", "<cmd>DiffviewFileHistory %<cr>", { desc = "Diffview file [H]istory" })
vim.keymap.set("n", "<leader>lH", "<cmd>DiffviewFileHistory<cr>", { desc = "Diffview repo [H]istory" })
vim.keymap.set("n", "<leader>lc", pick_commit, { desc = "Diff from picked [C]ommit" })
vim.keymap.set("n", "<leader>lm", picker(diff_branch), { desc = "Diff vs picked base branch" })
vim.keymap.set("n", "<leader>lM", picker(branch_commits), { desc = "Commits vs picked base branch" })
