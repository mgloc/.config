local function label(tabnr)
  local buflist = vim.fn.tabpagebuflist(tabnr)
  local bufnr = buflist[vim.fn.tabpagewinnr(tabnr)]
  local name = vim.api.nvim_buf_get_name(bufnr)

  local text = name == "" and "[No Name]" or vim.fn.fnamemodify(name, ":t")
  for _, b in ipairs(buflist) do
    if vim.api.nvim_buf_get_name(b):match("^diffview://") then
      text = "diff " .. text
      break
    end
  end

  local modified = false
  for _, b in ipairs(buflist) do
    if vim.bo[b].modified then
      modified = true
      break
    end
  end

  return string.format(" %d %s%s ", tabnr, text, modified and " ●" or "")
end

function _G.MyTabline()
  local s = ""
  local current = vim.fn.tabpagenr()
  for i = 1, vim.fn.tabpagenr("$") do
    local hl = i == current and "%#TabLineSel#" or "%#TabLine#"
    s = s .. hl .. "%" .. i .. "T" .. label(i):gsub("%%", "%%%%")
  end
  return s .. "%#TabLineFill#%T"
end

vim.o.tabline = "%!v:lua.MyTabline()"
