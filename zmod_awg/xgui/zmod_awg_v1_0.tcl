# Definitional proc to organize widgets for parameters.
proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"
  #Adding Page
  set Page_0 [ipgui::add_page $IPINST -name "Page 0"]
  ipgui::add_param $IPINST -name "C_FS1_DFLT_STATE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "C_FS2_DFLT_STATE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "C_RELAY_DFLT_STATE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "C_S00_AXI_ADDR_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "C_S00_AXI_DATA_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "DAC_SIZE" -parent ${Page_0}


}

proc update_PARAM_VALUE.C_FS1_DFLT_STATE { PARAM_VALUE.C_FS1_DFLT_STATE } {
	# Procedure called to update C_FS1_DFLT_STATE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_FS1_DFLT_STATE { PARAM_VALUE.C_FS1_DFLT_STATE } {
	# Procedure called to validate C_FS1_DFLT_STATE
	return true
}

proc update_PARAM_VALUE.C_FS2_DFLT_STATE { PARAM_VALUE.C_FS2_DFLT_STATE } {
	# Procedure called to update C_FS2_DFLT_STATE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_FS2_DFLT_STATE { PARAM_VALUE.C_FS2_DFLT_STATE } {
	# Procedure called to validate C_FS2_DFLT_STATE
	return true
}

proc update_PARAM_VALUE.C_RELAY_DFLT_STATE { PARAM_VALUE.C_RELAY_DFLT_STATE } {
	# Procedure called to update C_RELAY_DFLT_STATE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_RELAY_DFLT_STATE { PARAM_VALUE.C_RELAY_DFLT_STATE } {
	# Procedure called to validate C_RELAY_DFLT_STATE
	return true
}

proc update_PARAM_VALUE.C_S00_AXI_ADDR_WIDTH { PARAM_VALUE.C_S00_AXI_ADDR_WIDTH } {
	# Procedure called to update C_S00_AXI_ADDR_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_S00_AXI_ADDR_WIDTH { PARAM_VALUE.C_S00_AXI_ADDR_WIDTH } {
	# Procedure called to validate C_S00_AXI_ADDR_WIDTH
	return true
}

proc update_PARAM_VALUE.C_S00_AXI_DATA_WIDTH { PARAM_VALUE.C_S00_AXI_DATA_WIDTH } {
	# Procedure called to update C_S00_AXI_DATA_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_S00_AXI_DATA_WIDTH { PARAM_VALUE.C_S00_AXI_DATA_WIDTH } {
	# Procedure called to validate C_S00_AXI_DATA_WIDTH
	return true
}

proc update_PARAM_VALUE.DAC_SIZE { PARAM_VALUE.DAC_SIZE } {
	# Procedure called to update DAC_SIZE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.DAC_SIZE { PARAM_VALUE.DAC_SIZE } {
	# Procedure called to validate DAC_SIZE
	return true
}


proc update_MODELPARAM_VALUE.DAC_SIZE { MODELPARAM_VALUE.DAC_SIZE PARAM_VALUE.DAC_SIZE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.DAC_SIZE}] ${MODELPARAM_VALUE.DAC_SIZE}
}

proc update_MODELPARAM_VALUE.C_S00_AXI_DATA_WIDTH { MODELPARAM_VALUE.C_S00_AXI_DATA_WIDTH PARAM_VALUE.C_S00_AXI_DATA_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_S00_AXI_DATA_WIDTH}] ${MODELPARAM_VALUE.C_S00_AXI_DATA_WIDTH}
}

proc update_MODELPARAM_VALUE.C_S00_AXI_ADDR_WIDTH { MODELPARAM_VALUE.C_S00_AXI_ADDR_WIDTH PARAM_VALUE.C_S00_AXI_ADDR_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_S00_AXI_ADDR_WIDTH}] ${MODELPARAM_VALUE.C_S00_AXI_ADDR_WIDTH}
}

proc update_MODELPARAM_VALUE.C_RELAY_DFLT_STATE { MODELPARAM_VALUE.C_RELAY_DFLT_STATE PARAM_VALUE.C_RELAY_DFLT_STATE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_RELAY_DFLT_STATE}] ${MODELPARAM_VALUE.C_RELAY_DFLT_STATE}
}

proc update_MODELPARAM_VALUE.C_FS1_DFLT_STATE { MODELPARAM_VALUE.C_FS1_DFLT_STATE PARAM_VALUE.C_FS1_DFLT_STATE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_FS1_DFLT_STATE}] ${MODELPARAM_VALUE.C_FS1_DFLT_STATE}
}

proc update_MODELPARAM_VALUE.C_FS2_DFLT_STATE { MODELPARAM_VALUE.C_FS2_DFLT_STATE PARAM_VALUE.C_FS2_DFLT_STATE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_FS2_DFLT_STATE}] ${MODELPARAM_VALUE.C_FS2_DFLT_STATE}
}

