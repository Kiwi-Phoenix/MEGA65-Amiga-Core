-----------------------------------------------------------------------------------------
-- chip_ram_cache3.vhd
-----------------------------------------------------------------------------------------
-- Two-way set-associative, write-through Chip RAM cache with block-RAM data storage.
-- Cache hits have one clock of read latency because block RAM is synchronous.
--
-- Sept 2026   David Raynor (kiwi)
-- Assisted by GitHub Copilot AI for the design and implementation of the Chip RAM cache.
-----------------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity chip_ram_cache3 is
    generic (
        WORD_ADDR_W   : integer := 18;
        LINE_OFFSET_W : integer := 3;
        INDEX_W       : integer := 13
    );
    port (
        clk              : in  std_logic;
        reset            : in  std_logic;
        cache_bypass     : in  std_logic := '0';            -- When '1', bypass the cache and access memory directly

        chip_req         : in  std_logic;
        chip_addr        : in  std_logic_vector(WORD_ADDR_W-1 downto 0);
        chip_rd          : in  std_logic;
        chip_we          : in  std_logic_vector(1 downto 0);
        chip_din         : in  std_logic_vector(15 downto 0);
        chip_dma         : in  std_logic;
        chip_dout        : out std_logic_vector(15 downto 0);
        chip_dout4       : out std_logic_vector(63 downto 0) := (others => '0');
        chip_wide_count  : in std_logic_vector(1 downto 0) := "00";
        chip_wide_valid  : out std_logic := '0';
        chip_hit         : out std_logic;
        chip_waitrequest : out std_logic;
        chip_valid       : out std_logic;

        mem_rd           : out std_logic;
        mem_we           : out std_logic_vector(1 downto 0);
        mem_addr         : out std_logic_vector(WORD_ADDR_W-1 downto 0);
        mem_rd_addr      : out std_logic_vector(WORD_ADDR_W-1 downto 0);
        mem_rd_burstcount : out std_logic_vector(7 downto 0);
        mem_din          : out std_logic_vector(15 downto 0);
        mem_dout         : in  std_logic_vector(15 downto 0);
        mem_rd_valid     : in  std_logic;
        mem_busy         : in  std_logic
    );
end entity;

