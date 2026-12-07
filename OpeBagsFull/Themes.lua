local _, ns = ...

-- Themes. Every window and button goes through ns.Skin(kind, frame) (Core.lua),
-- which lands in ns.RegisterSkin here. A theme styles an element by kind:
--   "panel"     the Make room panel and the list manager window
--   "button"    push buttons
--   "close"     the X button
--   "editbox"   text boxes
--   "bagbutton" the icon beside the backpack
--
-- Built-in themes (Classic, Modern, Dark) only recolor Blizzard's own art, so
-- switching between them is instant and fully reversible. The ElvUI and
-- EllesmereUI themes hand our frames to those addons' own skinning, which
-- can't be undone: switching away from them needs a /reload.

local WHITE = "Interface\\Buttons\\WHITE8X8"
local CLASSIC_BACKDROP = {
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
	tile = true, tileSize = 32, edgeSize = 32,
	insets = { left = 11, right = 12, top = 12, bottom = 11 },
}
local GOLD = { 1, 0.82, 0 }

local elements = {} -- { kind, frame, locked = themeKey once skinned irreversibly }
local reloadOffered = false -- once per theme change, not once per frame

---------------------------------------------------------------------------
-- Detecting ElvUI and EllesmereUI
---------------------------------------------------------------------------

local function ElvUISkins()
	local elv = _G.ElvUI
	local E = type(elv) == "table" and elv[1]
	if type(E) ~= "table" or type(E.GetModule) ~= "function" then
		return
	end
	local ok, S = pcall(E.GetModule, E, "Skins")
	if ok and type(S) == "table" then
		return S
	end
end

-- EllesmereUI hands us a skin object once it has run our registered callback;
-- it never does if the user turned its third-party skins off.
local ellesmereSkin

local function TryRegisterEllesmere()
	local eui = _G.EllesmereUI
	if ns.ellesmereRegistered or type(eui) ~= "table" or type(eui.RegisterSkin) ~= "function" then
		return
	end
	ns.ellesmereRegistered = true
	pcall(eui.RegisterSkin, "OpeBagsFull", function(S)
		ellesmereSkin = S
		ns.ApplyTheme()
	end)
end

---------------------------------------------------------------------------
-- Built-in themes: recolor, never replace
---------------------------------------------------------------------------

