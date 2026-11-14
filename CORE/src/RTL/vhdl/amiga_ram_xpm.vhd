-- HyperRAM backing for up to 2 MB Chip + 1 MB Slow RAM, with a 512 KB XPM Kickstart store.
-- Minimig's banked addresses remain independent of the physical memory backend.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.globals.all;

entity amiga_ram_xpm is
    generic (
        BYPASS_CHIP_RAM_CACHE : boolean := false
    );
    port (
        main_clk                : in std_logic;
        amiga_reset             : in std_logic;
        main_ram_addr           : in std_logic_vector(22 downto 1);
        main_ram_wrdata         : in std_logic_vector(15 downto 0);
        main_ram_we_n           : in std_logic;
        main_ram_rd             : in std_logic;
        main_ram_dma            : in std_logic;
        main_ram_bhe_n          : in std_logic;
        main_ram_ble_n          : in std_logic;
        main_ram_rddata         : out std_logic_vector(15 downto 0);
        amiga_chip_scrub_addr   : in std_logic_vector(17 downto 0);
        amiga_chip_scrub        : in std_logic;
        ram_waitrequest_o       : out std_logic;
        ram_valid_o             : out std_logic;
        m2m_reset_i             : in std_logic;
        hr_clk_i                : in std_logic;
        hr_rst_i                : in std_logic;
        chip_avm_write_o        : out std_logic;
        chip_avm_read_o         : out std_logic;
        chip_avm_address_o      : out std_logic_vector(31 downto 0);
        chip_avm_writedata_o    : out std_logic_vector(15 downto 0);
        chip_avm_byteenable_o   : out std_logic_vector(1 downto 0);
        chip_avm_burstcount_o   : out std_logic_vector(7 downto 0);
        chip_avm_readdata_i     : in std_logic_vector(15 downto 0);
        chip_avm_readdatavalid_i : in std_logic;
        chip_avm_waitrequest_i  : in std_logic;
        qnice_clk_i             : in std_logic;
        qnice_rst_i             : in std_logic;
        qnice_dev_ce_i          : in std_logic;
        qnice_dev_we_i          : in std_logic;
        qnice_dev_id_i          : in std_logic_vector(15 downto 0);
        qnice_dev_addr_i        : in std_logic_vector(27 downto 0);
        qnice_dev_data_i        : in std_logic_vector(15 downto 0);
        qnice_dev_data_o        : out std_logic_vector(15 downto 0)
    );
end entity;

architecture rtl of amiga_ram_xpm is
    constant C_WORD_ADDR_W : positive := 21;
    signal ram_sel, slow_sel, rom_sel : std_logic;
    signal rd_rom : std_logic := '0';
    signal ram_addr : std_logic_vector(C_WORD_ADDR_W-1 downto 0);
    signal ram_we : std_logic_vector(1 downto 0);
    signal cache_dout, mem_dout : std_logic_vector(15 downto 0);
    signal cache_waitrequest, cache_valid : std_logic;
    signal cache_mem_rd, mem_valid, mem_busy : std_logic;
    signal cache_mem_we, mem_we : std_logic_vector(1 downto 0);
    signal cache_mem_addr, cache_mem_rd_addr, mem_addr : std_logic_vector(C_WORD_ADDR_W-1 downto 0);
    signal cache_mem_din, mem_din : std_logic_vector(15 downto 0);
    signal cache_mem_burstcount : std_logic_vector(7 downto 0);

    -- The cold-boot controller emits two one-clock scrub requests, without backpressure.
    -- Retain both until the CDC command FIFO accepts them, including during local reset.
    signal scrub_pending : std_logic_vector(1 downto 0) := "00";
    signal scrub_active : std_logic;
    signal scrub_addr : std_logic_vector(C_WORD_ADDR_W-1 downto 0);

    signal kick_we : std_logic_vector(1 downto 0);
    signal kick_din, kick_dout_a, kick_dout_b : std_logic_vector(15 downto 0);
    signal kick_addr : std_logic_vector(18 downto 1);
    signal kick_upper_qnice : std_logic := '0';
    signal kick_upper_meta : std_logic := '0';
    signal kick_upper : std_logic := '0';
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of kick_upper_meta : signal is "TRUE";
    attribute ASYNC_REG of kick_upper : signal is "TRUE";
