--
-- This file is part of oscimpdigital project.
--
-- Copyright (c) 2025-2026 Gwenhael Goavec-Merou <gwenhael.goavec-merou@trabucayre.com>
-- SPDX-License-Identifier: BSD-2-Clause
--
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
library UNISIM;
use UNISIM.VCOMPONENTS.ALL;

entity ad9648 is
	generic (
		ADC_SIZE : natural := 14
	);
	port (
		-- Clocks.
		-- -------
		clk_adc_ps_i     : in  std_logic;  -- Phase shifted copy: samples the pads.
		clk_adc_i        : in  std_logic;  -- Data domain.
		clk_adc_clkin_i  : in  std_logic;  -- CLKIN forwarding clock domain.

		-- Dynamically selects between unsigned binary ('0') or two's
		-- complement ('1'). The AD9648 outputs straight binary: inverting the
		-- MSB maps it to -2^(n-1) .. 2^(n-1)-1.
		unsigned_fmt_i   : in  std_logic;

		-- Source A (first DDR phase).
		-- ---------------------------
		source_a_valid_o : out std_logic;
		source_a_data_o  : out std_logic_vector(ADC_SIZE-1 downto 0);

		-- Source B (second DDR phase).
		-- ----------------------------
		source_b_valid_o : out std_logic;
		source_b_data_o  : out std_logic_vector(ADC_SIZE-1 downto 0);

		-- AD9648 pads.
		-- ------------
		data_i           : in  std_logic_vector(ADC_SIZE-1 downto 0);
		sync_o           : out std_logic;
		clkin_p_o        : out std_logic;
		clkin_n_o        : out std_logic
	);
end entity ad9648;

architecture bhv of ad9648 is

	-- Signals.
	-- --------
	signal adc_data_a_s        : std_logic_vector(ADC_SIZE-1 downto 0);
	signal adc_data_b_s        : std_logic_vector(ADC_SIZE-1 downto 0);
	signal adc_data_ibuf       : std_logic_vector(ADC_SIZE-1 downto 0);
	signal clkio_obuf          : std_logic;
	signal unsigned_fmt_meta_s : std_logic := '0';
	signal unsigned_fmt_adc_s  : std_logic := '0';

	attribute ASYNC_REG : string;
	attribute ASYNC_REG of unsigned_fmt_meta_s : signal is "TRUE";
	attribute ASYNC_REG of unsigned_fmt_adc_s  : signal is "TRUE";

begin

	-- Control.
	-- --------
	source_a_valid_o <= '1';
	source_b_valid_o <= '1';

	-- ADC phy.
	-- TODO: required to be changed when clkin and clkout have not the
	-- same frequency
	sync_o <= '1';

	process(clk_adc_i) begin
		if rising_edge(clk_adc_i) then
			unsigned_fmt_meta_s <= unsigned_fmt_i;
			unsigned_fmt_adc_s  <= unsigned_fmt_meta_s;
			-- Always latch the full slv
			source_a_data_o     <= adc_data_a_s;
			source_b_data_o     <= adc_data_b_s;

			-- when offset binary to two-complement: MSB must be inverted.
			if unsigned_fmt_adc_s = '0' then
				source_a_data_o(ADC_SIZE - 1) <= not adc_data_a_s(ADC_SIZE - 1);
				source_b_data_o(ADC_SIZE - 1) <= not adc_data_b_s(ADC_SIZE - 1);
			end if;
		end if;
	end process;

	-- Data pins.
	-- ----------
	gen_data : for i in 0 to ADC_SIZE-1 generate
		ibuf_data : IBUF
			port map (
				I => data_i(i),
				O => adc_data_ibuf(i)
			);

		iddr_data : IDDR
			generic map (
				DDR_CLK_EDGE => "SAME_EDGE_PIPELINED",
				INIT_Q1      => '0',
				INIT_Q2      => '0',
				SRTYPE       => "SYNC"
			)
			port map (
				C  => clk_adc_ps_i,
				CE => '1',
				S  => '0',
				R  => '0',
				D  => adc_data_ibuf(i),

				Q1 => adc_data_a_s(i),
				Q2 => adc_data_b_s(i)
			);
	end generate gen_data;

	-- CLKIN.
	-- ------
	oddr_clkin : ODDR
		generic map (
			DDR_CLK_EDGE => "OPPOSITE_EDGE",
			INIT         => '0',
			SRTYPE       => "ASYNC"
		)
		port map (
			Q  => clkio_obuf,
			C  => clk_adc_clkin_i,
			CE => '1',
			D1 => '1',
			D2 => '0',
			R  => '0',
			S  => '0'
		);

	obufds_clkin : OBUFDS
		generic map (
			IOSTANDARD => "DEFAULT",
			SLEW       => "SLOW"
		)
		port map (
			I  => clkio_obuf,
			O  => clkin_p_o,
			OB => clkin_n_o
		);

end architecture bhv;