local function TintTextures(frame, tint)
	local list = {}
	local function Add(tex)
		if tex then
			list[#list + 1] = tex
		end
	end
	Add(frame.Left)
	Add(frame.Middle)
	Add(frame.Right)
	for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
		if frame[getter] then
			Add(frame[getter](frame))
		end
	end
	for _, tex in ipairs(list) do
		if tex.SetVertexColor then
			if tex.SetDesaturated then
				tex:SetDesaturated(tint ~= nil)
			end
			if tint then
				tex:SetVertexColor(tint[1], tint[2], tint[3])
			else
				tex:SetVertexColor(1, 1, 1)
			end
		end
	end
end

-- colors: bg, border, accent (title and icon border), button (tint, or nil to
-- keep Blizzard's own buttons).
local function BuiltIn(colors)
	return function(kind, frame)
		if kind == "panel" then
			if not frame.SetBackdrop then
				return
			end
			local opacity = math.max(0, math.min(100, ns.db and ns.db.bgOpacity or 100)) / 100
			if colors then
				frame:SetBackdrop({
					bgFile = WHITE, edgeFile = WHITE, edgeSize = 1,
					insets = { left = 1, right = 1, top = 1, bottom = 1 },
				})
				frame:SetBackdropColor(colors.bg[1], colors.bg[2], colors.bg[3], colors.bg[4] * opacity)
				frame:SetBackdropBorderColor(unpack(colors.border))
			else
				frame:SetBackdrop(CLASSIC_BACKDROP)
				frame:SetBackdropColor(1, 1, 1, opacity)
				frame:SetBackdropBorderColor(1, 1, 1, 1)
			end
			if frame.title then
				local c = colors and colors.accent or GOLD
				frame.title:SetTextColor(c[1], c[2], c[3])
			end
		elseif kind == "menu" then
			-- dropdown lists: always a small flat box, never the big dialog frame
			if frame.SetBackdrop then
				local bg = colors and colors.bg or { 0.08, 0.08, 0.1, 0.97 }
				local border = colors and colors.border or { 0.6, 0.5, 0.2, 1 }
				frame:SetBackdrop({
					bgFile = WHITE, edgeFile = WHITE, edgeSize = 1,
					insets = { left = 1, right = 1, top = 1, bottom = 1 },
				})
				frame:SetBackdropColor(bg[1], bg[2], bg[3], 0.98)
				frame:SetBackdropBorderColor(border[1], border[2], border[3], 1)
			end
		elseif kind == "button" or kind == "editbox" then
			TintTextures(frame, colors and colors.button)
		elseif kind == "bagbutton" then
			if frame.Border then
				local c = colors and colors.accent or { 1, 1, 1 }
				frame.Border:SetVertexColor(c[1], c[2], c[3])
			end
		end
	end
end

---------------------------------------------------------------------------
-- ElvUI
---------------------------------------------------------------------------

local function ApplyElvUI(kind, frame)
	local S = ElvUISkins()
	if not S then
		return false
	end
	if kind == "panel" or kind == "menu" then
		if frame.SetTemplate then
			frame:SetTemplate("Transparent")
		elseif S.HandleFrame then
			S:HandleFrame(frame, true, "Transparent")
		end
	elseif kind == "button" and S.HandleButton then
		S:HandleButton(frame)
	elseif kind == "checkbox" and S.HandleCheckBox then
		S:HandleCheckBox(frame)
	elseif kind == "close" and S.HandleCloseButton then
		S:HandleCloseButton(frame)
	elseif kind == "editbox" and S.HandleEditBox then
		S:HandleEditBox(frame)
	else
		return false -- nothing to do for this kind, so nothing was made permanent
	end
	return true
end

---------------------------------------------------------------------------
-- EllesmereUI
---------------------------------------------------------------------------

local function ApplyEllesmere(kind, frame)
	local S = ellesmereSkin
	if not S then
		return false
	end
	local fn
	if kind == "panel" or kind == "menu" then
		fn = S.Shell
	elseif kind == "button" then
		fn = S.Button
	elseif kind == "close" then
		fn = S.CloseButton
	elseif kind == "editbox" then
		fn = S.EditBox
	end
	if type(fn) ~= "function" then
		return false
	end
	return pcall(fn, frame) and true or false
end

---------------------------------------------------------------------------
-- Registry
---------------------------------------------------------------------------

ns.themes = {
	classic = {
		label = "Classic",
		note = "The original dialog look.",
		available = function() return true end,
		apply = BuiltIn(nil),
	},
	modern = {
		label = "Modern",
		note = "A flat dark panel with a gold edge; buttons keep the game's own style.",
		available = function() return true end,
		apply = BuiltIn({ bg = { 0.06, 0.07, 0.09, 0.96 }, border = { 0.62, 0.5, 0.18, 1 }, accent = GOLD }),
	},
	dark = {
		label = "Dark",
		note = "A flat near-black panel with grey buttons.",
		available = function() return true end,
		apply = BuiltIn({
			bg = { 0.05, 0.05, 0.06, 0.97 }, border = { 0.32, 0.32, 0.35, 1 },
			accent = { 0.85, 0.85, 0.9 }, button = { 0.42, 0.42, 0.46 },
		}),
	},
	elvui = {
		label = "ElvUI",
		note = "Matches your ElvUI skin. Switching away asks for a reload.",
		available = function() return ElvUISkins() ~= nil end,
		apply = ApplyElvUI,
		permanent = true,
	},
	ellesmere = {
		label = "EllesmereUI",
		note = "Matches your EllesmereUI skin. Switching away asks for a reload.",
		available = function() return ellesmereSkin ~= nil end,
		apply = ApplyEllesmere,
		permanent = true,
	},
}

-- Order in menus.
ns.THEME_ORDER = { "classic", "modern", "dark", "elvui", "ellesmere" }

-- The theme actually in use: the saved choice if it's available, otherwise
-- "auto": ElvUI, then EllesmereUI, then Classic.
function ns.ResolveTheme()
	local want = ns.db and ns.db.theme or "auto"
	local theme = ns.themes[want]
	if theme and theme.available() then
		return want
	end
	for _, key in ipairs({ "elvui", "ellesmere" }) do
		if want == "auto" and ns.themes[key].available() then
			return key
		end
	end
	return "classic"
end

-- {value, label} for menus, only what this install can use.
function ns.ThemeChoices()
	local choices = { { "auto", "Automatic" } }
	for _, key in ipairs(ns.THEME_ORDER) do
		if ns.themes[key].available() then
			choices[#choices + 1] = { key, ns.themes[key].label }
		end
	end
	return choices
end

local function Style(element, key)
	local theme = ns.themes[key]
	if element.locked then
		-- ElvUI / EllesmereUI can't be undone on a live frame.
		if element.locked ~= key and not reloadOffered then
			reloadOffered = true
			if not ns.Confirm("Ope! Bag's Full needs a reload to finish switching themes. Reload the UI now?",
				"Reload now", "Later", ReloadUI) then
				ns.Print("Type /reload to finish switching themes.")
			end
		end
		return
	end
	local ok, result = pcall(theme.apply, element.kind, element.frame)
	if ok and result and theme.permanent then
		element.locked = key
	end
end

function ns.ApplyTheme()
	local key = ns.ResolveTheme()
	-- Offer a reload only when the theme actually changed, not when something
	-- else (the opacity slider) re-applies the same one.
	reloadOffered = key == ns.activeTheme
	ns.activeTheme = key
	for _, element in ipairs(elements) do
		Style(element, key)
	end
end

-- Called from ns.Skin for every frame we create.
function ns.RegisterSkin(kind, frame)
	local element = { kind = kind, frame = frame }
	elements[#elements + 1] = element
	if ns.db then
		Style(element, ns.ResolveTheme())
	end
end

function ns.SetTheme(key)
	if key ~= "auto" and not (ns.themes[key] and ns.themes[key].available()) then
		return false
	end
	ns.db.theme = key
	ns.ApplyTheme()
	return true
end

ns.RegisterEvent("PLAYER_LOGIN", function()
	TryRegisterEllesmere()
	ns.ApplyTheme()
end)
