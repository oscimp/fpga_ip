proc oscimp_ip_create {ip_name {list_ip_repo_path {}}} {
	set project_name $ip_name
	append project_name _design

	#create_project -part $part_name $project_name .
	create_project $project_name . -part xc7z010clg400-1 -force

	set_property IP_REPO_PATHS ${list_ip_repo_path} [current_project]
	update_ip_catalog

	#add_files -norecurse [glob cores/$core_name/*.v]
	#add_files -norecurse [glob $core_name/*.vhd]

	#ipx::package_project -import_files
	# -root_dir tmp/cores/$core_name

	#set core [ipx::current_core]

	#set_property VERSION $version $core
	#set_property NAME $project_name $core
	#set_property LIBRARY {user} $core
	#set_property SUPPORTED_FAMILIES {zynq Production} $core

}

proc package_save {} {
	set core [ipx::current_core]
	ipx::update_source_project_archive -component [ipx::current_core]
	ipx::merge_project_changes ports $core
	ipx::create_xgui_files $core
	ipx::update_checksums $core
	ipx::save_core $core
}

proc package_and_set_default_properties {version ip_name lib \
		vendor vendor_full url} {
	ipx::package_project -root_dir .

	set core [ipx::current_core]

	set display_name $ip_name
	set vers [string map {. _} $version]
	append display_name _v$vers

	set_property VERSION $version $core
	set_property NAME $ip_name $core
	set_property SUPPORTED_FAMILIES {zynq Production} $core
	set_property DISPLAY_NAME $display_name $core
	set_property DESCRIPTION $display_name $core

	set_property LIBRARY $lib $core
	set_property VENDOR $vendor $core
	set_property VENDOR_DISPLAY_NAME $vendor_full $core
	set_property COMPANY_URL $url $core
	set_property supported_families {\
    artix7        Production
    artix7l       Production
    aartix7       Production
    zynq          Production
    azynq         Production}\
  [ipx::current_core]

}

proc oscimp_ip_files {ip_name ip_files {top_name ""}} {
	set proj_fileset [get_filesets sources_1]
	add_files -norecurse -scan_for_includes -fileset $proj_fileset $ip_files
	if {$top_name == ""} {
		set_property "top" "$ip_name" $proj_fileset
	} else {
		set_property "top" "$top_name" $proj_fileset
	}
}

proc add_library_and_files {lib_name files} {
	set proj_fileset [get_filesets sources_1]
	foreach f_name $files {
		add_files -norecurse -scan_for_includes -fileset $proj_fileset $f_name
		set_property library $lib_name [get_files $f_name]
	}
}

# Replace files that were needed while parsing the packaging project with one
# packaged library-core dependency.  The dependency is recorded in both IP-XACT
# file groups so it is available to synthesis and behavioral simulation.
proc replace_packaged_files_with_subcore {vlnv files} {
	set core [ipx::current_core]
	if {$core == ""} {
		error "replace_packaged_files_with_subcore must run after ipx::package_project"
	}
	if {[get_ipdefs -all $vlnv] == ""} {
		error "required library core $vlnv is not present in the IP catalog"
	}

	foreach group_name {
		xilinx_anylanguagesynthesis
		xilinx_anylanguagebehavioralsimulation
	} {
		set file_group [ipx::get_file_groups $group_name -of_objects $core]
		if {$file_group == ""} {
			error "IP-XACT file group $group_name was not created"
		}

		foreach source_file $files {
			set source_tail [file tail $source_file]
			foreach packaged_file [ipx::get_files -of_objects $file_group] {
				set packaged_name [get_property NAME $packaged_file]
				if {[file tail $packaged_name] == $source_tail} {
					ipx::remove_file $packaged_name $file_group
				}
			}
		}

		ipx::add_subcore $vlnv $file_group
	}
}

proc add_ip_constraints {ip_name ip_constr_files {processing_order late}} {
	set proj_filegroup [ipx::get_file_groups -of_objects [ipx::current_core] -filter {NAME =~ *synthesis*}]
	foreach f_name $ip_constr_files {
		set file_add [ipx::add_file ./$f_name $proj_filegroup]
		set_property PROCESSING_ORDER $processing_order $file_add
  }
}

proc core_parameter {name display_name description {editable "true"}} {
	set core [ipx::current_core]

	set parameter [ipx::get_user_parameters $name -of_objects $core]
	set_property DISPLAY_NAME $display_name $parameter
	set_property DESCRIPTION $description $parameter
	set_property enablement_value $editable $parameter

	set parameter [ipgui::get_guiparamspec -name $name -component $core]
	set_property DISPLAY_NAME $display_name $parameter
	set_property TOOLTIP $description $parameter
}

proc core_combo_parameter {name display_name description list_value} {
	core_parameter $name $display_name $description
	set core [ipx::current_core]
	set user_parameter [ipx::get_user_parameters $name -of_objects $core]
	set_property widget {comboBox} [ipgui::get_guiparamspec -name $name -component $core ]
	set_property value_validation_type list $user_parameter
	set_property value_validation_list $list_value $user_parameter
}

