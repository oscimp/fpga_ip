--
-- This file is part of oscimpdigital project.
--
-- Copyright (c) 2026 Gwenhael Goavec-Merou <gwenhael.goavec-merou@trabucayre.com>
-- SPDX-License-Identifier: BSD-2-Clause
--
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
library UNISIM;
use UNISIM.VCOMPONENTS.ALL;

entity ad9717 is
	generic (
		DAC_SIZE : natural := 14
	);
	port (
		-- CandR.
		-- ------
		clk_dac_ps   : in  std_logic;  -- DCLKIO/CLKIN forwarding clock domain.
		clk_dac      : in  std_logic;  -- Data domain.
		rst_dac      : in  std_logic;

		-- Sink I (in-phase).
		-- ------------------
		sink_i_valid : in  std_logic;
		sink_i_data  : in  std_logic_vector(DAC_SIZE-1 downto 0);

		-- Sink Q (quadrature).
		-- --------------------
		sink_q_valid : in  std_logic;
		sink_q_data  : in  std_logic_vector(DAC_SIZE-1 downto 0);

		-- Dynamically selects between unsigned binary ('0') or two's complement ('1').
		signed_fmt   : in  std_logic;

		-- AD9717 pads.
		-- ------------
		clkio        : out std_logic;
		clkin        : out std_logic;
		data         : out std_logic_vector(DAC_SIZE-1 downto 0)
	);
end entity ad9717;

architecture rtl of ad9717 is

	-- Signals.
	-- --------
	signal data_i_s        : std_logic_vector(DAC_SIZE-1 downto 0);
	signal data_q_s        : std_logic_vector(DAC_SIZE-1 downto 0);
	signal data_i_n        : std_logic_vector(DAC_SIZE-1 downto 0);
	signal data_q_n        : std_logic_vector(DAC_SIZE-1 downto 0);
	signal signed_fmt_m1_s : std_logic := '0';
	signal signed_fmt_s    : std_logic := '0';
	signal clkio_obuf      : std_logic;
	signal clkin_obuf      : std_logic;
	signal data_obuf       : std_logic_vector(DAC_SIZE-1 downto 0);

	attribute ASYNC_REG : string;
	attribute ASYNC_REG of signed_fmt_m1_s : signal is "TRUE";
	attribute ASYNC_REG of signed_fmt_s    : signal is "TRUE";

begin
	process(clk_dac) begin
		if rising_edge(clk_dac) then
			signed_fmt_m1_s <= signed_fmt;
			signed_fmt_s    <= signed_fmt_m1_s;

			if sink_i_valid = '1' then
				data_i_s <= sink_i_data;
			end if;

			if sink_q_valid = '1' then
				data_q_s <= sink_q_data;
			end if;

			data_i_n <= data_i_s;
			data_q_n <= data_q_s;

			if signed_fmt_s = '0' then
				data_i_n(DAC_SIZE - 1) <= not data_i_s(DAC_SIZE-1);
				data_q_n(DAC_SIZE - 1) <= not data_q_s(DAC_SIZE-1);
			end if;

			if rst_dac = '1' then
				data_i_s <= (others => '0');
				data_q_s <= (others => '0');
				data_i_n <= (others => '0');
				data_q_n <= (others => '0');
			end if;
		end if;
	end process;

	-- DCLKIO.
	-- -------
	oddr_clkio : ODDR
		generic map (
			DDR_CLK_EDGE => "SAME_EDGE",
			INIT         => '0',
			SRTYPE       => "ASYNC"
		)
		port map (
			Q  => clkio_obuf,
			C  => clk_dac_ps,
			CE => '1',
			D1 => '1',
			D2 => '0',
			R  => rst_dac,
			S  => '0'
		);

	obuf_clkio : OBUF
		port map (
			I => clkio_obuf,
			O => clkio
		);

	-- CLKIN.
	-- ------
	oddr_clkin : ODDR
		generic map (
			DDR_CLK_EDGE => "SAME_EDGE",
			INIT         => '0',
			SRTYPE       => "ASYNC"
		)
		port map (
			Q  => clkin_obuf,
			C  => clk_dac_ps,
			CE => '1',
			D1 => '1',
			D2 => '0',
			R  => rst_dac,
			S  => '0'
		);

	obuf_clkin : OBUF
		port map (
			I => clkin_obuf,
			O => clkin
		);

	-- Data pins.
	-- ----------
	gen_data : for i in 0 to DAC_SIZE-1 generate
		oddr_data : ODDR
			generic map (
				DDR_CLK_EDGE => "SAME_EDGE",
				INIT         => '0',
				SRTYPE       => "ASYNC"
			)
			port map (
				Q  => data_obuf(i),
				C  => clk_dac,
				CE => '1',
				D1 => data_i_n(i),
				D2 => data_q_n(i),
				R  => rst_dac,
				S  => '0'
			);

		obuf_data : OBUF
			port map (
				I => data_obuf(i),
				O => data(i)
			);
	end generate gen_data;

end architecture rtl;