architecture rtl of chip_ram_cache3 is

    constant LINE_SIZE : integer := 2**LINE_OFFSET_W;
    constant SET_W     : integer := INDEX_W - 1;
    constant NUM_SETS  : integer := 2**SET_W;
    constant TAG_W     : integer := WORD_ADDR_W - SET_W - LINE_OFFSET_W;
    constant WAY_DEPTH : integer := NUM_SETS * LINE_SIZE;

    type cache_mem_t is array (0 to WAY_DEPTH/4-1) of std_logic_vector(7 downto 0);
    type bank_data_t is array (0 to 3) of std_logic_vector(7 downto 0);
    type tag_array_t is array (0 to NUM_SETS-1) of std_logic_vector(TAG_W-1 downto 0);
    type bit_array_t is array (0 to NUM_SETS-1) of std_logic;

    signal tag_array_0     : tag_array_t;
    signal tag_array_1     : tag_array_t;
    signal val_array_0     : bit_array_t := (others => '0');
    signal val_array_1     : bit_array_t := (others => '0');
    signal lru_array       : bit_array_t := (others => '0');

    attribute ram_style : string;
    attribute ram_style of tag_array_0     : signal is "distributed";
    attribute ram_style of tag_array_1     : signal is "distributed";
    attribute ram_style of val_array_0     : signal is "distributed";
    attribute ram_style of val_array_1     : signal is "distributed";
    attribute ram_style of lru_array       : signal is "distributed";

    -- Avoid duplicated folded ADDR15 nets in Vivado's dedicated RAM cascades.
    attribute cascade_height : integer;

    alias req_tag    : std_logic_vector(TAG_W-1 downto 0) is
        chip_addr(WORD_ADDR_W-1 downto WORD_ADDR_W-TAG_W);
    alias req_idx    : std_logic_vector(SET_W-1 downto 0) is
        chip_addr(WORD_ADDR_W-TAG_W-1 downto LINE_OFFSET_W);
    alias req_offset : std_logic_vector(LINE_OFFSET_W-1 downto 0) is
        chip_addr(LINE_OFFSET_W-1 downto 0);

    signal idx_int       : integer range 0 to NUM_SETS-1;
    signal offset_int    : integer range 0 to LINE_SIZE-1;
    signal flat_index    : integer range 0 to WAY_DEPTH-1;
    signal cache_q_lo_0  : bank_data_t := (others => (others => '0'));
    signal cache_q_hi_0  : bank_data_t := (others => (others => '0'));
    signal cache_q_lo_1  : bank_data_t := (others => (others => '0'));
    signal cache_q_hi_1  : bank_data_t := (others => (others => '0'));
    signal cache_q_addr  : std_logic_vector(WORD_ADDR_W-1 downto 0) := (others => '0');
    signal cache_q_valid : std_logic := '0';
    signal cache_q_wide_valid : std_logic := '0';
    signal hit_way_0     : std_logic;
    signal hit_way_1     : std_logic;
    signal hit_comb      : std_logic;
    signal hit_way       : std_logic;
    signal hit_ready     : std_logic;
    signal cache_wr_addr : integer range 0 to WAY_DEPTH-1;
    signal cache_wr_data : std_logic_vector(15 downto 0);
    signal cache_wr_en   : std_logic_vector(1 downto 0);
    signal cache_wr_way  : std_logic;

    type state_t is (ST_INVALIDATE, ST_IDLE, ST_HIT_RESPONSE, ST_WAIT_DATA,
                     ST_BYPASS_WAIT, ST_BYPASS_RESPONSE);
    signal state       : state_t := ST_IDLE;
    signal clear_idx   : integer range 0 to NUM_SETS-1 := 0;
    signal recv_cnt    : unsigned(LINE_OFFSET_W downto 0) := (others => '0');
    signal miss_addr   : std_logic_vector(WORD_ADDR_W-1 downto 0) := (others => '0');
    signal miss_tag    : std_logic_vector(TAG_W-1 downto 0) := (others => '0');
    signal miss_idx    : integer range 0 to NUM_SETS-1 := 0;
    signal miss_way    : std_logic := '0';
    signal fetch_dout  : std_logic_vector(15 downto 0) := (others => '0');
    signal bypass_addr : std_logic_vector(WORD_ADDR_W-1 downto 0) := (others => '0');
    signal bypass_dirty : std_logic := '0';
    signal fill_ready : std_logic;
    signal under_fill_hit, normal_hit : std_logic;
    signal hit_data : std_logic_vector(15 downto 0);

