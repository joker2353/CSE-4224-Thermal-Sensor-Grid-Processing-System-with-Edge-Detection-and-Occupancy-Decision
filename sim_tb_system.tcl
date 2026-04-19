# sim_tb_system.tcl
# Run from Vivado Tcl Console:  source {C:/Users/User/Desktop/l3/sim_tb_system.tcl}
#
# Compiles all RTL + tb_system testbench, elaborates, and runs the simulation.

set SRC  "C:/Users/User/Desktop/l3/l3.srcs/sources_1/new"
set SIM  "C:/Users/User/Desktop/l3/l3.srcs/sim_1/new"
set WDIR "C:/Users/User/Desktop/l3/_sim_sys"
file mkdir $WDIR

# ---- compile ----
set files [list \
    $SRC/MarReg8.v       \
    $SRC/MbrReg8.v       \
    $SRC/Ram256x8.v      \
    $SRC/MemoryUnit.v    \
    $SRC/uart_rx.v       \
    $SRC/registers.v     \
    $SRC/alu_mac.v       \
    $SRC/address_gen.v   \
    $SRC/datapath_bus.v  \
    $SRC/control_unit.v  \
    $SRC/SevenSegDisplay.v \
    $SRC/top.v           \
    $SIM/tb_system.v     \
]

set compile_cmd "xvlog --nolog --work work"
foreach f $files { append compile_cmd " $f" }

cd $WDIR
catch {eval exec $compile_cmd} result
puts $result

# ---- elaborate ----
catch {exec xelab --nolog --timescale 1ns/1ps --debug typical -top tb_system -snapshot tb_system_snap} result
puts $result

# ---- simulate ----
catch {exec xsim --nolog tb_system_snap --runall} result
puts $result
