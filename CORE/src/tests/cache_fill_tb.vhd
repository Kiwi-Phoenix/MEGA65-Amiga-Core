library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity cache_fill_tb is
end entity;

architecture test of cache_fill_tb is
    signal clk : std_logic := '0';
    signal reset : std_logic := '1';
    signal addr, mem_addr, mem_rd_addr : std_logic_vector(11 downto 0) := (others => '0');
    signal rd : std_logic := '0';
    signal req : std_logic := '1';
    signal we, mem_we : std_logic_vector(1 downto 0) := "00";
    signal din, dout, mem_din, mem_dout : std_logic_vector(15 downto 0) := (others => '0');
    signal busy, valid, mem_rd : std_logic;
    signal wide_valid : std_logic;
    signal wide_count : std_logic_vector(1 downto 0) := "00";
    signal dout4 : std_logic_vector(63 downto 0);
    signal mem_valid, mem_busy : std_logic := '0';
    signal burst : std_logic_vector(7 downto 0);
begin
    clk <= not clk after 5 ns;
    dut : entity work.chip_ram_cache3
        generic map (WORD_ADDR_W => 12, LINE_OFFSET_W => 4, INDEX_W => 3)
        port map (
            clk => clk, reset => reset, cache_bypass => '0',
            chip_req => req, chip_addr => addr, chip_rd => rd,
            chip_we => we, chip_din => din, chip_dma => '1',
            chip_dout => dout, chip_hit => open, chip_waitrequest => busy,
            chip_dout4 => dout4, chip_wide_count => wide_count, chip_wide_valid => wide_valid,
            chip_valid => valid, mem_rd => mem_rd, mem_we => mem_we,
            mem_addr => mem_addr, mem_rd_addr => mem_rd_addr,
            mem_rd_burstcount => burst, mem_din => mem_din,
            mem_dout => mem_dout, mem_rd_valid => mem_valid, mem_busy => mem_busy
        );
    stimulus : process
        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;
        procedure select_word(address : natural) is
        begin
            wait until falling_edge(clk);
            addr <= std_logic_vector(to_unsigned(address, addr'length));
            rd <= '1';
            tick;
        end procedure;
        procedure start_fill(address : natural) is
        begin
            select_word(address);
            for n in 0 to 8 loop
                exit when mem_rd = '1';
                tick;
                assert n < 8 report "Cache did not request a fill" severity failure;
            end loop;
            assert unsigned(mem_rd_addr) = address and burst = x"10"
                report "Cache did not request one aligned 16-word burst" severity failure;
            mem_busy <= '1';
            tick;
        end procedure;
        procedure beat(value : natural) is
        begin
            wait until falling_edge(clk);
            mem_dout <= std_logic_vector(to_unsigned(value, 16));
            mem_valid <= '1';
            tick;
            mem_valid <= '0';
            tick;
        end procedure;
        procedure expect_read(value : natural) is
        begin
            for n in 0 to 4 loop
                exit when valid = '1' and busy = '0';
                tick;
                assert n < 4 report "Read waited for an unreleased fill tail" severity failure;
            end loop;
            assert unsigned(dout) = value report "Cache returned the wrong fill word" severity failure;
        end procedure;
    begin
        tick; tick; reset <= '0';
        for n in 0 to 8 loop tick; end loop;
        start_fill(16#100#);
        assert valid = '0' and busy = '1'
            report "Critical word became readable before the first fill beat" severity failure;
        beat(16#5100#);
        expect_read(16#5100#);
        for n in 1 to 5 loop
            tick;
            assert valid = '1' and busy = '0' and dout = x"5100"
                report "Held early response was not stable" severity failure;
        end loop;
        wide_count <= "01"; tick;
        assert wide_valid = '0' report "Wide read exposed an unfilled second word" severity failure;
        beat(16#5101#);
        assert wide_valid = '1' and dout4(63 downto 32) = x"51005101"
            report "Two-word fill did not restart after both words arrived" severity failure;
        wide_count <= "11"; tick;
        assert wide_valid = '0' report "Four-word read exposed unfilled words" severity failure;
        beat(16#5102#);
        assert wide_valid = '0' report "Four-word read exposed an unfilled final word" severity failure;
        beat(16#5103#);
        assert wide_valid = '1' and dout4 = x"5100510151025103"
            report "Four-word fill did not restart with complete data" severity failure;
        wide_count <= "00";
        select_word(16#10F#);
        assert valid = '0' and busy = '1' report "Unfilled tail became readable" severity failure;
        select_word(16#200#);
        assert valid = '0' and busy = '1' and mem_rd = '0'
            report "Unrelated miss did not wait for the in-flight fill" severity failure;
        for n in 4 to 14 loop
            beat(16#5100# + n);
            assert valid = '0' and busy = '1' and mem_rd = '0'
                report "Unrelated miss consumed a partial fill" severity failure;
        end loop;
        select_word(16#100#);
        expect_read(16#5100#);
        select_word(16#10F#);
        beat(16#510F#);
        mem_busy <= '0';
        expect_read(16#510F#);

        start_fill(16#200#);
        beat(16#6200#);
        expect_read(16#6200#);
        wait until falling_edge(clk);
        rd <= '0'; we <= "10"; din <= x"AB00";
        tick;
        assert busy = '1' and mem_we = "00"
            report "Write overtook a partial fill" severity failure;
        for n in 1 to 15 loop beat(16#6200# + n); end loop;
        mem_busy <= '0';
        tick; tick;
        assert busy = '0' and mem_we = "10"
            report "Held write was not released after fill completion" severity failure;
        wait until falling_edge(clk);
        we <= "00"; rd <= '1';
        tick;
        expect_read(16#AB00#);
        select_word(16#20F#);
        expect_read(16#620F#);

        -- In this folded geometry, 010, 100 and 320 all select set 1.
        start_fill(16#010#);
        for n in 0 to 15 loop beat(16#7010# + n); end loop;
        mem_busy <= '0';
        expect_read(16#7010#);
        tick;
        start_fill(16#320#);
        beat(16#8320#);
        expect_read(16#8320#);
        select_word(16#100#);
        assert valid = '0' and busy = '1'
            report "The old victim tag must not expose a word overwritten by the fill" severity failure;
        select_word(16#010#);
        assert valid = '0' and busy = '1'
            report "Same-set hits must still wait" severity failure;
        select_word(16#20F#);
        assert valid = '1' and busy = '0' and dout = x"620F" and
               mem_rd = '0'
            report "Ready different-set read did not complete before the fill tail" severity failure;
        wide_count <= "11"; tick;
        assert wide_valid = '1' and dout4 = x"620F620C620D620E"
            report "Different-set wide hit during fill returned incorrect wrapped data" severity failure;
        wide_count <= "00";
        beat(16#8321#);
        assert valid = '1' and busy = '0' and dout = x"620F" and
               mem_rd = '0'
            report "Concurrent cache hit interfered with the fill or its response" severity failure;
        req <= '0';
        tick;
        assert valid = '0' and busy = '1' report "Unselected read released the fill hold" severity failure;
        req <= '1'; rd <= '0';
        tick;
        assert valid = '0' and busy = '1' report "No-strobe cycle released the fill hold" severity failure;
        rd <= '1'; we <= "01";
        tick;
        assert valid = '0' and busy = '1' and mem_we = "00"
            report "Write strobes must prevent a read from bypassing the fill" severity failure;
        we <= "00";
        select_word(16#200#);
        expect_read(16#AB00#);
        for n in 2 to 15 loop beat(16#8320# + n); end loop;
        mem_busy <= '0';
        expect_read(16#AB00#);
        select_word(16#320#);
        expect_read(16#8320#);
        select_word(16#321#);
        expect_read(16#8321#);
        select_word(16#32F#);
        expect_read(16#832F#);
        report "PASS: cache early restart, held responses, unfilled/unrelated reads and ordered partial writes";
        report "PASS: different-set hit under fill, same-set exclusion and complete fill data";
        finish;
    end process;
    process
    begin
        wait for 10 us;
        assert false report "Cache fill test timed out" severity failure;
    end process;
end architecture;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity cache_dma_stride_tb is end entity;

architecture test of cache_dma_stride_tb is
    signal clk : std_logic := '0';
    signal reset : std_logic := '1';
    signal addr, mem_addr, mem_rd_addr : std_logic_vector(20 downto 0) := (others => '0');
    signal rd, busy, valid, mem_rd : std_logic := '0';
    signal dout, mem_dout : std_logic_vector(15 downto 0) := (others => '0');
    signal mem_valid, mem_busy : std_logic := '0';
    signal burst : std_logic_vector(7 downto 0);
    signal requests : natural := 0;

    function word_data(address : natural) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(
            (address mod 65536 + 257 * (address / 65536)) mod 65536, 16));
    end function;
begin
    clk <= not clk after 5 ns;
    dut : entity work.chip_ram_cache3
        generic map (WORD_ADDR_W => 21, LINE_OFFSET_W => 4, INDEX_W => 13)
        port map (
            clk => clk, reset => reset, cache_bypass => '0',
            chip_req => '1', chip_addr => addr, chip_rd => rd,
            chip_we => "00", chip_din => x"0000", chip_dma => '1',
            chip_dout => dout, chip_hit => open, chip_waitrequest => busy,
            chip_valid => valid, mem_rd => mem_rd, mem_we => open,
            mem_addr => mem_addr, mem_rd_addr => mem_rd_addr,
            mem_rd_burstcount => burst, mem_din => open,
            mem_dout => mem_dout, mem_rd_valid => mem_valid, mem_busy => mem_busy
        );
    backend : process(clk)
        variable remaining : natural range 0 to 16 := 0;
        variable delay : natural range 0 to 10 := 0;
        variable base : natural := 0;
    begin
        if rising_edge(clk) then
            mem_valid <= '0';
            if reset = '1' then
                remaining := 0;
                delay := 0;
                requests <= 0;
                mem_busy <= '0';
            elsif mem_rd = '1' then
                assert remaining = 0 and burst = x"10"
                    report "Overlapping or non-line cache read" severity failure;
                assert to_integer(unsigned(mem_rd_addr)) =
                       (to_integer(unsigned(addr)) / 16) * 16
                    report "Cache changed the physical backend address" severity failure;
                base := to_integer(unsigned(mem_rd_addr));
                remaining := 16;
                delay := 10;
                mem_busy <= '1';
                requests <= requests + 1;
            elsif remaining /= 0 then
                if delay /= 0 then
                    delay := delay - 1;
                else
                    mem_dout <= word_data(base + 16 - remaining);
                    mem_valid <= '1';
                    remaining := remaining - 1;
                    if remaining = 0 then mem_busy <= '0'; end if;
                end if;
            end if;
        end if;
    end process;
    stimulus : process
        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;
        procedure read_word(address : natural) is
        begin
            wait until falling_edge(clk);
            addr <= std_logic_vector(to_unsigned(address, addr'length));
            rd <= '1';
            for n in 0 to 64 loop
                wait until rising_edge(clk);
                if valid = '1' and busy = '0' then
                    assert dout = word_data(address)
                        report "DMA stride read returned aliased data" severity failure;
                    rd <= '0';
                    tick;
                    return;
                end if;
                assert n < 64 report "DMA stride read timed out" severity failure;
            end loop;
        end procedure;
    begin
        tick; tick; reset <= '0';
        for n in 0 to 4097 loop tick; end loop;
        for offset in 0 to 15 loop
            read_word(16#20120# + offset);
            read_word(16#10120# + offset);
            read_word(16#20120# + offset);
            read_word(16#00120# + offset);
        end loop;
        report "Captured DMA stride backend fills: " & integer'image(requests);
        assert requests = 3
            report "Captured DMA stride should fill each of its three lines only once"
            severity failure;

        -- These different full tags collide after index folding.
        read_word(16#00120#);
        read_word(16#10920#);
        read_word(16#21120#);
        read_word(16#00120#);
        read_word(16#10920#);
        read_word(16#21120#);
        assert requests = 8
            report "Folded-index collision did not exercise two-way replacement"
            severity failure;
        report "PASS: captured DMA stride needs three fills; folded-index aliases retain full tags and physical addresses";
        finish;
    end process;
    process
    begin
        wait for 200 us;
        assert false report "DMA stride test timed out" severity failure;
    end process;
end architecture;
