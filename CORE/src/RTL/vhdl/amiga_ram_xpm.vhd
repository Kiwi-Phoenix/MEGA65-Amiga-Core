-- RAM / Memory interface.
-- Contains the RAM pipeline stages: cache, HyperRAM, SDRAM and BRAM.
-- BRAM stage handles the local block RAM for fast access and caching. Provides low-latency memory access for frequently used data.
-- And for the Amiga ROM. Provides low-latency access to the Kickstart ROM.
--
-- All memory access goes through the RAM pipeline stages, ensuring proper handling of cache, HyperRAM, SDRAM, and BRAM.
-- Handles the coordination between different memory types and ensures correct data flow.
-- Ensures proper timing and synchronization between different memory stages.
-- Provides a unified interface for the Amiga system to access different types of memory seamlessly.
-- Supports Chip RAM, SLOW RAM and Kickstart ROM access.--
-- All access passes through the cache stage, ensuring that frequently used data is quickly available and reducing latency for memory operations.
-- The Amiga Clock is stalled during memory wait states to ensure proper synchronization and timing between the CPU and memory accesses.
--
-- Minimig's banked addresses remain independent of the physical memory backend.
--
-- November 2026
-- Author: David Raynor (Kiwi)
-- Description: Amiga RAM interface with support for cache, HyperRAM, SDRAM, and BRAM stages.
-- Assisted by GitHub Copilot AI for the design and implementation of the RAM interface.
--

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.globals.all;
use work.sdram_pkg.all;

library xpm;
use xpm.vcomponents.all;

