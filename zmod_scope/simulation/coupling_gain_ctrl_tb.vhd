--
-- This file is part of oscimpdigital project.
--
-- Copyright (c) 2026 Gwenhael Goavec-Merou <gwenhael.goavec-merou@trabucayre.com>
-- SPDX-License-Identifier: BSD-2-Clause
--
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity coupling_gain_ctrl_tb is
end entity;

architecture sim of coupling_gain_ctrl_tb is
	-- 100 MHz, 100 ns pulse -> 10 cycles, so the sequence is short to simulate.
	constant SYS_CLK_FREQ      : natural := 100000000;
	constant STATE_DURATION_NS : natural := 100;
	constant DELAY_CYCLES      : natural := 10;

	signal clk   : std_logic := '0';
	signal rst   : std_logic := '1';
	signal done  : boolean   := false;

	signal update    : std_logic := '0';
	signal gain_sc1  : std_logic := '0';
	signal gain_sc2  : std_logic := '0';
	signal ac_dc_sc1 : std_logic := '0';
	signal ac_dc_sc2 : std_logic := '0';
	signal ready     : std_logic;

	signal com_sc   : std_logic_vector(1 downto 0);
	signal sc1_gain : std_logic_vector(1 downto 0);
	signal sc2_gain : std_logic_vector(1 downto 0);
	signal sc1_ac   : std_logic_vector(1 downto 0);
	signal sc2_ac   : std_logic_vector(1 downto 0);

	constant HIZ  : std_logic_vector(1 downto 0) := "00";
	constant LOW  : std_logic_vector(1 downto 0) := "01";
	constant HIGH : std_logic_vector(1 downto 0) := "10";

	-- Pulse observed by the checker: which relay, which direction, how long.
	type relay_t is (NONE, GAIN1, GAIN2, AC1, AC2);
	signal seen_relay : relay_t := NONE;
	signal seen_dir   : std_logic_vector(1 downto 0) := HIZ;
	signal seen_len   : natural := 0;

	-- Pulses recorded, in order.
	type log_relay_t is array (0 to 23) of relay_t;
	type log_dir_t   is array (0 to 23) of std_logic_vector(1 downto 0);
	type log_len_t   is array (0 to 23) of natural;
	signal log_relay : log_relay_t := (others => NONE);
	signal log_dir   : log_dir_t   := (others => HIZ);
	signal log_len   : log_len_t   := (others => 0);
	signal log_nb    : natural     := 0;
