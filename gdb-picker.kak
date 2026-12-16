# Open kakoune-gdb's backtrace through the same floating picker used by
# grep-word and other location lists.

declare-option -hidden bool gdb_backtrace_picker_pending false
declare-option -hidden str gdb_backtrace_picker_client ''

define-command -override gdb-backtrace-picker -docstring 'show the GDB backtrace in a picker' %{
    # The plugin's gdb-backtrace fails silently, which would leave the pending
    # flag set and pop the picker on some later backtrace. Check first.
    evaluate-commands %sh{
        [ "$kak_opt_gdb_session_started" = true ] || { echo "fail 'gdb: no session'"; exit; }
        [ "$kak_opt_gdb_program_stopped" = true ] || echo "fail 'gdb: program is not stopped'"
    }
    set-option global gdb_backtrace_picker_client %val{client}
    set-option global gdb_backtrace_picker_pending true
    try %{ gdb-enable-autojump }
    gdb-backtrace
}

define-command -override -hidden gdb-backtrace-picker-jump %{
    gdb-backtrace-jump
    # Only the zellij popup client closes; elsewhere the list is in the
    # editing client itself, and quit! would close that.
    evaluate-commands %sh{ [ "$kak_client" = picker ] && echo goto-picker-close }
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

# Frame up/down that work even when *gdb-backtrace* does not exist yet: the
# backtrace is fetched first, and the move happens once its FIFO is complete.
define-command -override gdb-frame-up -docstring 'select the stack frame above (towards the innermost)' %{
    gdb-frame-move up
}
define-command -override gdb-frame-down -docstring 'select the stack frame below (towards the callers)' %{
    gdb-frame-move down
}
define-command -override -hidden gdb-frame-move -params 1 %{
    evaluate-commands %sh{
        [ "$kak_opt_gdb_program_stopped" = true ] || echo "fail 'gdb: program is not stopped'"
    }
    try %{ gdb-enable-autojump }
    try %{
        evaluate-commands -buffer *gdb-backtrace* nop
        evaluate-commands "gdb-backtrace-%arg{1}"
    } catch %{
        remove-hooks global gdb-frame-move
        hook -once -group gdb-frame-move global BufCloseFifo '\*gdb-backtrace\*' "gdb-backtrace-%arg{1}"
        gdb-backtrace
    }
}
