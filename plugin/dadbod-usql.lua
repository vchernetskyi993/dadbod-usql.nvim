if vim.g.loaded_dadbod_usql then
  return
end
vim.g.loaded_dadbod_usql = true

-- Table helpers for vim-dadbod-ui; ones the user set win.
local helpers = vim.g.db_ui_table_helpers or {}
helpers.usql = vim.tbl_extend(
  "keep",
  helpers.usql or {},
  require("dadbod-usql").table_helpers
)
vim.g.db_ui_table_helpers = helpers

local group = vim.api.nvim_create_augroup("DadbodUsql", {})

vim.api.nvim_create_autocmd("User", {
  group = group,
  pattern = "*/DBExecutePre",
  callback = function(args)
    require("dadbod-usql.output").record(args.match)
  end,
})

vim.api.nvim_create_autocmd("BufReadPost", {
  group = group,
  pattern = "*.dbout",
  callback = function(args)
    require("dadbod-usql.output").highlight(args.buf)
  end,
})

vim.api.nvim_create_user_command("UsqlFormat", function(opts)
  if opts.args == "" then
    require("dadbod-usql").pick_format()
  else
    require("dadbod-usql").set_format(opts.args)
  end
end, {
  nargs = "?",
  complete = function()
    return require("dadbod-usql").formats
  end,
  desc = "Set the usql result format (plain/json/csv)",
})

vim.api.nvim_create_user_command("UsqlDatabase", function(opts)
  require("dadbod-usql").pick_database(opts.args ~= "" and opts.args or nil)
end, {
  nargs = "?",
  desc = "Switch the buffer's usql connection to another database",
})
