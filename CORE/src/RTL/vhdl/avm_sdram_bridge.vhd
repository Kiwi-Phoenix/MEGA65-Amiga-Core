-- Retain one native SDRAM read burst or single-word write under backpressure.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity avm_sdram_bridge is
    port (
        clk_i, rst_i        : in std_logic;
        s_write_i, s_read_i : in std_logic;
        s_address_i         : in std_logic_vector(31 downto 0);
        s_writedata_i       : in std_logic_vector(15 downto 0);
        s_byteenable_i      : in std_logic_vector(1 downto 0);
        s_burstcount_i      : in std_logic_vector(7 downto 0);
        s_waitrequest_o     : out std_logic;
        s_readdata_o        : out std_logic_vector(15 downto 0);
        s_readdatavalid_o   : out std_logic;
        m_write_o, m_read_o : out std_logic;
        m_address_o         : out std_logic_vector(31 downto 0);
        m_writedata_o       : out std_logic_vector(15 downto 0);
        m_byteenable_o      : out std_logic_vector(1 downto 0);
        m_burstcount_o      : out std_logic_vector(7 downto 0);
        m_waitrequest_i     : in std_logic;
        m_readdata_i        : in std_logic_vector(15 downto 0);
        m_readdatavalid_i   : in std_logic
    );
end entity;

architecture rtl of avm_sdram_bridge is
    type state_t is (IDLE, READ_CMD, READ_DATA, WRITE_CMD);
    signal state : state_t := IDLE;
    signal address : unsigned(31 downto 0) := (others => '0');
    signal remaining : natural range 0 to 255 := 0;
    signal data : std_logic_vector(15 downto 0);
    signal be : std_logic_vector(1 downto 0);
    signal burstcount : std_logic_vector(7 downto 0);
begin
    s_waitrequest_o <= '0' when state = IDLE and rst_i = '0' else '1';
    s_readdata_o <= m_readdata_i;
    s_readdatavalid_o <= m_readdatavalid_i when state = READ_DATA and rst_i = '0' else '0';
    m_write_o <= '1' when state = WRITE_CMD and rst_i = '0' else '0';
    m_read_o <= '1' when state = READ_CMD and rst_i = '0' else '0';
    m_address_o <= std_logic_vector(address);
    m_writedata_o <= data;
    m_byteenable_o <= be;
    m_burstcount_o <= burstcount;

    process(clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                state <= IDLE;
                remaining <= 0;
            else
                case state is
                    when IDLE =>
                        if s_read_i = '1' or s_write_i = '1' then
                            assert not (s_read_i = '1' and s_write_i = '1')
                                report "SDRAM bridge received simultaneous read/write" severity failure;
                            assert unsigned(s_burstcount_i) > 0
                                report "SDRAM bridge received an empty burst" severity failure;
                            assert unsigned(s_address_i) + resize(unsigned(s_burstcount_i), 32) <= 16#1C0000#
                                report "SDRAM access exceeds 2 MiB Chip + 1.5 MiB Slow" severity failure;
                            assert unsigned(s_burstcount_i) <= 16 and
                                   to_integer(unsigned(s_address_i(9 downto 0))) +
                                   to_integer(unsigned(s_burstcount_i)) <= 1024
                                report "SDRAM read burst exceeds a cache line or crosses a row" severity failure;
                            address     <= unsigned(s_address_i);
                            remaining   <= to_integer(unsigned(s_burstcount_i));
                            burstcount  <= s_burstcount_i;
                            data        <= s_writedata_i;
                            be          <= s_byteenable_i;
                            if s_read_i = '1' then
                                state <= READ_CMD;
                            else
                                assert s_burstcount_i = x"01"
                                    report "SDRAM bridge only supports single-word writes" severity failure;
                                state <= WRITE_CMD;
                            end if;
                        end if;
                    when READ_CMD =>
                        if m_waitrequest_i = '0' then
                            state <= READ_DATA;
                        end if;
                    when READ_DATA =>
                        if m_readdatavalid_i = '1' then
                            if remaining = 1 then
                                state <= IDLE;
                                remaining <= 0;
                            else
                                remaining <= remaining - 1;
                            end if;
                        end if;
                    when WRITE_CMD =>
                        if m_waitrequest_i = '0' then
                            state <= IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture;
