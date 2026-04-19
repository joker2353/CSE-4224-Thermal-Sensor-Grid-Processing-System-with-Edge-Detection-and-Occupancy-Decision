# Adds memory RTL to the Vivado project (run if Sources does not list them).
# Usage (pick one):
#   1) Vivado Tcl Console (with l3.xpr open):  source add_memory_sources.tcl
#   2) Batch:  vivado -mode batch -source add_memory_sources.tcl

set script_dir [file dirname [file normalize [info script]]]
set xpr [file join $script_dir l3.xpr]

if {[current_project -quiet] eq ""} {
  if {![file exists $xpr]} {
    puts "ERROR: Open l3.xpr first, or place this script next to l3.xpr"
    exit 1
  }
  open_project $xpr
}

set proj_dir [get_property DIRECTORY [current_project]]
set new_dir [file join $proj_dir l3.srcs sources_1 new]

foreach fname {Ram256x8.v MarReg8.v MbrReg8.v MemoryUnit.v} {
  set fpath [file join $new_dir $fname]
  if {![file exists $fpath]} {
    puts "ERROR: missing $fpath"
    continue
  }
  set existing [get_files -quiet -of_objects [get_filesets sources_1] $fpath]
  if {$existing eq ""} {
    add_files -fileset sources_1 $fpath
    puts "Added: $fname"
  } else {
    puts "Already in project: $fname"
  }
}

update_compile_order -fileset sources_1
if {[catch {save_project} err]} {
  puts "Note: save from GUI (File -> Save Project) if needed. ($err)"
} else {
  puts "Project saved."
}
puts "If files do not appear: Sources panel -> switch from Hierarchy to Compile Order (or list all sources in fileset)."
