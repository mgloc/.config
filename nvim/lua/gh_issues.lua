local M = {}

local repos_file = vim.fn.stdpath("data") .. "/gh-issues-repos.json"
local cache_root = vim.fn.stdpath("cache") .. "/gh-issues"
local sync_interval_ms = 30 * 60 * 1000
local full_sync_interval_s = 24 * 60 * 60
local kinds = { "issues", "prs" }

local syncing = {}
local timer

local jq_filter = table.concat({
  ".[] | {number, title, body, state, updated_at,",
  "url: .html_url, author: .user.login,",
  "labels: [.labels[].name], pr: (.pull_request != null)}",
}, " ")

local function notify(msg, level)
  vim.schedule(function()
    vim.notify("[gh-issues] " .. msg, level or vim.log.levels.INFO)
  end)
end

local function is_connection_error(stderr)
  return stderr:find("error connecting to ", 1, true) ~= nil or stderr:find('%u%l+ "https?://[^"]+": ') ~= nil
end

local function read_json(path)
  local f = io.open(path, "r")
  if not f then
    return nil
  end
  local content = f:read("*a")
  f:close()
  local ok, data = pcall(vim.json.decode, content)
  return ok and data or nil
end

local function write_json(path, data)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  local f = assert(io.open(path, "w"))
  f:write(vim.json.encode(data))
  f:close()
end

local function repos()
  return read_json(repos_file) or {}
end

local function current_root()
  return vim.fs.root(vim.fn.getcwd(), ".git")
end

local function cache_dir(nwo)
  return cache_root .. "/" .. nwo:gsub("/", "__")
end

local function current_dir()
  local root = current_root()
  local nwo = root and repos()[root]
  if not nwo then
    notify("not enabled for this repo, run :GhIssues enable", vim.log.levels.WARN)
    return nil
  end
  return cache_dir(nwo)
end

local function str(v)
  return (v == nil or v == vim.NIL) and "" or tostring(v)
end

local function issue_path(dir, issue)
  return string.format("%s/%s/%d.md", dir, issue.pr and "prs" or "issues", issue.number)
end

local function write_issue(dir, issue)
  local lines = {
    string.format("# #%d %s", issue.number, str(issue.title)),
    "url: " .. str(issue.url),
    "type: " .. (issue.pr and "pr" or "issue"),
    "author: " .. str(issue.author),
    "labels: " .. table.concat(issue.labels or {}, ", "),
    "updated: " .. str(issue.updated_at),
    "",
    (str(issue.body):gsub("\r\n", "\n")),
  }
  local f = assert(io.open(issue_path(dir, issue), "w"))
  f:write(table.concat(lines, "\n"))
  f:close()
end

local function prune(dir, keep)
  for _, kind in ipairs(kinds) do
    for name in vim.fs.dir(dir .. "/" .. kind) do
      local path = dir .. "/" .. kind .. "/" .. name
      if not keep[path] then
        os.remove(path)
      end
    end
  end
end

local function apply(dir, issues, full, state, started_at)
  for _, kind in ipairs(kinds) do
    vim.fn.mkdir(dir .. "/" .. kind, "p")
  end
  local keep, written, removed = {}, 0, 0
  for _, issue in ipairs(issues) do
    if issue.state == "closed" then
      if os.remove(issue_path(dir, issue)) then
        removed = removed + 1
      end
    else
      write_issue(dir, issue)
      keep[issue_path(dir, issue)] = true
      written = written + 1
    end
  end
  if full then
    prune(dir, keep)
    state.last_full = os.time()
  end
  state.last_sync = started_at
  write_json(dir .. "/state.json", state)
  return written, removed
end

function M.sync(opts)
  opts = opts or {}
  local root = opts.root or current_root()
  local nwo = root and repos()[root]
  if not nwo then
    if not opts.silent then
      notify("not enabled for this repo, run :GhIssues enable", vim.log.levels.WARN)
    end
    return
  end
  if syncing[root] then
    local queued = syncing[root].queued or {}
    syncing[root].queued = {
      root = root,
      full = queued.full or opts.full,
      silent = queued.silent ~= false and opts.silent,
    }
    return
  end

  local dir = cache_dir(nwo)
  local state = read_json(dir .. "/state.json") or {}
  local full = opts.full or not state.last_sync or not state.last_full or os.time() - state.last_full > full_sync_interval_s
  local started_at = os.date("!%Y-%m-%dT%H:%M:%SZ")
  local endpoint = string.format("repos/%s/issues?per_page=100&state=%s", nwo, full and "open" or "all")
  if not full then
    endpoint = endpoint .. "&since=" .. state.last_sync
  end

  syncing[root] = {}
  if not opts.silent then
    notify(string.format("%s sync of %s...", full and "full" or "incremental", nwo))
  end
  vim.system({ "gh", "api", "--paginate", "--jq", jq_filter, endpoint }, { cwd = root, text = true }, function(res)
    vim.schedule(function()
      local queued = syncing[root].queued
      syncing[root] = nil
      if queued then
        vim.schedule(function()
          M.sync(queued)
        end)
      end
      if res.code ~= 0 then
        local stderr = vim.trim(res.stderr or "")
        if not is_connection_error(stderr) then
          notify("sync failed: " .. stderr, vim.log.levels.ERROR)
        end
        return
      end
      local issues = {}
      for line in res.stdout:gmatch("[^\n]+") do
        table.insert(issues, vim.json.decode(line))
      end
      local written, removed = apply(dir, issues, full, state, started_at)
      if not opts.silent or removed > 0 then
        notify(string.format("%s: %d updated, %d removed", nwo, written, removed))
      end
    end)
  end)
