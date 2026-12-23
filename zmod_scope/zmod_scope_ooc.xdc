set ADC_DCO_period 10.000; # 100MHz ADC DCO input on adc_clkout_i
create_clock -period $ADC_DCO_period -name ADC_DCO \
	-waveform {0.000 5.000} [get_ports adc_clkout_i]

set ADC_REF_period 8.000; # 125MHz ADC reference input on adc_ref_clk_i
create_clock -period $ADC_REF_period -name ADC_REF \
	-waveform {0.000 4.000} [get_ports adc_ref_clk_i]
