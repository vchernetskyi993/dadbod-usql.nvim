# Agent guidance

- Lua: use `vim.iter` (`map`, `filter`, `fold`, `each`, `join`, `totable`) instead of `for` loops and `vim.tbl_map`/`vim.tbl_filter`. `map` drops items for which the function returns `nil`, so it can filter and transform at once.
- Run `make check` before finishing a change; `make format` fixes formatting.
