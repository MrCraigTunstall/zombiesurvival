local function U(value) return math.floor(value * (GAMEMODE.MenuScale or 1) + 0.5) end
if GM and IsValid(GM.HelpMenu) then GM.HelpMenu:Remove() GM.HelpMenu = nil end

local function Layout(menu)
	if GAMEMODE.RefreshMenuScale then GAMEMODE:RefreshMenuScale() end
	local width, height = ScrW(), ScrH()
	menu.LayoutDirty = nil
	if menu.LayoutWidth == width and menu.LayoutHeight == height then return end
	menu.LayoutWidth, menu.LayoutHeight = width, height
	menu:SetSize(math.min(U(1040), width - U(32)), math.min(U(600), height - U(64)))
	menu:Center()
	menu.Scroll:GetVBar():SetWide(U(12))
	menu.Navigation:GetVBar():SetWide(U(10))
	menu:InvalidateLayout(true)
end

local childLimits = {{"m_PlayerModels", 940, 600}, {"m_PlayerColors", 940, 600}, {"m_SpectatorBrowser", 700, 550}}
local function LayoutChildren()
	local width, height = ScrW(), ScrH()
	for _, limit in ipairs(childLimits) do
		local frame = GAMEMODE[limit[1]]
		if IsValid(frame) and frame:IsVisible() then
			local targetWidth, targetHeight = math.min(limit[2], width - 32), math.min(limit[3], height - 64)
			local x, y = frame:GetPos()
			if frame:GetWide() ~= targetWidth or frame:GetTall() ~= targetHeight or x ~= math.floor((width - targetWidth) / 2) or y ~= math.floor((height - targetHeight) / 2) then
				frame:SetSize(targetWidth, targetHeight)
				frame:Center()
				frame:InvalidateLayout(true)
			end
		end
	end
end

local function UpdateSpectateButton(menu, revision, getter)
	if not IsValid(MySelf) then return end
	local teamid = MySelf:Team()
	if menu.LastTeam == teamid and menu.SpectateRevision == revision and menu.SpectateGetter == getter then return end
	menu.LastTeam = teamid
	menu.SpectateRevision, menu.SpectateGetter = revision, getter
	local text = translate.Get(teamid == TEAM_SPECTATOR and "mm_unsp" or "mm_sp")
	if menu.SpectateButton.Title:GetText() ~= text then menu.SpectateButton.Title:SetText(text) end
end

local function UpdateLabels(menu)
	local revision, getter = translate.GetRevision(), translate.Get
	if menu.LanguageRevision ~= revision or menu.LanguageGetter ~= getter then
		menu.LanguageRevision, menu.LanguageGetter = revision, getter
		for _, entry in ipairs(menu.LocalizedLabels) do
			local text = getter(entry[2])
			if entry[1]:GetText() ~= text then entry[1]:SetText(text) end
		end
		for _, entry in ipairs(menu.TooltipLabels) do
			local text = getter(entry[2])
			if entry[1].TranslatedTooltip ~= text then
				entry[1].TranslatedTooltip = text
				entry[1]:SetTooltip(text)
			end
		end
	end
	UpdateSpectateButton(menu, revision, getter)
end

