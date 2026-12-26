-- edit:
-- expandable MP Trade Panel size
-- for EUI & vanilla UI
-------------------------------------------------
-- Diplomacy and Advisors Buttons that float out in the screen
-------------------------------------------------
include( "TradeLogic" );
Events.OpenPlayerDealScreenEvent.Add( OnOpenPlayerDealScreen );
Controls.ModifyButton:RegisterCallback( Mouse.eLClick, OnModify );



ContextPtr:SetInputHandler( InputHandler );

Controls.CloseButton:RegisterCallback( Mouse.eLClick, OnBack );

----------------------------------------------------------------
-- 'Active' (local human) player has changed
----------------------------------------------------------------
function OnDiploActivePlayerChanged( iActivePlayer, iPrevActivePlayer )
	if (not ContextPtr:IsHidden()) then
		OnBack();
	end
end
Events.GameplaySetActivePlayer.Add(OnDiploActivePlayerChanged);

local sgPrevCursor = 0;
----------------------------------------------------------------        
----------------------------------------------------------------  
function OnShowHide( bHide )
	if(not bHide) then 
		sgPrevCursor = UIManager:SetUICursor(0);
		LuaEvents.OpenSimpleDiploTrade();
	else
		UIManager:SetUICursor(sgPrevCursor);
	end
end
ContextPtr:SetShowHideHandler( OnShowHide );


----------------------------------------------------------------        
----------------------------------------------------------------  
function OnOpenAILeaderDiploTrade()
	-- An AI leader trade was started while we're open, close ourselves.
	if (not ContextPtr:IsHidden()) then
		OnBack();
	end
end
LuaEvents.OpenAILeaderDiploTrade.Add(OnOpenAILeaderDiploTrade);

-------------------------------------------------
-- NEW: expandable MP Trade Panel size
-------------------------------------------------
local EUI_options = Modding.OpenUserData( "Enhanced User Interface Options", 1);
local timeSinceLastDBWrite = 0;
function OnEditVerticalSize(v)
    if Controls.VerticalSizeDragArea:HasMouseOver() then
        local w, h = UIManager:GetScreenSizeVal();
        local dx, dy = UIManager:GetMouseDelta();
        if Controls.Pockets:IsHidden() then
			local y1 = math.max( math.min( Controls.MainGrid:GetSizeY() - dy, h - 500 ), 300 );
        	if os.clock() - timeSinceLastDBWrite > 0.1 then  -- 0.1s cooldown for DB access
        	    EUI_options.SetValue( "DB_iTradePanelSizeY2", y1 );
        	    timeSinceLastDBWrite = os.clock();
        	end
        	LuaEvents.TradePanelResize(y1, false);
        else
        	local y1 = math.max( math.min( Controls.MainGrid:GetSizeY() - 200 - dy, h - 500 ), 200 );
        	if os.clock() - timeSinceLastDBWrite > 0.1 then  -- 0.1s cooldown for DB access
        	    EUI_options.SetValue( "DB_iTradePanelSizeY", y1 );
        	    timeSinceLastDBWrite = os.clock();
        	end
        	LuaEvents.TradePanelResize(y1, true);
        end
    end
end
function OnMouseEnterDragArea()
    UIManager:SetUICursor(15);
    return true;
end
function OnMouseExitDragArea()
    UIManager:SetUICursor(0);
    return true;
end
function ApplyVerticalSizeChange(dy, bPockets)
    local tablesY, pocketY;
    if bPockets then
    	pocketY = math.floor(dy * 229/349);
    	tablesY = math.floor(dy * 120/349);

    	Controls.MainGrid:SetSizeY(dy + 200);
    	Controls.Pockets:SetSizeY(pocketY);
    	Controls.PocketsVertSeparator:SetSizeY(pocketY + 2);
    	Controls.UsPocketWhole:SetSizeY(pocketY - 9);
    	Controls.UsPocketPanel:SetSizeY(pocketY - 11);
    	Controls.ThemPocketWhole:SetSizeY(pocketY - 9);
    	Controls.ThemPocketPanel:SetSizeY(pocketY - 11);
    else
    	Controls.MainGrid:SetSizeY(dy);
    	local shift = 262 - (Controls.ModifyButton:IsHidden() and Controls.ModifyButton:GetSizeY() or 0)
    		- (Controls.ProposeButton:IsHidden() and Controls.ProposeButton:GetSizeY() or 0)
    		- (Controls.CancelButton:IsHidden() and Controls.CancelButton:GetSizeY() or 0);
    	tablesY = dy - shift;
    end

    Controls.Tables:SetSizeY(tablesY);
    Controls.TablesVertSeparator:SetSizeY(tablesY + 2);
    Controls.UsTableWhole:SetSizeY(tablesY);
    Controls.UsTablePanel:SetSizeY(tablesY - 3);
    Controls.ThemTableWhole:SetSizeY(tablesY);
    Controls.ThemTablePanel:SetSizeY(tablesY - 3);
	Controls.ModificationBlock:SetSizeY(tablesY);

    Controls.UsPocketPanel:CalculateInternalSize();
    Controls.UsPocketPanel:ReprocessAnchoring();
    Controls.ThemPocketPanel:CalculateInternalSize();
    Controls.ThemPocketPanel:ReprocessAnchoring();
    Controls.UsTablePanel:CalculateInternalSize();
    Controls.UsTablePanel:ReprocessAnchoring();
    Controls.ThemTablePanel:CalculateInternalSize();
    Controls.ThemTablePanel:ReprocessAnchoring();
