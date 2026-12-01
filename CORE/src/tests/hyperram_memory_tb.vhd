library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.globals.all;
use work.sdram_pkg.all;

entity hyperram_memory_tb is
    -- Adverse R6 read corners include FPGA I/O delays and relative clock skew.
    generic (G_BYPASS : boolean := false; G_SDRAM : boolean := false;
             G_SDRAM_DATA_DELAY : time := 5.7 ns;
             G_SDRAM_CLOCK_DELAY : time := 2.772 ns;
             G_SDRAM_INPUT_DELAY : time := 1.456 ns;
             G_SDRAM_SAMPLE_SKEW : time := -0.9 ns);
end entity;

architecture test of hyperram_memory_tb is
    signal clk : std_logic := '0';
    signal hr_clk : std_logic := '0';
    signal qclk : std_logic := '0';
    signal sd_clk : std_logic := '0';
    signal sd_sample_clk : std_logic := '0';
    signal sd_dq : std_logic_vector(15 downto 0);
    signal sd_dq_input : std_logic_vector(15 downto 0);
    signal sd_pin_clk : std_logic;
    signal sd_out : sdram_output_t;
    signal use_hyperram : std_logic := '1';
    signal reset, local_reset : std_logic := '1';
    signal addr : std_logic_vector(22 downto 1) := (others => '0');
    signal din, dout : std_logic_vector(15 downto 0);
    signal we_n, bhe_n, ble_n : std_logic := '1';
    signal rd, dma : std_logic := '0';
    signal fetch_words : std_logic_vector(1 downto 0) := "00";
    signal chip48 : std_logic_vector(47 downto 0);
    signal busy, valid : std_logic;
    signal phase_clk7, phase_clk7n : std_logic;
    signal bus_hold : std_logic;
    signal held_cycles : natural := 0;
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
    signal main_cycles : natural := 0;
    signal sdram_read_count : natural := 0;
    constant C_BASE : natural := to_integer(unsigned(C_HMAP_MACHINE_RAM)) * 4096;
