# Документация для агента-программиста: Механизм 1 (AlliancePack для Tournament Mod)

## Репозиторий и ветки
- `https://github.com/comm9896/civ5-patch-alliances`, ветка `feature/alliances-mvp`
- База: `catscatsforever/Civ5-Patch`, тег `12.3a` (ранее `12.2a`, выполнен ребаз)
- Форк для CI/релизов: `myfork` → `https://github.com/comm9896/civ5-patch-alliances`
-上下游: `origin` → `https://github.com/catscatsforever/Civ5-Patch.git`

## Что где лежит
- `CvGameCoreDLL_Expansion2/` — DLL-патч (~696 строк, 19 файлов), все вставки под `#ifdef CIV6_ALLIANCES`
- `_Defines.h` / `CvDefines.h` / `CvGameCoreDLLPCH.h` — feature-флаг и константы; флаг объявлен **до** `CvGameCoreDLLUtil.h`
- `tmp/ui/`, `UI/` — EUI-оверрайды; править `tmp/ui`, синхронизировать в `UI` и `release/AlliancePack/UI`
- `release/AlliancePack/` — исходник DLC (Civ5Pkg, UI, Gameplay/XML/Text, version.txt)
- `release/manifest.json` — таблица «версия Tournament Mod → AlliancePack → asset_url → sha256»
- `tools/patch_alliance.ps1`, `Обновить Альянсы.bat` — установщик/патчер с version lock и проверкой git
- `tools/make_release.ps1` — сборка чистого `AlliancePack_<version>.zip`
- `tools/validate.ps1`, `check_lua.ps1`, `validate_sql.ps1` — валидация перед каждым коммитом
- `.github/workflows/alliance-build.yml` — CI (VS2008 v90 + SDK 7.1), артефакт `CvGameCore_Expansion2`

## Ключевые точки DLL
| Файл | Что добавлено |
|---|---|
| `CvTeam.h/.cpp` | `m_aiAllianceLevel/Points`, `GetAllianceLevel/Points`, `Set/Change`, `CanFormAlliance`, `BreakAlliance`, `SyncAllianceSight`, `GetAllianceScore/VictoryPoints`, `doTurn()` очки/уровни, `Read/Write` (версия 1002), `isPermanentAllianceTrading()=true`, разрыв в `DoDeclareWar` |
| `CvPlot.h/.cpp` | `changeAdjacentSightForAllies()`, вызовы в `updateSight()` (owned/unit/recon), `GameplayUnitVisibility(true)` в `updateVisibility()`, `isInvisibleVisible()` |
| `CvUnit.cpp` | `isInvisible()` возвращает false для союзной команды |
| `CvDealClasses.cpp` | `IsPossibleToTradeItem` для `TRADE_ITEM_PERMANENT_ALLIANCE`, `AddPermamentAlliance()`, ветка в `FinalizeDeal` (уровень 1, open borders, `SyncAllianceSight`) |
| `CvGame.h/.cpp` | `ProposeAlliance`, `BreakAlliance` (через `DoFromUIDiploEvent`), `UniteAllianceForVictory` в `setWinner`, **`CanOpenCityScreen`** (разрешает союзный город) |
| `CvDiplomacyAI.cpp` | обработчики `FROM_UI_DIPLO_EVENT_HUMAN_PROPOSE_ALLIANCE` (человек-партнёр接受的 pending deal, ИИ авто-принятие) и `..._BREAK_ALLIANCE`, уведомления `DLLUI->AddMessage` |
| `CvPlayer.cpp` | `getYieldRateModifier()` бонусы по уровню |
| `CvEnums.h` | 2 новых `FromUIDiploEventTypes` |
| `Lua/CvLuaTeam.*`, `Lua/CvLuaGame.*` | `GetAllianceLevel/Points/Score/VictoryPoints/CanFormAlliance`, `ProposeAlliance`, `BreakAlliance` |

