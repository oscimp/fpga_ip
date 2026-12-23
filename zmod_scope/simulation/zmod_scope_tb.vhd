--
-- This file is part of oscimpdigital project.
--
-- Copyright (c) 2026 Gwenhael Goavec-Merou <gwenhael.goavec-merou@trabucayre.com>
-- SPDX-License-Identifier: BSD-2-Clause
--
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity zmod_scope_tb is
end entity;

architecture sim of zmod_scope_tb is
	constant ADC_SIZE : natural := 14;

	signal clk      : std_logic := '0';
	signal reset    : std_logic := '1';
	signal adc_clk  : std_logic := '0';
	signal done     : boolean   := false;

	-- AXI, held idle for the whole run.
	signal awaddr   : std_logic_vector(4 downto 0)  := (others => '0');
	signal wdata    : std_logic_vector(31 downto 0) := (others => '0');
	signal wstrb    : std_logic_vector(3 downto 0)  := (others => '1');
	signal araddr   : std_logic_vector(4 downto 0)  := (others => '0');
	signal awready  : std_logic;
	signal wready   : std_logic;
	signal bvalid   : std_logic;
	signal arready  : std_logic;
	signal rvalid   : std_logic;
	signal bresp    : std_logic_vector(1 downto 0);
	signal rresp    : std_logic_vector(1 downto 0);
	signal rdata    : std_logic_vector(31 downto 0);

	signal data_a_clk : std_logic;
	signal data_a_rst : std_logic;
	signal data_a_en  : std_logic;

	signal data_b_clk : std_logic;
	signal data_b_rst : std_logic;
	signal data_b_en  : std_logic;
	signal data_a     : std_logic_vector(ADC_SIZE-1 downto 0);
	signal data_b     : std_logic_vector(ADC_SIZE-1 downto 0);

	signal adc_clkin_p, adc_clkin_n, adc_sync : std_logic;
	signal adc_clk_o, adc_clk_ps_o : std_logic;
	signal adc_cs, adc_sclk : std_logic;
	signal adc_sdio : std_logic;
	signal adc_data : std_logic_vector(ADC_SIZE-1 downto 0) := (others => '0');

	signal com_sc, sc1_ac, sc2_ac, sc1_gain, sc2_gain : std_logic_vector(1 downto 0);

	-- Relays seen driven at least once.
	signal seen_gain1, seen_gain2, seen_ac1, seen_ac2 : boolean := false;

	function driven(v : std_logic_vector) return boolean is
	begin
		for i in v'range loop
			if v(i) /= '0' and v(i) /= '1' then
				return false;
			end if;
		end loop;
		return true;
	end function;
