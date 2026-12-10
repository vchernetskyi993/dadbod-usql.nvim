# dadbod-usql.nvim

[usql](https://github.com/xo/usql) adapter for [vim-dadbod](https://github.com/tpope/vim-dadbod): one adapter for every database usql speaks, including the ones vim-dadbod has no adapter for.

- `usql:` connection URLs for `:DB`, [vim-dadbod-ui](https://github.com/kristijanhusak/vim-dadbod-ui) and [vim-dadbod-completion](https://github.com/kristijanhusak/vim-dadbod-completion) (table names).
- Switchable result format: `plain` (usql's tables), `json` or `csv`. JSON results are indented with `jq`, when installed, and highlighted as JSON.

## Requirements

- Neovim 0.10+
- [vim-dadbod](https://github.com/tpope/vim-dadbod)
- [usql](https://github.com/xo/usql)
- optional: [jq](https://jqlang.org/) to indent JSON results; without it they are printed as usql prints them, one line per result set
- optional: the `json` treesitter parser to highlight JSON results

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim), as a dependency of vim-dadbod (or vim-dadbod-ui), so it is on `'runtimepath'` when a `usql:` URL is used:

```lua
{
  "vchernetskyi993/dadbod-usql.nvim",
  dependencies = {
    "tpope/vim-dadbod",
  },
}
```

No `setup()` call is needed.

## Usage

Prefix a usql URL with `usql:`:

```vim
:DB usql:sqlserver://user@host/db select 1;
```

```lua
vim.g.dbs = {
  { name = "reports", url = "usql:clickhouse://user@host:9000/reports" },
}
```

Queries run with `--no-password`, so keep passwords in `~/.usqlpass` (see usql's docs). `:DB usql:...` without a query opens an interactive usql, which can ask for one.

Terminate statements with `;` (or `\g`): usql runs a query file like a script and silently skips an unterminated last statement.

### Result format

```vim
:UsqlFormat        " pick one
:UsqlFormat json
```

```lua
require("dadbod-usql").pick_format()
require("dadbod-usql").set_format("csv")
require("dadbod-usql").format() -- current one
```

The format applies to queries run afterwards.

### Database

Switch the current buffer to another database on the same server, keeping its connection. The connection's URL can also leave the database out (`usql:sqlserver://user@host`), to pick one per buffer:

```vim
:UsqlDatabase          " pick one of the server's databases
:UsqlDatabase reports
```

```lua
require("dadbod-usql").pick_database()
require("dadbod-usql").pick_database("reports")
```

It switches the buffer's `b:db` by replacing the last path segment of its URL, sets `b:db_name` to the database (e.g. for a statusline), and refreshes [vim-dadbod-completion](https://github.com/kristijanhusak/vim-dadbod-completion), when installed. Databases are listed with usql's `\l`, so only on drivers that support it (e.g. PostgreSQL, SQL Server); on others usql's error is shown.

Not supported, as the path isn't the database there: Oracle (service name), SQLite and DuckDB (file), and SQL Server URLs with a `database` parameter, which takes precedence over the path.

## Configuration

Defaults:

```lua
require("dadbod-usql").setup {
  format = "plain", -- "plain" | "json" | "csv"
  pretty_json = true, -- indent JSON results with jq, when installed
  list_limit = 200, -- rows of the List table helper
}
```

## Table helpers

vim-dadbod-ui looks up table helpers by URL scheme, which is `usql` whatever database is behind it, so its per-database helpers don't apply. This plugin adds helpers that work on any database through usql:

| Helper     | Query                                                         | Shows                                                                            |
| ---------- | ------------------------------------------------------------- | -------------------------------------------------------------------------------- |
| `List`     | `select {usql_top} * from {usql_quote {table}} {usql_limit};` | first `list_limit` rows                                                          |
| `Count`    | `select count(*) from {usql_quote {table}};`                  | row count                                                                        |
| `Describe` | `\d+ {table}`                                                 | columns, indexes and, where the driver reports them, foreign keys and references |

Before running a query the adapter replaces these placeholders with the database's syntax, picked from the usql driver in the URL.

## Notes

- Results keep vim-dadbod's `.dbout` files, so vim-dadbod-ui's result features keep working; JSON highlighting is switched on per result instead of through the file type.
- Tables, views and materialized views come from usql's `\d`, as `schema.name`. vim-dadbod-ui doesn't know usql's schemas, so the drawer lists them flat.

## License

MIT