begin

	clk <= not clk after 5 ns when not done else '0';

	dut: entity work.coupling_gain_ctrl
		generic map (
			SYS_CLK_FREQ      => SYS_CLK_FREQ,
			STATE_DURATION_NS => STATE_DURATION_NS
		)
		port map (
			clk_i => clk, rst_i => rst,
			update_i    => update,
			gain_sc1_i  => gain_sc1,  gain_sc2_i  => gain_sc2,
			ac_dc_sc1_i => ac_dc_sc1, ac_dc_sc2_i => ac_dc_sc2,
			ready_o     => ready,
			com_sc_o    => com_sc,
			sc1_gain_o  => sc1_gain,  sc2_gain_o  => sc2_gain,
			sc1_ac_o    => sc1_ac,    sc2_ac_o    => sc2_ac
		);

	check_inv: process(clk)
		variable nb_driven : natural;
		variable drv       : std_logic_vector(1 downto 0);
		variable which     : relay_t;
	begin
		if falling_edge(clk) and rst = '0' then
			assert com_sc /= "11" and sc1_gain /= "11" and sc2_gain /= "11"
				and sc1_ac /= "11" and sc2_ac /= "11"
				report "both coil sides driven at once" severity failure;

			nb_driven := 0;
			drv       := HIZ;
			which     := NONE;
			if sc1_gain /= HIZ then nb_driven := nb_driven + 1; drv := sc1_gain; which := GAIN1; end if;
			if sc2_gain /= HIZ then nb_driven := nb_driven + 1; drv := sc2_gain; which := GAIN2; end if;
			if sc1_ac   /= HIZ then nb_driven := nb_driven + 1; drv := sc1_ac;   which := AC1;   end if;
			if sc2_ac   /= HIZ then nb_driven := nb_driven + 1; drv := sc2_ac;   which := AC2;   end if;

			assert nb_driven <= 1
				report "several relays driven at the same time" severity failure;

			if nb_driven = 1 then
				-- ConfigRelays.vhd: relay H <-> COM L, relay L <-> COM H.
				if drv = HIGH then
					assert com_sc = LOW report "COM not driven L against relay H" severity failure;
				else
					assert com_sc = HIGH report "COM not driven H against relay L" severity failure;
				end if;
				assert ready = '0' report "ready asserted while a relay is driven" severity failure;
			else
				assert com_sc = HIZ report "COM driven with no relay driven" severity failure;
			end if;

			-- Record the pulse (relay + direction + length).
			if which /= NONE then
				if which = seen_relay and drv = seen_dir then
					seen_len <= seen_len + 1;
				else
					seen_relay <= which;
					seen_dir   <= drv;
					seen_len   <= 1;
				end if;
			elsif seen_relay /= NONE then
				log_relay(log_nb) <= seen_relay;
				log_dir(log_nb)   <= seen_dir;
				log_len(log_nb)   <= seen_len;
				log_nb            <= log_nb + 1;
				seen_relay        <= NONE;
				seen_len          <= 0;
			end if;
		end if;
	end process;

	stim: process
		procedure expect(idx : natural; r : relay_t; d : std_logic_vector(1 downto 0)) is
		begin
			assert log_relay(idx) = r
				report "pulse " & natural'image(idx) & ": wrong relay" severity failure;
			assert log_dir(idx) = d
				report "pulse " & natural'image(idx) & ": wrong direction" severity failure;
			assert log_len(idx) = DELAY_CYCLES
				report "pulse " & natural'image(idx) & ": length is "
					& natural'image(log_len(idx)) & ", expected "
					& natural'image(DELAY_CYCLES) severity failure;
		end procedure;
	begin
		-- Power-up request: SC1 high gain / DC, SC2 low gain / AC.
		gain_sc1  <= '1'; ac_dc_sc1 <= '1';
		gain_sc2  <= '0'; ac_dc_sc2 <= '0';
		wait for 100 ns;
		rst <= '0';

		wait until ready = '1' for 10 us;
		assert ready = '1' report "init sequence never completed" severity failure;
		wait until falling_edge(clk);

		assert log_nb = 4
			report "expected 4 pulses, got " & natural'image(log_nb) severity failure;
		expect(0, GAIN1, HIGH);  -- high gain -> relay set
		expect(1, GAIN2, LOW);   -- low gain  -> relay reset
		expect(2, AC1,   HIGH);  -- DC        -> relay set
		expect(3, AC2,   LOW);   -- AC        -> relay reset
		report "init sequence ok (order, polarity, 4 pulses of "
			& natural'image(DELAY_CYCLES) & " cycles)";

		-- Nothing must move while the request is unchanged.
		wait for 1 us;
		assert log_nb = 4 report "relays driven while idle" severity failure;
		assert ready = '1' report "ready dropped while idle" severity failure;

		-- A new request reaches the relays on update, and on update only.
		ac_dc_sc2 <= '1';
		wait for 1 us;
		assert ready = '1' and log_nb = 4
			report "sequence restarted without update" severity failure;
		update <= '1';
		wait until falling_edge(clk);
		update <= '0';
		-- ready drops on the very edge that leaves IDLE: test it, do not wait
		-- for an edge that has already happened.
		assert ready = '0' report "update did not restart the sequence" severity failure;
		wait until ready = '1' for 10 us;
		assert ready = '1' report "second sequence never completed" severity failure;
		wait until falling_edge(clk);
		assert log_nb = 8
			report "expected 8 pulses, got " & natural'image(log_nb) severity failure;
		expect(4, GAIN1, HIGH);
		expect(5, GAIN2, LOW);
		expect(6, AC1,   HIGH);
		expect(7, AC2,   HIGH);  -- now DC
		report "re-run on update ok, and not before";

		-- A third request made while ready applies one sequence and no more.
		gain_sc1 <= '0';
		update <= '1';
		wait until falling_edge(clk);
		update <= '0';
		wait until ready = '1' for 10 us;
		assert ready = '1' report "third sequence never completed" severity failure;
		wait until falling_edge(clk);
		assert log_nb = 12
			report "expected 12 pulses, got "
				& natural'image(log_nb) severity failure;
		expect(8, GAIN1, LOW);
		report "one update produced one complete sequence";

		report "ALL CHECKS PASSED";
		done <= true;
		wait;
	end process;

end architecture sim;
