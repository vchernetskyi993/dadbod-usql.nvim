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

return M
