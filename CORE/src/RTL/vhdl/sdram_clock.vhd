library ieee;
use ieee.std_logic_1164.all;
library unisim;
use unisim.vcomponents.all;
library xpm;
use xpm.vcomponents.all;

entity sdram_clock is
    port (
        clk_i : in std_logic; -- 100 MHz board oscillator
        rst_i : in std_logic;
        clk_o : out std_logic;
        sample_clk_o : out std_logic;
        rst_o : out std_logic
    );
end entity;

architecture rtl of sdram_clock is
    signal feedback, clock_pll, sample_pll, locked : std_logic;
begin
    i_pll : PLLE2_BASE
        generic map (
            CLKIN1_PERIOD => 10.0,
            CLKFBOUT_MULT => 10,
            DIVCLK_DIVIDE => 1,
            CLKOUT0_DIVIDE => 8,
            CLKOUT1_DIVIDE => 8,
            CLKOUT1_PHASE => 135.0
        )
        port map (
            CLKIN1 => clk_i, RST => rst_i, PWRDWN => '0',
            CLKFBIN => feedback, CLKFBOUT => feedback,
            CLKOUT0 => clock_pll, CLKOUT1 => sample_pll, LOCKED => locked
        );
    i_bufg : BUFG port map (I => clock_pll, O => clk_o);
    i_sample_bufg : BUFG port map (I => sample_pll, O => sample_clk_o);
    i_reset : xpm_cdc_sync_rst
        generic map (INIT_SYNC_FF => 1)
        port map (src_rst => rst_i or not locked, dest_clk => clk_o, dest_rst => rst_o);
end architecture;
