vim.pack.add({
  { src = "https://github.com/kdheepak/lazygit.nvim" },
  { src = "https://github.com/lewis6991/gitsigns.nvim" },
  { src = "https://github.com/tpope/vim-fugitive" },
  { src = "https://github.com/sindrets/diffview.nvim" },
})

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
require("diffview").setup({
  use_icons = false,
})
vim.keymap.set("n", "<leader>ld", "<cmd>DiffviewOpen<cr>", { desc = "[D]iffview open" })
vim.keymap.set("n", "<leader>lh", "<cmd>DiffviewFileHistory %<cr>", { desc = "Diffview file [H]istory" })
vim.keymap.set("n", "<leader>lH", "<cmd>DiffviewFileHistory<cr>", { desc = "Diffview repo [H]istory" })
vim.keymap.set("n", "<leader>lc", "<cmd>DiffviewClose<cr>", { desc = "Diffview [C]lose" })
