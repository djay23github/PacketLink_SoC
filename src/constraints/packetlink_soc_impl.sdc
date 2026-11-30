# Implementation constraints for packetlink_soc_top.
# Clocks:
#   uart_clk   : 50 MHz, 20 ns
#   serdes_clk : 200 MHz, 5 ns

proc existing_ports {names} {
    set result {}
    foreach name $names {
        set ports [get_ports -quiet $name]
        if {[llength $ports] > 0} {
            foreach port $ports {
                lappend result $port
            }
        }
    }
    return $result
}

create_clock -name uart_clk   -period 20.000 [get_ports uart_clk]
create_clock -name serdes_clk -period 5.000  [get_ports serdes_clk]

set_clock_groups -asynchronous \
    -group [get_clocks uart_clk] \
    -group [get_clocks serdes_clk]

set_false_path -from [get_ports rst_n] -to [all_registers]

proc cut_sync_reset_net_timing {names} {
    foreach name $names {
        set nets [get_nets -quiet $name]
        if {[llength $nets] > 0} {
            set_false_path -through $nets

            set async_pins {}
            foreach pin [get_pins -quiet -of_objects $nets] {
                if {[regexp {/(RESET_B|SET_B)$} $pin]} {
                    lappend async_pins $pin
                }
            }

            if {[llength $async_pins] > 0} {
                set_false_path -to $async_pins
            }
        }
    }
}

cut_sync_reset_net_timing {
    uart_rst_n
    serdes_rst_n
}

set uart_input_ports [existing_ports {
    uart_rxd
}]

set serdes_input_ports [existing_ports {
    serdes_rx
}]

set uart_output_ports [existing_ports {
    uart_txd
    tx_fifo_full
    rx_fifo_empty
    tx_fifo_overflow
}]

set serdes_output_ports [existing_ports {
    serdes_tx
    rx_fifo_full
    tx_fifo_empty
    rx_fifo_overflow
    crc_error_sticky
    packet_valid_pulse
}]

group_path -name inputs -from [all_inputs]
group_path -name reg2reg -from [all_registers -clock_pins] -to [all_registers -data_pins]
group_path -name outputs -to [all_outputs]
group_path -name comb -from [all_inputs] -to [all_outputs]

if {[llength $uart_input_ports] > 0} {
    set_input_delay 4.000 -clock [get_clocks uart_clk] $uart_input_ports
}

if {[llength $serdes_input_ports] > 0} {
    set_input_delay 1.500 -clock [get_clocks serdes_clk] $serdes_input_ports
}

if {[llength $uart_output_ports] > 0} {
    set_output_delay 4.000 -clock [get_clocks uart_clk] $uart_output_ports
}

if {[llength $serdes_output_ports] > 0} {
    set_output_delay 1.500 -clock [get_clocks serdes_clk] $serdes_output_ports
}

set_max_fanout $::env(MAX_FANOUT_CONSTRAINT) [current_design]

if {[info exists ::env(MAX_TRANSITION_CONSTRAINT)]} {
    set_max_transition $::env(MAX_TRANSITION_CONSTRAINT) [current_design]
}

if {[info exists ::env(MAX_CAPACITANCE_CONSTRAINT)]} {
    set_max_capacitance $::env(MAX_CAPACITANCE_CONSTRAINT) [current_design]
}

set non_clock_inputs [concat $uart_input_ports $serdes_input_ports]

if {[llength $non_clock_inputs] > 0 && [info exists ::env(SYNTH_DRIVING_CELL)]} {
    set_driving_cell \
        -lib_cell [lindex [split $::env(SYNTH_DRIVING_CELL) "/"] 0] \
        -pin [lindex [split $::env(SYNTH_DRIVING_CELL) "/"] 1] \
        $non_clock_inputs
}

if {[info exists ::env(SYNTH_CLK_DRIVING_CELL)]} {
    set_driving_cell \
        -lib_cell [lindex [split $::env(SYNTH_CLK_DRIVING_CELL) "/"] 0] \
        -pin [lindex [split $::env(SYNTH_CLK_DRIVING_CELL) "/"] 1] \
        [get_ports {uart_clk serdes_clk}]
}

if {[info exists ::env(OUTPUT_CAP_LOAD)]} {
    set cap_load [expr $::env(OUTPUT_CAP_LOAD) / 1000.0]
    set_load $cap_load [all_outputs]
}

if {[info exists ::env(CLOCK_UNCERTAINTY_CONSTRAINT)]} {
    set_clock_uncertainty $::env(CLOCK_UNCERTAINTY_CONSTRAINT) [get_clocks {uart_clk serdes_clk}]
}

if {[info exists ::env(CLOCK_TRANSITION_CONSTRAINT)]} {
    set_clock_transition $::env(CLOCK_TRANSITION_CONSTRAINT) [get_clocks {uart_clk serdes_clk}]
}

if {[info exists ::env(TIME_DERATING_CONSTRAINT)]} {
    set_timing_derate -early [expr 1 - ($::env(TIME_DERATING_CONSTRAINT) / 100.0)]
    set_timing_derate -late  [expr 1 + ($::env(TIME_DERATING_CONSTRAINT) / 100.0)]
}
