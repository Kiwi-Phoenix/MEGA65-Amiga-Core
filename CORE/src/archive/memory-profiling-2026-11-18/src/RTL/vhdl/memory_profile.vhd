library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity memory_profile is
    generic (
        G_WIDTH : positive := 48;
        G_SAMPLE_BITS : positive := 21;
        G_ILA : boolean := false
    );
    port (
        clk_i, rst_i, active_i : in std_logic;
        hold_i, dma_i, read_i, write_i : in std_logic;
        request_i : in std_logic;
        burst_i : in std_logic_vector(7 downto 0);
        valid_i, busy_i, write_accepted_i : in std_logic;
        hyperram_i, bypass_i : in std_logic;
        counters_o : out std_logic_vector(21 * G_WIDTH - 1 downto 0);
        sample_o : out std_logic;
        trace_i : in std_logic_vector(127 downto 0) := (others => '0');
        owner_i : in std_logic_vector(4 downto 0) := (others => '0');
        audio_requests_i : in std_logic_vector(7 downto 0) := (others => '0');
        owner_counters_o : out std_logic_vector(8 * G_WIDTH - 1 downto 0) := (others => '0');
        trace_o : out std_logic_vector(543 downto 0) := (others => '0');
        trigger_o : out std_logic_vector(6 downto 0) := (others => '0')
    );
end entity;

architecture rtl of memory_profile is
    component memory_profile_ila is
        port (
            clk : in std_logic;
            probe0 : in std_logic_vector(1007 downto 0);
            probe1 : in std_logic_vector(7 downto 0);
            probe2 : in std_logic_vector(0 downto 0);
            probe3 : in std_logic_vector(543 downto 0);
            probe4 : in std_logic_vector(6 downto 0)
        );
    end component;
    type counters_t is array(0 to 20) of unsigned(G_WIDTH - 1 downto 0);
    signal counters : counters_t := (others => (others => '0'));
    signal run_length, request_time : unsigned(G_WIDTH - 1 downto 0) := (others => '0');
    signal previous_hold, previous_dma, pending, first_word : std_logic := '0';
    signal remaining : unsigned(7 downto 0) := (others => '0');
    type owner_counters_t is array(0 to 7) of unsigned(G_WIDTH - 1 downto 0);
    signal owner_counters : owner_counters_t := (others => (others => '0'));
    signal previous_owner, fill_owner : std_logic_vector(4 downto 0) := (others => '0');
    signal prof_data : std_logic_vector(21 * G_WIDTH - 1 downto 0);
    signal prof_tick : std_logic;
    signal prof_status : std_logic_vector(7 downto 0);
    signal prof_trace : std_logic_vector(543 downto 0);
    signal prof_trigger : std_logic_vector(6 downto 0);
    attribute mark_debug : string;
    attribute mark_debug of prof_data, prof_tick, prof_status : signal is "true";
    attribute mark_debug of prof_trace, prof_trigger : signal is "true";
    attribute keep_hierarchy : string;
    attribute keep_hierarchy of rtl : architecture is "yes";
