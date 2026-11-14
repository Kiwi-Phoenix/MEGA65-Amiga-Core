----------------------------------------------------------------------------------
--  Package for OSM (On-Screen Menu) Help constants and defining the menu lines.
----------------------------------------------------------------------------------


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

package OSM_pkg is


procedure OSM_menulines is
begin

if VERSION(1 to 3) /= "PRD" then
   menuline(  0, " Amiga Core " & VERSION , OPTM_G_HEADLINE);  
else
   menuline(  0, " Amiga Core "  , OPTM_G_HEADLINE);  
end if;
menuline(  1, ""                       , OPTM_G_LINE);
menuline(  2, " df0:%s"                , OPTM_G_ADF0 + OPTM_G_LOAD_ROM + OPTM_G_START + OPTM_DEP(OPTM_G_DF0MODE, 0)); -- C_MENU_DF0_MOUNT_LN
menuline(  3, " df0:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF0MODE, 1));                                  -- C_MENU_DF0_HW_LN
menuline(  4, " df1:%s"                , OPTM_G_ADF1 + OPTM_G_LOAD_ROM + OPTM_DEP(OPTM_G_DF1MODE, 0));                -- C_MENU_DF1_MOUNT_LN
menuline(  5, " df1:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF1MODE, 1));                                  -- C_MENU_DF1_HW_LN
menuline(  6, " df2:%s"                , OPTM_G_ADF2 + OPTM_G_LOAD_ROM + OPTM_DEP(OPTM_G_DF2MODE, 0));                -- C_MENU_DF2_MOUNT_LN
menuline(  7, " df2:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF2MODE, 1));                                  -- C_MENU_DF2_HW_LN
menuline(  8, " Drive Settings"        , OPTM_G_SUBMENU);  --1
   menuline(  9, " Drive Settings"        , OPTM_G_HEADLINE);
   menuline( 10, ""                       , OPTM_G_LINE);
   menuline( 11, " Drives"                , OPTM_G_HEADLINE);
   menuline( 12, ""                       , OPTM_G_LINE);
   menuline( 13, " 1"                     , OPTM_G_DRIVES + OPTM_G_STDSEL);        -- C_MENU_DRIVES_1
   menuline( 14, " 2"                     , OPTM_G_DRIVES);                        -- C_MENU_DRIVES_2
   menuline( 15, " 3"                     , OPTM_G_DRIVES);                        -- C_MENU_DRIVES_3
   menuline( 16, ""                       , OPTM_G_LINE);
   menuline( 17, " Drive df0"             , OPTM_G_HEADLINE);
   menuline( 18, ""                       , OPTM_G_LINE);
   menuline( 19, " Disk Image"            , OPTM_G_DF0MODE + OPTM_G_STDSEL);        -- C_MENU_DF0_IMG
   menuline( 20, " Hardware Floppy"       , OPTM_G_DF0MODE);                        -- C_MENU_DF0_HW  
   menuline( 21, ""                       , OPTM_G_LINE);
   menuline( 22, " Drive df1"             , OPTM_G_HEADLINE);
   menuline( 23, ""                       , OPTM_G_LINE);
   menuline( 24, " Disk Image"            , OPTM_G_DF1MODE + OPTM_DEP2(OPTM_G_DRIVES, 1, 2));   -- C_MENU_DF1_IMG
   menuline( 25, " Hardware Floppy"       , OPTM_G_DF1MODE + OPTM_DEP2(OPTM_G_DRIVES, 1, 2));   -- C_MENU_DF1_HW
   menuline( 26, " Off"                   , OPTM_G_DF1MODE + OPTM_G_STDSEL + OPTM_DEP(OPTM_G_DRIVES, 0));   -- C_MENU_DF1_OFF
   menuline( 27, ""                       , OPTM_G_LINE);
   menuline( 28, " Drive df2"             , OPTM_G_HEADLINE);
   menuline( 29, ""                       , OPTM_G_LINE);
   menuline( 30, " Disk Image"            , OPTM_G_DF2MODE+ OPTM_DEP(OPTM_G_DRIVES, 2));   -- C_MENU_DF2_IMG
   menuline( 31, " Hardware Floppy"       , OPTM_G_DF2MODE + OPTM_DEP(OPTM_G_DRIVES, 2));   -- C_MENU_DF2_HW
   menuline( 32, " Off"                   , OPTM_G_DF2MODE + OPTM_G_STDSEL + OPTM_DEP2(OPTM_G_DRIVES, 0, 1));   -- C_MENU_DF2_OFF
   menuline( 33, ""                       , OPTM_G_LINE);
menuline( 34, " Back to Main Menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Drive settingsw close 1
menuline( 35, ""                       , OPTM_G_LINE);
menuline( 36, " Volume: %s"            , OPTM_G_SUBMENU); --2
   menuline( 37, " Volume Control"        , OPTM_G_HEADLINE);
   menuline( 38, ""                       , OPTM_G_LINE);
   menuline( 39, " 100%"                  , OPTM_G_VOLUME + OPTM_G_STDSEL);          -- C_MENU_VOLUME
   menuline( 40, "  95%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 41, "  90%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 42, "  85%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 43, "  80%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 44, "  75%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 45, "  70%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 46, "  65%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 47, "  60%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 48, "  55%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 49, "  50%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 50, "  45%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 51, "  40%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 52, "  35%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 53, "  30%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 54, "  25%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 55, "  20%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 56, "  15%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 57, "  10%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 58, "   5%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 59, "   0%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 60, ""                       , OPTM_G_LINE);
menuline( 61, " Back to Main Menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Volume close 2
menuline( 62, " Slow RAM (A501)"       , OPTM_G_SLOWRAM + OPTM_G_SINGLESEL + OPTM_G_STDSEL);    -- C_MENU_SLOWRAM
menuline( 63, ""                       , OPTM_G_LINE);
menuline( 64, " Display"               , OPTM_G_HEADLINE);
menuline( 65, ""                       , OPTM_G_LINE);
   menuline( 66, " HDMI: %s"              , OPTM_G_SUBMENU); -- 3
      menuline( 67, " HDMI Settings"         , OPTM_G_HEADLINE);
      menuline( 68, ""                       , OPTM_G_LINE);
      menuline( 69, " 720p 50 Hz 16:9"       , OPTM_G_HDMI + OPTM_G_STDSEL);             -- C_MENU_HDMI_16_9_50
      menuline( 70, " 576p 50 Hz 4:3"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_4_3_50
      menuline( 71, " 576p 60 Hz 5:4"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_5_4_60 
      menuline( 72, ""                       , OPTM_G_LINE);
      menuline( 73, " DVI (no sound)"        , OPTM_G_HDMIDVI + OPTM_G_SINGLESEL);       -- C_MENU_HDMI_DVI
      menuline( 74, ""                       , OPTM_G_LINE);
   menuline( 75, " Back to Main Menu"   , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Close 3
      menuline( 76, " HDMI: %s"              , OPTM_G_SUBMENU);  --4
         menuline( 77, " HDMI Filter"           , OPTM_G_HEADLINE);
         menuline( 78, ""                       , OPTM_G_LINE);
         menuline( 79, " No Filter"             , OPTM_G_FILTER);                            -- C_MENU_FLT_NO_FILTER
         menuline( 80, " Sharp Bilinear"        , OPTM_G_FILTER);                            -- C_MENU_FLT_SHARP
         menuline( 81, " Bicubic"               , OPTM_G_FILTER);                            -- C_MENU_FLT_BICUBIC
         menuline( 82, " Smooth"                , OPTM_G_FILTER);                            -- C_MENU_FLT_SMOOTH
         menuline( 83, " Lanczos"               , OPTM_G_FILTER + OPTM_G_STDSEL);            -- C_MENU_FLT_LANCZOS
         menuline( 84, " Scanlines"             , OPTM_G_FILTER);                            -- C_MENU_FLT_SCANLINES
         menuline( 85, " CRT (S-Video)"         , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_SVIDEO
         menuline( 86, " CRT (Composite)"       , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_COMPOSITE
         menuline( 87, ""                       , OPTM_G_LINE);
      menuline(88, " Back to Main Menu"   , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- HDMI filter close 4
      menuline(89, " HDMI: Flicker-free"    , OPTM_G_HDMIFF + OPTM_G_SINGLESEL + OPTM_G_STDSEL);  -- C_MENU_HDMI_FF
      menuline(90, " VGA : %s"              , OPTM_G_SUBMENU); --5
         menuline(91, " VGA Display Mode"      , OPTM_G_HEADLINE);
         menuline(92, ""                       , OPTM_G_LINE);
         menuline(93, " Standard"              , OPTM_G_VGA + OPTM_G_STDSEL);                -- C_MENU_VGA_STD   
         menuline(94, ""                       , OPTM_G_LINE);
         menuline(95, " Retro 15 kHz mode"     , OPTM_G_TEXT);
         menuline(96, ""                       , OPTM_G_LINE);
         menuline(97, " 15 kHz with HS/VS"     , OPTM_G_VGA);                               -- C_MENU_VGA_15KHZHSVS
         menuline(98, " 15 kHz with CSYNC"     , OPTM_G_VGA);                               -- C_MENU_VGA_15KHZCS  
         menuline(99, ""                       , OPTM_G_LINE);
      menuline(100, " Back to Main Menu", OPTM_G_CLOSE + OPTM_G_SUBMENU); -- VGA Close 5
      menuline(101, " Reload Screen Config"  , OPTM_G_SCRRELOAD + OPTM_G_SINGLESEL);
      menuline(102, " OSM Scale: %s"         , OPTM_G_SUBMENU); --6
         menuline(103, " OSM Scaling"           , OPTM_G_HEADLINE);
         menuline(104, ""                       , OPTM_G_LINE);
         menuline(105, " 100%"                  , OPTM_G_OSM_MODE );                         -- C_MENU_OSM_SCALING
         menuline(106, " 94%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline(107, " 88%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline(108, " 81%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING   
         menuline(109, " 75%"                   , OPTM_G_OSM_MODE + OPTM_G_STDSEL);          -- C_MENU_OSM_SCALING
         menuline(110, " 69%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline(111, " 63%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline(112, " 56%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline(113, " 50%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline(114, ""                       , OPTM_G_LINE);
      menuline(115, " Back to Main Menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Scale Close 6
menuline(116, ""                       , OPTM_G_LINE);
menuline(117, " Audio"                 , OPTM_G_HEADLINE);
   menuline(118, ""                       , OPTM_G_LINE);
   menuline(119, " Stereo: %s"            , OPTM_G_SUBMENU); --7
   menuline(120, " Stereo Mix"            , OPTM_G_HEADLINE);
   menuline(121, ""                       , OPTM_G_LINE);
   menuline(122, " Full Stereo"           , OPTM_G_STEREO + OPTM_G_STDSEL);            -- C_MENU_STEREO
   menuline(123, " Wide Stereo"           , OPTM_G_STEREO);                            -- C_MENU_STEREO
   menuline(124, " Narrow Stereo"         , OPTM_G_STEREO);                            -- C_MENU_STEREO
   menuline(125, " Mono"                  , OPTM_G_STEREO);                            -- C_MENU_STEREO
   menuline(126, ""                       , OPTM_G_LINE);               
   menuline(127, " Back to Audio"  , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Stereo Close 7
   menuline(128, " A500 Filter"           , OPTM_G_A500FILT + OPTM_G_SINGLESEL + OPTM_G_STDSEL);   -- C_MENU_A500FILT
   menuline(129, " LED  Filter"           , OPTM_G_LEDFILT + OPTM_G_SINGLESEL  + OPTM_G_STDSEL);   -- C_MENU_LEDFILT
   menuline(130, ""                       , OPTM_G_LINE);               
menuline(131, " Keyboard : %s"         , OPTM_G_SUBMENU); -- 8
   menuline(132, " Keyboard Layout"       , OPTM_G_HEADLINE);
   menuline(133, ""                       , OPTM_G_LINE);
   menuline(134, " Amiga"                 , OPTM_G_KBD);                              -- C_MENU_KBD_AMIGA
   menuline(135, " MEGA65"                , OPTM_G_KBD + OPTM_G_STDSEL);
   menuline(136, ""                       , OPTM_G_LINE);
   menuline(137, " Back to Main Menu"  , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Keyboard close 8
menuline(138, " OSM Key  : %s"               , OPTM_G_SUBMENU); -- 9
   menuline(139, " Help"                  , OPTM_G_OSMKEY + OPTM_G_STDSEL);         -- C_MENU_OSMKEY_HELP
   menuline(140, " F11"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F11
   menuline(141, " F13"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F13
   menuline(142, " MEGA + Run/Stop"       , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_COMBO
   menuline(143, ""                       , OPTM_G_LINE);
menuline(144, " Back to Main Menu" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Key Close 9
menuline(145, ""                       , OPTM_G_LINE);
menuline(146, " Help"                  , OPTM_G_HELPME + OPTM_G_HELP);
menuline(147, " About"                 , OPTM_G_ABOUT  + OPTM_G_HELP);
menuline(148, ""                       , OPTM_G_LINE);
menuline(149, " Close Menu"            , OPTM_G_CLOSE);

end procedure OMS_menulines;



end package OSM_pkg;
