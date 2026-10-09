---------------------------------------------------------------------------
-- (c) Copyright: 2026 OscillatorIMP Digital
-- Author : Gwenhael Goavec-Merou<gwenhael.goavec-merou@trabucayre.com>
---------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

package oscimpDigital is
	component axi_handComm is
		generic (
			C_S_AXI_DATA_WIDTH  : integer   := 32;
			C_S_AXI_ADDR_WIDTH  : integer   := 4;
			INTERNAL_ADDR_WIDTH : integer := 2
		);
		port (
			S_AXI_ACLK      : in std_logic;
			S_AXI_RESET     : in std_logic;
			S_AXI_AWADDR    : in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
			S_AXI_AWPROT    : in std_logic_vector(2 downto 0);
			S_AXI_AWVALID   : in std_logic;
			S_AXI_AWREADY   : out std_logic;
			S_AXI_WSTRB     : in std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0);
			S_AXI_WVALID    : in std_logic;
			S_AXI_WREADY    : out std_logic;
			S_AXI_BRESP     : out std_logic_vector(1 downto 0);
			S_AXI_BVALID    : out std_logic;
			S_AXI_BREADY    : in std_logic;
			S_AXI_ARADDR    : in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
			S_AXI_ARPROT    : in std_logic_vector(2 downto 0);
			S_AXI_ARVALID   : in std_logic;
			S_AXI_ARREADY   : out std_logic;
			S_AXI_RRESP     : out std_logic_vector(1 downto 0);
			S_AXI_RVALID    : out std_logic;
			S_AXI_RREADY    : in std_logic;
			addr_o          : out std_logic_vector(INTERNAL_ADDR_WIDTH-1 downto 0);
			read_en_o       : out std_logic;
			write_en_o      : out std_logic
		);
	end component axi_handComm;

	component adi_spi3wires is
		generic (
			C_CTRL_LEN : natural := 8;
			C_DATA_LEN : natural := 8;
			C_VENDOR   : string  := "xilinx"
		);
		port (
			clk     : in  std_logic;
			rst     : in  std_logic;
			-- Control.
			start   : in  std_logic;
			ready   : out std_logic;
			clk_div : in  std_logic_vector(15 downto 0);
			dat_w   : in  std_logic_vector(C_CTRL_LEN + C_DATA_LEN - 1 downto 0);
			dat_r   : out std_logic_vector(C_CTRL_LEN + C_DATA_LEN - 1 downto 0);
			-- SPI 3-Wires pads.
			sclk    : out std_logic;
			cs_n    : out std_logic;
			sdio_io : inout std_logic
		);
	end component adi_spi3wires;
end package oscimpDigital;
