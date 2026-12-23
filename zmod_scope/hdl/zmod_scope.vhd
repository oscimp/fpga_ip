library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.numeric_std.ALL;
library UNISIM;
use UNISIM.VComponents.all;

library oscimp;
use oscimp.oscimpDigital.all;

entity zmod_scope is
	generic (
		ADC_SIZE             : natural   := 14;
		AXI_CLK_FREQ         : natural   := 100000000;
		-- Clock PLLs
		C_INTERNAL_ADC_IN_PLL : boolean  := true; -- use or not pll to clock the ADC
		C_INTERNAL_DCO_PLL    : boolean  := true; -- use internal pll feeded by ADC DCO clk
		-- ZMOD Controls default values
		C_C1_GAIN            : std_logic := '0'; -- 0: low, 1: high
		C_C2_GAIN            : std_logic := '0'; -- 0: low, 1: high
		C_C1_AC_DC           : std_logic := '0'; -- 0: AC, 1: DC
		C_C2_AC_DC           : std_logic := '0'; -- 0: AC, 1: DC

		-- Parameters of Axi Slave Bus Interface S00_AXI
		C_S00_AXI_DATA_WIDTH : integer   := 32;
		-- 5 = 2 (log2(C_S00_AXI_DATA_WIDTH / 8) + INTERNAL_ADDR_WIDTH)
		C_S00_AXI_ADDR_WIDTH : integer   := 5
	);
	port (
		-- AXI CandR
		s00_axi_aclk    : in  std_logic;
		s00_axi_reset   : in  std_logic;
		-- AXI signals
		s00_axi_awaddr  : in  std_logic_vector(C_S00_AXI_ADDR_WIDTH-1 downto 0);
		s00_axi_awprot  : in  std_logic_vector(2 downto 0);
		s00_axi_awvalid : in  std_logic;
		s00_axi_awready : out std_logic;
		s00_axi_wdata   : in  std_logic_vector(C_S00_AXI_DATA_WIDTH-1 downto 0);
		s00_axi_wstrb   : in  std_logic_vector((C_S00_AXI_DATA_WIDTH/8)-1 downto 0);
		s00_axi_wvalid  : in  std_logic;
		s00_axi_wready  : out std_logic;
		s00_axi_bresp   : out std_logic_vector(1 downto 0);
		s00_axi_bvalid  : out std_logic;
		s00_axi_bready  : in  std_logic;
		s00_axi_araddr  : in  std_logic_vector(C_S00_AXI_ADDR_WIDTH-1 downto 0);
		s00_axi_arprot  : in  std_logic_vector(2 downto 0);
		s00_axi_arvalid : in  std_logic;
		s00_axi_arready : out std_logic;
		s00_axi_rdata   : out std_logic_vector(C_S00_AXI_DATA_WIDTH-1 downto 0);
		s00_axi_rresp   : out std_logic_vector(1 downto 0);
		s00_axi_rvalid  : out std_logic;
		s00_axi_rready  : in  std_logic;

		-- CandR for others modules
		adc_clk_o       : out std_logic; -- copy of adc_clk_i or 0 phase shift DCO PLL output
		adc_clk_ps_o    : out std_logic; -- copy of adc_clk_ps_i or 90 phase shift DCO PLL output
		adc_rst_o       : out std_logic; -- copy of adc_rst_i or internal rst (adc_clk_o clk domain)

		-- ADC in (chan A)
		data_a_clk_o    : out std_logic;
		data_a_rst_o    : out std_logic;
		data_a_en_o     : out std_logic;
		data_a_o        : out std_logic_vector(ADC_SIZE-1 downto 0);

		-- ADC in (chan B)
		data_b_clk_o    : out std_logic;
		data_b_rst_o    : out std_logic;
		data_b_en_o     : out std_logic;
		data_b_o        : out std_logic_vector(ADC_SIZE-1 downto 0);

		--------------------
		-- ADC (physical) --
		--------------------
		-- Clocks (from A PLL feeeded by ADC DCO)
		adc_ref_clk_i   : in  std_logic;        -- reference clock used for clkin_n/p
		                                        -- Must be 100MHz when C_INTERNAL_ADC_IN_PLL = FALSE
		                                        -- Must be 125MHz when C_INTERNAL_ADC_IN_PLL = TRUE
		adc_clk_i       : in  std_logic := '0'; -- clk signal
		adc_clk_ps_i    : in  std_logic := '0'; -- 90 phase shifted
		adc_rst_i       : in  std_logic := '0'; -- reset signal(must be in adc_clk_i domain)
		-- Phys Clks
		adc_clkin_p_o   : out std_logic; -- ADC Clk input Signal (_p)
		adc_clkin_n_o   : out std_logic; -- ADC Clk input Signal (_n)
		adc_clkout_i    : in  std_logic; -- ADC DCO Clk (must be used as PLL input)

		adc_data_i      : in  std_logic_vector(ADC_SIZE-1 downto 0);
		adc_sync_o      : out std_logic;
		-- spi
		adc_cs_o        : out std_logic;
		adc_sclk_o      : out std_logic;
		adc_sdio_io     : inout std_logic;

		-- ZMOD Controls (Gains/Coupling)
		com_sc_o        : out std_logic_vector(1 downto 0);
		sc1_ac_o        : out std_logic_vector(1 downto 0);
		sc2_ac_o        : out std_logic_vector(1 downto 0);
		sc1_gain_o      : out std_logic_vector(1 downto 0);
		sc2_gain_o      : out std_logic_vector(1 downto 0)
	);
