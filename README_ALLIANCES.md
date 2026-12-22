# Alliance MVP for Civ V (Civ6-style)

Built on `catscatsforever/Civ5-Patch` tag `12.2a` (same baseline as the installed
`Tournament Mod V12.2a`).

## What is implemented

- One alliance type (`ALLIANCE_GENERAL`), three levels, alliance points gained
  each turn (+1 extra when both partners fight a common enemy).
- Alliance state lives in `CvTeam` arrays, is saved in `CvTeam::Read/Write`
  (save version 1002) and is deterministic in MP.
- Alliance is created through a synchronized `FROM_UI_DIPLO_EVENT` handler and
  the dormant `TRADE_ITEM_PERMANENT_ALLIANCE` trade item. No AI decision logic
  was added.
- Declaring war breaks the alliance. Open borders are granted on formation.
- Level bonuses: Science/Culture/Gold yield-rate modifiers (+10% at level 2,
  +20% at level 3) applied in `CvPlayer::getYieldRateModifier`.
- UI: alliance level/points in the diplomacy list; right-click a leader to
  propose; the trade screen's DoF pocket buttons are reused as alliance buttons.
- Localization keys in `Gameplay/XML/Text/CIV5GameTextInfos_Alliances.xml`
  (EN + RU), registered in `MPModsPack.Civ5Pkg`.

All C++ changes are wrapped in `#ifdef CIV6_ALLIANCES` defined in `CvDefines.h`.

## Build

The DLL is built by GitHub Actions (`.github/workflows/alliance-build.yml`)
using VS2008 v90 + SDK 7.1, matching the upstream project. Download
`CvGameCore_Expansion2` artifact and copy `CvGameCore_Expansion2.dll` into
the mod folder.

## Install

Copy the repository contents into
`...\Sid Meier's Civilization V\Assets\DLC\Tournament Mod V12.2a\`, including:

- `CvGameCore_Expansion2.dll` (from CI artifact)
- `UI\` (already regenerated from `tmp\ui`)
- `Gameplay\XML\Text\CIV5GameTextInfos_Alliances.xml`
- `MPModsPack.Civ5Pkg`

Old saves are **not** compatible (team save version bumped to 1002).

## Validation before every commit

```
powershell -File tools\validate.ps1 -ChangedOnly
```

Checks Lua 5.1 syntax with the game's own `lua51_Win32.dll`, XML well-formedness
and SQL queries against a temporary Civ V schema database.

## Known limitations

- AI never proposes alliances; it accepts only because the network event
  handler bypasses AI valuation.
- Additional alliance types (Civ6 has five) are not implemented.
- No joint-war mechanics, emergencies, alliance-specific units or policies.