begin
    slow_sel <= '1' when main_ram_addr(22 downto 20) = "100" else '0';
    ram_sel <= '1' when main_ram_addr(22 downto 21) = "00" or slow_sel = '1' else '0';
    rom_sel <= '1' when main_ram_addr(22 downto 19) = "1111" else '0';

    -- Preserve all four Chip banks and both Slow banks. Avalon addresses count words.
    ram_addr <= "10" & main_ram_addr(19 downto 1) when slow_sel = '1'
                else '0' & main_ram_addr(20 downto 1);
    ram_we <= (not main_ram_bhe_n & not main_ram_ble_n)
              when ram_sel = '1' and main_ram_we_n = '0' and
                   amiga_reset = '0' and scrub_active = '0' else "00";

    process(main_clk)
    begin
        if rising_edge(main_clk) then
            if rom_sel = '1' then
                rd_rom <= '1';
            elsif ram_sel = '1' then
                rd_rom <= '0';
            end if;
        end if;
    end process;
    main_ram_rddata <= kick_dout_a when rd_rom = '1' else cache_dout;
    ram_waitrequest_o <= '1' when ram_sel = '1' and scrub_active = '1' else
                         cache_waitrequest when ram_sel = '1' else '0';
    ram_valid_o <= '0' when ram_sel = '1' and scrub_active = '1' else
                   cache_valid when ram_sel = '1' else '1';

    scrub_active <= '1' when scrub_pending /= "00" else '0';
    scrub_addr <= std_logic_vector(to_unsigned(2, C_WORD_ADDR_W)) when scrub_pending(0) = '1'
                  else std_logic_vector(to_unsigned(3, C_WORD_ADDR_W));
    process(main_clk)
    begin
        if rising_edge(main_clk) then
            if m2m_reset_i = '1' then
                scrub_pending <= "00";
            else
                if scrub_active = '1' and mem_busy = '0' then
                    if scrub_pending(0) = '1' then
                        scrub_pending(0) <= '0';
                    else
                        scrub_pending(1) <= '0';
                    end if;
                end if;
                if amiga_chip_scrub = '1' then
                    assert amiga_chip_scrub_addr = std_logic_vector(to_unsigned(2, 18)) or
                           amiga_chip_scrub_addr = std_logic_vector(to_unsigned(3, 18))
                        report "Cold-boot scrub must target SysBase words 2 and 3"
                        severity failure;
                    if amiga_chip_scrub_addr(0) = '0' then
                        scrub_pending(0) <= '1';
                    else
                        scrub_pending(1) <= '1';
                    end if;
                end if;
            end if;
        end if;
    end process;
    mem_we <= "11" when scrub_active = '1' and mem_busy = '0' else
              "00" when scrub_active = '1' else cache_mem_we;
    mem_addr <= scrub_addr when scrub_active = '1' else cache_mem_addr;
    mem_din <= (others => '0') when scrub_active = '1' else cache_mem_din;

    chip_cache_inst : entity work.chip_ram_cache3
        generic map (
            WORD_ADDR_W => C_WORD_ADDR_W,
            LINE_OFFSET_W => 4,
            INDEX_W => 13
        )
        port map (
            clk => main_clk,
            reset => amiga_reset,
            cache_bypass => '1' when BYPASS_CHIP_RAM_CACHE else '0',
            chip_req => ram_sel and not scrub_active and not amiga_reset,
            chip_addr => ram_addr,
            chip_rd => main_ram_rd and ram_sel and not scrub_active and not amiga_reset,
            chip_we => ram_we,
            chip_din => main_ram_wrdata,
            chip_dma => main_ram_dma,
            chip_dout => cache_dout,
            chip_hit => open,
            chip_waitrequest => cache_waitrequest,
            chip_valid => cache_valid,
            mem_rd => cache_mem_rd,
            mem_we => cache_mem_we,
            mem_addr => cache_mem_addr,
            mem_rd_addr => cache_mem_rd_addr,
            mem_rd_burstcount => cache_mem_burstcount,
            mem_din => cache_mem_din,
            mem_dout => mem_dout,
            mem_rd_valid => mem_valid,
            mem_busy => mem_busy
        );

    chip_hyperram : entity work.ramctrl_hyperram
        generic map (
            WORD_ADDR_W => C_WORD_ADDR_W,
            G_BASE_ADDRESS => x"00" & C_HMAP_MACHINE_RAM(11 downto 0) & x"000"
        )
        port map (
            sysclk => main_clk,
            sys_reset_i => m2m_reset_i,
            sys_rd => cache_mem_rd,
            sys_we => mem_we,
            sys_addr => mem_addr,
            sys_rd_addr => cache_mem_rd_addr,
            sys_rd_burstcount => cache_mem_burstcount,
            sys_din => mem_din,
            sys_dout => mem_dout,
            sys_rd_valid => mem_valid,
            sys_busy => mem_busy,
            hr_clk_i => hr_clk_i,
            hr_rst_i => hr_rst_i,
            hr_avm_write_o => chip_avm_write_o,
            hr_avm_read_o => chip_avm_read_o,
            hr_avm_address_o => chip_avm_address_o,
            hr_avm_writedata_o => chip_avm_writedata_o,
            hr_avm_byteenable_o => chip_avm_byteenable_o,
            hr_avm_burstcount_o => chip_avm_burstcount_o,
            hr_avm_readdata_i => chip_avm_readdata_i,
            hr_avm_readdatavalid_i => chip_avm_readdatavalid_i,
            hr_avm_waitrequest_i => chip_avm_waitrequest_i
        );

    process(qnice_clk_i)
    begin
        if rising_edge(qnice_clk_i) then
            if qnice_rst_i = '1' then
                kick_upper_qnice <= '0';
            elsif qnice_dev_id_i = C_DEV_AMIGA_KICK and
                  qnice_dev_ce_i = '1' and qnice_dev_we_i = '1' then
                if qnice_dev_addr_i(18 downto 0) = (18 downto 0 => '0') then
                    kick_upper_qnice <= '0';
                elsif qnice_dev_addr_i(18) = '1' then
                    kick_upper_qnice <= '1';
                end if;
            end if;
        end if;
    end process;
    process(main_clk)
    begin
        if rising_edge(main_clk) then
            kick_upper_meta <= kick_upper_qnice;
            kick_upper <= kick_upper_meta;
        end if;
    end process;
    -- A 256 KB image mirrors through the 512 KB CPU window; a 512 KB image uses both halves.
    kick_addr <= main_ram_addr(18 downto 1) when kick_upper = '1'
                 else '0' & main_ram_addr(17 downto 1);
    process(all)
    begin
        qnice_dev_data_o <= x"EEEE";
        kick_we <= "00";
        kick_din <= (others => '0');
        if qnice_dev_id_i = C_DEV_AMIGA_KICK then
            if qnice_dev_ce_i = '1' and qnice_dev_we_i = '1' then
                if qnice_dev_addr_i(0) = '0' then
                    kick_we(1) <= '1';
                    kick_din(15 downto 8) <= qnice_dev_data_i(7 downto 0);
                else
                    kick_we(0) <= '1';
                    kick_din(7 downto 0) <= qnice_dev_data_i(7 downto 0);
                end if;
            end if;
            if qnice_dev_addr_i(0) = '0' then
                qnice_dev_data_o <= x"00" & kick_dout_b(15 downto 8);
            else
                qnice_dev_data_o <= x"00" & kick_dout_b(7 downto 0);
            end if;
        end if;
    end process;
    kick_rom : entity work.Amiga_ROM
        generic map (
            MEMORY_SIZE_BITS => 512 * 1024 * 8,
            ADDR_WIDTH => 18,
            DATA_WIDTH => 16
        )
        port map (
            main_clk => main_clk,
            main_ram_addr_i => kick_addr,
            kick_dout_a => kick_dout_a,
            qnice_clk_i => qnice_clk_i,
            qnice_dev_addr_i => qnice_dev_addr_i(18 downto 1),
            kick_we_b => kick_we,
            kick_din_b => kick_din,
            kick_dout_b => kick_dout_b
        );
end architecture;
