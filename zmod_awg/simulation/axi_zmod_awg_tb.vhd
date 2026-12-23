library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

entity axi_zmod_awg_tb is
end entity;

architecture tb of axi_zmod_awg_tb is
	constant CLK_PERIOD : time := 10 ns;

	signal reset         : std_logic := '1';
	signal clk           : std_logic := '0';
	signal wbs_add       : std_logic_vector(2 downto 0) := (others => '0');
	signal wbs_write     : std_logic := '0';
	signal wbs_writedata : std_logic_vector(31 downto 0) := (others => '0');
	signal wbs_read      : std_logic := '0';
	signal wbs_readdata  : std_logic_vector(31 downto 0);
	signal reset_o       : std_logic;
	signal signed_fmt_o  : std_logic;
	signal rl_en_o       : std_logic;
	signal fs1_o         : std_logic;
	signal fs2_o         : std_logic;
	signal start_o       : std_logic;
	signal ready_i       : std_logic := '0';
	signal clk_div_o     : std_logic_vector(15 downto 0);
	signal dat_w_o       : std_logic_vector(15 downto 0);
	signal dat_r_i       : std_logic_vector(15 downto 0) := x"CAFE";
begin
	clk <= not clk after CLK_PERIOD/2;

	dut : entity work.axi_zmod_awg
		generic map (
			ADDR_WIDTH  => 3,
			AXI_SIZE    => 32,
			SPI_BUS_LEN => 16
		)
		port map (
			reset         => reset,
			clk           => clk,
			wbs_add       => wbs_add,
			wbs_write     => wbs_write,
			wbs_writedata => wbs_writedata,
			wbs_read      => wbs_read,
			wbs_readdata  => wbs_readdata,
			reset_o       => reset_o,
			signed_fmt_o  => signed_fmt_o,
			rl_en_o       => rl_en_o,
			fs1_o         => fs1_o,
			fs2_o         => fs2_o,
			start_o       => start_o,
			ready_i       => ready_i,
			clk_div_o     => clk_div_o,
			dat_w_o       => dat_w_o,
			dat_r_i       => dat_r_i
		);

	stimulus : process
		procedure write_reg(
			constant address : in std_logic_vector(2 downto 0);
			constant value   : in std_logic_vector(31 downto 0)) is
		begin
			wbs_add       <= address;
			wbs_writedata <= value;
			wbs_write     <= '1';
			wait until rising_edge(clk);
			wait for 1 ns;
			wbs_write <= '0';
		end procedure;

		procedure read_reg(
			constant address  : in std_logic_vector(2 downto 0);
			constant expected : in std_logic_vector(31 downto 0)) is
		begin
			wbs_add  <= address;
			wbs_read <= '1';
			wait until rising_edge(clk);
			wait for 1 ns;
			wbs_read <= '0';
			assert wbs_readdata = expected
				report "unexpected register readback" severity failure;
		end procedure;
	begin
		wait for 2*CLK_PERIOD;
		wait until rising_edge(clk);
		reset <= '0';
		wait until rising_edge(clk);
		wait for 1 ns;

		assert clk_div_o = x"0004" and rl_en_o = '1' and start_o = '0'
			report "incorrect reset defaults" severity failure;

		write_reg("000", x"00000002");
		read_reg("000", x"00000002");

		write_reg("001", x"00000001");
		assert fs1_o = '1' and fs2_o = '0'
			report "gain outputs use the wrong bit order" severity failure;
		read_reg("001", x"00000001");

		write_reg("010", x"00001200");
		read_reg("010", x"00001200");

		write_reg("100", x"0000A55A");
		assert start_o = '1'
			report "SPI start did not pulse after a data write" severity failure;
		read_reg("100", x"0000A55A");
		assert start_o = '0'
			report "SPI start pulse lasted more than one cycle" severity failure;

		ready_i <= '1';
		wait for 1 ns;
		read_reg("011", x"00000001");
		read_reg("101", x"0000CAFE");

		finish;
	end process;
end architecture;