end zmod_scope;

architecture bhv of zmod_scope is
	-- comm
	constant INTERNAL_ADDR_WIDTH : natural := 3;
	signal addr_s                : std_logic_vector(INTERNAL_ADDR_WIDTH - 1 downto 0);
	signal write_en_s, read_en_s : std_logic;

	signal unsigned_fmt_s        : std_logic;
	-- SPI
	constant SPI_CTRL_LEN        : natural := 16;
	constant SPI_DATA_LEN        : natural := 8;
	constant SPI_BUS_LEN         : natural := SPI_CTRL_LEN + SPI_DATA_LEN;
	signal spi_start_s           : std_logic;
	signal spi_ready_s           : std_logic;
	signal spi_clk_div_s         : std_logic_vector(15 downto 0);
	signal spi_dat_w_s           : std_logic_vector(SPI_BUS_LEN-1 downto 0);
	signal spi_dat_r_s           : std_logic_vector(SPI_BUS_LEN-1 downto 0);

	-- Coupling / Gain.
	signal update_g_ac_s         : std_logic;
	signal gain_sc1_s            : std_logic;
	signal gain_sc2_s            : std_logic;
	signal ac_dc_sc1_s           : std_logic;
	signal ac_dc_sc2_s           : std_logic;
	signal ctrl_ready_s          : std_logic;

	-- ADC clocking PLL / direct signals
	signal adc_clkin_fb_s        : std_logic;
	signal adc_ref_clk_s         : std_logic;
	signal adc_ref_clk_bufg_s    : std_logic;
	signal adc_rstn_s            : std_logic;
	signal adc_rst_s             : std_logic;

	-- ADC DCO PLL / direct signals
	signal adc_dco_fb_s          : std_logic;
	signal adc_clk_s             : std_logic; -- clk signal
	signal adc_clk_ps_s          : std_logic; -- 90 phase shifted
	signal adc_clk_bufg_s        : std_logic; -- clk signal
	signal adc_clk_ps_bufg_s     : std_logic; -- 90 phase shifted
