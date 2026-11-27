-- Ordered machine-RAM requests through the framework's main-clock/HyperRAM CDC FIFO.
--
-- Sept 2026   David Raynor (kiwi)
-- Assisted by GitHub Copilot AI for the design and implementation of the HyperRAM controller.
-----------------------------------------------------------------------------------------------


library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ramctrl_hyperram is
    generic (
        WORD_ADDR_W      : positive := 21;
        G_BASE_ADDRESS   : std_logic_vector(31 downto 0) := x"00270000";
        WRITE_FIFO_DEPTH : positive := 32;
        READ_FIFO_DEPTH  : positive := 32
    );
    port (
        sysclk                  : in std_logic;
        sys_reset_i             : in std_logic;
        sys_rd                  : in std_logic;
        sys_we                  : in std_logic_vector(1 downto 0);
        sys_addr                : in std_logic_vector(WORD_ADDR_W-1 downto 0);
        sys_rd_addr             : in std_logic_vector(WORD_ADDR_W-1 downto 0);
        sys_rd_burstcount       : in std_logic_vector(7 downto 0);
        sys_din                 : in std_logic_vector(15 downto 0);
        sys_dout                : out std_logic_vector(15 downto 0);
        sys_rd_valid            : out std_logic;
        sys_busy                : out std_logic;
        write_accepted_o        : out std_logic;
        hr_clk_i                : in std_logic;
        hr_rst_i                : in std_logic;
        hr_avm_write_o          : out std_logic;
        hr_avm_read_o           : out std_logic;
        hr_avm_address_o        : out std_logic_vector(31 downto 0);
        hr_avm_writedata_o      : out std_logic_vector(15 downto 0);
        hr_avm_byteenable_o     : out std_logic_vector(1 downto 0);
        hr_avm_burstcount_o     : out std_logic_vector(7 downto 0);
        hr_avm_readdata_i       : in std_logic_vector(15 downto 0);
        hr_avm_readdatavalid_i  : in std_logic;
        hr_avm_waitrequest_i    : in std_logic
    );
end entity;

architecture rtl of ramctrl_hyperram is
    signal fifo_waitrequest, fifo_read, fifo_write, fifo_valid : std_logic;
    signal read_pending     : std_logic := '0';
    signal read_addr        : std_logic_vector(WORD_ADDR_W-1 downto 0) := (others => '0');
    signal read_burstcount  : std_logic_vector(7 downto 0) := x"01";
    signal fifo_burstcount  : std_logic_vector(7 downto 0);
    signal read_outstanding : natural range 0 to 255 := 0;
    signal request_address  : std_logic_vector(31 downto 0);
    signal write_seen       : std_logic := '0';
    signal last_write_addr  : std_logic_vector(WORD_ADDR_W-1 downto 0) := (others => '0');
    signal last_write_data  : std_logic_vector(15 downto 0) := (others => '0');
    signal last_write_be    : std_logic_vector(1 downto 0) := "00";
begin
    -- Present a read pulse immediately; retain it only if the FIFO is full.
    fifo_read <= (sys_rd or read_pending) and not sys_reset_i;
    fifo_write <= '1' when sys_reset_i = '0' and sys_rd = '0' and
                          read_pending = '0' and read_outstanding = 0 and sys_we /= "00" and
                          (write_seen = '0' or sys_addr /= last_write_addr or
                           sys_din /= last_write_data or sys_we /= last_write_be) else '0';
    request_address <= std_logic_vector(unsigned(G_BASE_ADDRESS) + resize(unsigned(read_addr), 32))
                       when read_pending = '1' else
                       std_logic_vector(unsigned(G_BASE_ADDRESS) + resize(unsigned(sys_rd_addr), 32))
                       when sys_rd = '1' else
                       std_logic_vector(unsigned(G_BASE_ADDRESS) + resize(unsigned(sys_addr), 32));
    sys_busy <= '1' when sys_reset_i = '1' or sys_rd = '1' or
                         read_pending = '1' or read_outstanding /= 0 else fifo_waitrequest;
    sys_rd_valid <= fifo_valid;
    write_accepted_o <= fifo_write and not fifo_waitrequest;
    fifo_burstcount <= read_burstcount when read_pending = '1' else
                      sys_rd_burstcount when sys_rd = '1' else x"01";

    process(sysclk)
    begin
        if rising_edge(sysclk) then
            if sys_reset_i = '1' then
                read_pending <= '0';
                read_outstanding <= 0;
                write_seen <= '0';
            else
                if sys_rd = '1' then
                    assert read_pending = '0' and read_outstanding = 0
                        report "Machine RAM received overlapping read requests" severity failure;
                    assert unsigned(sys_rd_burstcount) > 0 and
                           to_integer(unsigned(sys_rd_burstcount)) <= READ_FIFO_DEPTH
                        report "Machine RAM read burst exceeds CDC response FIFO capacity" severity failure;
                    read_addr <= sys_rd_addr;
                    read_burstcount <= sys_rd_burstcount;
                    read_pending <= fifo_waitrequest;
                elsif fifo_read = '1' and fifo_waitrequest = '0' then
                    read_pending <= '0';
                end if;

                if fifo_read = '1' and fifo_waitrequest = '0' then
                    read_outstanding <= to_integer(unsigned(fifo_burstcount));
                elsif fifo_valid = '1' then
                    assert read_outstanding /= 0
                        report "Machine RAM received an unexpected read response" severity failure;
                    if read_outstanding /= 0 then
                        read_outstanding <= read_outstanding - 1;
                    end if;
                end if;

                -- The SRAM-style bus can hold a write over several main-clock edges.
                if sys_we = "00" then
                    write_seen <= '0';
                elsif fifo_write = '1' and fifo_waitrequest = '0' then
                    write_seen <= '1';
                    last_write_addr <= sys_addr;
                    last_write_data <= sys_din;
                    last_write_be <= sys_we;
                end if;
            end if;
        end if;
    end process;

    i_avm_fifo : entity work.avm_fifo
        generic map (
             G_WR_DEPTH     => WRITE_FIFO_DEPTH
            ,G_RD_DEPTH     => READ_FIFO_DEPTH
            ,G_FILL_SIZE    => 6
            ,G_ADDRESS_SIZE => 32
            ,G_DATA_SIZE    => 16
        )
        port map (
             s_clk_i                => sysclk
            ,s_rst_i                => sys_reset_i
            ,s_avm_waitrequest_o    => fifo_waitrequest
            ,s_avm_write_i          => fifo_write
            ,s_avm_read_i           => fifo_read
            ,s_avm_address_i        => request_address
            ,s_avm_writedata_i      => sys_din
            ,s_avm_byteenable_i     => sys_we
            ,s_avm_burstcount_i     => fifo_burstcount
            ,s_avm_readdata_o       => sys_dout
            ,s_avm_readdatavalid_o  => fifo_valid
            ,m_clk_i                => hr_clk_i
            ,m_rst_i                => hr_rst_i
            ,m_avm_waitrequest_i    => hr_avm_waitrequest_i
            ,m_avm_write_o          => hr_avm_write_o
            ,m_avm_read_o           => hr_avm_read_o
            ,m_avm_address_o        => hr_avm_address_o
            ,m_avm_writedata_o      => hr_avm_writedata_o
            ,m_avm_byteenable_o     => hr_avm_byteenable_o
            ,m_avm_burstcount_o     => hr_avm_burstcount_o
            ,m_avm_readdata_i       => hr_avm_readdata_i
            ,m_avm_readdatavalid_i  => hr_avm_readdatavalid_i
        );
end architecture;
