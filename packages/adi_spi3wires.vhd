---------------------------------------------------------------------------
-- (c) Copyright: 2026 OscillatorIMP Digital
-- Author : Gwenhael Goavec-Merou<gwenhael.goavec-merou@trabucayre.com>
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
-- ADI SPI 3-Wires interface (MISO/MOSI merged on a single bidirectional
-- SDIO line).
--
-- Frame layout sent on SDIO (MSB first):
--   R/Wn (1b) + number of bits (2b) + addr (5b)  -> control phase (ctrl_len)
--   followed by the data phase (data_len)
--
-- The component declaration lives in
-- the shared oscimpDigital package: `use work.oscimpDigital.all;`
-------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
library UNISIM;
use UNISIM.VCOMPONENTS.ALL;

entity adi_spi3wires is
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
		sclk    : out   std_logic;
		cs_n    : out   std_logic;
		sdio_io : inout std_logic
	);
end entity adi_spi3wires;

architecture rtl of adi_spi3wires is

	constant DAT_SIZE : natural := C_CTRL_LEN + C_DATA_LEN;

	type state_t is (IDLE, SEND_FRAME);
	signal state : state_t := IDLE;

	-- Clock generation.
	signal clk_cnt  : unsigned(15 downto 0) := (others => '0');
	signal clk_rise : std_logic;
	signal clk_fall : std_logic;

	-- FSM registers.
	signal cs_n_s    : std_logic := '1';
	signal ready_s   : std_logic := '0';
	signal count     : unsigned(7 downto 0) := (others => '0');
	signal spi_w     : std_logic_vector(DAT_SIZE - 1 downto 0) := (others => '0');
	signal sdio_oe_v : std_logic_vector(DAT_SIZE - 1 downto 0) := (others => '0');
	signal dat_r_s   : std_logic_vector(DAT_SIZE - 1 downto 0) := (others => '0');

	-- sdio
	signal sdio_oe_s : std_logic;
	signal sdio_t_s  : std_logic;
	signal sdio_o_s  : std_logic;
	signal sdio_i_s  : std_logic;
begin

	-- SDIO / IO ---------------------------------------------------------------
	xilinx_io: if C_VENDOR = "xilinx" generate
		iobuf_inst: IOBUF
			port map (
				IO => sdio_io,
				O   => sdio_i_s,
				I   => sdio_o_s,
				T   => sdio_t_s -- Tristate vs Output-Enable
			);
	end generate xilinx_io;
	sdio_t_s <= not sdio_oe_s;

	-- Clock rise/fall strobes -------------------------------------------------
	clk_rise <= '1' when clk_cnt = (shift_right(unsigned(clk_div), 1) - 1) else '0';
	clk_fall <= '1' when clk_cnt = (unsigned(clk_div) - 1)                 else '0';

	-- Clock generation ---------------------------------------------------------
	process(clk) begin
		if rising_edge(clk) then
			-- Always increment counter
			clk_cnt <= clk_cnt + 1;

			-- set sclk when clk_cnt == clk_div / 2
			if clk_rise = '1' then
				sclk <= '1';
			end if;

			-- Force default when IDLE or reset or end of period
			if (rst or cs_n_s or clk_fall) = '1' then
				clk_cnt <= (others => '0');
				sclk    <= '0';
			end if;
		end if;
	end process;

	-- Chip Select ----------------------------------------------------------
	process(clk) begin
		if rising_edge(clk) then
			-- Set CS to low only during xmit
			if state = SEND_FRAME and rst = '0' then
				cs_n_s <= '0';
			else
				cs_n_s <= '1';
			end if;
		end if;
	end process;

	-- FSM ------------------------------------------------------------------
	process(clk) begin
		if rising_edge(clk) then
			if rst = '1' then
				state     <= IDLE;
				ready_s   <= '0';
				count     <= (others => '0');
				spi_w     <= (others => '0');
				sdio_oe_v <= (others => '0');
				dat_r_s   <= (others => '0');
			else
				case state is
					when IDLE =>
						ready_s <= '1';
						if start = '1' then
							ready_s   <= '0';
							count     <= to_unsigned(DAT_SIZE - 1, count'length);
							spi_w     <= dat_w;
							-- SDIO is always output when register value is sent.
							sdio_oe_v <= (DAT_SIZE - 1 downto C_DATA_LEN => '1')
									   & (C_DATA_LEN - 1 downto 0 => not dat_w(dat_w'high));
							state	  <= SEND_FRAME;
						end if;

					when SEND_FRAME =>
						-- update output on clk falling edge
						if clk_fall = '1' then
							spi_w     <= spi_w(spi_w'high - 1 downto 0) & '0';
							sdio_oe_v <= sdio_oe_v(sdio_oe_v'high - 1 downto 0) & '0';
							count     <= count - 1;
							-- last bit -> go back to IDLE
							if count = 0 then
								state <= IDLE;
							end if;
						end if;
						-- update read slv on sclk rising edge
						if clk_rise = '1' then
							dat_r_s <= dat_r_s(dat_r_s'high - 1 downto 0) & sdio_i_s;
						end if;
				end case;

			end if;
		end if;
	end process;

	-- Combinational outputs -------------------------------------------------
	sdio_o_s  <= spi_w(spi_w'high)          when state = SEND_FRAME else '0';
	sdio_oe_s <= sdio_oe_v(sdio_oe_v'high)  when state = SEND_FRAME else '0';

	cs_n  <= cs_n_s;
	ready <= ready_s;
	dat_r <= dat_r_s;

end architecture rtl;
