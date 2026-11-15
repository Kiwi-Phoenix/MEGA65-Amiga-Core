library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity memory_profile_tb is end entity;
architecture test of memory_profile_tb is
    signal clk : std_logic := '0';
    signal reset, active : std_logic := '1';
    signal waitrequest, ready, dma, rd, wr, request, valid, busy, accepted : std_logic := '0';
    signal held, tick_out : std_logic;
    signal data : std_logic_vector(21 * 8 - 1 downto 0);
    signal burst : std_logic_vector(7 downto 0) := x"10";
    signal trace : std_logic_vector(127 downto 0) := (others => '0');
    signal triggers : std_logic_vector(3 downto 0);
    signal expected_cpu, expected_dma, expected_read, expected_write : natural := 0;
begin
    clk <= not clk after 5 ns;
    timing : entity work.Amiga_Clk
        port map (
            clk_28 => clk, reset_n => not reset, ram_waitrequest_i => waitrequest,
            ram_valid_i => ready, ram_dma_i => dma, hold_o => held,
            clk7_en => open, clk7n_en => open, c1 => open, c3 => open,
            cck => open, eclk => open
        );
    dut : entity work.memory_profile
        generic map (G_WIDTH => 8, G_SAMPLE_BITS => 3)
        port map (
            clk_i => clk, rst_i => reset, active_i => active,
            hold_i => held, dma_i => dma, read_i => rd, write_i => wr,
            request_i => request, burst_i => burst, valid_i => valid,
            busy_i => busy, write_accepted_i => accepted,
            hyperram_i => '0', bypass_i => '0', counters_o => data, sample_o => tick_out,
            trace_i => trace, trigger_o => triggers
        );
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                expected_cpu <= 0; expected_dma <= 0;
                expected_read <= 0; expected_write <= 0;
            elsif active = '1' and held = '1' then
                if dma = '1' then expected_dma <= expected_dma + 1;
                else expected_cpu <= expected_cpu + 1; end if;
                if rd = '1' then expected_read <= expected_read + 1; end if;
                if wr = '1' then expected_write <= expected_write + 1; end if;
            end if;
        end if;
    end process;
    process
        procedure tick is
        begin
            wait until rising_edge(clk); wait for 1 ns;
        end procedure;
        procedure check(index, expected : natural) is
        begin
            assert unsigned(data((index + 1) * 8 - 1 downto index * 8)) = expected
                report "Wrong profile counter " & integer'image(index) &
                       ", expected " & integer'image(expected) &
                       ", got " & integer'image(to_integer(unsigned(data((index + 1) * 8 - 1 downto index * 8))))
                severity failure;
        end procedure;
    begin
        tick; reset <= '0';
        wait until falling_edge(clk);
        waitrequest <= '1'; rd <= '1';
        for n in 1 to 12 loop tick; end loop;
        ready <= '1';
        tick; tick;
        assert expected_cpu > 0 and expected_cpu < 12
            report "Test must distinguish actual C3 hold from raw waitrequest" severity failure;
        check(2, expected_cpu); check(4, 1); check(6, expected_cpu);
        check(0, 14); check(1, 14); check(12, 0);
        wait until falling_edge(clk);
        ready <= '0'; dma <= '1'; rd <= '0'; wr <= '1';
        for n in 1 to 9 loop tick; end loop;
        ready <= '1';
        tick; tick;
        check(3, expected_dma); check(5, 1); check(7, expected_dma);
        check(19, expected_read); check(20, expected_write);

        -- Ignore reset-time holds, then cross the timestamp wrap inside a burst.
        active <= '0'; ready <= '0';
        tick; tick;
        check(2, expected_cpu); check(3, expected_dma);
        check(0, 27); check(1, 25);
        ready <= '1'; active <= '1'; busy <= '1';
        while unsigned(data(7 downto 0)) /= 250 loop tick; end loop;
        check(1, 248); check(12, 223);
        request <= '1'; burst <= x"10";
        tick; request <= '0'; accepted <= '1';
        tick; accepted <= '0';
        tick; valid <= '1';
        for n in 1 to 16 loop
            tick;
            if n = 8 then
                valid <= '0'; tick; tick; valid <= '1';
            end if;
        end loop;
        valid <= '0'; busy <= '0';
        check(8, 1); check(10, 16); check(11, 1);
        check(13, 1); check(14, 3); check(15, 3);
        check(16, 1); check(17, 20); check(18, 20);
        check(12, 244);

        burst <= x"01"; request <= '1';
        tick; request <= '0';
        tick; valid <= '1';
        tick; valid <= '0';
        check(9, 1); check(10, 17); check(13, 2);
        check(14, 5); check(15, 3); check(16, 2);
        check(17, 22); check(18, 20);
        reset <= '1'; tick;
        for n in 0 to 20 loop check(n, 0); end loop;
        assert tick_out = '0' report "Reset must suppress ILA sampling" severity failure;
        reset <= '0'; ready <= '0'; dma <= '0'; rd <= '0'; wr <= '0';
        while held /= '1' loop tick; end loop;
        tick; tick;
        dma <= '1'; tick; tick; tick;
        dma <= '0'; tick;
        assert tick_out = '1' report "ILA sample divider is not aligned to elapsed cycles" severity failure;
        ready <= '1'; tick; tick;
        check(2, 3); check(3, 3); check(4, 2); check(5, 1);
        check(6, 2); check(7, 3);
        assert tick_out = '0' report "ILA sample must be one clock wide" severity failure;
        waitrequest <= '1'; ready <= '0'; dma <= '1'; rd <= '1';
        trace(82 downto 80) <= "011"; trace(90) <= '1'; trace(87) <= '1';
        while held /= '1' loop tick; end loop;
        wait for 1 ns;
        assert triggers = "1001" report "Missing critical-word/DMA trigger" severity failure;
        trace(88) <= '1'; wait for 1 ns;
        assert triggers = "1000" report "Committed word incorrectly triggers critical wait" severity failure;
        trace(87) <= '0'; wait for 1 ns;
        assert triggers = "1010" report "Missing other-line/DMA trigger" severity failure;
        rd <= '0'; trace(90) <= '0'; wait for 1 ns;
        assert triggers = "0100" report "Missing no-strobe fill-hold trigger" severity failure;
        wr <= '1'; wait for 1 ns;
        assert triggers = "0000" report "Write classified as a no-strobe hold" severity failure;
        wr <= '0'; active <= '0'; wait for 1 ns;
        assert triggers = "0000" report "Inactive core triggered read trace" severity failure;
        active <= '1'; trace(82 downto 80) <= "001"; wait for 1 ns;
        assert triggers = "0000" report "Idle cache triggered fill trace" severity failure;
        trace(82 downto 80) <= "011"; reset <= '1'; wait for 1 ns;
        assert triggers = "0000" report "Framework reset triggered read trace" severity failure;
        report "PASS: memory profile counts actual holds, owner changes, gapped bursts, accepted writes and wrap-safe latency";
        finish;
    end process;
    process
    begin
        wait for 10 us;
        assert false report "Memory profile test timed out" severity failure;
    end process;
end architecture;
