-- vim-dadbod adapter functions, called from autoload/db/adapter/usql.vim.
--
-- URLs are `usql:` followed by a usql URL, e.g. `usql:sqlserver://user@host/db`.

local usql = require("dadbod-usql")
local output = require("dadbod-usql.output")

local M = {}

local format_flags = {
  plain = {},
  json = { "--json", "--quiet" },
  csv = { "--csv", "--quiet" },
}

---@param url string
---@return string
local function target(url)
  return (url:gsub("^usql:", ""))
end

---@class DadbodUsql.Dialect
---@field top string|nil row limit after `select`, `%d` for the rows
---@field limit string|nil row limit at the end of the query
---@field quote string[] identifier quotes: opening and closing

---@type DadbodUsql.Dialect
local default_dialect = { limit = "limit %d", quote = { '"', '"' } }

-- Dialects by usql driver scheme and its aliases (see usql's `\drivers`).
-- Other drivers take the default one.
---@type table<string, DadbodUsql.Dialect>
local dialects = {}
vim
  .iter(pairs {
    ["sqlserver ms mssql azuresql adodb ad ado oleodbc oo ole tds ax ase sapase"] = {
      top = "top %d",
      quote = { "[", "]" },
    },
    ["firebirdsql fb firebird"] = { top = "first %d", quote = { '"', '"' } },
    ["oracle or ora oci oci8 odpi odpi-c"] = {
      limit = "fetch first %d rows only",
      quote = { '"', '"' },
    },
    [table.concat({
      "mysql my maria aurora mariadb percona memsql me tidb ti vitess vt",
      "mymysql zm mymy clickhouse ch bigquery bq databricks br brick bricks",
      "databrick hive hi hive2 impala im spanner sp maxcompute mc",
    }, " ")] = { limit = "limit %d", quote = { "`", "`" } },
  })
  :each(function(schemes, dialect)
    vim.iter(vim.split(schemes, " ")):each(function(scheme)
      dialects[scheme] = dialect
    end)
  end)

---@param url string
---@return DadbodUsql.Dialect
local function dialect(url)
  local scheme = target(url):match("^(%a[%w-]*)[+:]")
  return dialects[scheme and scheme:lower()] or default_dialect
end

--- Quotes `schema.table` (or `table`) part by part. Names come from the
--- catalog as stored, so quoting keeps them exact.
---@param name string
---@param quote string[]
---@return string
local function quote_name(name, quote)
  local open, close = quote[1], quote[2]
  local schema, tbl = name:match("^([^.]+)%.(.+)$")
  local parts = schema and { schema, tbl } or { name }
  return vim
    .iter(parts)
    :map(function(part)
      return open .. part:gsub(vim.pesc(close), close .. close) .. close
    end)
    :join(".")
end

--- Replaces the placeholders of the table helpers with the database's syntax:
--- `{usql_top}`/`{usql_limit}` with its row limit and `{usql_quote name}`
--- with the quoted name. vim-dadbod-ui would prompt for usql's `:variables`
--- as bind parameters, so they can't be used instead.
---@param url string
---@param file string query file
---@return string file to run: `file`, or a copy with placeholders replaced
local function expand(url, file)
  -- vim-dadbod's connection check builds the command before writing the file
  if vim.fn.filereadable(file) == 0 then
    return file
  end
  local lines = vim.fn.readfile(file)
  if not table.concat(lines, "\n"):find("{usql_", 1, true) then
    return file
  end

  local d = dialect(url)
  local rows = usql.config.list_limit
  local values = {
    usql_top = (d.top or ""):format(rows),
    usql_limit = (d.limit or ""):format(rows),
  }
  local expanded = vim.fn.tempname()
  vim.fn.writefile(
    vim
      .iter(lines)
      :map(function(line)
        line = line:gsub("{usql_quote ([^}]*)}", function(name)
          return quote_name(name, d.quote)
        end)
        return (line:gsub("{(usql_%a+)}", values))
      end)
      :totable(),
    expanded
  )
  return expanded
end

---@param url string
---@return string[]
local function batch(url)
  return { "usql", target(url), "--no-password" }
end

---@param url string
---@return string[]
function M.interactive(url)
  return { "usql", target(url) }
end

---@param url string
---@param file string query file
---@return string[]
function M.input(url, file)
  local format = usql.format()
  output.expect(file, format)

  local cmd = batch(url)
  vim.list_extend(cmd, format_flags[format])
  vim.list_extend(cmd, { "--file", expand(url, file) })
  if
    format ~= "json"
    or not usql.config.pretty_json
    or vim.fn.executable("jq") == 0
  then
    return cmd
  end

  -- usql prints each result set as a single-line JSON array; pretty-print
  -- those lines and pass anything else (status lines) through unchanged
  local shell = vim.iter(cmd):map(vim.fn.shellescape):join(" ")
  local jq = [[jq -rR 'fromjson? // .']]
  return { "bash", "-c", "set -o pipefail; " .. shell .. " | " .. jq }
end

--- Table, view and materialized view names for the dadbod-ui drawer and
--- completion. From `\d`, which lists sequences too: usql has `\dt` and
--- `\dv`, but no working command combining them.
---@param url string
---@return string[]
function M.tables(url)
  local cmd = batch(url)
  vim.list_extend(cmd, { "--json", "--quiet", "--command", [[\d]] })
  local ok, res = pcall(function()
    return vim.system(cmd, { text = true }):wait(10000)
  end)
  if not ok or res.code ~= 0 or not res.stdout then
    return {}
  end

  local decoded, rows = pcall(vim.json.decode, res.stdout)
  if not decoded or type(rows) ~= "table" then
    return {}
  end

  return vim
    .iter(rows)
    :map(function(row)
      local kind = type(row.Type) == "string" and row.Type:upper() or ""
      -- usql already hides system schemas; SQLite still lists its virtual
      -- table modules (fts4, rtree, ...) as system tables
      local listed = kind ~= "SEQUENCE" and not vim.startswith(kind, "SYSTEM ")
      local name = row.Name or row.name
      local schema = row.Schema or row.schema
      if not listed or type(name) ~= "string" or name == "" then
        return nil
      end
      if type(schema) == "string" and schema ~= "" then
        return schema .. "." .. name
      end
      return name
    end)
    :totable()
end

---@param res vim.SystemCompleted
---@return string[]|nil databases
---@return string|nil err usql's error
local function parse_databases(res)
  if res.code ~= 0 then
    local err = vim.trim(res.stderr or "")
    return nil, err ~= "" and err or ("usql exited with code " .. res.code)
  end

  local decoded, rows = pcall(vim.json.decode, res.stdout or "")
  if not decoded or type(rows) ~= "table" then
    return nil, [[unexpected \l output]]
  end

  return vim
    .iter(rows)
    :map(function(row)
      local name = row.Catalog
      return type(name) == "string" and name ~= "" and name or nil
    end)
    :totable()
end

--- Database names from usql's `\l`, on drivers that support it. Runs in the
--- background; `on_done` is called on the main loop.
---@param url string
---@param on_done fun(databases: string[]|nil, err: string|nil)
function M.databases(url, on_done)
  local cmd = batch(url)
  vim.list_extend(cmd, { "--json", "--quiet", "--command", [[\l]] })
  local ok, err = pcall(
    vim.system,
    cmd,
    { text = true, timeout = 10000 },
    function(res)
      vim.schedule(function()
        on_done(parse_databases(res))
      end)
    end
  )
  if not ok then
    on_done(nil, tostring(err))
  end
end

--- The URL with its last path segment, the database for most drivers,
--- replaced by `database`.
---@param url string
---@param database string
---@return string|nil url
---@return string|nil err
function M.with_database(url, database)
  local base, rest = target(url):match("^([^?#]*)(.*)$")
  local server, path = base:match("^(%a[%w+.-]*://[^/]*)(.*)$")
  if not server then
    return nil, "can't set the database of " .. url
  end

  local segment = database:gsub("[^%w%-._~]", function(c)
    return ("%%%02X"):format(c:byte())
  end)
  path = path:match("^(.*/)[^/]*$") or "/"
  return "usql:" .. server .. path .. segment .. rest
end

return M