entity amiga_ram_xpm is
    generic (
        BYPASS_CHIP_RAM_CACHE : boolean := false;        
        G_SDRAM : boolean := false
    );
    port (
        main_clk                : in std_logic;
        amiga_reset             : in std_logic;
        main_ram_addr           : in std_logic_vector(22 downto 1);
        main_ram_wrdata         : in std_logic_vector(15 downto 0);
        main_ram_we_n           : in std_logic;
        main_ram_rd             : in std_logic;
        main_ram_dma            : in std_logic;
        main_ram_fetch_words    : in std_logic_vector(1 downto 0) := "00";
        main_ram_bhe_n          : in std_logic;
        main_ram_ble_n          : in std_logic;
        main_ram_rddata         : out std_logic_vector(15 downto 0);
        main_ram_chip48         : out std_logic_vector(47 downto 0);
        amiga_chip_scrub_addr   : in std_logic_vector(17 downto 0);
        amiga_chip_scrub        : in std_logic;
        ram_waitrequest_o       : out std_logic;
        ram_valid_o             : out std_logic;
        m2m_reset_i             : in std_logic;
        hr_clk_i                : in std_logic;
        hr_rst_i                : in std_logic;
        ram_hyperram_i          : in std_logic := '1';
        ram_backend_ready_o     : out std_logic;
        sdram_clk_i             : in std_logic := '0';
        sdram_sample_clk_i      : in std_logic := '0';
        sdram_rst_i             : in std_logic := '1';
        sdram_dq_i              : in std_logic_vector(15 downto 0) := (others => '0');
        sdram_o                 : out sdram_output_t;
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
    constant C_WORD_ADDR_W      : positive := 21;
    signal ram_sel, slow_sel, rom_sel : std_logic;
    signal rd_rom               : std_logic := '0';
    signal ram_addr             : std_logic_vector(C_WORD_ADDR_W-1 downto 0);
    signal ram_we               : std_logic_vector(1 downto 0);
    signal cache_dout, mem_dout : std_logic_vector(15 downto 0);
    signal cache_dout4 : std_logic_vector(63 downto 0);
    signal cache_wide_valid : std_logic;
    signal cache_extra : std_logic_vector(47 downto 0);
    signal cache_addr           : std_logic_vector(C_WORD_ADDR_W-1 downto 0);
    signal cache_req, cache_rd  : std_logic;
    type wide_state_t is (W_IDLE, W_READ, W_DONE);
    signal wide_state          : wide_state_t := W_IDLE;
    signal wide_request, wide_match, wide_ready : std_logic;
    signal wide_addr           : std_logic_vector(C_WORD_ADDR_W-1 downto 0) := (others => '0');
    signal wide_count, wide_index : unsigned(1 downto 0) := (others => '0');
    signal wide_first          : std_logic_vector(15 downto 0) := (others => '0');
    signal wide_work, wide_data : std_logic_vector(47 downto 0) := (others => '0');
    signal cache_waitrequest, cache_valid    : std_logic;
    signal cache_mem_rd, mem_valid, mem_busy : std_logic;
    signal cache_mem_we, mem_we              : std_logic_vector(1 downto 0);
    signal cache_mem_addr, cache_mem_rd_addr, mem_addr : std_logic_vector(C_WORD_ADDR_W-1 downto 0);
    signal cache_mem_din, mem_din   : std_logic_vector(15 downto 0);
    signal cache_mem_burstcount     : std_logic_vector(7 downto 0);
    signal hyperram_selected        : std_logic := '1';
    signal backend_changing         : std_logic;
    signal hr_dout, sd_dout         : std_logic_vector(15 downto 0);
    signal hr_valid, hr_busy, sd_valid, sd_busy : std_logic;
    signal hr_rd, sd_rd : std_logic;
    signal hr_we, sd_we : std_logic_vector(1 downto 0);

    -- The cold-boot controller emits two one-clock scrub requests, without backpressure.
    -- Retain both until the CDC command FIFO accepts them, including during local reset.
    signal scrub_pending    : std_logic_vector(1 downto 0) := "00";
    signal scrub_active     : std_logic;
    signal scrub_addr       : std_logic_vector(C_WORD_ADDR_W-1 downto 0);

    signal kick_we : std_logic_vector(1 downto 0);
    signal kick_din, kick_dout_a, kick_dout_b : std_logic_vector(15 downto 0);
    signal kick_addr        : std_logic_vector(18 downto 1);
    signal kick_upper_qnice : std_logic := '0';
    signal kick_upper_meta  : std_logic := '0';
    signal kick_upper       : std_logic := '0';
    attribute ASYNC_REG     : string;
    attribute ASYNC_REG of kick_upper_meta : signal is "TRUE";
    attribute ASYNC_REG of kick_upper : signal is "TRUE";
begin
    -- The selector is synchronous to main_clk and changes only during Amiga reset.
    -- Both backends retain their own outstanding requests; never redirect a response.
    backend_changing <= '1' when amiga_reset = '1' and ram_hyperram_i /= hyperram_selected else '0';
    ram_backend_ready_o <= '1' when ram_hyperram_i = hyperram_selected else '0';
    process(main_clk)
    begin
        if rising_edge(main_clk) then
            if m2m_reset_i = '1' then
                hyperram_selected <= '1';
            elsif amiga_reset = '1' and
                  ((hyperram_selected = '1' and hr_busy = '0') or
                   (hyperram_selected = '0' and sd_busy = '0')) then
                assert G_SDRAM or ram_hyperram_i = '1'
                    report "SDRAM selected on a HyperRAM-only build" severity failure;
                if G_SDRAM then
                    hyperram_selected <= ram_hyperram_i;
                end if;
            end if;
        end if;
    end process;
    hr_rd <= cache_mem_rd and hyperram_selected and not backend_changing and not amiga_reset;
    sd_rd <= cache_mem_rd and not hyperram_selected and not backend_changing and not amiga_reset;
    hr_we <= mem_we when hyperram_selected = '1' and backend_changing = '0' else "00";
    sd_we <= mem_we when hyperram_selected = '0' and backend_changing = '0' else "00";
    mem_dout <= hr_dout when hyperram_selected = '1' else sd_dout;
    mem_valid <= hr_valid when hyperram_selected = '1' else sd_valid;
    mem_busy <= '1' when backend_changing = '1' else
                hr_busy when hyperram_selected = '1' else sd_busy;
    slow_sel <= '1' when main_ram_addr(22 downto 20) = "100" or
                         (hyperram_selected = '0' and main_ram_addr(22 downto 19) = "1010") else '0';
    ram_sel <= '1' when main_ram_addr(22 downto 21) = "00" or slow_sel = '1' else '0';
    rom_sel <= '1' when main_ram_addr(22 downto 19) = "1111" else '0';

    -- Preserve all four Chip banks and up to three Slow banks. Avalon addresses count words.
    ram_addr <= '1' & main_ram_addr(20 downto 1) when slow_sel = '1'
                else '0' & main_ram_addr(20 downto 1);
    ram_we <= (not main_ram_bhe_n & not main_ram_ble_n)
              when ram_sel = '1' and main_ram_we_n = '0' and
                   amiga_reset = '0' and scrub_active = '0' else "00";

    process(main_clk)
    begin
        if rising_edge(main_clk) then
            assert not (amiga_reset = '0' and hyperram_selected = '1' and
                        main_ram_addr(22 downto 19) = "1010" and
                        (main_ram_rd = '1' or main_ram_we_n = '0'))
                report "The third Slow RAM bank requires the SDRAM backend" severity failure;
            if rom_sel = '1' then
                rd_rom <= '1';
            elsif ram_sel = '1' then
                rd_rom <= '0';
            end if;
        end if;
    end process;
    -- SDRAM burst length four wraps within its aligned four-word group.
    -- Cached reads use four parallel word banks; bypass reads gather serially.
    wide_request <= '1' when ram_sel = '1' and slow_sel = '0' and
                             main_ram_rd = '1' and main_ram_we_n = '1' and main_ram_dma = '1' and
                             main_ram_fetch_words /= "00" and amiga_reset = '0' and scrub_active = '0'
                    else '0';
    wide_match <= '1' when wide_state /= W_IDLE and wide_addr = ram_addr and
                           wide_count = unsigned(main_ram_fetch_words) else '0';
    cache_extra <= cache_dout4(47 downto 32) & x"00000000" when main_ram_fetch_words = "01"
                   else cache_dout4(47 downto 0);
    wide_ready <= '1' when wide_state = W_DONE and wide_match = '1' else
                  '1' when wide_state = W_IDLE and cache_wide_valid = '1' else '0';
    cache_addr <= wide_addr(C_WORD_ADDR_W-1 downto 2) &
                  std_logic_vector(unsigned(wide_addr(1 downto 0)) + wide_index)
                  when wide_request = '1' and wide_match = '1' and wide_state = W_READ
                  else ram_addr;
    cache_req <= '0' when wide_request = '1' and wide_state = W_DONE and wide_match = '1' else
                 ram_sel and not scrub_active and not amiga_reset;
    cache_rd <= main_ram_rd and cache_req;
    process(main_clk)
        variable next_data : std_logic_vector(47 downto 0);
    begin
        if rising_edge(main_clk) then
            if amiga_reset = '1' then
                wide_state <= W_IDLE;
                wide_index <= (others => '0');
                wide_first <= (others => '0');
                wide_work <= (others => '0');
                wide_data <= (others => '0');
            elsif wide_request = '0' then
                wide_state <= W_IDLE;
            elsif wide_state = W_IDLE and not BYPASS_CHIP_RAM_CACHE then
                assert main_ram_fetch_words = "01" or main_ram_fetch_words = "11"
                    report "AGA fetch must request two or four words" severity failure;
                if cache_wide_valid = '1' then
                    wide_addr <= ram_addr;
                    wide_count <= unsigned(main_ram_fetch_words);
                    wide_first <= cache_dout4(63 downto 48);
                    wide_data <= cache_extra;
                    wide_state <= W_DONE;
                end if;
            elsif wide_match = '0' then
                assert main_ram_fetch_words = "01" or main_ram_fetch_words = "11"
                    report "AGA fetch must request two or four words" severity failure;
                if BYPASS_CHIP_RAM_CACHE then
                    wide_addr <= ram_addr;
                    wide_count <= unsigned(main_ram_fetch_words);
                    wide_index <= (others => '0');
                    wide_work <= (others => '0');
                    wide_state <= W_READ;
                else
                    wide_state <= W_IDLE;
                end if;
            elsif wide_state = W_READ and cache_valid = '1' and cache_waitrequest = '0' then
                next_data := wide_work;
                if wide_index = 0 then
                    wide_first <= cache_dout;
                else
                    next_data(63 - 16 * to_integer(wide_index) downto
                              48 - 16 * to_integer(wide_index)) := cache_dout;
                end if;
                wide_work <= next_data;
                if wide_index = wide_count then
                    wide_data <= next_data;
                    wide_state <= W_DONE;
                else
                    wide_index <= wide_index + 1;
                end if;
            end if;
        end if;
    end process;
    main_ram_chip48 <= cache_extra when wide_request = '1' and wide_state = W_IDLE and wide_ready = '1' else wide_data;
    main_ram_rddata <= kick_dout_a when rd_rom = '1' else
                       cache_dout4(63 downto 48) when wide_request = '1' and wide_state = W_IDLE and wide_ready = '1' else
                       wide_first when wide_request = '1' else cache_dout;
    ram_waitrequest_o <= '1' when ram_sel = '1' and scrub_active = '1' else
                         not wide_ready when wide_request = '1' else
                         cache_waitrequest when ram_sel = '1' else '0';
    ram_valid_o <= '0' when ram_sel = '1' and scrub_active = '1' else
                   wide_ready when wide_request = '1' else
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
    mem_din  <= (others => '0') when scrub_active = '1' else cache_mem_din;

    chip_cache_inst : entity work.chip_ram_cache3
        generic map (
             WORD_ADDR_W => C_WORD_ADDR_W
            ,LINE_OFFSET_W => 4
            ,INDEX_W => 13
        )
        port map (
             clk                => main_clk
            ,reset              => amiga_reset
            ,cache_bypass       => '1' when BYPASS_CHIP_RAM_CACHE else '0'
            ,chip_req           => cache_req
            ,chip_addr          => cache_addr
            ,chip_rd            => cache_rd
            ,chip_we            => ram_we
            ,chip_din           => main_ram_wrdata
            ,chip_dma           => main_ram_dma
            ,chip_dout          => cache_dout
            ,chip_dout4         => cache_dout4
            ,chip_wide_count    => main_ram_fetch_words
            ,chip_wide_valid    => cache_wide_valid
            ,chip_hit           => open
            ,chip_waitrequest   => cache_waitrequest
            ,chip_valid         => cache_valid
            ,mem_rd             => cache_mem_rd
            ,mem_we             => cache_mem_we
            ,mem_addr           => cache_mem_addr
            ,mem_rd_addr        => cache_mem_rd_addr
            ,mem_rd_burstcount  => cache_mem_burstcount
            ,mem_din            => cache_mem_din
            ,mem_dout           => mem_dout
            ,mem_rd_valid       => mem_valid
            ,mem_busy           => mem_busy
        );

    chip_hyperram : entity work.ramctrl_hyperram
        generic map (
             WORD_ADDR_W => C_WORD_ADDR_W
            ,G_BASE_ADDRESS => x"00" & C_HMAP_MACHINE_RAM(11 downto 0) & x"000"
        )
        port map (
             sysclk                 => main_clk
            ,sys_reset_i            => m2m_reset_i
            ,sys_rd                 => hr_rd
            ,sys_we                 => hr_we
            ,sys_addr               => mem_addr
            ,sys_rd_addr            => cache_mem_rd_addr
            ,sys_rd_burstcount      => cache_mem_burstcount
            ,sys_din                => mem_din
            ,sys_dout               => hr_dout
            ,sys_rd_valid           => hr_valid
            ,sys_busy               => hr_busy
            ,write_accepted_o       => open
            ,hr_clk_i               => hr_clk_i
            ,hr_rst_i               => hr_rst_i
            ,hr_avm_write_o         => chip_avm_write_o
            ,hr_avm_read_o          => chip_avm_read_o
            ,hr_avm_address_o       => chip_avm_address_o
            ,hr_avm_writedata_o     => chip_avm_writedata_o
            ,hr_avm_byteenable_o    => chip_avm_byteenable_o
            ,hr_avm_burstcount_o    => chip_avm_burstcount_o
            ,hr_avm_readdata_i      => chip_avm_readdata_i
            ,hr_avm_readdatavalid_i => chip_avm_readdatavalid_i
            ,hr_avm_waitrequest_i   => chip_avm_waitrequest_i
        );

    gen_sdram : if G_SDRAM generate
        signal fifo_reset   : std_logic;
        signal avm_write, avm_read, avm_wait, avm_valid : std_logic;
        signal avm_address  : std_logic_vector(31 downto 0);
        signal avm_writedata, avm_readdata : std_logic_vector(15 downto 0);
        signal avm_be       : std_logic_vector(1 downto 0);
        signal avm_burst    : std_logic_vector(7 downto 0);
        signal ctrl_write, ctrl_read, ctrl_wait, ctrl_valid : std_logic;
        signal ctrl_address : std_logic_vector(31 downto 0);
        signal ctrl_writedata, ctrl_readdata : std_logic_vector(15 downto 0);
        signal ctrl_be      : std_logic_vector(1 downto 0);
        signal ctrl_burst   : std_logic_vector(7 downto 0);
    begin
        i_fifo_reset : xpm_cdc_sync_rst
            generic map (INIT_SYNC_FF => 1)
            port map (
                 src_rst    => m2m_reset_i or sdram_rst_i
                ,dest_clk   => sdram_clk_i, dest_rst => fifo_reset
            );
        -- Reuse the ordered Avalon CDC adapter; SDRAM starts at word zero.
        i_sdram_cdc : entity work.ramctrl_hyperram
            generic map (WORD_ADDR_W => C_WORD_ADDR_W, G_BASE_ADDRESS => x"00000000")
            port map (
                 sysclk                 => main_clk
                ,sys_reset_i            => m2m_reset_i
                ,sys_rd                 => sd_rd
                ,sys_we                 => sd_we
                ,sys_addr               => mem_addr
                ,sys_rd_addr            => cache_mem_rd_addr
                ,sys_rd_burstcount      => cache_mem_burstcount
                ,sys_din                => mem_din
                ,sys_dout               => sd_dout
                ,sys_rd_valid           => sd_valid
                ,sys_busy               => sd_busy
                ,write_accepted_o       => open
                ,hr_clk_i               => sdram_clk_i
                ,hr_rst_i               => fifo_reset
                ,hr_avm_write_o         => avm_write
                ,hr_avm_read_o          => avm_read
                ,hr_avm_address_o       => avm_address
                ,hr_avm_writedata_o     => avm_writedata
                ,hr_avm_byteenable_o    => avm_be
                ,hr_avm_burstcount_o    => avm_burst
                ,hr_avm_readdata_i      => avm_readdata
                ,hr_avm_readdatavalid_i => avm_valid
                ,hr_avm_waitrequest_i   => avm_wait
            );
        i_burst_bridge : entity work.avm_sdram_bridge
            port map (
                 clk_i              => sdram_clk_i
                ,rst_i              => fifo_reset
                ,s_write_i          => avm_write
                ,s_read_i           => avm_read
                ,s_address_i        => avm_address
                ,s_writedata_i      => avm_writedata
                ,s_byteenable_i     => avm_be
                ,s_burstcount_i     => avm_burst
                ,s_waitrequest_o    => avm_wait
                ,s_readdata_o       => avm_readdata
                ,s_readdatavalid_o  => avm_valid
                ,m_write_o          => ctrl_write
                ,m_read_o           => ctrl_read
                ,m_address_o        => ctrl_address
                ,m_writedata_o      => ctrl_writedata
                ,m_byteenable_o     => ctrl_be
                ,m_burstcount_o     => ctrl_burst
                ,m_waitrequest_i    => ctrl_wait
                ,m_readdata_i       => ctrl_readdata
                ,m_readdatavalid_i  => ctrl_valid
            );
        i_sdram : entity work.sdram
            port map (
                 clk_i                  => sdram_clk_i
                ,sample_clk_i           => sdram_sample_clk_i
                ,rst_i                  => sdram_rst_i
                ,avm_write_i            => ctrl_write
                ,avm_read_i             => ctrl_read
                ,avm_address_i          => ctrl_address
                ,avm_writedata_i        => ctrl_writedata
                ,avm_byteenable_i       => ctrl_be
                ,avm_burstcount_i       => ctrl_burst
                ,avm_waitrequest_o      => ctrl_wait
                ,avm_readdata_o         => ctrl_readdata
                ,avm_readdatavalid_o    => ctrl_valid
                ,sdram_a_o              => sdram_o.a
                ,sdram_ba_o             => sdram_o.ba
                ,sdram_cas_n_o          => sdram_o.cas_n
                ,sdram_cke_o            => sdram_o.cke
                ,sdram_clk_o            => sdram_o.clk
                ,sdram_cs_n_o           => sdram_o.cs_n
                ,sdram_dq_in_i          => sdram_dq_i
                ,sdram_dqmh_o           => sdram_o.dqmh
                ,sdram_dqml_o           => sdram_o.dqml
                ,sdram_dq_oe_n_o        => sdram_o.dq_oe_n
                ,sdram_dq_out_o         => sdram_o.dq_out
                ,sdram_ras_n_o          => sdram_o.ras_n
                ,sdram_we_n_o           => sdram_o.we_n
            );
    end generate;
    gen_no_sdram : if not G_SDRAM generate
        sdram_o <= C_SDRAM_IDLE;
        sd_dout <= (others => '0');
        sd_valid <= '0';
        sd_busy <= '1';
    end generate;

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
             MEMORY_SIZE_BITS => 512 * 1024 * 8
            ,ADDR_WIDTH => 18
            ,DATA_WIDTH => 16
        )
        port map (
             main_clk           => main_clk
            ,main_ram_addr_i    => kick_addr
            ,kick_dout_a        => kick_dout_a
            ,qnice_clk_i        => qnice_clk_i
            ,qnice_dev_addr_i   => qnice_dev_addr_i(18 downto 1)
            ,kick_we_b          => kick_we
            ,kick_din_b         => kick_din
            ,kick_dout_b        => kick_dout_b
        );
end architecture;
