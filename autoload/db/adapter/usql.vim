" vim-dadbod adapter for `usql:` URLs. vim-dadbod finds it on 'runtimepath'
" by the scheme; the work is done in lua/dadbod-usql/adapter.lua.

function! db#adapter#usql#interactive(url) abort
  return v:lua.require'dadbod-usql.adapter'.interactive(a:url)
endfunction

function! db#adapter#usql#input(url, in) abort
  return v:lua.require'dadbod-usql.adapter'.input(a:url, a:in)
endfunction

function! db#adapter#usql#tables(url) abort
  return v:lua.require'dadbod-usql.adapter'.tables(a:url)
endfunction

" Skips vim-dadbod's blocking connection check, which only exists to prompt
" for a password; queries run with --no-password anyway.
function! db#adapter#usql#auth_input() abort
  return v:false
endfunction