# by default vivado is able to add axi but sometime it's better to have
# some control
proc add_axi_lite {bus_name {has_generic "true"} {base_signal_name ""} {mode "slave"}} {
	set core [ipx::current_core]
	if {$has_generic == "true"} {
		core_parameter C_S00_AXI_DATA_WIDTH {C S00 Axi Data Width} {Width of the S_AXI data bus.} "false"
		core_parameter C_S00_AXI_ADDR_WIDTH {C S00 Axi Addr Width} {Width of the S_AXI addr bus.} "false"
	}
	if {$base_signal_name == ""} {
		set bus [ipx::get_bus_interfaces -of_objects $core $bus_name]
	} else {
		set bus [ipx::get_bus_interfaces -of_objects $core $base_signal_name]
		set memory_map [ipx::get_memory_maps $base_signal_name -of_object $core]
		if {$memory_map != ""} {
			puts $bus_name
			puts $base_signal_name
			puts $memory_map
			ipx::remove_memory_map $base_signal_name $core
		}
	}

	#get_property NAME 

	#if {$base_signal_name == ""} {
		set_property NAME $bus_name $bus
	#} else {
	#	set_property NAME $base_signal_name $bus
	#}
	set_property INTERFACE_MODE $mode $bus
}

proc add_axi_stream {bus_name mode {has_generic "false"}} {
	if {$has_generic == "true"} {
		core_parameter C_M00_AXIS_TDATA_WIDTH {C M00 Axis TData Width} {Width of the M_AXIS data bus.}
	}
	set core [ipx::current_core]
	set bus [ipx::get_bus_interfaces -of_objects $core $bus_name]
	set_property NAME $bus_name $bus
	set_property INTERFACE_MODE $mode $bus
}

proc add_candr {bus_name {rst_polarity "ACTIVE_HIGH"}} {
	set clk_sig $bus_name
	append clk_sig _aclk
	set rst_sig $bus_name
	if {$rst_polarity == "ACTIVE_HIGH"} {
		append rst_sig _reset
	} else {
		append rst_sig _aresetn
	}

	set clk_name $bus_name
	append clk_name _signal_clock
	set rst_name $bus_name
	append rst_name _signal_reset

	# axi clock config
	set bus_clk [ipx::get_bus_interfaces $clk_sig]
	#set_property NAME $clk_name $bus_clk
	set parameter [ipx::get_bus_parameters -of_objects $bus_clk ASSOCIATED_BUSIF]
	set_property VALUE $bus_name $parameter

	# axi reset polarity config
	set bus [ipx::get_bus_interfaces $rst_sig]
	#set_property NAME $rst_name $bus
	ipx::add_bus_parameter POLARITY $bus
	set parameter [ipx::get_bus_parameters -of_objects $bus POLARITY]
	set_property VALUE $rst_polarity $parameter

	# 
	puts $bus_clk
	if {$bus_clk == ""} {
		puts "pas bon"
	}
	#set parameter [ipx::get_bus_parameters -of_objects $bus_clk ASSOCIATED_RESET]
	#if { $parameter == ""} {
	#	set parameter [ipx::add_bus_parameter ASSOCIATED_RESET $bus_clk]
	#}
	#set_property VALUE $rst_name $parameter
}

# search a bus with port_name name
# if not found search with bus_name name
# else return ""
proc get_bus {port_name bus_name} {
	set core [ipx::current_core]
	# search a bus called port_name
	set bus [ipx::get_bus_interfaces -of_objects $core $port_name]
	if {$bus == ""} {
		# search for a bus with bus_name
		set bus [ipx::get_bus_interfaces -of_objects $core $bus_name]
	}
	return $bus
}

proc add_clk {clk_name bus_name {associated_bus ""} {associated_rst ""}} {
	set core [ipx::current_core]
	set bus_if [get_bus $clk_name $bus_name]
	if {$bus_if == ""} {
		set bus_if [ipx::add_bus_interface $bus_name $core]
		set_property abstraction_type_vlnv xilinx.com:signal:clock_rtl:1.0 $bus_if
		set_property bus_type_vlnv xilinx.com:signal:clock:1.0 $bus_if
		set clk_map [ipx::add_port_map CLK $bus_if]
		set_property physical_name $clk_name $clk_map
		# set master/slave mode according to direction
		set dir [get_property DIRECTION [ipx::get_ports $clk_name -of_objects $core]]
		if {$dir == "out"} {
			set mode "master"
		} else {
			set mode "slave"
		}
		set_property INTERFACE_MODE $mode $bus_if
	}
	set_property NAME $bus_name $bus_if

	if {$associated_bus != ""} {
		set parameter [ipx::add_bus_parameter "ASSOCIATED_BUSIF" $bus_if]
		set_property VALUE $associated_bus $parameter
	}
	if {$associated_rst != "" } {
		set parameter [ipx::add_bus_parameter "ASSOCIATED_RESET" $bus_if]
		set_property value $associated_rst $parameter
	}

}

