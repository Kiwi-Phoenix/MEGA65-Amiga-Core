-- Globals for the Amiga Core
--
-- July 2025    David Raynor (Kiwi)

library ieee;
use ieee.std_logic_1164.all;

package Amiga_Globals is

	constant ENABLE_DONT_TOUCH : boolean := true;

	attribute description : string;
	alias     desc is description;

end package Amiga_Globals;
