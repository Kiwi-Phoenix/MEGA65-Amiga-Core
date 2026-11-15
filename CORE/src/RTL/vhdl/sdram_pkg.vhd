library ieee;
use ieee.std_logic_1164.all;

package sdram_pkg is
    type sdram_output_t is record
        a       : std_logic_vector(12 downto 0);
        ba      : std_logic_vector(1 downto 0);
        cas_n   : std_logic;
        cke     : std_logic;
        clk     : std_logic;
        cs_n    : std_logic;
        dqmh    : std_logic;
        dqml    : std_logic;
        dq_oe_n : std_logic_vector(15 downto 0);
        dq_out  : std_logic_vector(15 downto 0);
        ras_n   : std_logic;
        we_n    : std_logic;
    end record;
    constant C_SDRAM_IDLE : sdram_output_t := (
        a => (others => '0'), ba => (others => '0'),
        cas_n => '1', cke => '0', clk => '0', cs_n => '1',
        dqmh => '1', dqml => '1', dq_oe_n => (others => '1'),
        dq_out => (others => '0'), ras_n => '1', we_n => '1'
    );
end package;