## Lua API (для UI)
`Teams[t]:GetAllianceLevel(otherTeam)`, `GetAlliancePoints`, `CanFormAlliance`, `GetAllianceScore`, `GetAllianceVictoryPoints`;
`Game.ProposeAlliance(fromPlayer, toPlayer)`, `Game.BreakAlliance(fromPlayer, toPlayer)`.

## UI-файлы и奚-utils
- `AllianceStrings.lua` — `AllianceText(key)` с fallback (RU) при отсутствии ключа в базе
- `DiploList.lua/.xml` — `AllianceButton`, `BreakAllianceButton`, `ViewAllyCityButton`, `EmptyPopup`; кнопки + ПКМ + статус «Союз I (N)» + суммарные очки в тултипе
- `CityBannerManager.lua/.xml` — `IsAlliedOrSameTeam`, `EmptyPopup`, `g_TeamIM` для союза без командных кнопок, `RebuildAllCityBanners` на `SerialEventGameDataDirty`, `OnBannerClick` с `QueuePopup(EmptyPopup, GenericPopup+1)` + `SetCityScreenViewingMode(true)` + `DoSelectCityAtPlot`
- `CityView.lua` — `IsAlliedOrSameTeamCityView`, не очищать `ClearCityUIInfo` для союзника; read-only кнопки уже отключены базой
- `SimpleDiploTrade.lua/.xml` — 4 кнопки альянса в PvP-окне сделки
- `TradeLogic.lua` — кнопки DoF скрыты во избежание дублей
- `VictoryProgress.lua` — тултип суммарных очков альянса
- **Обязательно:** XML локализации с UTF-8 BOM (`EF BB BF`), otherwise движок их не загружает.

## Процесс обновления на новый релиз Tournament Mod
1. `git fetch origin --tags`; `git rebase <новый_тег>` (при ребазе на 12.3a был 1 конфликт `MPModsPack.Civ5Pkg` add/add — оставить `<TextData>`).
2. Проверить `_Defines.h`: `BUMP_SAVE_VERSION_TEAM 1002` + новые дефайны апстрима.
3. Сверить `tmp/ui` с upstream: приChanges в наших файлах перенести (на 12.3a — 1 строка в `CityBannerManager.lua` tooltip'а здоровья).
4. Синхронизировать `tmp/ui → UI → release/AlliancePack/UI`, обновить `version.txt`, `manifest.json`.
5. Валидация: `tools/validate.ps1 -ChangedOnly` (32-bit PowerShell).
6. `git push --force-with-lease myfork feature/alliances-mvp` → CI → скачать артефакт → `tools/make_release.ps1 -Version <версия>` → создать GitHub Release и загрузить zip → прописать `asset_url`/`sha256` в manifest.
7. Проверить установку: `tools/patch_alliance.ps1 -CheckOnly`, затем установка.

## Частые ловушки
- `ui_check.bat` в Tournament Mod удаляет `UI\` и не копирует `AllianceStrings.lua`/`DiploList.xml` — **не запускать** и не класть наши файлы туда.
- Только одна кастомная DLL: патчер отключает чужую `.dll` → `.disabled` (не трогать базовые `Expansion2` / `DLC_*`).
- `IsAlliedOrSameTeam` определён в `CityBannerManager.lua` — в `DiploList.lua` и `CityView.lua` нужны **локальные** копии (разные Lua-контексты).
- `EmptyPopup` обязателен для открытия чужого города (паттерн из `EspionageOverview.lua`), плюс `CvGame::CanOpenCityScreen` в DLL.
- Логи: `LoggingEnabled = 1`, `MessageLog = 1` → `Lua.log` (маркеры `ALLIANCE_MOD`).

## Тест-чеклист
Заключение/разрыв союза, кнопки в DiploList и PvP, ПКМ, общий обзор в реальном времени при движении юнитов, видимость союзных юнитов, баннер союзного города, вход в город (ЛКМ и кнопка), суммарные очки, совместная победа, save/load, 2 клиента MP (согласие человека).