begin

	clk     <= not clk     after 5 ns  when not done else '0';  -- 100 MHz
	adc_clk <= not adc_clk after 2 ns  when not done else '0';

	dut: entity work.zmod_scope
		generic map (
			ADC_SIZE     => ADC_SIZE,
			AXI_CLK_FREQ => 100000000,
			C_INTERNAL_ADC_IN_PLL => false,
			C_INTERNAL_DCO_PLL    => false,
			C_C1_GAIN    => '1',
			C_C2_GAIN    => '0',
			C_C1_AC_DC   => '1',
			C_C2_AC_DC   => '0'
		)
		port map (
			s00_axi_aclk    => clk,
			s00_axi_reset   => reset,
			s00_axi_awaddr  => awaddr,
			s00_axi_awprot  => "000",
			s00_axi_awvalid => '0',
			s00_axi_awready => awready,
			s00_axi_wdata   => wdata,
			s00_axi_wstrb   => wstrb,
			s00_axi_wvalid  => '0',
			s00_axi_wready  => wready,
			s00_axi_bresp   => bresp,
			s00_axi_bvalid  => bvalid,
			s00_axi_bready  => '1',
			s00_axi_araddr  => araddr,
			s00_axi_arprot  => "000",
			s00_axi_arvalid => '0',
			s00_axi_arready => arready,
			s00_axi_rdata   => rdata,
			s00_axi_rresp   => rresp,
			s00_axi_rvalid  => rvalid,
			s00_axi_rready  => '1',
			adc_clk_o       => adc_clk_o,
			adc_clk_ps_o    => adc_clk_ps_o,

			data_a_clk_o    => data_a_clk,
			data_a_rst_o    => data_a_rst,
			data_a_en_o     => data_a_en,
			data_a_o        => data_a,
			data_b_clk_o    => data_b_clk,
			data_b_rst_o    => data_b_rst,
			data_b_en_o     => data_b_en,
			data_b_o        => data_b,

			adc_ref_clk_i   => adc_clk,
			adc_clk_i       => adc_clk,
			adc_clk_ps_i    => adc_clk,
			adc_clkin_p_o   => adc_clkin_p,
			adc_clkin_n_o   => adc_clkin_n,
			adc_clkout_i    => adc_clk,
			adc_data_i      => adc_data,
			adc_sync_o      => adc_sync,
			adc_cs_o        => adc_cs,
			adc_sclk_o      => adc_sclk,
			adc_sdio_io     => adc_sdio,

			com_sc_o        => com_sc,
			sc1_ac_o        => sc1_ac,
			sc2_ac_o        => sc2_ac,
			sc1_gain_o      => sc1_gain,
			sc2_gain_o      => sc2_gain
		);

	-- Every output must hold a real level once out of reset.
	check: process(clk) begin
		if falling_edge(clk) and reset = '0' then
			assert driven(com_sc) and driven(sc1_gain) and driven(sc2_gain)
			   and driven(sc1_ac) and driven(sc2_ac)
				report "a relay drive output is not driven (com=" & to_string(com_sc)
					& " g1=" & to_string(sc1_gain) & " g2=" & to_string(sc2_gain)
					& " ac1=" & to_string(sc1_ac) & " ac2=" & to_string(sc2_ac) & ")"
				severity failure;

			assert data_a_clk = '0' or data_a_clk = '1'
				report "data_a_clk_o is not driven" severity failure;
			assert data_b_clk = '0' or data_b_clk = '1'
				report "data_b_clk_o is not driven" severity failure;
			assert data_a_rst = '0' or data_a_rst = '1'
				report "data_a_rst_o is not driven" severity failure;
			assert data_b_rst = '0' or data_b_rst = '1'
				report "data_b_rst_o is not driven" severity failure;
			assert adc_sync = '1'
				report "adc_sync_o is not asserted" severity failure;

			assert driven(bresp) and driven(rresp) and driven(rdata)
				report "an AXI response output is not driven" severity failure;
			assert (awready = '0' or awready = '1')
			   and (wready  = '0' or wready  = '1')
			   and (bvalid  = '0' or bvalid  = '1')
			   and (arready = '0' or arready = '1')
			   and (rvalid  = '0' or rvalid  = '1')
				report "an AXI handshake output is not driven" severity failure;
			assert (data_a_en = '0' or data_a_en = '1')
			   and (data_b_en = '0' or data_b_en = '1')
				report "a data_*_en_o is not driven" severity failure;
			assert (adc_cs = '0' or adc_cs = '1')
			   and (adc_sclk = '0' or adc_sclk = '1')
				report "an SPI pad is not driven" severity failure;

			if sc1_gain /= "00" then seen_gain1 <= true; end if;
			if sc2_gain /= "00" then seen_gain2 <= true; end if;
			if sc1_ac   /= "00" then seen_ac1   <= true; end if;
			if sc2_ac   /= "00" then seen_ac2   <= true; end if;
		end if;
	end process;

	stim: process begin
		wait for 100 ns;
		reset <= '0';
		-- 4 relays x 4 ms, plus margin.
		wait for 17 ms;
		assert seen_gain1 and seen_gain2 and seen_ac1 and seen_ac2
			report "power up sequence did not drive all four relays" severity failure;
		report "ALL CHECKS PASSED";
		done <= true;
		wait;
	end process;

end architecture sim;
