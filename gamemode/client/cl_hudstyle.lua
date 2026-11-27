ZSHUDStyle = {}
local style = ZSHUDStyle
style.Background = Color(0, 0, 0, 215)
style.Surface = Color(45, 45, 45, 160)
style.Glass = Color(0, 0, 0, 180)
style.GlassSurface = Color(0, 0, 0, 110)
style.GlassBorder = Color(135, 135, 135, 65)
style.Border = Color(90, 90, 90, 165)
style.Text = Color(235, 235, 235)
style.Muted = Color(175, 175, 175)
style.Accent = Color(200, 60, 60)
style.Danger = Color(220, 50, 50)
style.Warning = Color(220, 190, 70)
style.Track = Color(0, 0, 0, 210)
style.Shadow = Color(0, 0, 0, 90)

local gradient = Material("gui/gradient_down", "smooth")
local fade = Material("gui/gradient", "smooth")
local highlight = Color(255, 255, 255, 10)
local edgeHighlight = Color(150, 150, 150, 55)
local edgeShadow = Color(0, 0, 0, 160)
local insetHighlight = Color(255, 255, 255, 5)
local buttonHover = Color(94, 35, 32, 235)
local buttonSelected = Color(58, 24, 24, 225)
local buttonDisabled = Color(18, 18, 18, 165)
local buttonNormal = Color(0, 0, 0, 195)

local function Gradient(x, y, width, height, color)
 surface.SetMaterial(gradient)
 surface.SetDrawColor(color)
 surface.DrawTexturedRect(x, y, width, height)
end

function style.Scale()
 return math.Clamp(ScrH() / 900, 0.9, 2.4)
end

function style.RebuildFonts()
 local scale = style.Scale()
 for name, spec in pairs({Small = {13, 500}, Label = {14, 600}, Title = {17, 800}, Number = {30, 800}, Health = {44, 800}}) do
  local family = (name == "Number" or name == "Health") and "Typenoksidi_vrs" or name == "Title" and "hidden_vrs" or "Roboto"
  surface.CreateFont("ZSHUD" .. name, {font = family, size = math.floor(spec[1] * scale + 0.5), weight = spec[2], antialias = true, extended = true, shadow = true})
 end
end

function style.Fit(text, font, width)
 surface.SetFont(font)
 if surface.GetTextSize(text) <= width then return text end
 local clipped = ""
 for character in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
  local candidate = clipped .. character
  if surface.GetTextSize(candidate .. "…") > width then break end
  clipped = candidate
 end
 return clipped .. "…"
end

function style.Card(x, y, width, height, accent, glass, background)
 if width <= 2 or height <= 2 then return end
 if glass then
  surface.SetDrawColor(background or style.Glass)
  surface.DrawRect(x, y, width * 0.4, height)
  surface.SetMaterial(fade)
  surface.DrawTexturedRect(x + width * 0.4, y, width * 0.6, height)
  surface.SetDrawColor(edgeShadow)
  surface.DrawTexturedRect(x, y + height - 1, width, 1)
  return
 end
 surface.SetDrawColor(style.Shadow)
 surface.DrawRect(x + 2, y + 2, width - 2, height - 2)
 surface.SetDrawColor(style.Border)
 surface.DrawRect(x, y, width, height)
 surface.SetDrawColor(background or style.Background)
 surface.DrawRect(x + 1, y + 1, width - 2, height - 2)
 Gradient(x + 1, y + 1, width - 2, math.min(height - 2, 90 * style.Scale()), highlight)
 surface.SetDrawColor(edgeHighlight)
 surface.DrawRect(x + 1, y + 1, width - 2, 1)
 surface.SetDrawColor(edgeShadow)
 surface.DrawRect(x + 1, y + height - 2, width - 2, 1)
 if accent then
  local scale = style.Scale()
  surface.SetDrawColor(accent)
  surface.DrawRect(x, y, math.max(2, 2 * scale), math.min(height, 22 * scale))
  surface.DrawRect(x, y, math.min(width, 38 * scale), math.max(1, scale))
 end
end

function style.Inset(x, y, width, height, accent)
 if width <= 2 or height <= 2 then return end
 surface.SetDrawColor(edgeShadow)
 surface.DrawRect(x, y, width, height)
 surface.SetDrawColor(style.GlassSurface)
 surface.DrawRect(x + 1, y + 1, width - 2, height - 2)
 Gradient(x + 1, y + 1, width - 2, height - 2, insetHighlight)
 surface.SetDrawColor(style.GlassBorder)
 surface.DrawRect(x, y + height - 1, width, 1)
 if accent then
  surface.SetDrawColor(accent)
  surface.DrawRect(x, y + 1, math.max(1, style.Scale()), height - 2)
 end
end

function style.Button(x, y, width, height, hovered, selected, disabled)
 if width <= 2 or height <= 2 then return end
 surface.SetDrawColor(selected and style.Accent or hovered and style.Border or style.GlassBorder)
 surface.DrawRect(x, y, width, height)
 surface.SetDrawColor(disabled and buttonDisabled or hovered and buttonHover or selected and buttonSelected or buttonNormal)
 surface.DrawRect(x + 1, y + 1, width - 2, height - 2)
 Gradient(x + 1, y + 1, width - 2, height - 2, disabled and insetHighlight or highlight)
 surface.SetDrawColor(edgeHighlight)
 surface.DrawRect(x + 1, y + 1, width - 2, 1)
 surface.SetDrawColor(edgeShadow)
 surface.DrawRect(x + 1, y + height - 2, width - 2, 1)
 if selected then
  surface.SetDrawColor(style.Accent)
  surface.DrawRect(x + 1, y + 1, math.max(2, style.Scale() * 2), height - 2)
 end
end

style.RebuildFonts()
hook.Add("OnScreenSizeChanged", "ZSHUDStyleFonts", style.RebuildFonts)
