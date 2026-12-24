# Документация для агента-программиста: Механизм 3 (Standalone Alliances)

## Репозиторий и ветки
- `https://github.com/comm9896/civ5-standalone-alliances`, ветка `feature/standalone-alliances`
- База: **`Gedemon/Civ5-DLL`** (чистая BNW SDK 1.0.3.144), **без Tournament Mod и без EUI**
-_upstream: `https://github.com/Gedemon/Civ5-DLL.git`; `myfork` → `comm9896/civ5-standalone-alliances`
- CI: `.github/workflows/standalone-build.yml`, артефакт `StandaloneAlliancesDLL`
- **Независимость:** изменения в Tournament Mod (12.3a, 12.4…) не влияют на этот репозиторий.

## Отличия от Механизма 1
| Аспект | Механизм 1 | Механизм 3 |
|---|---|---|
| База DLL | `civ5-patch` (Tournament Mod) | чистая BNW SDK (`Gedemon/Civ5-DLL`) |
| Зависимость | Tournament Mod + EUI | **нет** |
| UI | EUI-оверрайды | ванильные BNW-файлы из `Assets\DLC\Expansion2\UI\InGame\` |
| Пакет | `AlliancePack.Civ5Pkg` (GUID `{7C4A9E21-...}`, Priority 999) | `StandaloneAlliances.Civ5Pkg` (GUID `{9F2D5B77-...}`, Priority 999) |
| Папка установки | `Assets\DLC\AlliancePack\` | `Assets\DLC\StandaloneAlliances\` |
| Установщик | `tools/patch_alliance.ps1` | `tools/install_standalone.ps1` |

## Состав DLL
Тот же альянсный патч (~696 строк, 18 файлов), перенесённый `patch.exe --fuzz=3` из Механизма 1 и адаптированный:
- `CvGameCoreDLLUtil/include/CvEnums.h` — 2 новых `FromUIDiploEventTypes` (в чистой SDK путь к `CvEnums.h` другой: корень `CvGameCoreDLLUtil/include`, не `CvGameCoreDLL_Expansion2/...`)
- `CvTeam.cpp::Write` — `uiVersion = 1002` (в чистой SDK нет `BUMP_SAVE_VERSION_TEAM`/`SAVE_BACKWARDS_COMPATIBILITY`; в `Read` уже стоит проверка `uiVersion >= 1002`)
- В `CvPlot::updateSight` отсутствует блок `FIX_CHANGEADJACENTSIGHT_RECON_INTERRACTION` → hunk recon пропущен (без потери функциональности)
- `CvGame::CanOpenCityScreen`, `CvGame::setWinner`, `isPermanentAllianceTrading`, `CvPlot::updateSight`, `CvPlayer::getYieldRateModifier` — все присутствуют в чистой SDK
- Все правки под `#ifdef CIV6_ALLIANCES` (флаг в `CvGameCoreDLLPCH.h` до `CvGameCoreDLLUtil.h`)

## Сборка
- `CvGameCoreDLL_Expansion2/_build_gh_actions.vcxproj` скопирован из Механизма 1, **пути мигрированы на `$(SolutionDir)..\`** (в чистой SDK `CvGameCoreDLLUtil`, `CvWorldBuilderMap`, `CvLocalization`, `CvGameDatabase`, `FirePlace`, `ThirdPartyLibs` лежат в корне репозитория, а не внутри `CvGameCoreDLL_Expansion2`).
- Добавлен `FirePlace/include/FireWorks/FCriticalSection.inl` (отсутствовал в Gedemon/Civ5-DLL, требуется `FCriticalSection.h`).
- `.gitignore` переписан: базовая SDK игнорировала всё, кроме `*.h/*.cpp`; разрешены `.github/`, `_build_gh_actions.vcxproj`, `release/`, `tools/`.
- CI требует VS2008 Express + .NET 4 + Windows SDK 7.1 + KB2519277 (кэшируется actions/cache).

## Состав standalone DLC (`release/StandaloneAlliances/`)
- `StandaloneAlliances.Civ5Pkg`
- `UI\`: `AllianceStrings.lua`, `CityBannerManager.lua/.xml`, `CityView.lua`, `DiploList.lua/.xml` — ванильные BNW-версии + альянсный патч (применён `patch.exe --fuzz=3` из `tmp/ui` Механизма 1; `DiploList.xml` взят готовым, т.к. совпадает с ванильным Expansion2)
- `Gameplay\XML\Text\en_US\`, `RU_RU\` — `CIV5GameTextInfos_Alliances.xml` с UTF-8 BOM
- DLL поставляется из CI-артефакта при установке (`tools/install_standalone.ps1`)

## Установка
`tools/install_standalone.ps1` копирует `release\StandaloneAlliances` + `artifacts\CvGameCore_Expansion2.dll` в `Assets\DLC\StandaloneAlliances\`, отключает чужие кастомные DLL (кроме базовых `Expansion*`/`DLC_*`), `-Restore` откатывает. **Не зависит от Tournament Mod и EUI.**

## Ловушки именно Механизма 3
- Пути include/lib в vcxproj: `$(SolutionDir)..\`, иначе `C1083: CvGameCoreDLLUtil_Win32Headers.h`.
- `FCriticalSection.inl` — добавить в `FirePlace/include/FireWorks/`.
- Ванильный `CityBannerManager.lua` не совпадает с EUI: применяется фuzz-патч, проверять `IsAlliedOrSameTeam`, `EmptyPopup`, `RebuildAllCityBanners`.
- `EmptyPopup` путь в standalone: `Assets/UI/InGame/Popups/EmptyPopup` (базовая игра), в Механизме 1 — тот же файл.
- `DiploList.lua` в ванильной BNW отличается от EUI — патч применялся с fuzz; после любых правок валидировать `tools/check_lua.ps1` (Lua 5.1).

## Перенос исправлений из Механизма 1 в Механизм 3
1. В `civ5-patch-alliances` сгенерировать diff по `CvGameCoreDLL_Expansion2` (только альянсные коммиты).
2. В `civ5-standalone-sdk` применить `patch.exe -p1 --batch --forward --fuzz=3`, проверить `.rej`, нормализовать CRLF (`core.autocrlf=true`), исправить `uiVersion=1002` и `CvEnums.h`.
3. Для UI: diff `tmp/ui` применить к ванильным копиям в `tmp/ui` standalone, синхронизировать `release/StandaloneAlliances/UI`.
4. Валидация Lua/XML, CI, установка и регрессионный прогон (SP + MP, вход в город, общий обзор, joint victory).
