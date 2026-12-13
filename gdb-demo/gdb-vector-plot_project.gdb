# source gdb_debugging/gdb-vector-plot_export_values.py

# The demo's vector is in scope after the push_back line. The breakpoint exports
# each new sample and continues so the plot refreshes while the demo runs.
break main.cpp:33
commands
  silent
  export-values samples
  continue
end