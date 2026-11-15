-- Amiga_Clk - VHDL replacement for Minimig_MiSTerMEGA65/rtl/amiga_clk.v
--
-- Generates the chipset's derived timing: clk7_en/clk7n_en (7.09 MHz enables),
-- c1/c3 (quadrature phases used by the CPU bridge) and cck (colour clock) and
-- eclk (10-phase CIA E-clock ring), all from one free-running divide-by-4
-- counter plus a colour-clock toggle and an E-clock shift ring - exactly as
-- the original Verilog did.
--
-- New: ram_waitrequest_i / ram_valid_i let a variable-latency RAM controller
-- (HyperRAM, XPM test model, etc.) freeze ALL of the above signals together,
-- atomically, for as long as a read is outstanding. They are generated from
-- the same counter/registers here rather than gated individually downstream,
-- so the whole chipset (Agnus/Denise/Paula/CIA) and, via c1/c3, the CPU
-- phases in Amiga_M65.vhd stay perfectly in lock-step while frozen.
--
-- Both new inputs default to "never stall" so existing instantiations that
-- don't yet drive them keep behaving exactly as before.
--
-- As notes in the code comments, DMA reads must trigger on a specific clock phase to ensure proper timing with the chipset.
--
-- Aug 2026    David Raynor (Kiwi) - Initial VHDL port, adds RAM stall support.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity Amiga_Clk is
    port (
        clk_28              : in  std_logic;                     -- 28.375 MHz Amiga master clock
        reset_n             : in  std_logic;

        -- RAM stall interface (Avalon-MM style: level-sensitive waitrequest,
        -- OR'd with readdatavalid so either style of RAM controller works)
        ram_waitrequest_i   : in  std_logic := '0';               -- '1' = hold all clocks below
        ram_valid_i         : in  std_logic := '1';               -- '1' = read data valid, releases the hold
        ram_dma_i           : in  std_logic := '0';               -- '1' = DMA in progress, holds all clocks below

        clk7_en             : out std_logic;                     -- 7.09 MHz enable (posedge)
        clk7n_en            : out std_logic;                     -- 7.09 MHz enable (negedge)
        c1                  : out std_logic;                     -- quadrature phase 1
        c3                  : out std_logic;                     -- quadrature phase 3
        cck                 : out std_logic;                     -- colour clock (3.55 MHz)
        eclk                : out std_logic_vector(9 downto 0);   -- CIA E-clock one-hot ring (709 kHz)
        hold_o              : out std_logic
    );
end entity;

architecture rtl of Amiga_Clk is

    signal hold          : std_logic;

    signal clk7_cnt       : unsigned(1 downto 0) := "10";
    signal clk7_en_reg    : std_logic := '1';
    signal clk7n_en_reg   : std_logic := '1';
    signal cck_reg        : std_logic := '1';
    signal shifter        : std_logic_vector(9 downto 0) := (0 => '1', others => '0');

    signal clk_7          : std_logic;
    signal c1_reg, c3_reg : std_logic := '0';

begin

    -- A legacy RAM read presents its address before C3 and consumes data at C3.
    -- Let an in-flight request reach C3, then hold that data phase until valid.
    -- The results for different hold conditions are observed on the screen as described below:
    -- hold <= ram_waitrequest_i and not ram_valid_i when clk7_cnt = "00" else '0';  -- Boot ok and even loads Workbench :-)  
    -- hold <= ram_waitrequest_i and not ram_valid_i when clk7_cnt = "01" else '0';  -- Results in a Green start up screen
    -- hold <= ram_waitrequest_i and not ram_valid_i when clk7_cnt = "10" else '0';  -- Results in "mostly" start-up but then flashes a blue screen, this indicates a problem with the custom chipset.
    -- hold <= ram_waitrequest_i and not ram_valid_i when clk7_cnt = "11" else '0';  -- Result in startup being stuck on this phase, Dark Grey display.
    
    -- Both CPU and DMA accesses must reach the C3 data phase before the clock
    -- stops. Freezing a CPU access immediately can stop at any clk7 phase.
    hold <= ram_waitrequest_i and not ram_valid_i when clk7_cnt = "00" else '0';
    hold_o <= hold;
    
    clk_7 <= clk7_cnt(1);

    clk7_en  <= clk7_en_reg;
    clk7n_en <= clk7n_en_reg;
    cck      <= cck_reg;
    eclk     <= shifter;
    c1       <= c1_reg;
    c3       <= c3_reg;

   
    div4_cck_eclk_proc : process (clk_28, reset_n)
    begin
        if reset_n = '0' then
            clk7_cnt     <= "10";
            clk7_en_reg  <= '1';
            clk7n_en_reg <= '1';
            cck_reg      <= '1';
            shifter      <= (0 => '1', others => '0');
        elsif rising_edge(clk_28) then
            if hold = '0' then
                if clk7_cnt = "00" then
                    clk7_en_reg <= '1';
                else
                    clk7_en_reg <= '0';
                end if;

                if clk7_cnt = "10" then
                    clk7n_en_reg <= '1';
                else
                    clk7n_en_reg <= '0';
                end if;

                clk7_cnt <= clk7_cnt + 1;

                if clk7_cnt = "01" then
                    cck_reg <= not cck_reg;
                    shifter <= shifter(8 downto 0) & shifter(9);
                    if shifter = (shifter'range => '0') then
                        shifter <= (0 => '1', others => '0');
                    end if;
                end if;
            end if;
        end if;
    end process div4_cck_eclk_proc;

    -- c1/c3 chase clk_7 every clk_28 edge; gated too so they don't take an
    -- extra sample while everything else is frozen
    c1_c3_proc : process (clk_28)
    begin
        if rising_edge(clk_28) then
            if hold = '0' then
                c3_reg <= clk_7;
                c1_reg <= not c3_reg;
            end if;
        end if;
    end process c1_c3_proc;

end architecture;