begin

	data_a_clk_o <= adc_clk_s;
	data_b_clk_o <= adc_clk_s;
	data_a_rst_o <= adc_rst_s;
	data_b_rst_o <= adc_rst_s;

	adc_clk_o    <= adc_clk_s;
	adc_clk_ps_o <= adc_clk_ps_s;
	adc_rst_o    <= adc_rst_s;

	---------------------------------------
	-- PLL or direct signal to clock ADC --
	---------------------------------------
	-- This PLL or adc_ref_clk_i are used
	-- to drive ADC input clock pin via adc_clkin_p/n_o
	-- the frequency must be 100MHz.
	adc_in_pll: if C_INTERNAL_ADC_IN_PLL = true generate
		adc_in_pll_inst: PLLE2_ADV
		generic map (
			-- Parameters.
			CLKFBOUT_MULT  => 64,
			CLKIN1_PERIOD  => 8.0, -- 125MHz
			CLKOUT0_DIVIDE => 16,  -- 100MHz
			CLKOUT0_PHASE  => 0.0,
			DIVCLK_DIVIDE  => 5,
			REF_JITTER1    => 0.01,
			STARTUP_WAIT   => "FALSE"
		)
		port map (
			-- Inputs.
			CLKFBIN  => adc_clkin_fb_s,
			CLKIN1   => adc_ref_clk_i,
			CLKIN2   => '0',
			CLKINSEL => '1',
			PWRDWN   => '0',
			RST      => adc_rst_i,

			-- Ports for dynamic reconfiguration
			DADDR          => b"0000000",
			DCLK           => '0',
			DEN            => '0',
			DI             => x"0000",
			DO             => Open,
			DRDY           => Open,
			DWE            => '0',

			-- Outputs.
			CLKFBOUT => adc_clkin_fb_s,
			CLKOUT0  => adc_ref_clk_bufg_s,
			LOCKED   => Open
		);
		bufg_adc_ref_clk : BUFG port map(I => adc_ref_clk_bufg_s, O => adc_ref_clk_s);
	end generate adc_in_pll;

	adc_ext_pll: if C_INTERNAL_ADC_IN_PLL = false generate
		adc_ref_clk_s <= adc_ref_clk_i;
	end generate adc_ext_pll;

	-------------------------------------------------------------------
	-- Internal PLL or input signal to drive ad9648 logic/primitives --
	-------------------------------------------------------------------

	adc_dco_int_pll: if C_INTERNAL_DCO_PLL = true generate
		adc_dco_pll: PLLE2_ADV
		generic map (
			-- Parameters.
			CLKFBOUT_MULT  => 16,
			CLKIN1_PERIOD  => 10.0,
			CLKOUT0_DIVIDE => 16,
			CLKOUT0_PHASE  => 0.0,
			CLKOUT1_DIVIDE => 16,
			CLKOUT1_PHASE  => 90.0,
			DIVCLK_DIVIDE  => 1,
			REF_JITTER1    => 0.01,
			STARTUP_WAIT   => "FALSE"
		)
		port map (
			-- Inputs.
			CLKFBIN        => adc_dco_fb_s,
			CLKIN1         => adc_clkout_i,
			CLKIN2         => '0',
			CLKINSEL       => '1', -- 1: CLKIN1, 0: CLKIN2
			PWRDWN         => '0',
			RST            => adc_rst_i,

			-- Ports for dynamic reconfiguration
			DADDR          => b"0000000",
			DCLK           => '0',
			DEN            => '0',
			DI             => x"0000",
			DO             => Open,
			DRDY           => Open,
			DWE            => '0',

			-- Outputs.
			CLKFBOUT       => adc_dco_fb_s,
			CLKOUT0        => adc_clk_bufg_s,
			CLKOUT1        => adc_clk_ps_bufg_s,
			LOCKED         => adc_rstn_s
		);
		adc_rst_s <= not adc_rstn_s;
		bufg_adc_clk    : BUFG port map(I => adc_clk_bufg_s,    O => adc_clk_s);
		bufg_adc_ps_clk : BUFG port map(I => adc_clk_ps_bufg_s, O => adc_clk_ps_s);

	end generate adc_dco_int_pll;
	adc_dco_ext_pll: if C_INTERNAL_DCO_PLL = false generate
		adc_rst_s    <= adc_rst_i;
		adc_clk_s    <= adc_clk_i;
		adc_clk_ps_s <= adc_clk_ps_i;
	end generate adc_dco_ext_pll;

	adc_inst: entity work.ad9648
		generic map (ADC_SIZE => ADC_SIZE)
		port map (
			-- Clocks.
			-- -------
			clk_adc_ps_i     => adc_clk_ps_s,  -- Phase shifted copy: samples the pads.
			clk_adc_i        => adc_clk_s,     -- Data domain.
			clk_adc_clkin_i  => adc_ref_clk_s, -- CLKIN forwarding clock domain.

			-- Dynamically selects between unsigned binary ('0') or two's
			-- complement ('1'). The AD9648 outputs straight binary: inverting the
			-- MSB maps it to -2^(n-1) .. 2^(n-1)-1.
			unsigned_fmt_i   => unsigned_fmt_s,

			-- Source A (first DDR phase).
			-- ---------------------------
			source_a_valid_o => data_a_en_o,
			source_a_data_o  => data_a_o,

			-- Source B (second DDR phase).
			-- ----------------------------
			source_b_valid_o => data_b_en_o,
			source_b_data_o  => data_b_o,

			-- AD9648 pads.
			-- ------------
			data_i           => adc_data_i,
			sync_o           => adc_sync_o,
			clkin_p_o        => adc_clkin_p_o,
			clkin_n_o        => adc_clkin_n_o
		);

	spi_inst: adi_spi3wires
	generic map (
		C_CTRL_LEN => SPI_CTRL_LEN,
		C_DATA_LEN => SPI_DATA_LEN,
		C_VENDOR   => "xilinx"
	)
	port map (
		clk     => s00_axi_aclk,
		rst     => s00_axi_reset,

		-- Control.
		start   => spi_start_s,
		ready   => spi_ready_s,
		clk_div => spi_clk_div_s,
		dat_w   => spi_dat_w_s,
		dat_r   => spi_dat_r_s,

		-- SPI 3-Wires pads.
		sclk    => adc_sclk_o,
		cs_n    => adc_cs_o,
		sdio_io => adc_sdio_io
	);

	axi_zmod_scope_inst : entity work.axi_zmod_scope
	generic map(
		AXI_SIZE    => C_S00_AXI_DATA_WIDTH,
		ADDR_WIDTH  => INTERNAL_ADDR_WIDTH,
		SPI_BUS_LEN => SPI_BUS_LEN,
		C_C1_GAIN   => C_C1_GAIN ,
		C_C2_GAIN   => C_C2_GAIN ,
		C_C1_AC_DC  => C_C1_AC_DC,
		C_C2_AC_DC  => C_C2_AC_DC
	)
	port map(reset => s00_axi_reset, clk => s00_axi_aclk,
		wbs_add        => addr_s,
		wbs_write      => write_en_s,
		wbs_writedata  => s00_axi_wdata,
		wbs_read       => read_en_s,
		wbs_readdata   => s00_axi_rdata,

		unsigned_fmt_o => unsigned_fmt_s,

		---------------------
		-- ZMOD Scope Ctrl --
		---------------------
		-- update Gain and AC/DC
		update_g_ac_o  => update_g_ac_s,
		-- Gain Ctrl
		gain_ch1_o     => gain_sc1_s,
		gain_ch2_o     => gain_sc2_s,
		-- AC/DC Ctrl
		ac_dc_ch1_o    => ac_dc_sc1_s,
		ac_dc_ch2_o    => ac_dc_sc2_s,
		-- Gain, AC/DC module idle
		ctrl_ready_i   => ctrl_ready_s,

		---------
		-- SPI --
		---------
		start_o        => spi_start_s,
		ready_i        => spi_ready_s,
		clk_div_o      => spi_clk_div_s,
		dat_w_o        => spi_dat_w_s,
		dat_r_i        => spi_dat_r_s
	);

	coupling_gain_ctrl_inst : entity work.coupling_gain_ctrl
	generic map (
		SYS_CLK_FREQ      => AXI_CLK_FREQ, -- Frequency to uses
		STATE_DURATION_NS => 4000000       -- 4ms
	)
	port map (
		clk_i             => s00_axi_aclk,
		rst_i             => s00_axi_reset,
		-- Control.
		update_i          => update_g_ac_s,
		gain_sc1_i        => gain_sc1_s,
		gain_sc2_i        => gain_sc2_s,
		ac_dc_sc1_i       => ac_dc_sc1_s,
		ac_dc_sc2_i       => ac_dc_sc2_s,
		ready_o           => ctrl_ready_s,

		-- ZMOD relay drive pads.
		com_sc_o          => com_sc_o,
		sc1_gain_o        => sc1_gain_o,
		sc2_gain_o        => sc2_gain_o,
		sc1_ac_o          => sc1_ac_o,
		sc2_ac_o          => sc2_ac_o
	);

	zmod_scopeHandComm: axi_handComm
	generic map (
		C_S_AXI_DATA_WIDTH  => C_S00_AXI_DATA_WIDTH,
		C_S_AXI_ADDR_WIDTH  => C_S00_AXI_ADDR_WIDTH,
		INTERNAL_ADDR_WIDTH => INTERNAL_ADDR_WIDTH
	)
	port map (
		S_AXI_ACLK    => s00_axi_aclk,
		S_AXI_RESET   => s00_axi_reset,
		S_AXI_AWADDR  => s00_axi_awaddr,
		S_AXI_AWPROT  => s00_axi_awprot,
		S_AXI_AWVALID => s00_axi_awvalid,
		S_AXI_AWREADY => s00_axi_awready,
		S_AXI_WSTRB   => s00_axi_wstrb,
		S_AXI_WVALID  => s00_axi_wvalid,
		S_AXI_WREADY  => s00_axi_wready,
		S_AXI_BRESP   => s00_axi_bresp,
		S_AXI_BVALID  => s00_axi_bvalid,
		S_AXI_BREADY  => s00_axi_bready,
		S_AXI_ARADDR  => s00_axi_araddr,
		S_AXI_ARPROT  => s00_axi_arprot,
		S_AXI_ARVALID => s00_axi_arvalid,
		S_AXI_ARREADY => s00_axi_arready,
		S_AXI_RRESP   => s00_axi_rresp,
		S_AXI_RVALID  => s00_axi_rvalid,
		S_AXI_RREADY  => s00_axi_rready,
		read_en_o     => read_en_s,
		write_en_o    => write_en_s,
		addr_o        => addr_s
	);
end bhv;
