--
-- This file is part of oscimpdigital project.
--
-- Copyright (c) 2026 Gwenhael Goavec-Merou <gwenhael.goavec-merou@trabucayre.com>
-- SPDX-License-Identifier: BSD-2-Clause
--
-- Drives the four HFD4/4.5L latching relays of the ZMOD Scope: gain (low /
-- high) and coupling (AC / DC) for both channels.
--
-- The relays share a common coil terminal (COM). Setting or resetting one is
-- done by driving its own line and COM in opposite directions for the pulse
-- width the datasheet requires (4 ms), then releasing both: a latching relay
-- keeps its position and must NOT be driven continuously. Only one relay is
-- driven at a time.
--
-- Each drive port carries the two coil sides of one relay:
--     bit 1 -> H side, bit 0 -> L side
-- so "00" = released, "01" = L driven, "10" = H driven.
--
-- Polarities and the pulse sequencing follow Digilent's reference
-- implementation, hdl/ConfigRelays.vhd (ProcRelayReg):
--     relay set   (high gain / DC) -> relay H, COM L
--     relay reset (low gain  / AC) -> relay L, COM H
--
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity coupling_gain_ctrl is
	generic (
		-- Frequency of clk_i, in Hz.
		SYS_CLK_FREQ      : natural := 100000000;
		-- Relay drive pulse width, in ns. 4 ms is the HFD4/4.5L set/reset time.
		STATE_DURATION_NS : natural := 4000000
	);
	port (
		clk_i       : in  std_logic;
		rst_i       : in  std_logic;  -- Synchronous, active high.

		-- Control.
		update_i    : in  std_logic;  -- commit modifications.
		gain_sc1_i  : in  std_logic;  -- '0': low gain,    '1': high gain.
		gain_sc2_i  : in  std_logic;
		ac_dc_sc1_i : in  std_logic;  -- '0': AC coupling, '1': DC coupling.
		ac_dc_sc2_i : in  std_logic;
		ready_o     : out std_logic;

		-- ZMOD relay drive pads.
		-- ----------------------
		com_sc_o    : out std_logic_vector(1 downto 0);
		sc1_gain_o  : out std_logic_vector(1 downto 0);
		sc2_gain_o  : out std_logic_vector(1 downto 0);
		sc1_ac_o    : out std_logic_vector(1 downto 0);
		sc2_ac_o    : out std_logic_vector(1 downto 0)
	);
end entity coupling_gain_ctrl;
architecture bhv of coupling_gain_ctrl is
	constant SIG_HIZ : std_logic_vector(1 downto 0) := "00";

	-- Pulse width, in clk_i cycles.
	-- ---------------------------
	constant DELAY_CYCLES : natural :=
		natural(real(STATE_DURATION_NS) * real(SYS_CLK_FREQ) / 1.0e9);

	-- Bits needed to hold a value. TIMER_WIDTH adds a dedicated borrow bit.
	function nbits(v : natural) return natural is
		variable val : natural := v;
		variable res : natural := 1;
	begin
		while val > 1 loop
			val := val / 2;
			res := res + 1;
		end loop;
		return res;
	end function nbits;

	-- One more bit to uses counter overflow to uses
	-- MSB as done
	constant TIMER_WIDTH : natural := nbits(DELAY_CYCLES - 1) + 1;
	constant TIMER_LOAD  : unsigned(TIMER_WIDTH-1 downto 0) :=
		to_unsigned(DELAY_CYCLES - 1, TIMER_WIDTH);

	-- State machine.
	type state_t is (INIT, CFG_GAIN_SC1, CFG_GAIN_SC1_RST,
		CFG_GAIN_SC2, CFG_GAIN_SC2_RST,
		CFG_COUPLING_SC1, CFG_COUPLING_SC1_RST,
		CFG_COUPLING_SC2, CFG_COUPLING_SC2_RST, IDLE
	);
	signal state : state_t := INIT;

	signal timer_s        : unsigned(TIMER_WIDTH-1 downto 0) := (others => '0');
	signal timer_done_s   : std_logic;
	signal relay_config_s : std_logic_vector(1 downto 0) := SIG_HIZ;
	signal ready_s        : std_logic;

begin
	ready_o      <= ready_s;
	timer_done_s <= timer_s(timer_s'high);

	process(clk_i) begin
		if rising_edge(clk_i) then
			timer_s      <= timer_s - 1;
			if (timer_done_s or ready_s or rst_i) = '1' then
				timer_s <= TIMER_LOAD;
			end if;
		end if;
	end process;

	process(clk_i) begin
		if rising_edge(clk_i) then
			-- Default disabled.
			-- last assignment wins it's enough
			com_sc_o   <= SIG_HIZ;
			sc1_gain_o <= SIG_HIZ;
			sc2_gain_o <= SIG_HIZ;
			sc1_ac_o   <= SIG_HIZ;
			sc2_ac_o   <= SIG_HIZ;

			if rst_i = '1' then
				state          <= INIT;
				relay_config_s <= SIG_HIZ;
				ready_s        <= '0';
			else
				case state is
					-- Latch the first relay request and start the sequence.
					when INIT =>
						relay_config_s <= gain_sc1_i & (not gain_sc1_i);
						state          <= CFG_GAIN_SC1;

					-- Gain, channel 1.
					when CFG_GAIN_SC1 =>
						com_sc_o   <= not relay_config_s;
						sc1_gain_o <= relay_config_s;
						if timer_done_s = '1' then
							state <= CFG_GAIN_SC1_RST;
						end if;

					when CFG_GAIN_SC1_RST =>
						relay_config_s <= gain_sc2_i & (not gain_sc2_i);
						state          <= CFG_GAIN_SC2;

					-- Gain, channel 2.
					when CFG_GAIN_SC2 =>
						com_sc_o   <= not relay_config_s;
						sc2_gain_o <= relay_config_s;
						if timer_done_s = '1' then
							state <= CFG_GAIN_SC2_RST;
						end if;

					when CFG_GAIN_SC2_RST =>
						relay_config_s <= ac_dc_sc1_i & (not ac_dc_sc1_i);
						state          <= CFG_COUPLING_SC1;

					-- Coupling, channel 1.
					when CFG_COUPLING_SC1 =>
						com_sc_o <= not relay_config_s;
						sc1_ac_o <= relay_config_s;
						if timer_done_s = '1' then
							state <= CFG_COUPLING_SC1_RST;
						end if;

					when CFG_COUPLING_SC1_RST =>
						relay_config_s <= ac_dc_sc2_i & (not ac_dc_sc2_i);
						state          <= CFG_COUPLING_SC2;

					-- Coupling, channel 2.
					when CFG_COUPLING_SC2 =>
						com_sc_o <= not relay_config_s;
						sc2_ac_o <= relay_config_s;
						if timer_done_s = '1' then
							state <= CFG_COUPLING_SC2_RST;
						end if;

					when CFG_COUPLING_SC2_RST =>
						state <= IDLE;

					-- Every relay holds the latched position: wait for the
					-- next request.
					when IDLE =>
						ready_s <= '1';
						if update_i = '1' then
							ready_s <= '0';
							state   <= INIT;
						end if;

					when others =>
						state <= INIT;
				end case;
			end if;
		end if;
	end process;
end architecture bhv;
