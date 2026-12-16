# Kakoune config shaped after ~/.config/helix, without overriding Kakoune defaults.
#
# Leader is <space>, which already enters user mode. Helix keys that would
# clobber core motions live here instead:
#
#   goto (code travel)
#     gd definition     gr references      gy type      gI implementation
#     gs fzf symbols    go source/header   gn/gp next/prev diagnostic
#     g[/g] prev/next symbol
#     ga alternate buffer          <c-o>/<c-i> jump back/forward
#   normal
#     <c-n>/<c-p> next/previous git hunk
#   user (<space>)
#     l LSP menu        h hover            = format
#     f fzf file, e open file  b fzf buffer      ,/. prev/next buffer    q close
#     / or @ grep word  * / # search word  B git blame
#     i diagnostic display (c inline, e end-of-line, o gutter flags)
#     L external :lint
#
# Left alone on purpose: x and <a-x> (line bounds), <a-.> (repeat motion),
# <a-,> (drop main selection), @ (tabs to spaces), * (search from selection).

# Kakoune normally identifies .m files as Objective-C.
hook global BufCreate .*\.m$ %{
    set-option buffer filetype matlab
}

# Kakoune has no KDL filetype (used by zellij); kak-tree-sitter highlights it.
hook global BufCreate .*\.kdl$ %{
    set-option buffer filetype kdl
}

source "%val{config}/travel.kak"
source "%val{config}/format.kak"
source "%val{config}/treesitter.kak"
source "%val{config}/lsp.kak"
source "%val{config}/fzf.kak"
source "%val{config}/plugins/kakoune-gdb/gdb.kak"
source "%val{config}/gdb-picker.kak"

hook global BufCreate .*\.gdb$ %{
    set-option buffer filetype sh
}

hook global WinSetOption filetype=gdb %{
    addhl window/gdb regex '^#.*$' comment
    addhl window/gdb regex '\b(break|commands|silent|end|run|continue|display|source|set)\b' keyword
}

plug "h-youhei/kakoune-surround" %{
    # The plugin automatically binds `ms`, `mr`, and `md` by default
    map global user s ': surround<ret>' -docstring 'surround'

}
# Toggle line comments on the current line or all selected lines.
# ctrl - / is common. And / is on the 7 key in icelandic
map global normal <c-7> ':comment-line<ret>' -docstring 'toggle comment'
map global normal '#' ':comment-line<ret>' -docstring 'toggle comment'
map global user c ':comment-line<ret>' -docstring 'toggle comment'

# Comment markers for filetypes defined in this config (the built-in table misses them).
hook global BufSetOption filetype=csharp %{
    set-option buffer comment_line '//'
    set-option buffer comment_block_begin '/*'
    set-option buffer comment_block_end '*/'
}
hook global BufSetOption filetype=matlab %{
    set-option buffer comment_line '%'
    set-option buffer comment_block_begin '%{'
    set-option buffer comment_block_end '%}'
}

map global normal <a-8> '<a-(>'
map global normal <a-9> '<a-)>'

map global user y '<a-|>xsel --input --clipboard<ret>'
map global user P '!xsel --output --clipboard<ret>'
map global user p '<a-!>xsel --output --clipboard<ret>'
map global user R '|xsel --output --clipboard<ret>'


colorscheme modus-vivendi-tinted

# Relative numbers, cursor line number, column 120 ruler.
add-highlighter global/numbers number-lines -relative -hlcursor -separator ' ' -min-digits 2
add-highlighter global/ruler column 120 comment

set-option global grepcmd 'rg -n --column --hidden --glob !.git --glob !**/node_modules/**'

declare-option -hidden str modeline_git ''
set-option global modelinefmt '{{mode_info}} %opt{modeline_git} %val{bufname} %val{cursor_line}:%val{cursor_char_column} %opt{gdb_indicator} {{context_info}}'

declare-user-mode debugger
map global user d ':enter-user-mode debugger<ret>' -docstring 'debugger menu'
map global normal <a-d> ':enter-user-mode debugger<ret>' -docstring 'debugger menu'
map global normal <F5> ':gdb-continue-or-run<ret>' -docstring 'continue or run'
map global normal <F9> ':gdb-toggle-breakpoint<ret>' -docstring 'toggle breakpoint'
map global normal <F10> ':gdb-next<ret>' -docstring 'step over'
map global normal <F11> ':gdb-step<ret>' -docstring 'step into'
map global debugger n ':gdb-next<ret>' -docstring 'step over'
map global debugger s ':gdb-step<ret>' -docstring 'step into'
map global debugger f ':gdb-finish<ret>' -docstring 'step out'
map global debugger c ':gdb-continue<ret>' -docstring 'continue'
map global debugger r ':gdb-run<ret>' -docstring 'run'
map global debugger b ':gdb-toggle-breakpoint<ret>' -docstring 'toggle breakpoint'
map global debugger p ':gdb-print<ret>' -docstring 'print expression'
map global debugger e ':gdb-export-values<ret>' -docstring 'export selected expression at breakpoint'
map global debugger w ':gdb-display<ret>' -docstring 'display selected expression'
map global debugger t ':gdb-backtrace-picker<ret>' -docstring 'backtrace'
map global debugger u ':gdb-frame-up<ret>' -docstring 'frame up'
map global debugger d ':gdb-frame-down<ret>' -docstring 'frame down'
map global debugger N ':gdb-session-new<ret>' -docstring 'new gdb session'
map global debugger C ':gdb-session-connect<ret>' -docstring 'connect to gdb'

define-command -override -hidden modeline-git-update %{
    evaluate-commands %sh{
        dir=${kak_buffile%/*}
        [ -n "$kak_buffile" ] || exit 0
        branch=$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null || true)
        branch=$(printf '%s' "$branch" | sed "s/'/''/g")
        printf "set-option window modeline_git '%%{%s}'\n" "$branch"
    }
}

# C# is not detected by the runtime. Reuse the C++ highlighter until a real one exists.
hook global BufCreate .*\.cs$ %{
    set-option buffer filetype csharp
}
hook global WinSetOption filetype=csharp %{
    # kak-tree-sitter has a real C# grammar; only fall back when it is absent.
    evaluate-commands %sh{ [ "$kak_opt_kts_loaded" = true ] && echo fail }
    require-module cpp
    try %{ remove-highlighter window/csharp }
    add-highlighter window/csharp ref cpp
    hook -once -always window WinSetOption filetype=.* %{
        try %{ remove-highlighter window/csharp }
    }
}

define-command -override -hidden git-diff-if-repo -params 1 %{
    evaluate-commands %sh{
        dir=${kak_buffile%/*}
        [ -n "$kak_buffile" ] || exit 0
        git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
        printf 'try %%{ git %s }\n' "$1"
    }
}

hook global WinCreate .* %{
    modeline-git-update
    git-diff-if-repo show-diff
    hook window -group modeline-git FocusIn .* modeline-git-update
    hook window -group modeline-git BufWritePost .* %{
        modeline-git-update
        git-diff-if-repo update-diff
    }
}

# Markdown soft-wrap, matching helix text-width 80. Typst width is for the formatter only.
hook global WinSetOption filetype=markdown %{
    try %{ remove-highlighter window/softwrap }
    add-highlighter window/softwrap wrap -word -width 80 -indent
    set-option window autowrap_column 80
    hook -once -always window WinSetOption filetype=.* %{
        try %{ remove-highlighter window/softwrap }
    }
}
hook global WinSetOption filetype=typst %{
    set-option window autowrap_column 120
}
