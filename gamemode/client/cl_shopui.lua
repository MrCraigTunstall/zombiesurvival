surface.CreateFont("ZSMenuTitle", {font = "hidden_vrs", size = 26, weight = 0, antialias = true, extended = true})
surface.CreateFont("ZSMenuBody", {font = "Roboto", size = 16, weight = 500, antialias = true, extended = true})
surface.CreateFont("ZSMenuHeading", {font = "Roboto", size = 18, weight = 600, antialias = true, extended = true})
surface.CreateFont("ZSMenuSmall", {font = "Roboto", size = 13, weight = 500, antialias = true, extended = true})

local scaledFonts = {Title = {26, 0, "hidden_vrs"}, Heading = {18, 600}, Body = {16, 500}, Small = {13, 500}}
function GM:RefreshMenuScale()
	local width, height = ScrW(), ScrH()
	local scale = math.max(1, math.min(2, width / 1920, height / 1080))
	if self.MenuScale == scale then return scale end
	self.MenuScale = scale
	for name, spec in pairs(scaledFonts) do
		surface.CreateFont("ZSMenuScaled" .. name, {font = spec[3] or "Roboto", size = math.floor(spec[1] * scale + 0.5), weight = spec[2], antialias = true, extended = true})
	end
	return scale
end
GM:RefreshMenuScale()
hook.Add("OnScreenSizeChanged", "ZSMenuScaledFonts", function() GAMEMODE:RefreshMenuScale() end)

local style = ZSHUDStyle
GM.ShopColors = {background = style.Background, header = Color(45, 45, 45, 195), row = Color(18, 18, 18, 185),
	hover = Color(42, 42, 42, 220), selected = Color(40, 20, 20, 210), accent = style.Accent,
	muted = style.Muted, border = style.Border, text = style.Text, warning = style.Warning, highlight = Color(255, 255, 255, 14)}
local colors = GM.ShopColors

local function U(value) return math.floor(value * (GAMEMODE.MenuScale or 1) + 0.5) end

function GM:PaintShopFrame(width, height)
	local headerHeight = self.ShopHeaderHeight or 72
	style.Card(0, 0, width, height)
	surface.SetDrawColor(colors.header)
	surface.DrawRect(0, 0, width, U(headerHeight))
	surface.SetDrawColor(colors.border)
	surface.DrawRect(0, U(headerHeight), width, math.max(1, U(1)))
	surface.SetDrawColor(colors.accent)
	surface.DrawRect(U(16), U(headerHeight - 2), math.min(U(56), math.max(0, width - U(32))), math.max(1, U(2)))
	if height > U(150) then style.Inset(U(12), height - U(50), width - U(24), U(42)) end
end

function GM:StyleShopFrame(frame)
	if self.RefreshCatalogueTranslations then self:RefreshCatalogueTranslations() end
	frame.Paint = self.PaintShopFrame
end

local function SetStyledDisabled(self, disabled)
	local result = self.ZSNativeSetDisabled(self, disabled)
	local foreground = disabled and colors.muted or colors.text
	if foreground ~= self.ZSButtonForeground then
		self.ZSButtonForeground = foreground
		self:SetTextColor(foreground)
	end
	return result
end

function GM:StyleShopButton(button, primary, scaled)
	button:SetFont(scaled and "ZSMenuScaledSmall" or "ZSMenuSmall")
	if button.SetTooltipPanelOverride then button:SetTooltipPanelOverride("ZSShopTooltip") end
	button.ZSButtonPrimary = primary
	if not button.ZSNativeSetDisabled then button.ZSNativeSetDisabled = button.SetDisabled end
	button.SetDisabled = SetStyledDisabled
	button:SetDisabled(not button:IsEnabled())
	button.Paint = function(self, width, height)
		style.Button(0, 0, width, height, self.Hovered or self.Depressed, self.ZSButtonPrimary, not self:IsEnabled())
	end
end

function GM:PaintShopItem(width, height)
	local selected = self.On or self.Selected
	surface.SetDrawColor(selected and colors.selected or self.Hovered and colors.hover or colors.row)
	surface.DrawRect(0, 0, width, height)
	if self.PriceLabel then
		style.Inset(width - U(112), U(6), U(106), height - U(12))
	elseif self.m_PriceLabel then
		style.Inset(width - U(140), U(6), U(134), height - U(12))
	end
	surface.SetDrawColor(colors.highlight)
	surface.DrawRect(1, 1, width - 2, math.max(1, U(1)))
	surface.SetDrawColor(selected and colors.accent or colors.border)
	surface.DrawOutlinedRect(0, 0, width, height)
	if selected then surface.DrawRect(0, 0, math.max(2, U(3)), height) end