function GM:ShowHelp()
	local menu = self.HelpMenu
	if IsValid(menu) and menu:IsVisible() then
		menu:Close()
		return
	end
	PlayMenuOpenSound()
	if not IsValid(menu) then
		menu = vgui.Create("DFrame")
		menu:SetVisible(false)
		self.HelpMenu = menu
		menu:SetTitle("")
		menu:ShowCloseButton(false)
		menu:SetDraggable(false)
		menu:SetDeleteOnClose(false)
		menu.ShopHeaderHeight = 76
		self:StyleShopFrame(menu)
		local colors, style = self.ShopColors, ZSHUDStyle
		menu.Paint = function(panel, width, height)
			GAMEMODE.PaintShopFrame(panel, width, height)
			if panel.HasSidebar then style.Inset(U(12), U(88), U(256), height - U(144)) end
		end
		menu.Title = EasyLabel(menu, translate.Get("mm_menu"), "ZSMenuScaledTitle", colors.text)
		menu.Title:SetContentAlignment(4)
		menu.Subtitle = EasyLabel(menu, translate.Get("mm_hub_description"), "ZSMenuScaledSmall", colors.muted)
		menu.CloseButton = vgui.Create("DButton", menu)
		menu.CloseButton:SetText(translate.Get("mm_close"))
		self:StyleShopButton(menu.CloseButton, false, true)
		menu.CloseButton.DoClick = function() if IsValid(menu) then menu:Close() end end
		menu.Scroll = vgui.Create("DScrollPanel", menu)
		menu.Navigation = vgui.Create("DScrollPanel", menu)
		for _, scroll in ipairs({menu.Scroll, menu.Navigation}) do
			local bar = scroll:GetVBar()
			bar:SetWide(U(12))
			bar.Paint = function(_, width, height) style.Inset(0, 0, width, height) end
			for _, button in ipairs({bar.btnUp, bar.btnDown, bar.btnGrip}) do
				button.Paint = function(panel, width, height) style.Button(0, 0, width, height, panel.Hovered, false, false) end
			end
		end
		menu.Cards, menu.TooltipLabels = {}, {}
		menu.LocalizedLabels = {{menu.Title, "mm_menu"}, {menu.Subtitle, "mm_hub_description"}, {menu.CloseButton, "mm_close"}}
		local actions = {
			{"help_help", "mm_help_description", function() MakepHelp() end, "icon16/book_open.png"},
			{"mm_options", "mm_options_description", function() MakepOptions() end, "icon16/cog.png"},
			{"mm_pm3", "mm_models_description", function() MakepPlayerModel() end, "icon16/user.png"},
			{"mm_cosmetics", "mm_cosmetics_description", function() RunConsoleCommand("zs_cosmetics") end, "icon16/star.png"},
			{"taunt_title", "taunt_description", function() GAMEMODE:OpenTauntMenu() end, "icon16/emoticon_smile.png"},
			{"mm_pc", "mm_color_description", function() MakepPlayerColor() end, "icon16/color_wheel.png"},
			{"mapvote_title", "mm_mapvote_description", function() GAMEMODE:OpenMapVote() end, "icon16/map.png"},
			{"mm_spectators", "mm_spectators_description", function() MakepSpectators() end, "icon16/group.png"},
			{"mm_sp", "mm_spectate_description", function() RunConsoleCommand("spectate") end, "icon16/eye.png"},
			{"mm_credits", "mm_credits_description", function() MakepCredits() end, "icon16/heart.png"},
			{"mm_credits2", "mm_credits_description", function() MakepCredits2() end, "icon16/heart.png"},
			{"notification_details_title", "notification_details_description", function() GAMEMODE:OpenNotificationDetails() end, "icon16/information.png"}
		}
		for _, action in ipairs(actions) do
			local callback = action[3]
			local button = vgui.Create("DButton", menu.Scroll:GetCanvas())
			button:SetText("")
			self:StyleShopButton(button, false, true)
			button.ActionID = action[1]
			button.NavigationAction = #menu.Cards < 4
			button.Paint = function(panel, width, height)
				style.Button(0, 0, width, height, panel.Hovered or panel.Depressed, false, false)
				style.Inset(U(12), U(12), U(32), U(32))
				surface.SetDrawColor(panel.NavigationAction and colors.accent or colors.border)
				surface.DrawRect(0, U(8), U(panel.NavigationAction and 3 or 1), height - U(16))
				surface.SetDrawColor(colors.border)
				surface.DrawRect(U(14), U(52), width - U(28), math.max(1, U(1)))
			end
			button.DoClick = function() if IsValid(menu) then menu:Close() callback() end end
			button.Icon = vgui.Create("DImage", button)
			button.Icon:SetImage(action[4])
			button.Icon:SetMouseInputEnabled(false)
			button.Title = EasyLabel(button, translate.Get(action[1]), "ZSMenuScaledHeading", colors.text)
			button.Title:SetMouseInputEnabled(false)
			button.Title:SetContentAlignment(4)
			button.Title:SetWrap(true)
			button.Description = EasyLabel(button, translate.Get(action[2]), "ZSMenuScaledSmall", colors.muted)
			button.Description:SetWrap(true)
			button.Description:SetMouseInputEnabled(false)
			button:SetTooltipPanelOverride("ZSShopTooltip")
			menu.TooltipLabels[#menu.TooltipLabels + 1] = {button, action[2]}
			menu.LocalizedLabels[#menu.LocalizedLabels + 1] = {button.Description, action[2]}
			if action[1] ~= "mm_sp" then menu.LocalizedLabels[#menu.LocalizedLabels + 1] = {button.Title, action[1]} end
			button.PerformLayout = function(panel, width, height)
				panel.Icon:SetPos(U(20), U(20))
				panel.Icon:SetSize(U(16), U(16))
				panel.Title:SetPos(U(56), U(10))
				panel.Title:SetSize(width - U(68), U(40))
				panel.Description:SetVisible(not panel.Short)
				panel.Description:SetPos(U(14), panel.Short and U(46) or U(58))
				panel.Description:SetSize(width - U(28), panel.Short and 0 or math.max(0, height - U(66)))
			end
			menu.Cards[#menu.Cards + 1] = button
			if action[1] == "mm_sp" then menu.SpectateButton = button end
		end
		menu.PerformLayout = function(panel, width, height)
			panel.Short = height < U(360)
			panel.ShopHeaderHeight = panel.Short and 48 or 76
			panel.Title:SetPos(U(20), U(8))
			panel.Title:SetSize(width - U(40), U(34))
			panel.Subtitle:SetPos(U(20), U(48))
			panel.Subtitle:SetSize(width - U(40), U(20))
			panel.Subtitle:SetVisible(not panel.Short)
			panel.CloseButton:SetSize(U(115), U(32))
			panel.CloseButton:SetPos(width - U(131), height - U(40))
			panel.HasSidebar = width >= U(900) and not panel.Short
			local top = panel.Short and U(60) or U(92)
			local availableHeight = height - top - U(panel.Short and 48 or 56)
			panel.Navigation:SetVisible(panel.HasSidebar)
			panel.Navigation:SetPos(U(20), top)
			panel.Navigation:SetSize(U(240), availableHeight)
			local contentX = panel.HasSidebar and U(284) or U(16)
			panel.Scroll:SetPos(contentX, top)
			panel.Scroll:SetSize(width - contentX - U(16), availableHeight)
			local available = panel.Scroll:GetWide() - U(16)
			local gap = U(12)
			local columns = math.max(1, math.min(2, math.floor((available + gap) / (U(250) + gap))))
			local buttonWidth = (available - (columns - 1) * gap) / columns
			local buttonHeight = U(panel.Short and 64 or 100)
			local navigationCount, contentCount = 0, 0
			for _, button in ipairs(panel.Cards) do
				button.Short = panel.Short
				if panel.HasSidebar and button.NavigationAction then
					if button:GetParent() ~= panel.Navigation:GetCanvas() then button:SetParent(panel.Navigation:GetCanvas()) end
					button:SetSize(U(224), buttonHeight)
					button:SetPos(0, navigationCount * (buttonHeight + gap))
					navigationCount = navigationCount + 1
				else
					if button:GetParent() ~= panel.Scroll:GetCanvas() then button:SetParent(panel.Scroll:GetCanvas()) end
					button:SetSize(buttonWidth, buttonHeight)
					button:SetPos(contentCount % columns * (buttonWidth + gap), math.floor(contentCount / columns) * (buttonHeight + gap))
					contentCount = contentCount + 1
				end
			end
			panel.Navigation:GetCanvas():SetTall(math.max(0, navigationCount * (buttonHeight + gap) - gap))
			panel.Scroll:GetCanvas():SetTall(math.max(0, math.ceil(contentCount / columns) * (buttonHeight + gap) - gap))
		end
		local nativeThink = menu.Think
		menu.Think = function(panel)
			if not panel:IsVisible() then return end
			if panel.LayoutDirty then Layout(panel) end
			if nativeThink then nativeThink(panel) end
			local now = RealTime()
			if now < (panel.NextStateRefresh or 0) then return end
			panel.NextStateRefresh = now + 0.25
			UpdateLabels(panel)
		end
		menu.OnRemove = function(panel)
			panel.Cards, panel.LocalizedLabels, panel.TooltipLabels = nil, nil, nil
			panel.SpectateButton, panel.Scroll, panel.Navigation = nil, nil, nil
			panel.Title, panel.Subtitle, panel.CloseButton = nil, nil, nil
			panel.LanguageGetter, panel.SpectateGetter = nil, nil
			if self.HelpMenu == panel then self.HelpMenu = nil end
		end
	end
	Layout(menu)
	UpdateLabels(menu)
	menu:SetVisible(true)
	menu:MakePopup()
	return menu
end

hook.Add("OnScreenSizeChanged", "ZSMainMenuLayout", function()
	local menu = GAMEMODE.HelpMenu
	if IsValid(menu) then
		if menu:IsVisible() then Layout(menu) else menu.LayoutDirty = true end
	end
	LayoutChildren()
end)