end

function M.enable()
  local root = current_root()
  if not root then
    notify("not inside a git repository", vim.log.levels.ERROR)
    return
  end
  vim.system({ "gh", "repo", "view", "--json", "nameWithOwner", "-q", ".nameWithOwner" }, { cwd = root, text = true }, function(res)
    vim.schedule(function()
      if res.code ~= 0 then
        notify("gh repo view failed: " .. vim.trim(res.stderr or ""), vim.log.levels.ERROR)
        return
      end
      local all = repos()
      all[root] = vim.trim(res.stdout)
      write_json(repos_file, all)
      notify("enabled for " .. all[root])
      M.sync({ root = root, full = true })
      M.start_timer()
    end)
  end)
end

function M.disable()
  local root = current_root()
  local all = repos()
  local nwo = root and all[root]
  if not nwo then
    notify("not enabled for this repo", vim.log.levels.WARN)
    return
  end
  all[root] = nil
  write_json(repos_file, all)
  vim.fn.delete(cache_dir(nwo), "rf")
  notify("disabled for " .. nwo .. " and cache removed")
end

function M.start_timer()
  if timer then
    return
  end
  timer = vim.uv.new_timer()
  timer:start(sync_interval_ms, sync_interval_ms, function()
    vim.schedule(function()
      M.sync({ silent = true })
    end)
  end)
end

local function url_of(path)
  for line in io.lines(path) do
    local url = line:match("^url: (.+)$")
    if url then
      return url
    end
  end
end

local function open_in_browser(path)
  local url = path and url_of(path)
  if url then
    vim.ui.open(url)
  end
end

local function open_md_mapping(to_item)
  return {
    char = "<C-o>",
    func = function()
      local item = MiniPick.get_picker_matches().current
      if item then
        MiniPick.default_choose(to_item(item))
      end
      return true
    end,
  }
end

function M.pick_titles()
  local dir = current_dir()
  if not dir then
    return
  end
  local items = {}
  for _, kind in ipairs(kinds) do
    for name in vim.fs.dir(dir .. "/" .. kind) do
      local path = dir .. "/" .. kind .. "/" .. name
      local f = io.open(path, "r")
      if f then
        local title = (f:read("*l") or ""):gsub("^# ", "")
        f:close()
        table.insert(items, {
          text = (kind == "prs" and "[PR] " or "") .. title,
          path = path,
          number = tonumber(name:match("^(%d+)")) or 0,
        })
      end
    end
  end
  table.sort(items, function(a, b)
    return a.number > b.number
  end)
  MiniPick.start({
    source = {
      name = "GitHub issues",
      items = items,
      choose = function(item)
        open_in_browser(item and item.path)
      end,
    },
    mappings = {
      open_md = open_md_mapping(function(item)
        return item
      end),
    },
  })
end

function M.pick_grep()
  local dir = current_dir()
  if not dir then
    return
  end
  local function absolute(item)
    local parts = vim.split(item, "\0", { plain = true })
    parts[1] = dir .. "/" .. parts[1]
    return parts
  end
  MiniPick.builtin.grep_live({ globs = { "*.md" } }, {
    source = {
      name = "GitHub issues grep",
      cwd = dir,
      choose = function(item)
        open_in_browser(item and absolute(item)[1])
      end,
    },
    mappings = {
      open_md = open_md_mapping(function(item)
        return table.concat(absolute(item), "\0")
      end),
    },
  })
end

function M.setup()
  local actions = {
    sync = function()
      M.sync()
    end,
    full = function()
      M.sync({ full = true })
    end,
    enable = M.enable,
    disable = M.disable,
    titles = M.pick_titles,
    grep = M.pick_grep,
  }
  vim.api.nvim_create_user_command("GhIssues", function(cmd)
    local action = actions[cmd.args ~= "" and cmd.args or "titles"]
    if not action then
      notify("unknown action: " .. cmd.args, vim.log.levels.ERROR)
      return
    end
    action()
  end, {
    nargs = "?",
    complete = function()
      return vim.tbl_keys(actions)
    end,
  })

  vim.keymap.set("n", "<leader>si", M.pick_titles, { desc = "[S]earch GitHub [I]ssue titles" })
  vim.keymap.set("n", "<leader>sI", M.pick_grep, { desc = "[S]earch GitHub [I]ssues content" })

  local root = current_root()
  if root and repos()[root] then
    M.sync({ silent = true })
  end
  M.start_timer()
end

return M