begin
    assert G_SAMPLE_BITS <= G_WIDTH report "Profiler sample divider exceeds counter width" severity failure;
    gen_words : for n in 0 to 20 generate
        prof_data((n + 1) * G_WIDTH - 1 downto n * G_WIDTH) <= std_logic_vector(counters(n));
    end generate;
    counters_o <= prof_data;
    prof_tick <= '1' when rst_i = '0' and counters(0)(G_SAMPLE_BITS - 1 downto 0) = 0 else '0';
    sample_o <= prof_tick;
    prof_status <= write_i & read_i & busy_i & dma_i & hold_i & not active_i & bypass_i & hyperram_i;
    prof_trace(127 downto 0) <= trace_i;
    prof_trace(132 downto 128) <= owner_i;
    prof_trace(137 downto 133) <= fill_owner;
    prof_trace(138) <= pending;
    prof_trace(146 downto 139) <= audio_requests_i;
    prof_trace(147) <= '1' when rst_i = '0' and active_i = '1' and
                              hold_i = '1' and dma_i = '1' and owner_i(2 downto 0) = "011" else '0';
    prof_trace(148) <= '1' when prof_trace(147) = '1' and pending = '1' and
                              fill_owner(2 downto 0) /= "011" and
                              trace_i(82 downto 80) = "011" and
                              trace_i(90) = '1' and trace_i(87) = '0' else '0';
    prof_trace(149) <= hold_i and active_i and not rst_i;
    prof_trace(150) <= '0';
    prof_trace(153 downto 151) <= "001";
    prof_trace(159 downto 154) <= (others => '0');
    gen_owner_words : for n in 0 to 7 generate
        owner_counters_o((n + 1) * G_WIDTH - 1 downto n * G_WIDTH) <= std_logic_vector(owner_counters(n));
        prof_trace(160 + (n + 1) * 48 - 1 downto 160 + n * 48) <=
            std_logic_vector(resize(owner_counters(n), 48));
    end generate;
    trace_o <= prof_trace;
    trigger_o <= prof_trigger;
    process(all)
    begin
        prof_trigger <= (others => '0');
        prof_trigger(6 downto 4) <= prof_trace(149 downto 147);
        if rst_i = '0' and active_i = '1' and hold_i = '1' and
           trace_i(82 downto 80) = "011" then
            if trace_i(90) = '1' then
                prof_trigger(0) <= trace_i(87) and not trace_i(88);
                prof_trigger(1) <= not trace_i(87);
                prof_trigger(3) <= dma_i;
            end if;
            if read_i = '0' and write_i = '0' then
                prof_trigger(2) <= '1';
            end if;
        end if;
    end process;

    gen_ila : if G_ILA generate
        assert G_WIDTH = 48 report "Memory ILA requires 48-bit counters" severity failure;
        u_memory_profile_ila : memory_profile_ila
            port map (clk => clk_i, probe0 => prof_data, probe1 => prof_status,
                      probe2(0) => prof_tick, probe3 => prof_trace, probe4 => prof_trigger);
    end generate;

    process(clk_i)
        variable length, latency : unsigned(G_WIDTH - 1 downto 0);
        variable owner : natural range 0 to 1;
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                counters <= (others => (others => '0'));
                run_length <= (others => '0');
                request_time <= (others => '0');
                previous_hold <= '0';
                previous_dma <= '0';
                pending <= '0';
                first_word <= '0';
                remaining <= (others => '0');
                owner_counters <= (others => (others => '0'));
                previous_owner <= (others => '0');
                fill_owner <= (others => '0');
            else
                previous_owner <= owner_i;
                counters(0) <= counters(0) + 1;
                previous_hold <= hold_i and active_i;
                previous_dma <= dma_i;
                if active_i = '1' then
                    counters(1) <= counters(1) + 1;
                    if busy_i = '1' then counters(12) <= counters(12) + 1; end if;
                end if;
                run_length <= (others => '0');
                if hold_i = '1' and active_i = '1' then
                    owner_counters(to_integer(unsigned(owner_i(2 downto 0)))) <=
                        owner_counters(to_integer(unsigned(owner_i(2 downto 0)))) + 1;
                    if dma_i = '1' then owner := 1; else owner := 0; end if;
                    counters(2 + owner) <= counters(2 + owner) + 1;
                    if previous_hold = '0' or previous_dma /= dma_i then
                        counters(4 + owner) <= counters(4 + owner) + 1;
                        length := to_unsigned(1, G_WIDTH);
                    else
                        length := run_length + 1;
                    end if;
                    run_length <= length;
                    if length > counters(6 + owner) then counters(6 + owner) <= length; end if;
                    if read_i = '1' then counters(19) <= counters(19) + 1; end if;
                    if write_i = '1' then counters(20) <= counters(20) + 1; end if;
                end if;

                if write_accepted_i = '1' then counters(11) <= counters(11) + 1; end if;
                if request_i = '1' then
                    -- Cache mem_rd is registered one edge after its initiating bus owner.
                    fill_owner <= previous_owner;
                    assert pending = '0' report "Profiler observed overlapping RAM reads" severity failure;
                    assert unsigned(burst_i) = 1 or unsigned(burst_i) = 16
                        report "Profiler observed an unsupported RAM burst" severity failure;
                    if unsigned(burst_i) = 16 then
                        counters(8) <= counters(8) + 1;
                    else
                        counters(9) <= counters(9) + 1;
                    end if;
                    pending <= '1';
                    first_word <= '1';
                    remaining <= unsigned(burst_i);
                    request_time <= counters(0);
                end if;
                if valid_i = '1' then
                    assert pending = '1' report "Profiler observed an unexpected RAM response" severity failure;
                    counters(10) <= counters(10) + 1;
                    latency := counters(0) - request_time;
                    if first_word = '1' then
                        counters(13) <= counters(13) + 1;
                        counters(14) <= counters(14) + latency;
                        if latency > counters(15) then counters(15) <= latency; end if;
                        first_word <= '0';
                    end if;
                    remaining <= remaining - 1;
                    if remaining = 1 then
                        pending <= '0';
                        counters(16) <= counters(16) + 1;
                        counters(17) <= counters(17) + latency;
                        if latency > counters(18) then counters(18) <= latency; end if;
                    end if;
                end if;
            end if;
        end if;
    end process;
end architecture;
