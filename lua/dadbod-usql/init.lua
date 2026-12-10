-- usql adapter for vim-dadbod, with a switchable result format.
--
--   require("dadbod-usql").set_format("json")
--   require("dadbod-usql").pick_format()

local M = {}

---@alias DadbodUsql.Format "plain"|"json"|"csv"

---@type DadbodUsql.Format[]
M.formats = { "plain", "json", "csv" }

---@class DadbodUsql.Config
---@field format DadbodUsql.Format result format of new queries
---@field pretty_json boolean indent JSON results with `jq`, when installed
---@field list_limit integer rows of the `List` table helper

---@type DadbodUsql.Config
M.config = {
  format = "plain",
  pretty_json = true,
  list_limit = 200,
}

--- vim-dadbod-ui table helpers for `usql:` connections. vim-dadbod-ui keys
--- helpers by scheme, which is `usql` for every database, so they are made
--- of usql meta-commands and placeholders the adapter replaces per database.
M.table_helpers = {
  List = "select {usql_top} * from {usql_quote {table}} {usql_limit};",
  Count = "select count(*) from {usql_quote {table}};",
  Describe = [[\d+ {table}]],
}

---@param config DadbodUsql.Config|nil
function M.setup(config)
  config = vim.tbl_deep_extend("force", M.config, config or {})
  if not vim.tbl_contains(M.formats, config.format) then
    vim.notify(
      "dadbod-usql: unknown format " .. tostring(config.format),
      vim.log.levels.ERROR
    )
    config.format = M.config.format
  end
  M.config = config
end

---@return DadbodUsql.Format
function M.format()
  return M.config.format
end

---@param format string
function M.set_format(format)
  if not vim.tbl_contains(M.formats, format) then
    vim.notify("dadbod-usql: unknown format " .. format, vim.log.levels.ERROR)
    return
  end
  M.config.format = format
  vim.notify("usql results: " .. format)
end

function M.pick_format()
  vim.ui.select(M.formats, {
    prompt = "usql result format",
    format_item = function(format)
      return format == M.config.format and format .. " (current)" or format
    end,
  }, function(format)
    if format then
      M.set_format(format)
    end
  end)
end

---@param buf integer
local function fetch_completion(buf)
  local file = "autoload/vim_dadbod_completion.vim"
  if #vim.api.nvim_get_runtime_file(file, false) > 0 then
    vim.fn["vim_dadbod_completion#fetch"](buf)
  end
end

---@param buf integer
---@return string|nil
local function buffer_url(buf)
  local url = vim.b[buf].db
  if type(url) == "string" and vim.startswith(url, "usql:") then
    return url
  end
end

--- Shows a progress message, updating the one with `id`, if given.
---@param msg string
---@param status "running"|"success"|"failed"|"cancel"
---@param id integer|string|nil
---@return integer|string|nil id
local function progress(msg, status, id)
  if vim.fn.has("nvim-0.12") == 0 then
    vim.api.nvim_echo({ { msg } }, false, {})
    return
  end
  return vim.api.nvim_echo({ { msg } }, false, {
    id = id,
    kind = "progress",
    status = status,
    source = "dadbod-usql",
  })
end

--- Switches the current buffer's connection (`b:db`) to `database`, or to
--- the one picked from usql's `\l`, and sets `b:db_name` to it.
---@param database string|nil
function M.pick_database(database)
  local buf = vim.api.nvim_get_current_buf()
  local url = buffer_url(buf)
  if not url then
    vim.notify("dadbod-usql: no usql: URL in b:db", vim.log.levels.ERROR)
    return
  end
  local adapter = require("dadbod-usql.adapter")

  local function switch(name)
    local new_url, err = adapter.with_database(url, name)
    if not new_url then
      vim.notify("dadbod-usql: " .. err, vim.log.levels.ERROR)
      return
    end
    vim.b[buf].db = new_url
    vim.b[buf].db_name = name
    fetch_completion(buf)
  end

  if database then
    switch(database)
    return
  end

  local id = progress("Listing databases…", "running")
  adapter.databases(url, function(databases, err)
    if not vim.api.nvim_buf_is_valid(buf) or vim.b[buf].db ~= url then
      progress("Database list discarded: connection changed", "cancel", id)
      return
    end
    if not databases then
      progress("Listing databases failed", "failed", id)
      vim.notify("dadbod-usql: " .. err, vim.log.levels.ERROR)
      return
    end
    progress("Listed databases", "success", id)
    vim.ui.select(databases, { prompt = "usql database" }, function(name)
      if name then
        switch(name)
      end
    end)
  end)
end

return M
