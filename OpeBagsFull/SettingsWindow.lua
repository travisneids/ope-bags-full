local _, ns = ...

-- Ope's own settings window. Unlike the game's Options screen it sits beside
-- the game, so the Make room panel and the list manager stay visible while you
-- change things: every control applies immediately.
--
-- (The same settings also exist in Esc > Options > AddOns for people who look
-- there; both write to ns.db.)

local WIDTH = 380
local window
local controls = {} -- { update = function() } re-reads its value from ns.db
local updating = false -- true while we move controls ourselves

local y -- layout cursor while the window is being built

local function Tooltip(frame, title, tip)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 1, 1)
		GameTooltip:AddLine(tip, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
end

local function AddHeader(text)
	y = y - 8
	local label = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("TOPLEFT", 24, y)
	label:SetText(text)
	y = y - 20
end

local function AddCheck(key, label, tip)
	local check = CreateFrame("CheckButton", nil, window, "UICheckButtonTemplate")
	check:SetSize(24, 24)
	check:SetPoint("TOPLEFT", 22, y)
	ns.Skin("checkbox", check)
	local text = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("LEFT", check, "RIGHT", 4, 0)
	text:SetText(label)
	check:SetHitRectInsets(0, -(WIDTH - 80), 0, 0) -- the label is clickable too
	Tooltip(check, label, tip)
	check:SetScript("OnClick", function(self)
		ns.db[key] = self:GetChecked() and true or false
		ns.Refresh()
	end)
	controls[#controls + 1] = {
		update = function()
			check:SetChecked(ns.db[key] and true or false)
		end,
	}
	y = y - 26
end

local function AddSlider(key, label, min, max, step, tip, onChange)
	y = y - 6 -- air above a slider, which has no box of its own
	local name = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	name:SetPoint("TOPLEFT", 24, y)
	name:SetText(label)
	local value = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	value:SetPoint("TOPRIGHT", -24, y)
	y = y - 20

	-- Built by hand (no Blizzard template) so it looks the same on every client.
	local slider = CreateFrame("Slider", nil, window)
	slider:SetSize(WIDTH - 48, 16)
	slider:SetPoint("TOPLEFT", 24, y)
	slider:SetOrientation("HORIZONTAL")
	slider:EnableMouse(true)
	slider:SetMinMaxValues(min, max)
	slider:SetValueStep(step)
	if slider.SetObeyStepOnDrag then
		slider:SetObeyStepOnDrag(true)
	end
	local track = slider:CreateTexture(nil, "BACKGROUND")
	track:SetColorTexture(0.28, 0.28, 0.3, 0.9)
	track:SetPoint("LEFT", 0, 0)
	track:SetPoint("RIGHT", 0, 0)
	track:SetHeight(4)
	slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	local thumb = slider:GetThumbTexture()
	if thumb then
		thumb:SetSize(20, 26)
	end
	Tooltip(slider, label, tip)
	slider:SetScript("OnValueChanged", function(_, v)
		if updating then
			return
		end
		v = math.floor(v / step + 0.5) * step
		ns.db[key] = v
		value:SetText(v)
		if onChange then
			onChange()
		end
		ns.Refresh()
	end)
	controls[#controls + 1] = {
		update = function()
			slider:SetValue(ns.db[key])
			value:SetText(ns.db[key])
		end,
	}
	y = y - 26
end

---------------------------------------------------------------------------
-- Theme chooser: a dropdown built by hand, so it works on every client
---------------------------------------------------------------------------

local ROW = 22
local menu, catcher, menuRows

local function ThemeLabel(key)
	if key == "auto" then
		return "Automatic (" .. ns.themes[ns.ResolveTheme()].label .. ")"
	end
	return ns.themes[key] and ns.themes[key].label or key
end

local function CloseMenu()
	if menu then
		menu:Hide()
		catcher:Hide()
	end
end

local function PickTheme(key)
	CloseMenu()
	if key == "auto" then
		ns.db.theme = "auto"
		ns.ApplyTheme()
	else
		ns.SetTheme(key)
	end
	ns.Refresh(true)
end

local function OpenMenu(anchor)
	if not menu then
		-- a click anywhere else closes the menu
		catcher = CreateFrame("Button", nil, UIParent)
		catcher:SetAllPoints(UIParent)
		catcher:SetFrameStrata("FULLSCREEN_DIALOG")
		catcher:SetScript("OnClick", CloseMenu)
		catcher:Hide()

		menu = CreateFrame("Frame", "OpeBagsFullThemeMenu", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		menu:SetFrameStrata("TOOLTIP")
		menu:SetClampedToScreen(true)
		menu:EnableMouse(true)
		menu:Hide()
		ns.Skin("menu", menu)
		menuRows = {}
		for i = 1, 6 do -- Automatic + every theme there is
			local row = CreateFrame("Button", nil, menu)
			row:SetHeight(ROW)
			row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * ROW)
			row:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * ROW)
			row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
			row.highlight:SetAllPoints()
			row.highlight:SetColorTexture(1, 1, 1, 0.12)
			row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			row.text:SetPoint("LEFT", 8, 0)
			row.check = row:CreateTexture(nil, "OVERLAY")
			row.check:SetSize(14, 14)
			row.check:SetPoint("RIGHT", -6, 0)
			row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
			row:SetScript("OnClick", function(self)
				PickTheme(self.key)
			end)
			menuRows[i] = row
		end
	end
	local choices = ns.ThemeChoices()
	local current = ns.db.theme or "auto"
	for i, row in ipairs(menuRows) do
		local choice = choices[i]
		if choice then
			row.key = choice[1]
			row.text:SetText(ThemeLabel(choice[1]))
			row.check:SetShown(choice[1] == current)
			row:Show()
		else
			row:Hide()
		end
	end
	menu:SetSize(anchor:GetWidth(), 8 + #choices * ROW)
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
	catcher:Show()
	menu:Show()
end

local function AddTheme()
	local label = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("TOPLEFT", 24, y)
	label:SetText("Theme")
	y = y - 20

	local button = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	button:SetSize(WIDTH - 48, 24)
	button:SetPoint("TOPLEFT", 24, y)
	ns.Skin("button", button)
	-- A down arrow drawn from five bars: Blizzard's arrow textures are padded
	-- off-center and every theme draws them differently.
	for bar = 1, 5 do
		local width = 11 - (bar - 1) * 2
		local piece = button:CreateTexture(nil, "OVERLAY")
		piece:SetColorTexture(1, 0.82, 0, 1)
		piece:SetSize(width, 1)
		piece:SetPoint("RIGHT", -16 + width / 2, 3 - bar) -- centered on the arrow's middle
	end
	Tooltip(button, "Theme", "How Ope's windows look. Automatic uses ElvUI or EllesmereUI if you have one, otherwise Classic.")
	button:SetScript("OnClick", function(self)
		if menu and menu:IsShown() then
			CloseMenu()
		else
			OpenMenu(self)
		end
	end)
	y = y - 28

	local note = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	note:SetPoint("TOPLEFT", 26, y)
	note:SetWidth(WIDTH - 52)
	note:SetJustifyH("LEFT")
	y = y - 32

	controls[#controls + 1] = {
		update = function()
			button:SetText(ThemeLabel(ns.db.theme or "auto"))
			local active = ns.themes[ns.ResolveTheme()]
			note:SetText(active and active.note or "")
		end,
	}
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

function ns.CreateSettingsWindow()
	if window then
		return window
	end
	window = CreateFrame("Frame", "OpeBagsFullSettings", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	window:SetWidth(WIDTH)
	local p = ns.db.settingsPoint
	if type(p) == "table" and p[1] then
		window:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		window:SetPoint("CENTER", UIParent, "CENTER", 260, 0)
	end
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relativePoint, x, yy = self:GetPoint()
		ns.db.settingsPoint = { point, relativePoint, x, yy }
	end)
	window:Hide()
	if UISpecialFrames then
		table.insert(UISpecialFrames, "OpeBagsFullSettings") -- Esc closes it
	end

	window.title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	window.title:SetPoint("TOP", 0, -18)
	window.title:SetText("Ope! Bag's Full")
	local version = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	version:SetPoint("TOP", window.title, "BOTTOM", 0, -2)
	version:SetText("Settings  -  version " .. ns.Version())
	ns.Skin("panel", window)

	window.close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
	window.close:SetPoint("TOPRIGHT", -6, -6)
	ns.Skin("close", window.close)

	y = -52
	AddHeader("What can go")
	AddCheck("includeCommon", "Include white items",
		"Gray items always count as junk. Turn this on to also let white (common) items go, cheapest first. Bags, ammo, keys, class reagents and quest items are always kept.")
	AddCheck("includeUncommon", "Include green items",
		"Also let green (uncommon) items go, cheapest first. Careful: this includes Bind on Equip gear that could sell on the auction house.")
	AddCheck("keepConsumables", "Keep food, drink and potions",
		"When white or green items are allowed, never trash consumables like food, water, potions, bandages and scrolls.")
	AddCheck("respectStashOrTrash", "Keep crafting materials (Stash or Trash)",
		"If you also use the Stash or Trash addon: never trash white or green items that your professions, or your alts', can use.")

	AddHeader("Making room")
	AddSlider("goal", "Free slots to aim for", 1, 20, 1,
		"How many free bag slots Make room works toward. Also adjustable with + and - in the panel.")
	AddCheck("combineStacks", "Combine stacks first",
		"Before trashing anything, merge partial stacks of the same item (free bag space, nothing lost).")

	AddHeader("Look")
	AddTheme()
	AddSlider("bgOpacity", "Window background opacity", 20, 100, 5,
		"How see-through Ope's windows are. Applies to the Classic, Modern and Dark themes; ElvUI and EllesmereUI use their own transparency settings. Lower values show more of the game behind the window, which can make the text harder to read.",
		function()
			ns.ApplyTheme()
		end)
	AddCheck("showBagButton", "Show the Ope icon on your backpack",
		"Adds a bag icon beside the default backpack window showing your free slots. Click it to make room, Shift-click to trash the cheapest item.")

	AddCheck("floatingBagButton", "Keep the Ope icon on screen (drag to move)",
		"For bag addons Ope can't sit on: shows the icon by itself, wherever you drag it, whether or not bags are open. Ope attaches on its own to the default bags, EllesmereUI Bags, ElvUI, AdiBags, ArkInventory, Baganator and Bagnon.")

	AddHeader("Vendors and alerts")
	AddCheck("autoSellJunk", "Sell junk at vendors automatically",
		"When you open a vendor, sell all gray items and anything on your junk list. You can buy them back from the vendor's Buyback tab.")
	AddCheck("alertWhenFull", "Alert when bags are full",
		"When you try to loot with full bags, play a sound, name the cheapest item to trash and open the Make room panel.")
	AddSlider("lowSpaceWarning", "Warn when this many slots are left", 0, 10, 1,
		"Print a warning when your free bag slots drop to this number. 0 turns it off.")

	-- jump to the other windows, to see changes as you make them
	y = y - 14
	local panelButton = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	panelButton:SetSize(164, 24)
	panelButton:SetPoint("TOPLEFT", 24, y)
	panelButton:SetText("Show Make room panel")
	ns.Skin("button", panelButton)
	panelButton:SetScript("OnClick", function()
		ns.ShowPanel()
	end)
	local listsButton = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	listsButton:SetSize(164, 24)
	listsButton:SetPoint("LEFT", panelButton, "RIGHT", 4, 0)
	listsButton:SetText("Keep and junk lists")
	ns.Skin("button", listsButton)
	listsButton:SetScript("OnClick", function()
		ns.ShowLists()
	end)
	y = y - 24

	window:SetHeight(-y + 28)
	window:SetScript("OnShow", function()
		ns.UpdateSettings()
	end)
	window:SetScript("OnHide", CloseMenu)
	return window
end

function ns.UpdateSettings()
	if not (window and window:IsShown()) then
		return
	end
	updating = true
	for _, control in ipairs(controls) do
		control.update()
	end
	updating = false
end

function ns.ShowSettings()
	ns.CreateSettingsWindow()
	window:Show()
	ns.UpdateSettings()
end

function ns.ToggleSettings()
	ns.CreateSettingsWindow()
	if window:IsShown() then
		window:Hide()
	else
		ns.ShowSettings()
	end
end
