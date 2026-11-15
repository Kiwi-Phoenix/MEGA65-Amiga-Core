-- Package to defined the Board constant.
-- Used in config to select the Mega board revision (e.g., R6)
-- The package remains the same regards of the board.
-- The script that created the Project's XPR bring in the correct board revision package based
-- on the file name.

Package Mega_Board_pkg is
    constant BOARD_REVISION : string := "MEGA_R6";
end package Mega_Board_pkg;