begin
    clk <= not clk after 17.621 ns;
    hr_clk <= not hr_clk after 5 ns;
    qclk <= not qclk after 10 ns;
    sd_clk <= not sd_clk after 4 ns;
    sd_sample_clk <= transport sd_clk after 3 ns + G_SDRAM_SAMPLE_SKEW;
    sd_pin_clk <= transport sd_out.clk after G_SDRAM_CLOCK_DELAY;
    sd_dq_input <= transport sd_dq after G_SDRAM_INPUT_DELAY;
    process(clk)
    begin
        if rising_edge(clk) then
            main_cycles <= main_cycles + 1;
            if bus_hold = '1' then held_cycles <= held_cycles + 1; end if;
        end if;
    end process;
    bus_clock : entity work.Amiga_Clk
        port map (
            clk_28 => clk, reset_n => not local_reset,
            ram_waitrequest_i => busy, ram_valid_i => valid, ram_dma_i => dma,
            clk7_en => phase_clk7, clk7n_en => phase_clk7n,
            c1 => open, c3 => open, cck => open, eclk => open, hold_o => bus_hold
        );
    process(clk)
    begin
        if rising_edge(clk) and local_reset = '0' and phase_clk7 = '1' and
           rd = '1' and dma = '1' and fetch_words /= "00" then
            assert valid = '1' and busy = '0'
                report "Amiga data phase consumed an incomplete wide fetch" severity failure;
        end if;
    end process;
    dut : entity work.amiga_ram_xpm
        generic map (BYPASS_CHIP_RAM_CACHE => G_BYPASS, G_SDRAM => G_SDRAM)
        port map (
            main_clk => clk, amiga_reset => local_reset,
            main_ram_addr => addr, main_ram_wrdata => din, main_ram_we_n => we_n,
            main_ram_rd => rd, main_ram_dma => dma, main_ram_bhe_n => bhe_n,
            main_ram_fetch_words => fetch_words, main_ram_chip48 => chip48,
            main_ram_ble_n => ble_n, main_ram_rddata => dout,
            amiga_chip_scrub_addr => scrub_addr, amiga_chip_scrub => scrub,
            ram_waitrequest_o => busy, ram_valid_o => valid,
            m2m_reset_i => reset, hr_clk_i => hr_clk, hr_rst_i => reset,
            ram_hyperram_i => use_hyperram, sdram_clk_i => sd_clk,
            sdram_sample_clk_i => sd_sample_clk,
            sdram_rst_i => reset, sdram_dq_i => sd_dq_input, sdram_o => sd_out,
            chip_avm_write_o => ram_write, chip_avm_read_o => ram_read,
            chip_avm_address_o => ram_address, chip_avm_writedata_o => ram_din,
            chip_avm_byteenable_o => ram_be, chip_avm_burstcount_o => ram_burst,
            chip_avm_readdata_i => ram_dout, chip_avm_readdatavalid_i => ram_valid,
            chip_avm_waitrequest_i => ram_wait,
            qnice_clk_i => qclk, qnice_rst_i => reset, qnice_dev_ce_i => qce,
            qnice_dev_we_i => qwe, qnice_dev_id_i => C_DEV_AMIGA_KICK,
            qnice_dev_addr_i => qaddr, qnice_dev_data_i => qdin, qnice_dev_data_o => qdout
        );
    gen_sdram_model : if G_SDRAM generate
        process
        begin
            wait until rising_edge(sd_pin_clk);
            if sd_out.cs_n = '0' and sd_out.ras_n = '1' and
               sd_out.cas_n = '0' and sd_out.we_n = '1' then
                -- CL3 launches at n+2; "valid by n+3" is not a third-cycle launch.
                wait for 2 * 8 ns + G_SDRAM_DATA_DELAY + 1 ps;
                assert not is_x(sd_dq)
                    report "SDRAM model missed the datasheet CL3 first-data window" severity failure;
            end if;
        end process;
        process(sd_pin_clk)
            variable last_refresh : time := 0 ns;
        begin
            if rising_edge(sd_pin_clk) then
                if reset = '1' then
                    last_refresh := 0 ns;
                elsif sd_out.cs_n = '0' and sd_out.ras_n = '0' and
                      sd_out.cas_n = '0' and sd_out.we_n = '1' then
                    assert last_refresh = 0 ns or now - last_refresh <= 7812.5 ns
                        report "Native SDRAM burst delayed refresh beyond 64 ms / 8192" severity failure;
                    last_refresh := now;
                end if;
                if sd_out.cs_n = '0' and sd_out.ras_n = '1' and
                   sd_out.cas_n = '0' and sd_out.we_n = '1' then
                    sdram_read_count <= sdram_read_count + 1;
                end if;
            end if;
        end process;
        gen_dq : for i in sd_dq'range generate
            sd_dq(i) <= sd_out.dq_out(i) when sd_out.dq_oe_n(i) = '0' else 'Z';
        end generate;
        model : entity work.sdram_sim
            generic map (G_RAM_DEBUG => false, G_RAM_SIZE => 21,
                         G_DATA_DELAY => G_SDRAM_DATA_DELAY, G_BOARD_DELAY => 0 ns)
            port map (
                sdram_clk_i => sd_pin_clk, sdram_cke_i => sd_out.cke,
                sdram_ras_n_i => sd_out.ras_n, sdram_cas_n_i => sd_out.cas_n,
                sdram_we_n_i => sd_out.we_n, sdram_cs_n_i => sd_out.cs_n,
                sdram_ba_i => sd_out.ba, sdram_a_i => sd_out.a,
                sdram_dqml_i => sd_out.dqml, sdram_dqmh_i => sd_out.dqmh,
                sdram_dq_io => sd_dq
            );
    end generate;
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
        variable last_read_cycles : natural := 0;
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
            variable start_cycle : natural;
        begin
            wait until falling_edge(clk);
            start_cycle := main_cycles;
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
            last_read_cycles := main_cycles - start_cycle;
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
        procedure measure_line(label_text : string; is_sdram : boolean) is
            variable commands : natural;
        begin
            for n in 0 to 15 loop
                write_word(16#003000# + 2 * n, std_logic_vector(to_unsigned(16#7100# + n, 16)));
            end loop;
            wait for 5 us;
            if is_sdram then commands := sdram_read_count; else commands := read_count; end if;
            read_word(16#003000#, x"7100", false);
            report label_text & " isolated cold read latency: " & integer'image(last_read_cycles) & " main-clock cycles";
            if is_sdram then
                assert (G_BYPASS and last_read_cycles <= 14) or
                       (not G_BYPASS and last_read_cycles <= 16)
                    report "SDRAM cold-read latency regressed" severity failure;
                if not G_BYPASS then
                    assert sdram_read_count = commands + 1
                        report "SDRAM cache line was split into multiple READ commands" severity failure;
                end if;
            else
                assert last_read_cycles <= 21 report "HyperRAM cold-read latency regressed" severity failure;
            end if;
            for n in 1 to 15 loop
                read_word(16#003000# + 2 * n, std_logic_vector(to_unsigned(16#7100# + n, 16)), false);
            end loop;
            rd <= '0'; tick;
            wait for 2 us;
            if not G_BYPASS then
                if is_sdram then
                    assert sdram_read_count = commands + 1
                        report "SDRAM native burst lost or repeated cache-line words" severity failure;
                else
                    assert read_count = commands + 1
                        report "HyperRAM early restart duplicated a line request" severity failure;
                end if;
            end if;
        end procedure;
        procedure check_wide_fetches(label_text : string) is
            type words_t is array(0 to 3) of std_logic_vector(15 downto 0);
            constant words : words_t := (x"1234", x"5678", x"9ABC", x"DEF0");
            variable expected : std_logic_vector(47 downto 0);
            procedure read_wide(offset : natural; count : natural) is
                variable held_start : natural;
            begin
                wait until falling_edge(clk);
                while phase_clk7n /= '1' loop wait until falling_edge(clk); end loop;
                held_start := held_cycles;
                addr <= std_logic_vector(to_unsigned(16#3018# / 2 + offset, addr'length));
                rd <= '1'; dma <= '1';
                fetch_words <= std_logic_vector(to_unsigned(count, 2));
                tick;
                for n in 0 to 10000 loop
                    exit when valid = '1' and busy = '0';
                    tick;
                    assert n < 10000 report "Wide DMA read timed out" severity failure;
                end loop;
                expected := (others => '0');
                for n in 1 to count loop
                    expected(63 - 16 * n downto 48 - 16 * n) := words((offset + n) mod 4);
                end loop;
                assert dout = words(offset) and chip48 = expected
                    report label_text & " wide DMA offset " & integer'image(offset) &
                           " count " & integer'image(count) & ": first=" & to_hstring(dout) &
                           " extra=" & to_hstring(chip48) & " expected=" & to_hstring(expected)
                    severity failure;
                if not G_BYPASS and offset > 0 then
                    assert held_cycles = held_start
                        report label_text & " warm wide fetch stalled the bus" severity failure;
                end if;
                for n in 1 to 8 loop
                    tick;
                    assert valid = '1' and busy = '0' and
                           dout = words(offset) and chip48 = expected
                        report "Held wide fetch response changed" severity failure;
                end loop;
            end procedure;
        begin
            for n in 0 to 3 loop write_word(16#3018# + 2 * n, words(n)); end loop;
            write_word(16#3020#, x"BAD0");
            local_reset <= '1'; tick; local_reset <= '0';
            wait for 200 us;
            for offset in 0 to 3 loop
                read_wide(offset, 1);
                read_wide(offset, 3);
            end loop;
            rd <= '0'; dma <= '0'; fetch_words <= "00"; tick;
            assert chip48 = expected report "Extra words did not survive the bus handoff" severity failure;
            write_word(16#301A#, x"AB00", "10");
            wait until falling_edge(clk);
            while phase_clk7n /= '1' loop wait until falling_edge(clk); end loop;
            addr <= std_logic_vector(to_unsigned(16#3018# / 2, addr'length));
            rd <= '1'; dma <= '1'; fetch_words <= "11";
            tick;
            for n in 0 to 10000 loop
                exit when valid = '1' and busy = '0';
                tick;
                assert n < 10000 report "Wide fetch after byte write timed out" severity failure;
            end loop;
            assert dout = x"1234" and chip48 = x"AB789ABCDEF0"
                report "Wide fetch missed the coherent byte write" severity failure;
            rd <= '0'; dma <= '0'; fetch_words <= "00"; tick;

            -- Abort with a fetch outstanding, not merely after its response.
            local_reset <= '1'; tick; local_reset <= '0';
            wait for 200 us;
            wait until falling_edge(clk);
            while phase_clk7n /= '1' loop wait until falling_edge(clk); end loop;
            addr <= std_logic_vector(to_unsigned(16#3018# / 2, addr'length));
            rd <= '1'; dma <= '1'; fetch_words <= "11";
            tick;
            assert busy = '1' and valid = '0'
                report "Wide fetch completed before all words arrived" severity failure;
            local_reset <= '1'; rd <= '0'; tick;
            assert chip48 = x"000000000000"
                report "Reset retained an old wide response" severity failure;
            dma <= '0'; fetch_words <= "00"; local_reset <= '0';
            wait for 200 us;
            read_word(16#3018#, x"1234");
            read_word(16#301A#, x"AB78");
            report "PASS: " & label_text & " AGA wide fetch ordering, wrap, held response, byte write and reset";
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

        measure_line("HyperRAM", false);
        check_wide_fetches("HyperRAM");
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
        if G_SDRAM then
            -- A live change is ignored until reset. Hold an old read in flight,
            -- then switch and scrub while reset is still asserted.
            use_hyperram <= '0';
            read_word(16#000000#, x"1000");
            block_hr <= '1';
            wait until falling_edge(clk);
            addr <= std_logic_vector(to_unsigned(16#000A00# / 2, addr'length));
            rd <= '1';
            for n in 1 to 20 loop tick; end loop;
            local_reset <= '1'; rd <= '0';
            scrub <= '1'; scrub_addr <= std_logic_vector(to_unsigned(2, 18)); tick;
            scrub_addr <= std_logic_vector(to_unsigned(3, 18)); tick;
            scrub <= '0';
            for n in 1 to 20 loop tick; end loop;
            block_hr <= '0';
            wait for 200 us;
            local_reset <= '0';
            wait for 200 us;
            before_writes := write_count; before_reads := read_count;
            read_word(16#000004#, x"0000"); read_word(16#000006#, x"0000");
            wait for 2 us;
            read_word(16#002200#, x"FFFF");
            report "SDRAM cold read latency: " & integer'image(last_read_cycles) & " main-clock cycles";
            read_word(16#002200#, x"FFFF");
            report "SDRAM repeated read latency: " & integer'image(last_read_cycles) & " main-clock cycles";
            measure_line("SDRAM", true);
            check_wide_fetches("SDRAM");
            for bank in 0 to 6 loop
                if bank < 4 then
                    write_word(bank * 16#80000#, std_logic_vector(to_unsigned(16#5000# + bank, 16)));
                    write_word(bank * 16#80000# + 16#7FFFE#, std_logic_vector(to_unsigned(16#6000# + bank, 16)));
                else
                    write_word(16#400000# + (bank - 4) * 16#80000#, std_logic_vector(to_unsigned(16#5000# + bank, 16)));
                    write_word(16#400000# + (bank - 4) * 16#80000# + 16#7FFFE#, std_logic_vector(to_unsigned(16#6000# + bank, 16)));
                end if;
            end loop;
            write_word(16#1FFFFE#, x"AA00", "10");
            write_word(16#4FFFFE#, x"00BB", "01");
            write_word(16#57FFFE#, x"00CC", "01");
            read_word(16#57FFFE#, x"60CC");
            write_word(16#57FFFE#, x"DD00", "10");
            local_reset <= '1'; tick; local_reset <= '0';
            wait for 200 us;
            for bank in 0 to 6 loop
                if bank < 4 then
                    read_word(bank * 16#80000#, std_logic_vector(to_unsigned(16#5000# + bank, 16)));
                else
                    read_word(16#400000# + (bank - 4) * 16#80000#, std_logic_vector(to_unsigned(16#5000# + bank, 16)));
                end if;
            end loop;
            read_word(16#1FFFFE#, x"AA03");
            read_word(16#4FFFFE#, x"60BB");
            read_word(16#57FFFE#, x"DDCC");
            dma <= '1';
            read_word(16#080000#, x"5001", false);
            read_word(16#100000#, x"5002", false);
            read_word(16#180000#, x"5003");
            dma <= '0';
            read_word(16#7C0000#, x"9876");
            assert write_count = before_writes and read_count = before_reads
                report "SDRAM machine traffic leaked into HyperRAM" severity failure;
            use_hyperram <= '1';
            read_word(16#000000#, x"5000");
            local_reset <= '1'; tick; tick;
            -- Early restart may leave a fill in flight; hold reset until it drains.
            wait for 2 us;
            local_reset <= '0';
            wait for 200 us;
            read_word(16#000000#, x"1000");
            read_word(16#1FFFFE#, x"AA03");
            read_word(16#4FFFFE#, x"20BB");
            -- Reapply a startup SDRAM selection after global reset restores HyperRAM.
            use_hyperram <= '0';
            local_reset <= '1'; reset <= '1';
            for n in 1 to 10 loop tick; end loop;
            reset <= '0';
            scrub <= '1'; scrub_addr <= std_logic_vector(to_unsigned(2, 18)); tick;
            scrub_addr <= std_logic_vector(to_unsigned(3, 18)); tick;
            scrub <= '0';
            wait for 200 us;
            local_reset <= '0';
            wait for 200 us;
            before_writes := write_count; before_reads := read_count;
            read_word(16#000000#, x"5000");
            read_word(16#000004#, x"0000"); read_word(16#000006#, x"0000");
            read_word(16#500000#, x"5006"); read_word(16#57FFFE#, x"DDCC");
            write_word(16#4FFFFE#, x"7654");
            read_word(16#4FFFFE#, x"7654");
            read_word(16#7C0000#, x"9876");
            assert write_count = before_writes and read_count = before_reads
                report "Startup SDRAM selection fell back to HyperRAM" severity failure;
            report "PASS: SDRAM pin-level model, 3.5 MiB mapping, byte lanes, burst adapter, DMA, ROM isolation and reset-only switching";
        end if;
        report "PASS: HyperRAM mapping (2 MB Chip + 1 MB Slow), byte lanes, cache/bypass, CDC, arbitration, reset/scrub and ROM sizing";
        finish;
    end process;
    process
    begin
        wait for 5 ms;
        assert false report "Testbench watchdog expired" severity failure;
    end process;
end architecture;

entity sdram_memory_tb is
end entity;
architecture test of sdram_memory_tb is
begin
    testbench : entity work.hyperram_memory_tb generic map (G_SDRAM => true);
end architecture;

entity sdram_memory_bypass_tb is
end entity;
architecture test of sdram_memory_bypass_tb is
begin
    testbench : entity work.hyperram_memory_tb generic map (G_SDRAM => true, G_BYPASS => true);
end architecture;

entity sdram_memory_fast_data_tb is
end entity;
architecture test of sdram_memory_fast_data_tb is
begin
    testbench : entity work.hyperram_memory_tb
        generic map (G_SDRAM => true, G_SDRAM_DATA_DELAY => 2.2 ns,
                     G_SDRAM_CLOCK_DELAY => 1.146 ns, G_SDRAM_INPUT_DELAY => 0.253 ns,
                     G_SDRAM_SAMPLE_SKEW => 0.5 ns);
end architecture;

entity sdram_memory_bypass_fast_data_tb is
end entity;
architecture test of sdram_memory_bypass_fast_data_tb is
begin
    testbench : entity work.hyperram_memory_tb
        generic map (G_SDRAM => true, G_BYPASS => true, G_SDRAM_DATA_DELAY => 2.2 ns,
                     G_SDRAM_CLOCK_DELAY => 1.146 ns, G_SDRAM_INPUT_DELAY => 0.253 ns,
                     G_SDRAM_SAMPLE_SKEW => 0.5 ns);
end architecture;

entity hyperram_memory_bypass_tb is
end entity;

architecture test of hyperram_memory_bypass_tb is
begin
    testbench : entity work.hyperram_memory_tb
        generic map (G_BYPASS => true);
end architecture;
