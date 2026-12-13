-- Amiga Core Version Control
--
-- Use this to set the Version of the Release.
-- The constant is used in various places in the design, 
-- mostly in config.vhd
--
-- November 2026    David Raynor (Kiwi)

library ieee;
use ieee.std_logic_1164.all;

package version_pkg is
-- Config version for the Amiga Core
-- This constant defines the current version of the Amiga Core design.
-- Config.vhd module will show the version on the top line of the OSM
-- for most builds.  It will exclude from PRD releases and only appear in development or QA builds.
-- PRD will still show up the ABout dialog.
--
-- Naming conventions for version string.
-- WIP - Work in progress / Pre-Release 
--     - Used for Alpha and Beta releases
-- DEV - Development builds
--     - Used to identify a Development build.  Not for public release
-- QA  - Quality Assurance builds
--     - Used to identify a QA build.  Not for public release.
-- PRD - Production Build.
--     - Used to identify a Production build.  For public release.
--
-- Build Status
-- This constant defines the current build status of the Amiga Core design.
-- It can be set to values like "MODIFIED / UNOFFICIAL", "OFFICIAL", etc.
-- Derive from the VERSION constant to determine the build type if needed.
-- PRD - OFFICIAL
-- DEV - DEVELOPMENT
-- WIP - WORK IN PROGRESS / PRE-RELEASE
-- QA - QUALITY ASSURANCE
--
--  Can use comment in this module to tag the build with a 1-liner description.  


    constant VERSION : string := "WIP-V3-A1";   -- Development build for V3.0
    constant BUILD_STATUS : string := "Alpha Release";
    
    

end package version_pkg;
