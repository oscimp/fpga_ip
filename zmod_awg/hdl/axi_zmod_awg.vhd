library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.numeric_std.all;

Entity axi_zmod_awg is 
    generic(
		ADDR_WIDTH         : natural := 3;
		AXI_SIZE           : natural := 32; -- Data port size read/write data
		SPI_BUS_LEN        : natural := 32;
		-- Default configuration for output relay and output gains.
		C_RELAY_DFLT_STATE : std_logic := '1'; -- 0: disable, 1: enable
		C_FS1_DFLT_STATE   : std_logic := '0'; -- 0: +/- 1V, 1: +/- 5V
		C_FS2_DFLT_STATE   : std_logic := '0'  -- 0: +/- 1V, 1: +/- 5V
    );
    port (
		-- Syscon signals
		reset         : in std_logic;
		clk           : in std_logic;
		-- Wishbone signals
		wbs_add       : in std_logic_vector(ADDR_WIDTH-1 downto 0);
		wbs_write     : in std_logic;
		wbs_writedata : in std_logic_vector(AXI_SIZE-1 downto 0);
		wbs_read      : in std_logic;
		wbs_readdata  : out std_logic_vector(AXI_SIZE-1 downto 0);

		---------------------------------
		-- ZMOD Control (DAC and gain) --
		---------------------------------
		-- DAC Ctrl fields
		reset_o       : out std_logic;
		signed_fmt_o  : out std_logic;
		rl_en_o       : out std_logic;
		-- Gain Ctrl
		fs1_o         : out std_logic;
		fs2_o         : out std_logic;
		---------------------------------
		-- AD9717 SPI interface --
		---------------------------------
		start_o       : out std_logic;
		ready_i       : in  std_logic;
		clk_div_o     : out std_logic_vector(15 downto 0);
		dat_w_o       : out std_logic_vector(SPI_BUS_LEN-1 downto 0);
		dat_r_i       : in  std_logic_vector(SPI_BUS_LEN-1 downto 0)
    );
end entity axi_zmod_awg;

-----------------------------------------------------------------------
Architecture bhv of axi_zmod_awg is
-----------------------------------------------------------------------
	constant REG_DAC_CTRL    : natural := 0;
	constant REG_GAIN_CTRL   : natural := 1;
	constant REG_SPI_CLK_DIV : natural := 2;
	constant REG_SPI_STATUS  : natural := 3;
	constant REG_SPI_DAT_W   : natural := 4;
	constant REG_SPI_DAT_R   : natural := 5;
	signal readdata_s        : std_logic_vector(AXI_SIZE-1 downto 0);
	-- DAC Ctrl fields
	signal reset_s           : std_logic;
	signal signed_fmt_s      : std_logic;
	signal rl_en_s           : std_logic;
	-- Gain Ctrl
	signal fs1_s             : std_logic;
	signal fs2_s             : std_logic;

	-- SPI
	signal clk_div_s         : std_logic_vector(15 downto 0);
	signal dat_w_s           : std_logic_vector(SPI_BUS_LEN-1 downto 0);
begin
	-- output
	reset_o      <= reset_s;
	signed_fmt_o <= signed_fmt_s;
	rl_en_o      <= rl_en_s;
	fs1_o        <= fs1_s;
	fs2_o        <= fs2_s;

	clk_div_o    <= clk_div_s;
	dat_w_o      <= dat_w_s;

	-- manage register
	write_bloc : process(clk, reset)
	begin
		if reset = '1' then 
			reset_s      <= '1';               -- force DAC reset during startup
			signed_fmt_s <= '0';
			rl_en_s      <= C_RELAY_DFLT_STATE; -- Enable by default
			fs1_s        <= C_FS1_DFLT_STATE;   -- 0: +/- 1V, 1: +/- 5V
			fs2_s        <= C_FS2_DFLT_STATE;   -- 0: +/- 1V, 1: +/- 5V
			start_o      <= '0';
			dat_w_s      <= (others => '0');
			clk_div_s    <= x"0004";
		elsif rising_edge(clk) then
			reset_s <= '0'; -- must be asserted for one clock cycle.
			start_o <= '0';
			if (wbs_write = '1' ) then
				case to_integer(unsigned(wbs_add)) is
				when REG_DAC_CTRL =>
					reset_s      <= wbs_writedata(0);
					signed_fmt_s <= wbs_writedata(1);
					rl_en_s      <= wbs_writedata(2);
				when REG_GAIN_CTRL =>
					fs1_s <= wbs_writedata(0);
					fs2_s <= wbs_writedata(1);
				when REG_SPI_CLK_DIV =>
					clk_div_s <= wbs_writedata(clk_div_s'length-1 downto 0);
				when REG_SPI_DAT_W =>
					dat_w_s <= wbs_writedata(dat_w_s'length-1 downto 0);
					start_o <= '1';
				when others =>
				end case;
			  end if;
		 end if;
	end process write_bloc;

	read_bloc : process(clk, reset)
	begin
		if reset = '1' then
			wbs_readdata <= (others => '0');
		elsif rising_edge(clk) then
			if (wbs_read = '1') then
				wbs_readdata <= readdata_s;
			end if;
		end if;
	end process read_bloc;

	r_b: process(wbs_add, rl_en_s, signed_fmt_s, reset_s,
				fs1_s, fs2_s, clk_div_s, ready_i, dat_w_s, dat_r_i) begin
		readdata_s <= (others => '0');
		case to_integer(unsigned(wbs_add)) is
		when REG_DAC_CTRL =>
			readdata_s(2 downto 0) <= rl_en_s & signed_fmt_s & reset_s;
		when REG_GAIN_CTRL =>
			readdata_s(1 downto 0) <= fs2_s & fs1_s;
		when REG_SPI_CLK_DIV =>
			readdata_s(clk_div_s'length - 1 downto 0) <= clk_div_s;
		when REG_SPI_STATUS =>
			readdata_s(0) <= ready_i;
		when REG_SPI_DAT_W  =>
			readdata_s(dat_w_s'length - 1 downto 0) <= dat_w_s;
		when REG_SPI_DAT_R =>
			readdata_s(dat_r_i'length -1 downto 0) <= dat_r_i;
		when others =>
			readdata_s <= (others => '0');
		end case;
	end process r_b;

end architecture bhv;
