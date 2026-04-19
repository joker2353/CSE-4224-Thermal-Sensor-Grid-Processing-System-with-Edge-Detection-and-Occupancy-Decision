## ============================================================
## LEGACY constraints — multiplier design (UserDisabled in l3.xpr).
## These ports (sw_*, product_out, seg_digit0/1, anode, start)
## belong to the OLD multiplier top module which is AutoDisabled.
## This file is NOT used for the current SAP-1 thermal design;
## use basys3.xdc instead.
##
## Pin conflicts fixed:
##   seg_digit1[1] was U4 (= anode[1]) → reassigned to W3
##   seg_digit1[2] was U2 (= anode[0]) → reassigned to V3
## ============================================================

## Clock signal
set_property PACKAGE_PIN W5 [get_ports clk]							
	set_property IOSTANDARD LVCMOS33 [get_ports clk]
	create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports clk]
 
## Switches (Multiplicand: SW0-SW3, Multiplier: SW4-SW7)
set_property PACKAGE_PIN V17 [get_ports {sw_multiplicand[0]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {sw_multiplicand[0]}]
set_property PACKAGE_PIN V16 [get_ports {sw_multiplicand[1]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {sw_multiplicand[1]}]
set_property PACKAGE_PIN W16 [get_ports {sw_multiplicand[2]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {sw_multiplicand[2]}]
set_property PACKAGE_PIN W17 [get_ports {sw_multiplicand[3]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {sw_multiplicand[3]}]
set_property PACKAGE_PIN W15 [get_ports {sw_multiplier[0]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {sw_multiplier[0]}]
set_property PACKAGE_PIN V15 [get_ports {sw_multiplier[1]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {sw_multiplier[1]}]
set_property PACKAGE_PIN W14 [get_ports {sw_multiplier[2]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {sw_multiplier[2]}]
set_property PACKAGE_PIN W13 [get_ports {sw_multiplier[3]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {sw_multiplier[3]}]
 
## LEDs (Product Output: LED0-LED7)
set_property PACKAGE_PIN U16 [get_ports {product_out[0]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {product_out[0]}]
set_property PACKAGE_PIN E19 [get_ports {product_out[1]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {product_out[1]}]
set_property PACKAGE_PIN U19 [get_ports {product_out[2]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {product_out[2]}]
set_property PACKAGE_PIN V19 [get_ports {product_out[3]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {product_out[3]}]
set_property PACKAGE_PIN W18 [get_ports {product_out[4]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {product_out[4]}]
set_property PACKAGE_PIN U15 [get_ports {product_out[5]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {product_out[5]}]
set_property PACKAGE_PIN U14 [get_ports {product_out[6]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {product_out[6]}]
set_property PACKAGE_PIN V14 [get_ports {product_out[7]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {product_out[7]}]

## Done LED (LED15)
set_property PACKAGE_PIN L1 [get_ports done_led]					
	set_property IOSTANDARD LVCMOS33 [get_ports done_led]
	
## 7-Segment Display (Digit 0 - LSB)
set_property PACKAGE_PIN W7 [get_ports {seg_digit0[0]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit0[0]}]
set_property PACKAGE_PIN W6 [get_ports {seg_digit0[1]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit0[1]}]
set_property PACKAGE_PIN U8 [get_ports {seg_digit0[2]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit0[2]}]
set_property PACKAGE_PIN V8 [get_ports {seg_digit0[3]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit0[3]}]
set_property PACKAGE_PIN U5 [get_ports {seg_digit0[4]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit0[4]}]
set_property PACKAGE_PIN V5 [get_ports {seg_digit0[5]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit0[5]}]
set_property PACKAGE_PIN U7 [get_ports {seg_digit0[6]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit0[6]}]

## 7-Segment Display (Digit 1 - MSB mapping from your sample)
set_property PACKAGE_PIN V7 [get_ports {seg_digit1[0]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit1[0]}]
set_property PACKAGE_PIN W3 [get_ports {seg_digit1[1]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit1[1]}]
set_property PACKAGE_PIN V3 [get_ports {seg_digit1[2]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit1[2]}]
set_property PACKAGE_PIN W2 [get_ports {seg_digit1[3]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit1[3]}]
set_property PACKAGE_PIN U1 [get_ports {seg_digit1[4]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit1[4]}]
set_property PACKAGE_PIN T1 [get_ports {seg_digit1[5]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit1[5]}]
set_property PACKAGE_PIN T2 [get_ports {seg_digit1[6]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {seg_digit1[6]}]

## Anodes
set_property PACKAGE_PIN U2 [get_ports {anode[0]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {anode[0]}]
set_property PACKAGE_PIN U4 [get_ports {anode[1]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {anode[1]}]
set_property PACKAGE_PIN V4 [get_ports {anode[2]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {anode[2]}]
set_property PACKAGE_PIN W4 [get_ports {anode[3]}]					
	set_property IOSTANDARD LVCMOS33 [get_ports {anode[3]}]

## Buttons
set_property PACKAGE_PIN U18 [get_ports start]						
	set_property IOSTANDARD LVCMOS33 [get_ports start]
set_property PACKAGE_PIN T18 [get_ports reset]						
	set_property IOSTANDARD LVCMOS33 [get_ports reset]