end
LuaEvents.TradePanelResize.Add(ApplyVerticalSizeChange)

Controls.VerticalSizeDragArea:RegisterSliderCallback( OnEditVerticalSize );
Controls.VerticalSizeDragArea:RegisterCallback( Mouse.eMouseEnter, OnMouseEnterDragArea );
Controls.VerticalSizeDragArea:RegisterCallback( Mouse.eMouseExit, OnMouseExitDragArea );

---------------------------------------------------------------------------------
-- Dedicated alliance buttons in the PvP (human-human) trade screen
---------------------------------------------------------------------------------
function OnPvPProposeAlliance()
	local iUs = Game.GetActivePlayer();
	local pDeal = UI.GetScratchDeal();
	if (pDeal == nil or Game.ProposeAlliance == nil) then return; end
	local iThem = pDeal:GetOtherPlayer( iUs );
	if (iThem == nil or iThem < 0 or iThem == iUs) then return; end
	if (Players[iUs] == nil or Players[iThem] == nil) then return; end
	local pUsTeam = Players[iUs]:GetTeam();
	local pThemTeam = Players[iThem]:GetTeam();
	if (pUsTeam.CanInviteToAlliance == nil or not pUsTeam:CanInviteToAlliance(pThemTeam)) then return; end
	Game.ProposeAlliance( iUs, iThem );
	UpdatePvPAllianceButtons();
end

function OnPvPBreakAlliance()
	local iUs = Game.GetActivePlayer();
	local pDeal = UI.GetScratchDeal();
	if (pDeal == nil or Game.BreakAlliance == nil) then return; end
	local iThem = pDeal:GetOtherPlayer( iUs );
	if (iThem == nil or iThem < 0 or iThem == iUs) then return; end
	local pUsTeam = Players[iUs]:GetTeam();
	local pThemTeam = Players[iThem]:GetTeam();
	if (pUsTeam.GetAllianceLevel == nil or pUsTeam:GetAllianceLevel(pThemTeam) <= 0) then return; end
	Game.BreakAlliance( iUs, iThem );
	UpdatePvPAllianceButtons();
end

function UpdatePvPAllianceButtons()
	if (Controls.UsPocketAlliance == nil or Controls.UsPocketBreakAlliance == nil) then return; end
	local iUs = Game.GetActivePlayer();
	local pDeal = UI.GetScratchDeal();
	if (pDeal == nil) then return; end
	local iThem = pDeal:GetOtherPlayer( iUs );
	if (iThem == nil or iThem < 0 or iThem == iUs) then
		Controls.UsPocketAlliance:SetHide( true );
		Controls.UsPocketBreakAlliance:SetHide( true );
		Controls.ThemPocketAlliance:SetHide( true );
		Controls.ThemPocketBreakAlliance:SetHide( true );
		return;
	end
	local pUsTeam = Players[iUs]:GetTeam();
	local pThemTeam = Players[iThem]:GetTeam();
	local bCanForm = (pUsTeam.CanInviteToAlliance ~= nil and pUsTeam:CanInviteToAlliance(pThemTeam));
	local iLevel = (pUsTeam.GetAllianceLevel ~= nil) and pUsTeam:GetAllianceLevel(pThemTeam) or 0;
	for _, btn in ipairs({Controls.UsPocketAlliance, Controls.ThemPocketAlliance}) do
		btn:SetHide( not bCanForm );
		btn:SetText( AllianceText(pUsTeam.HasAnyAlliance ~= nil and pUsTeam:HasAnyAlliance() and "TXT_KEY_ALLIANCE_JOIN" or "TXT_KEY_ALLIANCE_PROPOSE") );
		btn:SetToolTipString( AllianceText("TXT_KEY_ALLIANCE_BONUS_TT") );
	end
	for _, btn in ipairs({Controls.UsPocketBreakAlliance, Controls.ThemPocketBreakAlliance}) do
		btn:SetHide( iLevel <= 0 );
		btn:SetText( AllianceText("TXT_KEY_ALLIANCE_BREAK_BUTTON") );
		btn:SetToolTipString( AllianceText("TXT_KEY_ALLIANCE_BREAK_TT") );
	end
end

if (Controls.UsPocketAlliance ~= nil) then
	Controls.UsPocketAlliance:RegisterCallback( Mouse.eLClick, OnPvPProposeAlliance );
	Controls.ThemPocketAlliance:RegisterCallback( Mouse.eLClick, OnPvPProposeAlliance );
	Controls.UsPocketBreakAlliance:RegisterCallback( Mouse.eLClick, OnPvPBreakAlliance );
	Controls.ThemPocketBreakAlliance:RegisterCallback( Mouse.eLClick, OnPvPBreakAlliance );
end
Events.OpenPlayerDealScreenEvent.Add( UpdatePvPAllianceButtons );
Events.SerialEventGameDataDirty.Add( UpdatePvPAllianceButtons );