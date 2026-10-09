# Definitional proc to organize widgets for parameters.
proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"
  #Adding Page
  set Page_0 [ipgui::add_page $IPINST -name "Page 0"]
  ipgui::add_param $IPINST -name "C_CTRL_LEN" -parent ${Page_0}
  ipgui::add_param $IPINST -name "C_DATA_LEN" -parent ${Page_0}
  ipgui::add_param $IPINST -name "C_VENDOR" -parent ${Page_0}


}

proc update_PARAM_VALUE.C_CTRL_LEN { PARAM_VALUE.C_CTRL_LEN } {
	# Procedure called to update C_CTRL_LEN when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_CTRL_LEN { PARAM_VALUE.C_CTRL_LEN } {
	# Procedure called to validate C_CTRL_LEN
	return true
}

proc update_PARAM_VALUE.C_DATA_LEN { PARAM_VALUE.C_DATA_LEN } {
	# Procedure called to update C_DATA_LEN when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_DATA_LEN { PARAM_VALUE.C_DATA_LEN } {
	# Procedure called to validate C_DATA_LEN
	return true
}

proc update_PARAM_VALUE.C_VENDOR { PARAM_VALUE.C_VENDOR } {
	# Procedure called to update C_VENDOR when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_VENDOR { PARAM_VALUE.C_VENDOR } {
	# Procedure called to validate C_VENDOR
	return true
}


proc update_MODELPARAM_VALUE.C_CTRL_LEN { MODELPARAM_VALUE.C_CTRL_LEN PARAM_VALUE.C_CTRL_LEN } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_CTRL_LEN}] ${MODELPARAM_VALUE.C_CTRL_LEN}
}

proc update_MODELPARAM_VALUE.C_DATA_LEN { MODELPARAM_VALUE.C_DATA_LEN PARAM_VALUE.C_DATA_LEN } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_DATA_LEN}] ${MODELPARAM_VALUE.C_DATA_LEN}
}

proc update_MODELPARAM_VALUE.C_VENDOR { MODELPARAM_VALUE.C_VENDOR PARAM_VALUE.C_VENDOR } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_VENDOR}] ${MODELPARAM_VALUE.C_VENDOR}
}

