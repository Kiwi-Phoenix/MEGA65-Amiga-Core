library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity amiga_cold_boot_tb is
end entity;

architecture test of amiga_cold_boot_tb is
   signal clk : std_logic := '0';
   signal requested, applied : std_logic_vector(1 downto 0) := "00";
   signal backend_ready : std_logic := '1';
   signal reset, scrub : std_logic;
   signal addr : std_logic_vector(17 downto 0);
begin
   clk <= not clk after 5 ns;
   dut : entity work.amiga_cold_boot
      generic map (G_MACHINE_DEFAULT => std_logic_vector'("00"))
      port map (
         clk_i => clk, machine_i => requested, machine_o => applied,
         ram_backend_ready_i => backend_ready, drv_map_i => x"28",
         amiga_reset_o => reset, chip_scrub_o => scrub, chip_scrub_addr_o => addr
      );

   process
      procedure tick is
      begin
         wait until rising_edge(clk);
         wait for 1 ns;
      end procedure;
      procedure finish_boot is
      begin
         for n in 1 to 70 loop
            exit when scrub = '1';
            assert reset = '1' severity failure;
            tick;
         end loop;
         assert reset = '1' and scrub = '1' and unsigned(addr) = 2 severity failure;
         tick;
         assert reset = '1' and scrub = '1' and unsigned(addr) = 3 severity failure;
         tick;
         assert reset = '1' and scrub = '0' severity failure;
         tick;
         assert reset = '0' and scrub = '0' severity failure;
      end procedure;
   begin
      tick;
      assert reset = '0' severity failure;
      requested <= "01";
      backend_ready <= '0';
      tick;
      assert reset = '1' and applied = "01" severity failure;
      requested <= "11";
      for n in 1 to 90 loop
         tick;
         assert reset = '1' and scrub = '0' and applied = "01"
            report "Reset or applied settings changed before backend acknowledgement" severity failure;
      end loop;
      backend_ready <= '1';
      finish_boot;
      tick;
      assert reset = '1' and applied = "11" severity failure;
      finish_boot;
      tick;
      assert reset = '0' severity failure;
      report "PASS: cold boot applies a stable snapshot and waits for the selected RAM backend";
      finish;
   end process;
end architecture;
