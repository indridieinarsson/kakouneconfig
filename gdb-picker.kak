# Open kakoune-gdb's backtrace through the same floating picker used by
# grep-word and other location lists.

declare-option -hidden bool gdb_backtrace_picker_pending false
declare-option -hidden str gdb_backtrace_picker_client ''

define-command -override gdb-backtrace-picker -docstring 'show the GDB backtrace in a picker' %{
    set-option global gdb_backtrace_picker_client %val{client}
    set-option global gdb_backtrace_picker_pending true
    try %{ gdb-enable-autojump }
    gdb-backtrace
}

define-command -override -hidden gdb-backtrace-picker-jump %{
    gdb-backtrace-jump
    goto-picker-close
}

define-command -override gdb-export-values -docstring 'register export-values for the selected expression' %{
    gdb-cmd commands '
' silent '
' export-values "%val{selection}" '
' end
}

define-command -override gdb-plot-selected -docstring 'Plot the selected variable' %{
    gdb-cmd plot "%val{selection}"
}

define-command -override gdb-display -docstring 'display the selected expression whenever execution stops' %{
    gdb-cmd display "%val{selection}"
}

# kakoune-gdb fills *gdb-backtrace* asynchronously in its tools client. Wait
# for the FIFO to close, then open that buffer from the original editing
# client, where zellij/tmux/WezTerm picker detection has the right environment.
hook global BufOpenFifo '\*gdb-backtrace\*' %{
    evaluate-commands %sh{
        [ "$kak_opt_gdb_backtrace_picker_pending" = true ] || exit 0
        printf '%s\n' 'hook -once buffer BufCloseFifo .* gdb-backtrace-picker-ready'
    }
}

define-command -override -hidden gdb-backtrace-picker-ready %{
    set-option global gdb_backtrace_picker_pending false
    eval -try-client %opt{gdb_backtrace_picker_client} %{
        buffer *gdb-backtrace*
        map buffer normal <ret> ': gdb-backtrace-picker-jump<ret>'
        try %{
            zellij-pane --check
            goto-picker
        } catch %{
            goto-preview-enable
        }
    }
}
