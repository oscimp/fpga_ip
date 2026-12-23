variable fpga_ip $::env(OSCIMP_DIGITAL_IP)

source $fpga_ip/scripts/core_ip.tcl

set ip_name {zmod_awg}
set version 1.0
set core_dir [file dirname [file normalize [info script]]]
set packages_dir [file normalize [file join $core_dir .. packages]]

set packages_lib {oscimp}
set packages_vlnv {ggm:cogen:oscimp_common:1.0}

oscimp_ip_create $ip_name [list $packages_dir]
set pkg_files [list \
	[file join $packages_dir oscimpDigital.vhd] \
	[file join $packages_dir axi_handComm.vhd] \
	[file join $packages_dir adi_spi3wires.vhd]]

set core_files [list \
	[file join $core_dir hdl ad9717.vhd] \
	[file join $core_dir hdl axi_zmod_awg.vhd] \
	[file join $core_dir hdl zmod_awg.vhd]]

add_library_and_files $packages_lib $pkg_files
oscimp_ip_files $ip_name $core_files
set_property library $packages_lib [get_files $core_files]
update_compile_order -fileset sources_1

package_and_set_default_properties $version $ip_name cogen \
	ggm {Gwenhael Goavec-Merou} http://www.trabucayre.com
replace_packaged_files_with_subcore $packages_vlnv $pkg_files

core_parameter DAC_SIZE {DAC Size} {Input sample and DAC data width.}
core_parameter C_RELAY_DFLT_STATE {Default Relay State} \
	{Output relay state after reset. 0: disabled, 1: enabled.}
core_parameter C_FS1_DFLT_STATE {Channel 1 Default Range} \
	{Channel 1 output range after reset. 0: +/-1 V, 1: +/-5 V.}
core_parameter C_FS2_DFLT_STATE {Channel 2 Default Range} \
	{Channel 2 output range after reset. 0: +/-1 V, 1: +/-5 V.}

add_axi_lite s00_axi
add_rst s00_axi_reset s00_axi_reset
set_rst_polarity s00_axi_reset ACTIVE_HIGH
add_clk s00_axi_aclk s00_axi_aclk s00_axi s00_axi_reset

add_clk dac_clk_ps_i dac_clk_ps_i
add_rst dac_rst_i dac_rst_i
set_rst_polarity dac_rst_i ACTIVE_HIGH
add_clk dac_clk_i dac_clk_i "" adc_rst_i


add_real_bus data_a_in slave \
	{
		{"data_a_i"     "DATA"}
		{"data_a_en_i"  "DATA_EN"}
		{"data_a_clk_i" "DATA_CLK"}
		{"data_a_rst_i" "DATA_RST"}
	}

add_real_bus data_b_in slave \
	{
		{"data_b_i"     "DATA"}
		{"data_b_en_i"  "DATA_EN"}
		{"data_b_clk_i" "DATA_CLK"}
		{"data_b_rst_i" "DATA_RST"}
}

# Physical ZMOD interface: DAC data/control, DAC clocks, relay controls and
# DAC SPI signals are grouped using the zmod_awg physical interface.
add_generic_bus phys_interface slave \
	ggm:interface:zmod_awg_if:1.0 \
	ggm:interface:zmod_awg_if_rtl:1.0 \
	{
		{"dac_clkin_o" "CLKIN"}
		{"dac_clkio_o" "CLKIO"}
		{"dac_data_o"  "DATA"}
		{"dac_rst_o"   "RST"}
		{"dac_rl_en_o" "RL_EN"}
		{"dac_fs1_o"   "FS1"}
		{"dac_fs2_o"   "FS2"}
		{"dac_cs_o"    "SPI_CSN"}
		{"dac_sclk_o"  "SPI_CLK"}
		{"dac_sdio_io" "SPI_SDIO"}
	}

rename core_parameter {}

package_save
close_project
