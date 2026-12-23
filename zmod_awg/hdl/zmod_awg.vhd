library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.numeric_std.ALL;
library oscimp;
use oscimp.oscimpDigital.all;

entity zmod_awg is
	generic (
		DAC_SIZE             : natural   := 14;
		-- Parameters of Axi Slave Bus Interface S00_AXI
		C_S00_AXI_DATA_WIDTH : integer   := 32;
		-- 5 = 2 (log2(C_S00_AXI_DATA_WIDTH / 8) + INTERNAL_ADDR_WIDTH)
		C_S00_AXI_ADDR_WIDTH : integer   := 5;
		-- Default configuration for output relay and output gains.
		C_RELAY_DFLT_STATE   : std_logic := '1';  -- 0: disable, 1: enable
		C_FS1_DFLT_STATE     : std_logic := '0'; -- 0: +/- 1V, 1: +/- 5V
		C_FS2_DFLT_STATE     : std_logic := '0'  -- 0: +/- 1V, 1: +/- 5V
	);
	port (
		s00_axi_aclk  : in std_logic;
		s00_axi_reset : in std_logic;
		dac_clk_i     : in std_logic;
		dac_clk_ps_i  : in std_logic;
		dac_rst_i     : in std_logic; -- lowlevel/primitives reset (in dac_clk_i clk domain)
		-- AXI signals
		s00_axi_awaddr  : in std_logic_vector(C_S00_AXI_ADDR_WIDTH-1 downto 0);
		s00_axi_awprot  : in std_logic_vector(2 downto 0);
		s00_axi_awvalid : in std_logic;
		s00_axi_awready : out std_logic;
		s00_axi_wdata   : in std_logic_vector(C_S00_AXI_DATA_WIDTH-1 downto 0);
		s00_axi_wstrb   : in std_logic_vector((C_S00_AXI_DATA_WIDTH/8)-1 downto 0);
		s00_axi_wvalid  : in std_logic;
		s00_axi_wready  : out std_logic;
		s00_axi_bresp   : out std_logic_vector(1 downto 0);
		s00_axi_bvalid  : out std_logic;
		s00_axi_bready  : in std_logic;
		s00_axi_araddr  : in std_logic_vector(C_S00_AXI_ADDR_WIDTH-1 downto 0);
		s00_axi_arprot  : in std_logic_vector(2 downto 0);
		s00_axi_arvalid : in std_logic;
		s00_axi_arready : out std_logic;
		s00_axi_rdata   : out std_logic_vector(C_S00_AXI_DATA_WIDTH-1 downto 0);
		s00_axi_rresp   : out std_logic_vector(1 downto 0);
		s00_axi_rvalid  : out std_logic;
		s00_axi_rready  : in std_logic;

		-- DAC in (chan A)
		data_a_clk_i : in std_logic;
		data_a_rst_i : in std_logic;
		data_a_en_i  : in std_logic;
		data_a_i     : in std_logic_vector(DAC_SIZE-1 downto 0);

		-- DAC in (chan B)
		data_b_clk_i : in std_logic;
		data_b_rst_i : in std_logic;
		data_b_en_i  : in std_logic;
		data_b_i     : in std_logic_vector(DAC_SIZE-1 downto 0);

		-- DAC (physical)
		-- data
		dac_data_o   : out std_logic_vector(DAC_SIZE-1 downto 0);
		-- ctrl
		dac_rst_o    : out std_logic;
		-- clks
		dac_clkin_o  : out std_logic;
		dac_clkio_o  : out std_logic;
		-- spi
		dac_cs_o     : out std_logic;
		dac_sclk_o   : out std_logic;
		dac_sdio_io  : inout std_logic;

		-- ZMOD AWG Controls
		dac_rl_en_o : out std_logic;
		dac_fs1_o   : out std_logic;
		dac_fs2_o   : out std_logic
	);
end zmod_awg;

architecture bhv of zmod_awg is
	-- comm
	constant INTERNAL_ADDR_WIDTH : natural := 3;
	signal addr_s                : std_logic_vector(INTERNAL_ADDR_WIDTH - 1 downto 0);
	signal write_en_s, read_en_s : std_logic;

	signal signed_fmt_s          : std_logic;
	-- SPI
	constant SPI_CTRL_LEN        : natural := 8;
	constant SPI_DATA_LEN        : natural := 8;
	constant SPI_BUS_LEN         : natural := SPI_CTRL_LEN + SPI_DATA_LEN;
	signal spi_start_s           : std_logic;
	signal spi_ready_s           : std_logic;
	signal spi_clk_div_s         : std_logic_vector(15 downto 0);
	signal spi_dat_w_s           : std_logic_vector(SPI_BUS_LEN-1 downto 0);
	signal spi_dat_r_s           : std_logic_vector(SPI_BUS_LEN-1 downto 0);
begin

	dac_impl: entity work.ad9717
	generic map (
		DAC_SIZE => DAC_SIZE
	)
	port map (
		-- Clocks.
		-- ------
		clk_dac_ps   => dac_clk_ps_i,
		clk_dac      => dac_clk_i,
		rst_dac      => dac_rst_i,

		-- Chan A
		-- ------------------
		sink_i_valid => data_a_en_i,
		sink_i_data  => data_a_i,

		-- Sink Q (quadrature).
		-- --------------------
		sink_q_valid => data_b_en_i,
		sink_q_data  => data_b_i,

		-- Dynamically selects between unsigned binary ('0')
		-- or two's complement ('1').
		signed_fmt   => signed_fmt_s,

		-- AD9717 pads.
		-- ------------
		clkio        => dac_clkio_o,
		clkin        => dac_clkin_o,
		data         => dac_data_o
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
		sclk    => dac_sclk_o,
		cs_n    => dac_cs_o,
		sdio_io => dac_sdio_io
	);

	axi_zmod_awg_inst : entity work.axi_zmod_awg
	generic map(
		AXI_SIZE           => C_S00_AXI_DATA_WIDTH,
		ADDR_WIDTH         => INTERNAL_ADDR_WIDTH,
		SPI_BUS_LEN        => SPI_BUS_LEN,
		C_RELAY_DFLT_STATE => C_RELAY_DFLT_STATE,
		C_FS1_DFLT_STATE   => C_FS1_DFLT_STATE,
		C_FS2_DFLT_STATE   => C_FS2_DFLT_STATE
	)
	port map(reset => s00_axi_reset, clk => s00_axi_aclk,
		wbs_add       => addr_s,
		wbs_write     => write_en_s,
		wbs_writedata => s00_axi_wdata, 
		wbs_read      => read_en_s,
		wbs_readdata  => s00_axi_rdata,  

		reset_o       => dac_rst_o,
		signed_fmt_o  => signed_fmt_s,
		rl_en_o       => dac_rl_en_o,
		fs1_o         => dac_fs1_o,
		fs2_o         => dac_fs2_o,
		start_o       => spi_start_s,
		ready_i       => spi_ready_s,
		clk_div_o     => spi_clk_div_s,
		dat_w_o       => spi_dat_w_s,
		dat_r_i       => spi_dat_r_s
	);

	zmod_awgHandComm: axi_handComm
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
