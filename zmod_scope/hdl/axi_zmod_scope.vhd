library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.numeric_std.all;

Entity axi_zmod_scope is 
    generic(
		ADDR_WIDTH  : natural   := 3;
		AXI_SIZE    : natural   := 32;   -- Data port size read/write data
		SPI_BUS_LEN : natural   := 32;   -- SPI DATA + CTRL len
		-- Default params
		C_C1_GAIN    : std_logic := '0'; -- 0: low, 1: high
		C_C2_GAIN    : std_logic := '0'; -- 0: low, 1: high
		C_C1_AC_DC   : std_logic := '0'; -- 0: AC, 1: DC
		C_C2_AC_DC   : std_logic := '0'  -- 0: AC, 1: DC
    );
    port (
		-- Syscon signals
		reset         : in  std_logic;
		clk           : in  std_logic;
		-- Wishbone signals
		wbs_add       : in  std_logic_vector(ADDR_WIDTH-1 downto 0);
		wbs_write     : in  std_logic;
		wbs_writedata : in  std_logic_vector(AXI_SIZE-1 downto 0);
		wbs_read      : in  std_logic;
		wbs_readdata  : out std_logic_vector(AXI_SIZE-1 downto 0);

		------------------------------------------------
		-- ZMOD Control (ADC Gain and AC/DC Coupling) --
		------------------------------------------------
		-- ADC Ctrl fields
		unsigned_fmt_o : out std_logic;
		-- update Gain and AC/DC
		update_g_ac_o  : out std_logic;
		ctrl_ready_i   : in  std_logic;
		-- Gain Ctrl
		gain_ch1_o     : out std_logic;
		gain_ch2_o     : out std_logic;
		-- AC/DC Ctrl
		ac_dc_ch1_o    : out std_logic;
		ac_dc_ch2_o    : out std_logic;
		---------------------------------
		-- AD9648 SPI interface --
		---------------------------------
		start_o        : out std_logic;
		ready_i        : in  std_logic;
		clk_div_o      : out std_logic_vector(15 downto 0);
		dat_w_o        : out std_logic_vector(SPI_BUS_LEN-1 downto 0);
		dat_r_i        : in  std_logic_vector(SPI_BUS_LEN-1 downto 0)
    );
end entity axi_zmod_scope;

-----------------------------------------------------------------------
Architecture bhv of axi_zmod_scope is
-----------------------------------------------------------------------
	constant REG_ADC_CTRL    : natural := 0;
	constant REG_GAIN_CTRL   : natural := 1;
	constant REG_AC_CTRL     : natural := 2;
	constant REG_G_AC_CTRL   : natural := 3;
	constant REG_SPI_CLK_DIV : natural := 4;
	constant REG_SPI_STATUS  : natural := 5;
	constant REG_SPI_DAT_W   : natural := 6;
	constant REG_SPI_DAT_R   : natural := 7;
	signal readdata_s        : std_logic_vector(AXI_SIZE-1 downto 0);
	-- ADC Ctrl fields
	signal unsigned_fmt_s    : std_logic;
	-- Gain Ctrl
	signal gain_ch1_s        : std_logic;
	signal gain_ch2_s        : std_logic;
	-- AC/DC Ctrl
	signal ac_dc_ch1_s       : std_logic;
	signal ac_dc_ch2_s       : std_logic;

	-- SPI
	signal clk_div_s         : std_logic_vector(15 downto 0);
	signal dat_w_s           : std_logic_vector(SPI_BUS_LEN-1 downto 0);
begin
	-- output
	unsigned_fmt_o <= unsigned_fmt_s;
	gain_ch1_o     <= gain_ch1_s;
	gain_ch2_o     <= gain_ch2_s;
	ac_dc_ch1_o    <= ac_dc_ch1_s;
	ac_dc_ch2_o    <= ac_dc_ch2_s;

	clk_div_o      <= clk_div_s;
	dat_w_o        <= dat_w_s;

	-- manage register
	write_bloc : process(clk, reset)
	begin
		if reset = '1' then 
			unsigned_fmt_s <= '0';        -- 0: convert, 1: pass raw unsigned ADC data
			-- Gain, AC/DC
			update_g_ac_o  <= '0';        -- update gain and AC/DC
			gain_ch1_s     <= C_C1_GAIN;  -- 0: low, 1: high
			gain_ch2_s     <= C_C2_GAIN;  -- 0: low, 1: high
			ac_dc_ch1_s    <= C_C1_AC_DC; -- 0: AC, 1: DC
			ac_dc_ch2_s    <= C_C2_AC_DC; -- 0: AC, 1: DC
			-- SPI
			start_o        <= '0';
			dat_w_s        <= (others => '0');
			clk_div_s      <= x"0004";
		elsif rising_edge(clk) then
			start_o       <= '0';
			update_g_ac_o <= '0';
			if (wbs_write = '1' ) then
				case to_integer(unsigned(wbs_add)) is
				when REG_ADC_CTRL =>
					unsigned_fmt_s <= wbs_writedata(0);
				when REG_GAIN_CTRL =>
					gain_ch1_s <= wbs_writedata(0);
					gain_ch2_s <= wbs_writedata(1);
				when REG_AC_CTRL =>
					ac_dc_ch1_s <= wbs_writedata(0);
					ac_dc_ch2_s <= wbs_writedata(1);
				-- don't check writedata value only uses this register to
				-- commit gain/coupling new configuration.
				when REG_G_AC_CTRL =>
					update_g_ac_o <= '1';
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
				--wbs_readdata <= readdata_s;
				case to_integer(unsigned(wbs_add)) is
				when REG_ADC_CTRL =>
					wbs_readdata(wbs_readdata'left downto 2) <= (others => '0');
					wbs_readdata(1 downto 0) <= ctrl_ready_i & unsigned_fmt_s;
				when REG_GAIN_CTRL =>
					wbs_readdata(wbs_readdata'left downto 2) <= (others => '0');
					wbs_readdata(1 downto 0) <= gain_ch2_s & gain_ch1_s;
				when REG_AC_CTRL =>
					wbs_readdata(wbs_readdata'left downto 2) <= (others => '0');
					wbs_readdata(1 downto 0) <= ac_dc_ch2_s & ac_dc_ch1_s;
				when REG_SPI_CLK_DIV =>
					wbs_readdata(wbs_readdata'left downto clk_div_s'length) <= (others => '0');
					wbs_readdata(clk_div_s'length - 1 downto 0) <= clk_div_s;
				when REG_SPI_STATUS =>
					wbs_readdata(wbs_readdata'left downto 1) <= (others => '0');
					wbs_readdata(0) <= ready_i;
				when REG_SPI_DAT_W  =>
					wbs_readdata(wbs_readdata'left downto dat_w_s'length) <= (others => '0');
					wbs_readdata(dat_w_s'length -1 downto 0) <= dat_w_s;
				when REG_SPI_DAT_R =>
					wbs_readdata(wbs_readdata'left downto dat_r_i'length) <= (others => '0');
					wbs_readdata(dat_r_i'length -1 downto 0) <= dat_r_i;
				when others =>
					wbs_readdata <= (others => '0');
				end case;
			end if;
		end if;
	end process read_bloc;

end architecture bhv;
