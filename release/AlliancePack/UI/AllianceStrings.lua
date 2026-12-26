-- Fallback localization for alliance UI.  Used only when the DLC TextData
-- localization XML has not been loaded into the game's localization database.
ALLIANCE_FALLBACK = {
	["TXT_KEY_ALLIANCE_GENERAL"] = "Союз",
	["TXT_KEY_ALLIANCE_LEVEL"] = "Уровень",
	["TXT_KEY_ALLIANCE_POINTS"] = "Очки союза",
	["TXT_KEY_ALLIANCE_PROPOSE"] = "Предложить союз",
	["TXT_KEY_ALLIANCE_FORMED"] = "Союз заключён",
	["TXT_KEY_ALLIANCE_BREAK_BUTTON"] = "Расторгнуть союз",
	["TXT_KEY_ALLIANCE_BREAK_TT"] = "Прекратить союз с этой цивилизацией.",
	["TXT_KEY_ALLIANCE_BROKEN"] = "Союз расторгнут",
	["TXT_KEY_ALLIANCE_VIEW_CITY"] = "Город союзника",
	["TXT_KEY_ALLIANCE_EXISTS"] = "Союз уже заключён",
	["TXT_KEY_ALLIANCE_BREAK_ON_WAR"] = "Объявление войны расторгает союз.",
	["TXT_KEY_ALLIANCE_BONUS_TT"] = "Союз даёт открытые границы, общий обзор и доступ к городам союзника.",
	["TXT_KEY_ALLIANCE_RETURN_TO_MAP"] = "Вернуться к карте",
	["TXT_KEY_ALLIANCE_CITY_VIEW_TITLE"] = "Просмотр города союзника",
	["TXT_KEY_ALLIANCE_TOTAL_SCORE"] = "Суммарные очки альянса",
	["TXT_KEY_ALLIANCE_TOTAL_VP"] = "Очки победы альянса",
	["TXT_KEY_ALLIANCE_JOIN"] = "Пригласить в альянс",
	["TXT_KEY_ALLIANCE_LEAVE_FIRST"] = "Выйдите из текущего альянса, чтобы принять новый",
	["TXT_KEY_ALLIANCE_JOINED"] = "Присоединение к альянсу",
	["TXT_KEY_ALLIANCE_NON_AGGRESSION"] = "Пакт о ненападении (3 хода)",
};

function AllianceText( key )
	if (Locale ~= nil and Locale.HasTextKey ~= nil and Locale.HasTextKey(key)) then
		return Locale.ConvertTextKey(key);
	end
	return ALLIANCE_FALLBACK[key] or key;
end
