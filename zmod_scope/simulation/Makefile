TOPLEVEL_LANG ?= vhdl
SIM ?= ghdl

PWD := $(shell pwd)

COMPILE_ARGS += --std=08

VHDL_SOURCES = $(PWD)/../hdl/coupling_gain_ctrl.vhd

TOPLEVEL = coupling_gain_ctrl
MODULE = top_coupling_gain_ctrl_tb

SIM_BUILD = build
SIM_ARGS += -gSTATE_DURATION_NS=100
SIM_ARGS += --vcd=$(SIM_BUILD)/waveform.vcd

include $(shell cocotb-config --makefiles)/Makefile.sim

view:
	gtkwave $(SIM_BUILD)/waveform.vcd
