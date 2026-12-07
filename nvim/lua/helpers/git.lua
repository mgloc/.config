local M = {}

-- find default branch
function M.default_branch()
  for _, b in ipairs({ "master", "main" }) do
    vim.fn.system({ "git", "rev-parse", "--verify", "--quiet", b })
    if vim.v.shell_error == 0 then
      return b
    end
  end
  return "master"
end

-- list all branches
function M.branches()
  local out = vim.fn.systemlist({ "git", "branch", "--all", "--format=%(refname:short)" })
  return vim.tbl_filter(function(b)
    return b ~= "origin" and not b:match("/HEAD$")
  end, out)
end

function M.branches_default_first()
  local default = M.default_branch()
  local items = { default }
  for _, b in ipairs(M.branches()) do
    if b ~= default then
      table.insert(items, b)
    end
  end
  return items
end

return M
