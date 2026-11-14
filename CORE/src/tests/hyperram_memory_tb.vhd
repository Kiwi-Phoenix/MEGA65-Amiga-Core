library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.globals.all;

entity hyperram_memory_tb is
    generic (G_BYPASS : boolean := false);
end entity;

architecture test of hyperram_memory_tb is
    signal clk : std_logic := '0';
    signal hr_clk : std_logic := '0';
    signal qclk : std_logic := '0';
    signal reset, local_reset : std_logic := '1';
    signal addr : std_logic_vector(22 downto 1) := (others => '0');
    signal din, dout : std_logic_vector(15 downto 0);
    signal we_n, bhe_n, ble_n : std_logic := '1';
    signal rd, dma : std_logic := '0';
    signal busy, valid : std_logic;
    signal scrub : std_logic := '0';
    signal scrub_addr : std_logic_vector(17 downto 0) := (others => '0');
    signal qce, qwe : std_logic := '0';
    signal qaddr : std_logic_vector(27 downto 0) := (others => '0');
    signal qdin, qdout : std_logic_vector(15 downto 0);
    signal ram_write, ram_read, ram_valid, ram_wait : std_logic;
    signal ram_address : std_logic_vector(31 downto 0);
    signal ram_din, ram_dout : std_logic_vector(15 downto 0);
    signal ram_be : std_logic_vector(1 downto 0);
    signal ram_burst : std_logic_vector(7 downto 0);
    signal av_write, av_read, av_valid, av_wait : std_logic;
    signal av_address : std_logic_vector(31 downto 0);
    signal av_din, av_dout : std_logic_vector(15 downto 0);
    signal av_be : std_logic_vector(1 downto 0);
    signal av_burst : std_logic_vector(7 downto 0);
    signal floppy_read : std_logic := '0';
    signal floppy_wait, floppy_valid : std_logic;
    signal floppy_dout : std_logic_vector(15 downto 0);
    signal block_hr : std_logic := '0';
    signal chip_end_written, slow_end_written : boolean := false;
    signal write_count, read_count, floppy_count : natural := 0;
    constant C_BASE : natural := to_integer(unsigned(C_HMAP_MACHINE_RAM)) * 4096;
