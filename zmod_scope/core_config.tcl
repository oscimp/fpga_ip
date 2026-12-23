variable fpga_ip $::env(OSCIMP_DIGITAL_IP)

source $fpga_ip/scripts/core_ip.tcl

set ip_name {zmod_scope}
set version 1.0
set core_dir [file dirname [file normalize [info script]]]
set packages_dir [file normalize [file join $core_dir .. packages]]
set ooc_constraints [file join $core_dir zmod_scope_ooc.xdc]

set packages_lib {oscimp}
set packages_vlnv {ggm:cogen:oscimp_common:1.0}

oscimp_ip_create $ip_name [list $packages_dir]
set pkg_files [list \
	[file join $packages_dir oscimpDigital.vhd] \
	[file join $packages_dir axi_handComm.vhd] \
	[file join $packages_dir adi_spi3wires.vhd]]

set core_files [list \
	[file join $core_dir hdl ad9648.vhd] \
	[file join $core_dir hdl coupling_gain_ctrl.vhd] \
	[file join $core_dir hdl axi_zmod_scope.vhd] \
	[file join $core_dir hdl zmod_scope.vhd]]

add_files -norecurse -fileset constrs_1 $ooc_constraints

add_library_and_files $packages_lib $pkg_files
oscimp_ip_files $ip_name $core_files
set_property library $packages_lib [get_files $core_files]
update_compile_order -fileset sources_1

package_and_set_default_properties $version $ip_name cogen \
	ggm {Gwenhael Goavec-Merou} http://www.trabucayre.com
replace_packaged_files_with_subcore $packages_vlnv $pkg_files
add_ip_constraints $ip_name [list [file tail $ooc_constraints]]

core_parameter ADC_SIZE {ADC Size} {ADC data width and output sample width.}
core_parameter C_INTERNAL_ADC_IN_PLL {Internal ADC Input PLL} \
	{Use the internal PLL to generate the 100 MHz ADC input clock from 125 MHz.}
core_parameter C_INTERNAL_DCO_PLL {Internal ADC DCO PLL} \
	{Use the internal PLL to generate the ADC data and 90 degree phase-shifted clocks.}
core_parameter AXI_CLK_FREQ {AXI Clock Frequency} \
	{s00_axi_aclk frequency, in Hz. Sets the relay drive pulse width.}
core_parameter C_C1_GAIN {Channel 1 Gain} \
	{Gain applied at reset, channel 1. 0: low, 1: high.}
core_parameter C_C2_GAIN {Channel 2 Gain} \
	{Gain applied at reset, channel 2. 0: low, 1: high.}
core_parameter C_C1_AC_DC {Channel 1 Coupling} \
	{Coupling applied at reset, channel 1. 0: AC, 1: DC.}
core_parameter C_C2_AC_DC {Channel 2 Coupling} \
	{Coupling applied at reset, channel 2. 0: AC, 1: DC.}

add_axi_lite s00_axi
add_rst s00_axi_reset s00_axi_reset
set_rst_polarity s00_axi_reset ACTIVE_HIGH
add_clk s00_axi_aclk s00_axi_aclk s00_axi s00_axi_reset


# Reference clock and reset
add_clk adc_ref_clk_i adc_ref_clk
add_rst adc_rst_i adc_rst_i
set_rst_polarity adc_rst_i ACTIVE_HIGH

# Optional clk 0 and 90 when clocking is external
add_clk adc_clk_i adc_clk_i "" adc_rst_i
add_clk adc_clk_ps_i adc_clk_ps_i "" adc_rst_i

# others cores using these two clocks or used to be
# in the same clock domain.
add_rst adc_rst_o adc_rst_o
set_rst_polarity adc_rst_o ACTIVE_HIGH
add_clk adc_clk_o adc_clk_o "" adc_rst_o
add_clk adc_clk_ps_o adc_clk_ps_o

# Hide these signals when C_INTERNAL_DCO_PLL is false
foreach bus_name {adc_clk_i adc_clk_ps_i} {
	set_property enablement_dependency \
		{spirit:decode(id('MODELPARAM_VALUE.C_INTERNAL_DCO_PLL')) == 0} \
		[ipx::get_bus_interfaces $bus_name -of_objects [ipx::current_core]]
}

# Sample buses, one per ADC channel. Master: this core produces them.
add_real_bus data_a_out master \
	{
		{"data_a_o"     "DATA"}
		{"data_a_en_o"  "DATA_EN"}
		{"data_a_clk_o" "DATA_CLK"}
		{"data_a_rst_o" "DATA_RST"}
	}

add_real_bus data_b_out master \
	{
		{"data_b_o"     "DATA"}
		{"data_b_en_o"  "DATA_EN"}
		{"data_b_clk_o" "DATA_CLK"}
		{"data_b_rst_o" "DATA_RST"}
	}

add_generic_bus phys_interface slave \
	ggm:interface:zmod_scope_if:1.0 \
	ggm:interface:zmod_scope_if_rtl:1.0 \
	{
		{"adc_clkin_p_o" "CLK_P"}
		{"adc_clkin_n_o" "CLK_N"}
		{"adc_clkout_i"  "CLK_O"}
		{"adc_data_i"    "DATA"}
		{"adc_sync_o"    "SYNC"}
		{"com_sc_o"      "COM_SC"}
		{"sc1_ac_o"      "SC1_AC"}
		{"sc2_ac_o"      "SC2_AC"}
		{"sc1_gain_o"    "SC1_GAIN"}
		{"sc2_gain_o"    "SC2_GAIN"}
		{"adc_cs_o"      "SPI_CSN"}
		{"adc_sclk_o"    "SPI_CLK"}
		{"adc_sdio_io"   "SPI_SDIO"}
	}

rename core_parameter {}

package_save
close_project
