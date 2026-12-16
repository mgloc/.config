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

function M.commits()
  local out = vim.fn.systemlist({ "git", "log", "--format=%h %ad %s (%an)", "--date=short" })
  if vim.v.shell_error ~= 0 then
    return {}
  end
  return vim.tbl_map(function(l)
    return { text = l, hash = l:match("^(%S+)") }
  end, out)
end

function M.diff_lines(toplevel, args)
  local out = vim.fn.systemlist(vim.list_extend({ "git", "-C", toplevel }, args))
  local items, path, oldpath, old, new = {}, nil, nil, 0, 0
  for _, l in ipairs(out) do
    local a, b = l:match("^%-%-%- a/(.*)"), l:match("^%+%+%+ b/(.*)")
    local o, n = l:match("^@@ %-(%d+)[,%d]* %+(%d+)")
    if a then
      oldpath = a
    elseif b then
      path = b
    elseif l == "+++ /dev/null" then
      path = oldpath
    elseif l:match("^%-%-%- ") then
      oldpath = nil
    elseif o then
      old, new = tonumber(o) or 0, tonumber(n) or 0
    elseif path and l:sub(1, 1) == "+" then
      table.insert(items, { text = path .. ":" .. new .. ": " .. l, path = path, lnum = new, side = "b" })
      new = new + 1
    elseif path and l:sub(1, 1) == "-" then
      table.insert(items, { text = path .. ":" .. old .. ": " .. l, path = path, lnum = old, side = "a" })
      old = old + 1
    end
  end
  return items
end

return M