begin
    clk <= not clk after 17.621 ns;
    hr_clk <= not hr_clk after 5 ns;
    qclk <= not qclk after 10 ns;
    dut : entity work.amiga_ram_xpm
        generic map (BYPASS_CHIP_RAM_CACHE => G_BYPASS)
        port map (
            main_clk => clk, amiga_reset => local_reset,
            main_ram_addr => addr, main_ram_wrdata => din, main_ram_we_n => we_n,
            main_ram_rd => rd, main_ram_dma => dma, main_ram_bhe_n => bhe_n,
            main_ram_ble_n => ble_n, main_ram_rddata => dout,
            amiga_chip_scrub_addr => scrub_addr, amiga_chip_scrub => scrub,
            ram_waitrequest_o => busy, ram_valid_o => valid,
            m2m_reset_i => reset, hr_clk_i => hr_clk, hr_rst_i => reset,
            chip_avm_write_o => ram_write, chip_avm_read_o => ram_read,
            chip_avm_address_o => ram_address, chip_avm_writedata_o => ram_din,
            chip_avm_byteenable_o => ram_be, chip_avm_burstcount_o => ram_burst,
            chip_avm_readdata_i => ram_dout, chip_avm_readdatavalid_i => ram_valid,
            chip_avm_waitrequest_i => ram_wait,
            qnice_clk_i => qclk, qnice_rst_i => reset, qnice_dev_ce_i => qce,
            qnice_dev_we_i => qwe, qnice_dev_id_i => C_DEV_AMIGA_KICK,
            qnice_dev_addr_i => qaddr, qnice_dev_data_i => qdin, qnice_dev_data_o => qdout
        );
    arbiter : entity work.avm_arbit
        generic map (G_PREFER_SWAP => false, G_ADDRESS_SIZE => 32, G_DATA_SIZE => 16)
        port map (
            clk_i => hr_clk, rst_i => reset,
            s0_avm_write_i => '0', s0_avm_read_i => floppy_read,
            s0_avm_address_i => x"00100000", s0_avm_writedata_i => x"0000",
            s0_avm_byteenable_i => "11", s0_avm_burstcount_i => x"10",
            s0_avm_readdata_o => floppy_dout, s0_avm_readdatavalid_o => floppy_valid,
            s0_avm_waitrequest_o => floppy_wait,
            s1_avm_write_i => ram_write, s1_avm_read_i => ram_read,
            s1_avm_address_i => ram_address, s1_avm_writedata_i => ram_din,
            s1_avm_byteenable_i => ram_be, s1_avm_burstcount_i => ram_burst,
            s1_avm_readdata_o => ram_dout, s1_avm_readdatavalid_o => ram_valid,
            s1_avm_waitrequest_o => ram_wait,
            m_avm_write_o => av_write, m_avm_read_o => av_read,
            m_avm_address_o => av_address, m_avm_writedata_o => av_din,
            m_avm_byteenable_o => av_be, m_avm_burstcount_o => av_burst,
            m_avm_readdata_i => av_dout, m_avm_readdatavalid_i => av_valid,
            m_avm_waitrequest_i => av_wait
        );

    memory_model : process(hr_clk)
        type memory_t is array(0 to 3 * 1024 * 1024 / 2 - 1) of std_logic_vector(15 downto 0);
        variable memory : memory_t := (others => x"0000");
        variable left_words : natural := 0;
        variable response_addr : natural := 0;
        variable delay : natural := 0;
        variable cycle : natural := 0;
        variable index : natural;
        variable held : boolean := false;
        variable held_command : std_logic_vector(59 downto 0);
    begin
        if rising_edge(hr_clk) then
            av_valid <= '0';
            cycle := cycle + 1;
            if reset = '1' then
                left_words := 0;
                held := false;
            else
                if held then
                    assert (av_write & av_read & av_address & av_din & av_be & av_burst) = held_command
                        report "Avalon command changed under backpressure" severity failure;
                end if;
                held := (av_write = '1' or av_read = '1') and av_wait = '1';
                held_command := av_write & av_read & av_address & av_din & av_be & av_burst;
                assert not (av_write = '1' and av_read = '1')
                    report "Simultaneous Avalon read and write" severity failure;
                if av_wait = '0' and av_write = '1' then
                    index := to_integer(unsigned(av_address));
                    assert index >= C_BASE and index < C_BASE + memory'length
                        report "Machine write outside reserved aperture" severity failure;
                    if index = C_BASE + 16#0FFFFF# then chip_end_written <= true; end if;
                    if index = C_BASE + 16#17FFFF# then slow_end_written <= true; end if;
                    index := index - C_BASE;
                    if av_be(0) = '1' then memory(index)(7 downto 0) := av_din(7 downto 0); end if;
                    if av_be(1) = '1' then memory(index)(15 downto 8) := av_din(15 downto 8); end if;
                    write_count <= write_count + 1;
                elsif av_wait = '0' and av_read = '1' then
                    assert left_words = 0 report "Overlapping downstream reads" severity failure;
                    response_addr := to_integer(unsigned(av_address));
                    left_words := to_integer(unsigned(av_burst));
                    delay := 23;
                    if response_addr >= C_BASE then read_count <= read_count + 1; end if;
                end if;
                if left_words /= 0 then
                    if delay /= 0 then
                        delay := delay - 1;
                    elsif cycle mod 3 /= 0 then
                        if response_addr >= C_BASE then
                            assert response_addr < C_BASE + memory'length
                                report "Read burst crossed machine aperture" severity failure;
                            av_dout <= memory(response_addr - C_BASE);
                        else
                            av_dout <= x"F00D";
                        end if;
                        av_valid <= '1';
                        response_addr := response_addr + 1;
                        left_words := left_words - 1;
                    end if;
                end if;
            end if;
            if block_hr = '1' or left_words /= 0 or cycle mod 7 < 3 then
                av_wait <= '1';
            else
                av_wait <= '0';
            end if;
        end if;
    end process;
    process(hr_clk)
    begin
        if rising_edge(hr_clk) and floppy_valid = '1' then
            assert floppy_dout = x"F00D" report "Machine response leaked to floppy master" severity failure;
            floppy_count <= floppy_count + 1;
        end if;
    end process;

    stimulus : process
        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;
        procedure write_word(byte_address : natural; value : std_logic_vector(15 downto 0);
                             enables : std_logic_vector(1 downto 0) := "11") is
        begin
            wait until falling_edge(clk);
            addr <= std_logic_vector(to_unsigned(byte_address / 2, addr'length));
            din <= value;
            bhe_n <= not enables(1); ble_n <= not enables(0); we_n <= '0';
            tick;
            for n in 0 to 10000 loop
                exit when busy = '0';
                tick;
                assert n < 10000 report "Write timed out" severity failure;
            end loop;
            for n in 1 to 4 loop tick; end loop;
            we_n <= '1'; bhe_n <= '1'; ble_n <= '1';
            tick;
        end procedure;
        procedure read_word(byte_address : natural; expected : std_logic_vector(15 downto 0);
                            release_bus : boolean := true) is
        begin
            wait until falling_edge(clk);
            addr <= std_logic_vector(to_unsigned(byte_address / 2, addr'length));
            rd <= '1';
            tick;
            for n in 0 to 10000 loop
                exit when valid = '1' and busy = '0';
                tick;
                assert n < 10000 report "Read timed out" severity failure;
            end loop;
            assert dout = expected report "Wrong read at byte " & integer'image(byte_address) &
                ": got " & to_hstring(dout) & ", expected " & to_hstring(expected) severity failure;
            if release_bus then rd <= '0'; tick; end if;
        end procedure;
        procedure rom_byte(byte_address : natural; value : std_logic_vector(7 downto 0)) is
        begin
            wait until falling_edge(qclk);
            qaddr <= std_logic_vector(to_unsigned(byte_address, qaddr'length));
            qdin <= x"00" & value; qce <= '1'; qwe <= '1';
            wait until rising_edge(qclk);
            wait until falling_edge(qclk);
            qce <= '0'; qwe <= '0';
        end procedure;
        variable before_reads, before_writes : natural;
    begin
        wait for 300 ns;
        reset <= '0'; local_reset <= '0';
        wait for 200 us;
        write_word(16#000000#, x"1234");
        write_word(16#400000#, x"ABCD");
        write_word(16#07FFFE#, x"5678");
        write_word(16#47FFFE#, x"DEF0");
        read_word(16#000000#, x"1234");
        read_word(16#400000#, x"ABCD");
        read_word(16#07FFFE#, x"5678");
        read_word(16#47FFFE#, x"DEF0");
        write_word(16#000000#, x"AA00", "10");
        write_word(16#400000#, x"0055", "01");
        read_word(16#000000#, x"AA34");
        read_word(16#400000#, x"AB55");
        before_writes := write_count;
        write_word(16#000040#, x"9876");
        wait for 5 us;
        assert write_count = before_writes + 1 report "Held write was duplicated" severity failure;

        before_reads := read_count;
        read_word(16#000040#, x"9876", false);
        for n in 1 to 8 loop tick; end loop;
        assert read_count = before_reads + 1 or (not G_BYPASS and read_count = before_reads)
            report "Held read was duplicated" severity failure;
        dma <= '1';
        read_word(16#400000#, x"AB55", false);
        read_word(16#000000#, x"AA34");
        dma <= '0';

        -- Keep the competing floppy request asserted until the arbiter accepts it.
        wait until falling_edge(hr_clk);
        floppy_read <= '1';
        loop
            wait until rising_edge(hr_clk);
            exit when floppy_wait = '0';
        end loop;
        floppy_read <= '0';
        read_word(16#400040#, x"0000");
        wait for 2 us;
        assert floppy_count = 16 report "Floppy burst lost or misrouted" severity failure;

        -- Fill the command FIFO, then queue a read while the downstream slave is blocked.
        block_hr <= '1';
        for n in 0 to 15 loop
            write_word(16#000100# + n * 2, std_logic_vector(to_unsigned(n + 1, 16)));
        end loop;
        wait until falling_edge(clk);
        addr <= std_logic_vector(to_unsigned(16#000100# / 2, addr'length)); rd <= '1';
        for n in 1 to 50 loop tick; end loop;
        assert busy = '1' and valid = '0' report "Blocked read incorrectly completed" severity failure;
        block_hr <= '0';
        read_word(16#000100#, x"0001");

        -- Force actual FIFO saturation and retain the stalled write until space returns.
        wait for 5 us;
        before_writes := write_count;
        block_hr <= '1', '0' after 20 us;
        for n in 0 to 39 loop
            write_word(16#000200# + n * 2, std_logic_vector(to_unsigned(n + 256, 16)));
        end loop;
        wait for 10 us;
        assert write_count = before_writes + 40 report "Saturated FIFO lost or duplicated writes" severity failure;
        for n in 0 to 39 loop
            read_word(16#000200# + n * 2, std_logic_vector(to_unsigned(n + 256, 16)));
        end loop;

        -- Local reset must preserve backing RAM and drain an in-flight fill before new reads.
        write_word(16#000004#, x"1111"); write_word(16#000006#, x"2222");
        block_hr <= '1';
        wait until falling_edge(clk);
        addr <= std_logic_vector(to_unsigned(16#000800# / 2, addr'length)); rd <= '1';
        for n in 1 to 20 loop tick; end loop;
        local_reset <= '1'; rd <= '0';
        scrub <= '1'; scrub_addr <= std_logic_vector(to_unsigned(2, 18)); tick;
        scrub_addr <= std_logic_vector(to_unsigned(3, 18)); tick;
        scrub <= '0'; tick;
        local_reset <= '0';
        for n in 1 to 20 loop tick; end loop;
        block_hr <= '0';
        wait for 200 us;
        read_word(16#000004#, x"0000"); read_word(16#000006#, x"0000");
        read_word(16#400000#, x"AB55");

        -- Every 512 KB bank must retain its own first/last words, including across eviction.
        for bank in 0 to 5 loop
            if bank < 4 then
                write_word(bank * 16#80000#, std_logic_vector(to_unsigned(16#1000# + bank, 16)));
                write_word(bank * 16#80000# + 16#7FFFE#, std_logic_vector(to_unsigned(16#2000# + bank, 16)));
            else
                write_word(16#400000# + (bank - 4) * 16#80000#, std_logic_vector(to_unsigned(16#1000# + bank, 16)));
                write_word(16#400000# + (bank - 4) * 16#80000# + 16#7FFFE#, std_logic_vector(to_unsigned(16#2000# + bank, 16)));
            end if;
        end loop;
        wait for 10 us;
        assert chip_end_written and slow_end_written
            report "Machine RAM did not reach both the 2 MB Chip and 1 MB Slow endpoints" severity failure;
        local_reset <= '1'; tick; local_reset <= '0';
        wait for 200 us;
        for bank in 0 to 5 loop
            if bank < 4 then
                read_word(bank * 16#80000#, std_logic_vector(to_unsigned(16#1000# + bank, 16)));
                read_word(bank * 16#80000# + 16#7FFFE#, std_logic_vector(to_unsigned(16#2000# + bank, 16)));
            else
                read_word(16#400000# + (bank - 4) * 16#80000#, std_logic_vector(to_unsigned(16#1000# + bank, 16)));
                read_word(16#400000# + (bank - 4) * 16#80000# + 16#7FFFE#, std_logic_vector(to_unsigned(16#2000# + bank, 16)));
            end if;
        end loop;
        -- Exercise every word-address bit and distinguish the upper Chip and Slow byte lanes.
        for bit_index in 1 to 20 loop
            write_word(2**bit_index, std_logic_vector(to_unsigned(16#3000# + bit_index, 16)));
        end loop;
        for bit_index in 1 to 19 loop
            write_word(16#400000# + 2**bit_index, std_logic_vector(to_unsigned(16#4000# + bit_index, 16)));
        end loop;
        for bit_index in 1 to 20 loop
            read_word(2**bit_index, std_logic_vector(to_unsigned(16#3000# + bit_index, 16)));
        end loop;
        for bit_index in 1 to 19 loop
            read_word(16#400000# + 2**bit_index, std_logic_vector(to_unsigned(16#4000# + bit_index, 16)));
        end loop;
        write_word(16#1FFFFE#, x"AA00", "10");
        write_word(16#4FFFFE#, x"00BB", "01");
        read_word(16#1FFFFE#, x"AA03");
        read_word(16#4FFFFE#, x"20BB");
        dma <= '1';
        read_word(16#080000#, x"3013", false);
        read_word(16#100000#, x"3014", false);
        read_word(16#180000#, x"1003");
        dma <= '0';

        -- The power-on splash is initialized before any QNICE ROM write.
        read_word(16#780000#, x"0007");
        read_word(16#780002#, x"FF00");
        read_word(16#780004#, x"00F8");
        read_word(16#780006#, x"0008");
        rom_byte(0, x"12"); rom_byte(1, x"34");
        rom_byte(262142, x"56"); rom_byte(262143, x"78");
        wait for 1 us;
        read_word(16#780000#, x"1234"); read_word(16#7C0000#, x"1234");
        read_word(16#7BFFFE#, x"5678"); read_word(16#7FFFFE#, x"5678");
        rom_byte(262144, x"AB"); rom_byte(262145, x"CD");
        rom_byte(524286, x"DE"); rom_byte(524287, x"F0");
        wait for 1 us;
        read_word(16#780000#, x"1234"); read_word(16#7C0000#, x"ABCD");
        read_word(16#7FFFFE#, x"DEF0");
        -- Reload a smaller ROM; the previously populated upper half must mirror again.
        rom_byte(0, x"98"); rom_byte(1, x"76"); wait for 1 us;
        read_word(16#7C0000#, x"9876");
        report "PASS: HyperRAM mapping (2 MB Chip + 1 MB Slow), byte lanes, cache/bypass, CDC, arbitration, reset/scrub and ROM sizing";
        finish;
    end process;
    process
    begin
        wait for 3 ms;
        assert false report "Testbench watchdog expired" severity failure;
    end process;
end architecture;

entity hyperram_memory_bypass_tb is
end entity;

architecture test of hyperram_memory_bypass_tb is
begin
    testbench : entity work.hyperram_memory_tb
        generic map (G_BYPASS => true);
end architecture;
