if !has("nvim")
  finish
endif
if exists("b:current_syntax")
  finish
endif

syntax case match

syntax keyword Character return exit call echo exec runscr runlab impscr read IMPORT up PREV new
syntax keyword Boolean true false
syntax keyword Repeat for while if equals nequals and or not compare sleep
syntax keyword Special import pack print_all_vars print print_debug
syntax keyword Function var var_if var_array var_array_fill is_var test enforce enforce_one assert of_type get_type

syntax match Operator "[\.,;+{}()\[\]/@#\^\|&]"
syntax match Repeat "[><=:\?\!]"
syntax match Character "[-~]"
syntax match Function "->"
syntax match Character "==\s*$"

syntax keyword Number len null sub add mult divi int inc dec INDEX

syntax match Integer "\<\d\+L"
syntax match Integer "\<0x\([0-9]\|[a-f]\|[A-F]\)\+L"
syntax match Integer "\<\d\+[Ee]+\=\d\+L"

syntax match Number "\<\d\+\>"
syntax match Number "-\<\d\+\>"
syntax match Number "\<0x\([0-9]\|[a-f]\|[A-F]\)\+"

syntax match Float "\<\d\+\.\d*\([Ee][-+]\=\d\+\)\="
syntax match Float "-\d\+\.\d*\([Ee][-+]\=\d\+\)\="
syntax match Float "\<\.\d\+\([Ee][-+]\=\d\+\)\="
syntax match Float "-\.\d\+\([Ee][-+]\=\d\+\)\="
syntax match Float "\<\d\+[Ee][-+]\=\d\+"
syntax match Float "-\d\+[Ee][-+]\=\d\+"

syntax region String start=/"/ skip=/\\\\\|\\"/ end=/"/ end=/$/
syntax region Comment start=/<</ end=/>>/
syntax region Comment start="//" end="$"
syntax region Comment start="\\fold" end="$"

syntax sync fromstart
setlocal foldmethod=indent

let b:current_syntax = "scajl"
