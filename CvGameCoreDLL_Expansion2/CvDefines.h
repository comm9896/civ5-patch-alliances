/*	-------------------------------------------------------------------------------------------------------
	© 1991-2012 Take-Two Interactive Software and its subsidiaries.  Developed by Firaxis Games.  
	Sid Meier's Civilization V, Civ, Civilization, 2K Games, Firaxis Games, Take-Two Interactive Software 
	and their respective logos are all trademarks of Take-Two interactive Software, Inc.  
	All other marks and trademarks are the property of their respective owners.  
	All rights reserved. 
	------------------------------------------------------------------------------------------------------- */
#pragma once

#ifndef CVDEFINES_H
#define CVDEFINES_H

#define NUM_CITY_PLOTS										(37)
#define CITY_HOME_PLOT										(0)
#define CITY_PLOTS_RADIUS									(3)
#define CITY_PLOTS_DIAMETER									((CITY_PLOTS_RADIUS*2) + 1)

#define CIV5_WBMAP_EXT										".Civ5Map"
// ---------------------------------------------------------------------------
// Civ6-style alliance MVP (feature flag + tuning constants).
// All alliance code is wrapped in #ifdef CIV6_ALLIANCES so it can be merged
// with upstream patches by toggling a single define.
// ---------------------------------------------------------------------------
#define CIV6_ALLIANCES

#define ALLIANCE_MAX_LEVEL              (3)
#define ALLIANCE_LEVEL_2_POINTS         (30)
#define ALLIANCE_LEVEL_3_POINTS         (120)
#define ALLIANCE_POINTS_PER_TURN        (1)
#define ALLIANCE_POINTS_COMMON_WAR      (1)
#define ALLIANCE_LEVEL2_SCIENCE_MOD     (10)
#define ALLIANCE_LEVEL3_SCIENCE_MOD     (20)
#define ALLIANCE_LEVEL2_CULTURE_MOD     (10)
#define ALLIANCE_LEVEL3_CULTURE_MOD     (20)
#define ALLIANCE_LEVEL2_GOLD_MOD        (10)
#define ALLIANCE_LEVEL3_GOLD_MOD        (20)

#define MAP_TRANSFER_EXT									"_t"

#define NEWLINE												"\n"
#define SEPARATOR											"\n-----------------------"

#endif	// CVDEFINES_H