end

function GM:PaintShopSearch(width, height)
	style.Inset(0, 0, width, height, self:HasFocus() and colors.accent)
	self:DrawTextEntryText(colors.text, colors.selected, colors.accent)
	if self:GetValue() == "" then
		draw.SimpleText(self:GetPlaceholderText() or "", self.ZSMenuScaled and "ZSMenuScaledBody" or "ZSMenuBody", 8 * (self.ZSMenuScaled and GAMEMODE.MenuScale or 1), height * 0.5, colors.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
end

function GM:StyleShopSearch(entry, scaled)
	entry.ZSMenuScaled = scaled
	entry:SetFont(scaled and "ZSMenuScaledBody" or "ZSMenuBody")
	entry:SetTextColor(colors.text)
	entry:SetHighlightColor(colors.selected)
	entry:SetCursorColor(colors.accent)
	entry.Paint = self.PaintShopSearch
end

function GM:CreateScaledMenuCloseButton(frame, tooltip)
	frame:ShowCloseButton(false)
	local button = vgui.Create("DButton", frame)
	frame.CloseButton = button
	button:SetText("X") self:StyleShopButton(button, false, true)
	button:SetTooltip(tooltip or translate.Get("close"))
	button.DoClick = function() frame:Close() end
	local nativeLayout = frame.PerformLayout
	frame.PerformLayout = function(panel, width, height)
		if nativeLayout then nativeLayout(panel, width, height) end
		local scale = GAMEMODE.MenuScale or 1
		button:SetSize(math.floor(30 * scale + 0.5), math.floor(24 * scale + 0.5))
		button:SetPos(width - math.floor(38 * scale + 0.5), math.floor(4 * scale + 0.5))
	end
	return button
end

function GM:ScaleMenuChoice(choice)
	if choice.ZSScaledChoice then return end
	choice.ZSScaledChoice = true
	local layout = choice.PerformLayout
	choice.PerformLayout = function(control, ...)
		layout(control, ...)
		local scale = GAMEMODE.MenuScale or 1
		control:SetTextInset(math.floor(8 * scale + 0.5), 0)
		if IsValid(control.DropButton) then
			control.DropButton:SetSize(math.floor(15 * scale + 0.5), math.floor(15 * scale + 0.5))
			control.DropButton:AlignRight(math.floor(4 * scale + 0.5))
			control.DropButton:CenterVertical()
		end
	end
	local opened = choice.OnMenuOpened
	choice.OnMenuOpened = function(control, menu)
		if opened then opened(control, menu) end
		local scale = GAMEMODE.MenuScale or 1
		menu.Paint = function(_, width, height) draw.RoundedBox(4, 0, 0, width, height, colors.background) end
		for _, option in ipairs(menu:GetCanvas():GetChildren()) do
			if option.SetFont then
				option:SetFont("ZSMenuScaledBody")
				option:SetTextColor(color_white)
				option.UpdateColours = function(panel) panel:SetTextColor(color_white) end
				option.Paint = function(panel, width, height)
					draw.RoundedBox(4, 0, 0, width, height, panel:IsHovered() and colors.hover or colors.row)
				end
				option:SetTextInset(math.floor(8 * scale + 0.5), 0)
				local layout = option.PerformLayout
				option.PerformLayout = function(panel, width, height)
					layout(panel, width, height)
					panel:SetTall(math.floor(32 * scale + 0.5))
				end
			end
		end
		menu:InvalidateLayout(true)
		local x, y = control:LocalToScreen(0, control:GetTall())
		menu:Open(x, y, false, control)
	end
end

function GM:ScaleMenuSheet(sheet)
	if sheet.ZSScaledMenuSheet then return end
	sheet.ZSScaledMenuSheet = true
	local nativeLayout = sheet.PerformLayout
	sheet.PerformLayout = function(panel, ...)
		local scale = GAMEMODE.MenuScale or 1
		local function pixels(value) return math.floor(value * scale + 0.5) end
		panel:SetPadding(pixels(8))
		panel.tabScroller:DockMargin(pixels(3), 0, pixels(3), 0)
		for _, item in ipairs(panel.Items) do
			local tab = item.Tab
			if not tab.ZSScaledMenuTab then
				tab.ZSScaledMenuTab = true
				local nativeHeight, nativeScheme, nativeTabLayout = tab.GetTabHeight, tab.ApplySchemeSettings, tab.PerformLayout
				tab.GetTabHeight = function(control) return math.floor(nativeHeight(control) * (GAMEMODE.MenuScale or 1) + 0.5) end
				tab.ApplySchemeSettings = function(control)
					nativeScheme(control)
					local factor = GAMEMODE.MenuScale or 1
					local icon = IsValid(control.Image)
					if icon then control.Image:SetSize(math.floor(16 * factor + 0.5), math.floor(16 * factor + 0.5)) end
					control:SetTextInset(math.floor((icon and 26 or 10) * factor + 0.5), math.floor(4 * factor + 0.5))
					local width = control:GetContentSize()
					control:SetSize(width + math.floor(10 * factor + 0.5), control:GetTabHeight())
				end
				tab.PerformLayout = function(control, ...)
					nativeTabLayout(control, ...)
					local factor = GAMEMODE.MenuScale or 1
					if IsValid(control.Image) then control.Image:SetPos(math.floor(7 * factor + 0.5), math.floor(3 * factor + 0.5)) end
				end
			end
			item.Panel:SetPos(panel:GetPadding(), pixels(20) + panel:GetPadding())
		end
		return nativeLayout(panel, ...)
	end
end

local function WrapShopMessageText(text, width, font)
	surface.SetFont(font)
	local _, height = surface.GetTextSize("Mg")
	local lines, line = {}, ""
	local function Append(word)
		local candidate = line == "" and word or line .. " " .. word
		if surface.GetTextSize(candidate) <= width then line = candidate return end
		if line ~= "" then lines[#lines + 1] = line line = "" end
		if surface.GetTextSize(word) <= width then line = word return end
		for character in word:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
			candidate = line .. character
			if line ~= "" and surface.GetTextSize(candidate) > width then lines[#lines + 1] = line line = character else line = candidate end
		end
	end
	for paragraph in (text .. "\n"):gmatch("(.-)\n") do
		for word in paragraph:gmatch("%S+") do Append(word) end
		lines[#lines + 1] = line line = ""
	end
	return table.concat(lines, "\n"), #lines * height
end

function GM:ShowShopMessage(text, title, buttonText)
 self:RefreshMenuScale()
 local function U(value) return math.floor(value * (GAMEMODE.MenuScale or 1) + 0.5) end
 local frame = self.ShopMessageFrame
 if IsValid(frame) then frame:Remove() end
 frame = vgui.Create("DFrame")
 self.ShopMessageFrame = frame
 frame:SetTitle(title or "")
 frame:SetDeleteOnClose(true)
 frame:SetSizable(false)
 surface.SetFont("ZSMenuScaledBody")
 local desiredWidth = surface.GetTextSize(title or "") + U(64)
 for line in ((text or "") .. "\n"):gmatch("(.-)\n") do desiredWidth = math.max(desiredWidth, surface.GetTextSize(line) + U(48)) end
 frame:SetSize(math.min(math.max(U(280), desiredWidth), U(520), ScrW() - U(24)), U(128))
 frame.lblTitle:SetFont("ZSMenuScaledBody")
 self:StyleShopFrame(frame)
 self:CreateScaledMenuCloseButton(frame)
 local scroll = frame:Add("DScrollPanel")
 scroll:SetZPos(2)
 local body = scroll:Add("DLabel")
 body:SetFont("ZSMenuScaledBody")
 body:SetTextColor(color_white)
 body:SetWrap(false)
 body:SetAutoStretchVertical(false)
 body:SetText(text or "")
 local button = frame:Add("DButton")
 button:SetZPos(1)
 button:SetText(buttonText or translate.Get("close"))
 self:StyleShopButton(button, true, true)
 button.DoClick = function() frame:Close() end
 local nativeLayout = frame.PerformLayout
 frame.PerformLayout = function(panel, wide, tall)
  nativeLayout(panel, wide, tall)
  panel.lblTitle:SetPos(U(12), U(6))
  panel.lblTitle:SetSize(wide - U(64), U(26))
  scroll:SetPos(U(16), U(48))
  scroll:SetSize(wide - U(32), math.max(U(24), tall - U(106)))
  button:SetPos(U(16), tall - U(46))
  button:SetSize(wide - U(32), U(30))
 end
 frame.Paint = function(panel, wide, tall)
  style.Card(0, 0, wide, tall, colors.accent)
  style.Inset(U(8), U(8), wide - U(16), U(30))
  surface.SetDrawColor(colors.accent)
  surface.DrawRect(U(8), U(12), U(2), U(22))
 end
 local wide = frame:GetWide()
 body:SetWide(wide - U(32))
 local wrapped, textHeight = WrapShopMessageText(text or "", wide - U(48), "ZSMenuScaledBody")
 body:SetText(wrapped)
 body:SetTall(textHeight)
 frame:SetTall(math.min(ScrH() - U(24), math.max(U(122), textHeight + U(106))))
 body:Dock(TOP)
 frame:InvalidateLayout(true)
 frame:Center()
 frame:MakePopup()
 return frame
end