begin


    assert INDEX_W >= 2
        report "chip_ram_cache3 requires INDEX_W >= 2 for two-way associativity"
        severity failure;
    assert LINE_OFFSET_W >= 2
        report "chip_ram_cache3 requires at least four words per line" severity failure;

    -- Spread power-of-two DMA strides without discarding any tag bits.
    p_set_index : process(req_idx, req_tag)
        variable folded : unsigned(SET_W-1 downto 0);
    begin
        folded := unsigned(req_idx);
        for n in 0 to TAG_W-1 loop
            folded(SET_W-1-(n mod SET_W)) :=
                folded(SET_W-1-(n mod SET_W)) xor req_tag(TAG_W-1-n);
        end loop;
        idx_int <= to_integer(folded);
    end process;
    offset_int <= to_integer(unsigned(req_offset));
    flat_index <= idx_int * LINE_SIZE + offset_int;

    hit_way_0 <= '1' when val_array_0(idx_int) = '1' and tag_array_0(idx_int) = req_tag else '0';
    hit_way_1 <= '1' when val_array_1(idx_int) = '1' and tag_array_1(idx_int) = req_tag else '0';
    hit_comb  <= hit_way_0 or hit_way_1;
    hit_way   <= '1' when hit_way_1 = '1' else '0';

    process(state, cache_bypass, chip_we, hit_comb, flat_index, chip_din, mem_busy,
            hit_way, mem_rd_valid, miss_idx, miss_way, recv_cnt, mem_dout)
    begin
        cache_wr_addr <= flat_index;
        cache_wr_data <= chip_din;
        cache_wr_en   <= "00";
        cache_wr_way  <= hit_way;

        if state = ST_IDLE and cache_bypass = '0' and chip_we /= "00" and
           hit_comb = '1' and mem_busy = '0' then
            cache_wr_en <= chip_we;
        elsif state = ST_WAIT_DATA and mem_rd_valid = '1' then
            cache_wr_addr <= miss_idx * LINE_SIZE + to_integer(recv_cnt);
            cache_wr_data <= mem_dout;
            cache_wr_en   <= "11";
            cache_wr_way  <= miss_way;
        end if;
    end process;

    -- Four word banks allow a synchronous read of an aligned four-word group.
    banks : for b in 0 to 3 generate
        signal cache_data_lo_0, cache_data_hi_0 : cache_mem_t;
        signal cache_data_lo_1, cache_data_hi_1 : cache_mem_t;
        attribute ram_style of cache_data_lo_0 : signal is "block";
        attribute ram_style of cache_data_hi_0 : signal is "block";
        attribute ram_style of cache_data_lo_1 : signal is "block";
        attribute ram_style of cache_data_hi_1 : signal is "block";
        attribute cascade_height of cache_data_lo_0 : signal is 1;
        attribute cascade_height of cache_data_hi_0 : signal is 1;
        attribute cascade_height of cache_data_lo_1 : signal is 1;
        attribute cascade_height of cache_data_hi_1 : signal is 1;
    begin
        process(clk)
        begin
            if rising_edge(clk) then
                cache_q_lo_0(b) <= cache_data_lo_0(flat_index / 4);
                cache_q_hi_0(b) <= cache_data_hi_0(flat_index / 4);
                cache_q_lo_1(b) <= cache_data_lo_1(flat_index / 4);
                cache_q_hi_1(b) <= cache_data_hi_1(flat_index / 4);
                if cache_wr_addr mod 4 = b then
                    if cache_wr_way = '0' then
                        if cache_wr_en(0) = '1' then
                            cache_data_lo_0(cache_wr_addr / 4) <= cache_wr_data(7 downto 0);
                        end if;
                        if cache_wr_en(1) = '1' then
                            cache_data_hi_0(cache_wr_addr / 4) <= cache_wr_data(15 downto 8);
                        end if;
                    else
                        if cache_wr_en(0) = '1' then
                            cache_data_lo_1(cache_wr_addr / 4) <= cache_wr_data(7 downto 0);
                        end if;
                        if cache_wr_en(1) = '1' then
                            cache_data_hi_1(cache_wr_addr / 4) <= cache_wr_data(15 downto 8);
                        end if;
                    end if;
                end if;
            end if;
        end process;
    end generate;
    process(clk)
    begin
        if rising_edge(clk) then
            cache_q_addr <= chip_addr;
            cache_q_valid <= '1';
            cache_q_wide_valid <= '1';
            if cache_wr_en /= "00" and cache_wr_addr = flat_index then
                cache_q_valid <= '0';
            end if;
            if cache_wr_en /= "00" and cache_wr_addr / 4 = flat_index / 4 then
                cache_q_wide_valid <= '0';
            end if;
        end if;
    end process;

    hit_ready <= '1' when cache_bypass = '0' and bypass_dirty = '0' and
                              hit_comb = '1' and cache_q_valid = '1' and cache_q_addr = chip_addr else '0';

    -- Restart reads from committed fill words; writes and unrelated misses still wait.
    fill_ready <= '1' when state = ST_WAIT_DATA and cache_bypass = '0' and
                           chip_addr(WORD_ADDR_W-1 downto LINE_OFFSET_W) =
                           miss_addr(WORD_ADDR_W-1 downto LINE_OFFSET_W) and
                           offset_int < to_integer(recv_cnt) and
                           cache_q_valid = '1' and cache_q_addr = chip_addr else '0';

    -- A victim tag may still be valid while its data is being replaced.
    under_fill_hit <= '1' when state = ST_WAIT_DATA and
                               reset = '0' and idx_int /= miss_idx and
                               hit_ready = '1' and chip_req = '1' and chip_rd = '1' and
                               chip_we = "00" else '0';
    normal_hit <= hit_ready when state = ST_IDLE and chip_req = '1' and chip_rd = '1'
                  else under_fill_hit;
    hit_data <= cache_q_hi_1(flat_index mod 4) & cache_q_lo_1(flat_index mod 4) when hit_way = '1'
                else cache_q_hi_0(flat_index mod 4) & cache_q_lo_0(flat_index mod 4);
    chip_hit <= '1' when state = ST_HIT_RESPONSE and chip_rd = '1' else normal_hit;

    chip_dout <= cache_q_hi_1(flat_index mod 4) & cache_q_lo_1(flat_index mod 4) when fill_ready = '1' and miss_way = '1'
                  else cache_q_hi_0(flat_index mod 4) & cache_q_lo_0(flat_index mod 4) when fill_ready = '1'
                  else hit_data when state = ST_HIT_RESPONSE or normal_hit = '1'
                 else fetch_dout;

    process(all)
        variable slot, last_offset : integer;
        variable word_data : std_logic_vector(15 downto 0);
    begin
        for n in 0 to 3 loop
            slot := (flat_index + n) mod 4;
            if (fill_ready = '1' and miss_way = '1') or
               (fill_ready = '0' and hit_way = '1') then
                word_data := cache_q_hi_1(slot) & cache_q_lo_1(slot);
            else
                word_data := cache_q_hi_0(slot) & cache_q_lo_0(slot);
            end if;
            chip_dout4(63 - n*16 downto 48 - n*16) <= word_data;
        end loop;
        last_offset := (offset_int / 4) * 4 + 3;
        if chip_wide_count = "01" and offset_int mod 4 /= 3 then
            last_offset := offset_int + 1;
        end if;
        chip_wide_valid <= '0';
        if chip_req = '1' and chip_rd = '1' and chip_we = "00" and
           chip_wide_count /= "00" and cache_bypass = '0' and cache_q_wide_valid = '1' then
            if normal_hit = '1' or
               (state = ST_HIT_RESPONSE and hit_ready = '1') or
               (fill_ready = '1' and last_offset < to_integer(recv_cnt)) then
                chip_wide_valid <= '1';
            end if;
        end if;
    end process;

    chip_waitrequest <= '1' when chip_we /= "00" and
                                 (mem_busy = '1' or
                                  (state /= ST_IDLE and state /= ST_INVALIDATE))
                        else '0' when state = ST_HIT_RESPONSE or fill_ready = '1' or under_fill_hit = '1'
                        else '0' when state = ST_BYPASS_RESPONSE and chip_addr = bypass_addr
                        else '0' when state = ST_IDLE and hit_ready = '1'
                        else '1' when state = ST_WAIT_DATA or state = ST_BYPASS_WAIT or
                                           state = ST_BYPASS_RESPONSE
                        else '1' when chip_req = '1' and chip_rd = '1'
                        else '0';

    chip_valid <= '0' when chip_we /= "00"
                  else '1' when fill_ready = '1' and chip_req = '1' and chip_rd = '1'
                  else '1' when state = ST_HIT_RESPONSE and chip_rd = '1'
                  else '1' when state = ST_BYPASS_RESPONSE and chip_rd = '1' and chip_addr = bypass_addr
                  else normal_hit;

    mem_we   <= chip_we when state = ST_IDLE or state = ST_INVALIDATE else "00";
    mem_addr <= chip_addr;
    mem_din  <= chip_din;

    process(clk)
    begin
        if rising_edge(clk) then
            mem_rd      <= '0';

            if reset = '1' then
                val_array_0(clear_idx) <= '0';
                val_array_1(clear_idx) <= '0';
                clear_idx   <= 0;
                state       <= ST_INVALIDATE;
                mem_rd_burstcount <= x"01";
                bypass_dirty <= '0';
                recv_cnt    <= (others => '0');
                fetch_dout  <= (others => '0');
                bypass_addr <= (others => '0');
            else
                if cache_bypass = '1' and chip_we /= "00" then
                    bypass_dirty <= '1';
                end if;

                case state is
                    when ST_INVALIDATE =>
                        val_array_0(clear_idx) <= '0';
                        val_array_1(clear_idx) <= '0';
                        if clear_idx = NUM_SETS - 1 then
                            bypass_dirty <= '0';
                            state <= ST_IDLE;
                        else
                            clear_idx <= clear_idx + 1;
                        end if;

                    when ST_IDLE =>
                        if cache_bypass = '0' and bypass_dirty = '1' then
                            clear_idx <= 0;
                            state     <= ST_INVALIDATE;

                        elsif chip_we /= "00" then
                            null;

                        elsif cache_bypass = '1' and chip_req = '1' and chip_rd = '1' and mem_busy = '0' then
                            mem_rd      <= '1';
                            mem_rd_addr <= chip_addr;
                            mem_rd_burstcount <= x"01";
                            bypass_addr <= chip_addr;
                            state       <= ST_BYPASS_WAIT;

                        elsif cache_bypass = '0' and chip_req = '1' and chip_rd = '1' and hit_comb = '1' and hit_ready = '0' then
                            lru_array(idx_int) <= not hit_way;
                            state <= ST_HIT_RESPONSE;

                        elsif cache_bypass = '0' and chip_req = '1' and chip_rd = '1' and hit_ready = '1' then
                            if hit_way = '1' then
                                fetch_dout <= cache_q_hi_1(flat_index mod 4) & cache_q_lo_1(flat_index mod 4);
                            else
                                fetch_dout <= cache_q_hi_0(flat_index mod 4) & cache_q_lo_0(flat_index mod 4);
                            end if;
                            lru_array(idx_int) <= not hit_way;

                        elsif cache_bypass = '0' and chip_req = '1' and chip_rd = '1' and hit_comb = '0' and mem_busy = '0' then
                            miss_addr   <= chip_addr;
                            miss_tag    <= req_tag;
                            miss_idx    <= idx_int;
                            if val_array_0(idx_int) = '0' then
                                miss_way <= '0';
                            elsif val_array_1(idx_int) = '0' then
                                miss_way <= '1';
                            else
                                miss_way <= lru_array(idx_int);
                            end if;

                            mem_rd      <= '1';
                            mem_rd_addr <= chip_addr(WORD_ADDR_W-1 downto LINE_OFFSET_W) &
                                           std_logic_vector(to_unsigned(0, LINE_OFFSET_W));
                            mem_rd_burstcount <= std_logic_vector(to_unsigned(LINE_SIZE, 8));
                            recv_cnt    <= (others => '0');
                            state       <= ST_WAIT_DATA;
                        end if;

                    when ST_HIT_RESPONSE =>
                        if hit_way = '1' then
                            fetch_dout <= cache_q_hi_1(flat_index mod 4) & cache_q_lo_1(flat_index mod 4);
                        else
                            fetch_dout <= cache_q_hi_0(flat_index mod 4) & cache_q_lo_0(flat_index mod 4);
                        end if;
                        state <= ST_IDLE;

                    when ST_WAIT_DATA =>
                        -- Leave LRU updates to the fill; both may complete on this edge.
                        if under_fill_hit = '1' then
                            fetch_dout <= hit_data;
                        end if;
                        if mem_rd_valid = '1' then
                            if recv_cnt = LINE_SIZE - 1 then
                                if miss_way = '0' then
                                    val_array_0(miss_idx) <= '1';
                                    tag_array_0(miss_idx) <= miss_tag;
                                else
                                    val_array_1(miss_idx) <= '1';
                                    tag_array_1(miss_idx) <= miss_tag;
                                end if;
                                lru_array(miss_idx) <= not miss_way;
                                state               <= ST_IDLE;
                            else
                                recv_cnt <= recv_cnt + 1;
                            end if;
                        end if;

                    when ST_BYPASS_WAIT =>
                        if mem_rd_valid = '1' then
                            fetch_dout  <= mem_dout;
                            state       <= ST_BYPASS_RESPONSE;
                        end if;

                    when ST_BYPASS_RESPONSE =>
                        if chip_rd = '0' then
                            state <= ST_IDLE;
                        elsif chip_addr /= bypass_addr and mem_busy = '0' then
                            mem_rd      <= '1';
                            mem_rd_addr <= chip_addr;
                            mem_rd_burstcount <= x"01";
                            bypass_addr <= chip_addr;
                            state       <= ST_BYPASS_WAIT;
                        end if;
                end case;
            end if;
        end if;
    end process;

end architecture;