proc add_rst {rst_name bus_name} {
	set core [ipx::current_core]

	# test if bus with same pin name exist
	set rst_bus [ipx::get_bus_interfaces -of_objects $core $rst_name]
	# no bus exist with rst_name
	if {$rst_bus == ""} {
		# search for a bus with bus_name
		set rst_bus [ipx::get_bus_interfaces -of_objects $core $bus_name]
		if {$rst_bus == ""} {
			# nothing already exist -> create
			set rst_bus [ipx::add_bus_interface $bus_name $core]

			set_property abstraction_type_vlnv xilinx.com:signal:reset_rtl:1.0 $rst_bus
			set_property bus_type_vlnv xilinx.com:signal:reset:1.0 $rst_bus
			ipx::add_port_map RST $rst_bus
			set_property physical_name $rst_name [ipx::get_port_maps RST \
				-of_objects $rst_bus]
			set dir [get_property DIRECTION [ipx::get_ports $rst_name -of_objects $core]]
			if {$dir == "out"} {
				set mode "master"
			} else {
				set mode "slave"
			}

			set_property INTERFACE_MODE $mode $rst_bus
		}
	} else {
		set_property NAME $bus_name $rst_bus
	}

}

proc set_rst_polarity {rst_name polarity} {
    set bus [ipx::get_bus_interfaces $rst_name -of_objects [ipx::current_core]]
	if {$bus == ""} {
		puts "bus called $rst_name not found"
		puts [ipx::get_bus_interfaces -of_objects [ipx::current_core]]
	}
    ipx::add_bus_parameter POLARITY $bus
    set parameter [ipx::get_bus_parameters -of_objects $bus POLARITY]
    set_property VALUE $polarity $parameter
}

proc add_port_map {bus phys logic} {
	set map [ipx::add_port_map $phys $bus]
	set_property "PHYSICAL_NAME" $phys $map
	set_property "LOGICAL_NAME" $logic $map

}

proc add_generic_bus {if_name mode if_type if_rtl_type sigs} {
	set bus [ipx::add_bus_interface $if_name [ipx::current_core]]
	set_property ABSTRACTION_TYPE_VLNV $if_rtl_type $bus
	set_property BUS_TYPE_VLNV $if_type $bus
	set_property INTERFACE_MODE $mode $bus
	foreach port_map $sigs {
		add_port_map $bus {*}$port_map
	}
}

proc add_complex_bus {if_name mode sigs} {
	set bus [ipx::add_bus_interface $if_name [ipx::current_core]]
	set_property ABSTRACTION_TYPE_VLNV xilinx.com:interface:complex_rtl:1.0 $bus
	set_property BUS_TYPE_VLNV xilinx.com:interface:complex:1.0 $bus
	set_property INTERFACE_MODE $mode $bus
	foreach port_map $sigs {
		add_port_map $bus {*}$port_map
	}
}
proc add_real_bus {if_name mode sigs} {
	set bus [ipx::add_bus_interface $if_name [ipx::current_core]]
	set_property ABSTRACTION_TYPE_VLNV xilinx.com:interface:real_rtl:1.0 $bus
	set_property BUS_TYPE_VLNV xilinx.com:interface:real:1.0 $bus
	set_property INTERFACE_MODE $mode $bus
	foreach port_map $sigs {
		add_port_map $bus {*}$port_map
	}
}

proc connect_axi_candr {ps7 ps7_rst ps7_axi ip bus_if id addr {bus_clk ""} {bus_rst ""} {rst_pol "HIGH"} {reg_name "reg0"}} {
	if {$bus_rst == ""} {
		set bus_rst "${bus_if}_reset"
	}
	if {$bus_clk == "" } {
		set bus_clk "${bus_if}_aclk"
	}

	if {$rst_pol == "HIGH"} {
		set rst_port "peripheral_reset"
	} else {
		set rst_port "peripheral_aresetn"
	}

	puts $bus_rst
	puts $bus_clk

	connect_bd_net [get_bd_pins $ps7_rst/$rst_port] [get_bd_pins $ip/${bus_rst}]
	connect_bd_net [get_bd_pins $ps7/FCLK_CLK0] [get_bd_pins $ip/${bus_clk}]

	if {$id < 10} {
		set axi_mst "M0${id}"
	} else {
		set axi_mst "M${id}"
	}
	append axi_mst "_AXI"

	connect_bd_intf_net \
    	[get_bd_intf_pins $ps7_axi/$axi_mst] [get_bd_intf_pins $ip/$bus_if]
	
	set base_name [join [lrange [split $ip "/"] 1 end] "_"]
	puts "create_bd_addr_seg -verbose -range 0x00010000 -offset $addr [get_bd_addr_spaces $ps7/Data] [get_bd_addr_segs $ip/$bus_if/$reg_name] SEG_${ip}_${bus_if}"
	puts "create_bd_addr_seg -verbose -range 0x00010000 -offset $addr [get_bd_addr_spaces $ps7/Data] [get_bd_addr_segs $ip/$bus_if/$reg_name] SEG_${base_name}_${bus_if}"

	create_bd_addr_seg -verbose -range 0x00010000 -offset $addr \
		[get_bd_addr_spaces $ps7/Data] \
		[get_bd_addr_segs $ip/$bus_if/$reg_name] \
		"SEG_${base_name}_${bus_if}"

}
