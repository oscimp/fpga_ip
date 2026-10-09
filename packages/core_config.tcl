variable fpga_ip $::env(OSCIMP_DIGITAL_IP)

source $fpga_ip/scripts/core_ip.tcl

set ip_name {oscimp_common}
set version 1.0
set core_dir [file dirname [file normalize [info script]]]
set packages_lib {oscimp}

adi_ip_create $ip_name

set common_files [list \
	[file join $core_dir oscimpDigital.vhd] \
	[file join $core_dir axi_handComm.vhd] \
	[file join $core_dir adi_spi3wires.vhd] \
]

add_library_and_files $packages_lib $common_files
update_compile_order -fileset sources_1

ipx::package_project -root_dir $core_dir
set core [ipx::current_core]
set_property VENDOR {ggm} $core
set_property LIBRARY {cogen} $core
set_property NAME $ip_name $core
set_property VERSION $version $core
set_property DISPLAY_NAME {Oscimp common HDL library} $core
set_property DESCRIPTION \
	{Shared VHDL package and helper entities for Oscimp packaged IP.} $core
set_property VENDOR_DISPLAY_NAME {Gwenhael Goavec-Merou} $core
set_property COMPANY_URL {http://www.trabucayre.com} $core
set_property TAXONOMY {/Libraries} $core
set_property SUPPORTED_FAMILIES {\
	artix7  Production \
	artix7l Production \
	aartix7 Production \
	zynq    Production \
	azynq   Production} $core

ipx::update_source_project_archive -component $core
ipx::update_checksums $core
ipx::save_core $core
close_project
