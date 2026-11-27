----------------------------------------------------------------------------------
-- Amiga ROM module
-- Wrapper for instantiating the Amiga Kickstart ROM using XPM IP.
--
-- Sept 2026    David Raynor (Kiwi)
--
----------------------------------------------------------------------------------


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use ieee.numeric_std.all;

library xpm;
use xpm.vcomponents.all;


entity Amiga_ROM is
    generic (
        MEMORY_SIZE_BITS    : integer := 2**18 * 16;       -- 512KB
        READ_LATENCY        : integer := 1;
        ADDR_WIDTH          : integer := 18;
        DATA_WIDTH          : integer := 16
    
    );
    Port ( 
        main_clk            : in  std_logic;

        -- Load ROM from QNICE interface (M2M)
        qnice_clk_i         : in  std_logic;
        qnice_dev_addr_i    : in  std_logic_vector(ADDR_WIDTH downto 1);
        kick_we_b           : in  std_logic_vector(1 downto 0);
        kick_din_b          : in  std_logic_vector(15 downto 0);
        kick_dout_b         : out std_logic_vector(DATA_WIDTH-1 downto 0);

        -- Read ROM Data
        main_ram_addr_i     : in  std_logic_vector(ADDR_WIDTH downto 1);
        kick_dout_a         : out std_logic_vector(DATA_WIDTH-1 downto 0)    
  );
end entity;

architecture RTL of Amiga_ROM is
   
begin

    kick_rom_xpm : xpm_memory_tdpram
        generic map (
             MEMORY_SIZE            => MEMORY_SIZE_BITS
            ,MEMORY_PRIMITIVE       => "auto"
            ,MEMORY_INIT_FILE       => "splash.mem"
            ,USE_MEM_INIT           => 1
            ,CLOCKING_MODE          => "independent_clock"
            ,WAKEUP_TIME            => "disable_sleep"
            ,AUTO_SLEEP_TIME        => 0
            ,ECC_MODE               => "no_ecc"
            ,ADDR_WIDTH_A           => ADDR_WIDTH
            ,ADDR_WIDTH_B           => ADDR_WIDTH
            ,WRITE_DATA_WIDTH_A     => DATA_WIDTH
            ,WRITE_DATA_WIDTH_B     => DATA_WIDTH
            ,READ_DATA_WIDTH_A      => DATA_WIDTH
            ,READ_DATA_WIDTH_B      => DATA_WIDTH
            ,BYTE_WRITE_WIDTH_A     => 8
            ,BYTE_WRITE_WIDTH_B     => 8
            ,READ_LATENCY_A         => READ_LATENCY
            ,READ_LATENCY_B         => READ_LATENCY
            ,WRITE_MODE_A           => "no_change"
            ,WRITE_MODE_B           => "no_change"
            ,RST_MODE_A             => "SYNC"
            ,RST_MODE_B             => "SYNC"
        )
        port map (
             clka           => main_clk
            ,ena            => '1'
            ,wea            => "00"
            ,addra          => main_ram_addr_i(ADDR_WIDTH downto 1)
            ,dina           => (others => '0')
            ,douta          => kick_dout_a

            ,clkb           => qnice_clk_i
            ,enb            => '1'
            ,web            => kick_we_b
            ,addrb          => qnice_dev_addr_i(ADDR_WIDTH downto 1)
            ,dinb           => kick_din_b
            ,doutb          => kick_dout_b

            ,sleep          => '0'
            ,rsta           => '0'
            ,rstb           => '0'
            ,regcea         => '1'
            ,regceb         => '1'
            ,injectsbiterra => '0'
            ,injectsbiterrb => '0'
            ,injectdbiterra => '0'
            ,injectdbiterrb => '0'
            ,dbiterra       => open
            ,dbiterrb       => open
        );



end architecture;
