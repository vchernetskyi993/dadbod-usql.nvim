-- Highlights JSON results as JSON.
--
-- The format of a result file can't be told from its name (always `.dbout`)
-- or from the current format, which may have changed since the query ran.
-- So the adapter's `input()` notes the format per query file, and on
-- `DBExecutePre` (fired right after `input()`, with the result buffer's
-- `b:db` set) it is moved to the result file. Queries on other adapters
-- never reach `input()` and are left alone.

local M = {}

---@type table<string, DadbodUsql.Format> query file -> format
local pending = {}

---@type table<string, DadbodUsql.Format> result file -> format
local results = {}

---@param input string
---@param format DadbodUsql.Format
function M.expect(input, format)
  pending[input] = format
end

---@param match string `<result file>/DBExecutePre`
function M.record(match)
  local file = match:gsub("/DBExecutePre$", "")
  local query = vim.fn.getbufvar(file, "db", {})
  local input = type(query) == "table" and query.input or nil
  results[file] = input and pending[input] or nil
  if input then
    pending[input] = nil
  end
end

---@param buf integer
function M.highlight(buf)
  local file = vim.api.nvim_buf_get_name(buf)
  if results[file] == "json" then
    if pcall(vim.treesitter.start, buf, "json") then
      vim.b[buf].dadbod_usql_json = true
    end
  elseif vim.b[buf].dadbod_usql_json then
    vim.treesitter.stop(buf)
    vim.b[buf].dadbod_usql_json = nil
  end
end

return M
