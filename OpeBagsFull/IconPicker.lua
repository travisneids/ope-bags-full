local _, ns = ...

-- /ope icons: a grid of candidate pictures for the Ope icon. Click one and the
-- icon on your bags changes at once. A name the client doesn't know shows as a
-- solid green square, which means "not a real icon".

local ICON_PATH = "Interface\\Icons\\"

-- { value, label }. "number" is the free slot count on a flat square.
local CHOICES = {
	{ "number", "Number only" },
	{ ns.CUSTOM_ICON, "Ope! bag (our own, default)" },
	{ ICON_PATH .. "INV_Misc_Bag_10", "INV_Misc_Bag_10" },
	{ ICON_PATH .. "INV_Misc_Bag_07", "INV_Misc_Bag_07" },
	{ ICON_PATH .. "INV_Misc_Bag_08", "INV_Misc_Bag_08" },
	{ ICON_PATH .. "INV_Misc_Bag_09", "INV_Misc_Bag_09" },
	{ ICON_PATH .. "INV_Misc_Bag_11", "INV_Misc_Bag_11" },
	{ ICON_PATH .. "INV_Misc_Bag_12", "INV_Misc_Bag_12" },
	{ ICON_PATH .. "INV_Misc_Bag_13", "INV_Misc_Bag_13" },
	{ ICON_PATH .. "INV_Misc_Bag_14", "INV_Misc_Bag_14" },
	{ ICON_PATH .. "INV_Misc_Bag_EnchantedMageweave", "INV_Misc_Bag_EnchantedMageweave" },
	{ ICON_PATH .. "INV_Misc_Bag_CenarionHerbBag", "INV_Misc_Bag_CenarionHerbBag" },
	{ ICON_PATH .. "INV_Misc_Bag_SoulBag", "INV_Misc_Bag_SoulBag" },
	{ ICON_PATH .. "INV_Box_01", "INV_Box_01" },
	{ ICON_PATH .. "INV_Box_02", "INV_Box_02" },
	{ ICON_PATH .. "INV_Misc_Coin_01", "INV_Misc_Coin_01" },
	{ ICON_PATH .. "INV_Misc_Gear_01", "INV_Misc_Gear_01" },
	{ ICON_PATH .. "INV_Misc_Note_01", "INV_Misc_Note_01" },
}

local COLUMNS, CELL, GAP = 6, 40, 8
local window

local function Current()
	return ns.db.bagIcon or ns.ICON
end

function ns.UpdateIconPicker()
	if not (window and window:IsShown()) then
		return
	end
	for _, cell in ipairs(window.cells) do
		cell.selected:SetShown(cell.value == Current())
	end
end

function ns.CreateIconPicker()
	if window then
		return window
	end
	local rows = math.ceil(#CHOICES / COLUMNS)
	local width = COLUMNS * (CELL + GAP) - GAP + 48
	window = CreateFrame("Frame", "OpeBagsFullIcons", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	window:SetSize(width, rows * (CELL + GAP) - GAP + 108)
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	window:Hide()
	if UISpecialFrames then
		table.insert(UISpecialFrames, "OpeBagsFullIcons") -- Esc closes it
	end

	window.title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	window.title:SetPoint("TOP", 0, -18)
	window.title:SetText("Pick the Ope icon")
	ns.Skin("panel", window)
	window.close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
	window.close:SetPoint("TOPRIGHT", -6, -6)
	ns.Skin("close", window.close)

	local hint = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("TOP", 0, -44)
	hint:SetWidth(width - 40)
	hint:SetText("Click one to use it. A solid green square means that icon doesn't exist.")

	window.name = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	window.name:SetPoint("BOTTOM", 0, 20)

	window.cells = {}
	for i, choice in ipairs(CHOICES) do
		local value, label = choice[1], choice[2]
		local cell = CreateFrame("Button", nil, window)
		cell:SetSize(CELL, CELL)
		cell:SetPoint("TOPLEFT", 24 + ((i - 1) % COLUMNS) * (CELL + GAP),
			-72 - math.floor((i - 1) / COLUMNS) * (CELL + GAP))
		cell.value = value
		local pic = cell:CreateTexture(nil, "BACKGROUND")
		pic:SetAllPoints()
		if value == "number" then
			pic:SetColorTexture(0.08, 0.08, 0.1, 0.95)
			local text = cell:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
			text:SetPoint("BOTTOMRIGHT", -2, 2)
			text:SetText("12")
		else
			pic:SetTexture(value)
			if value == ns.CUSTOM_ICON then
				pic:SetTexCoord(0, 1, 0, 1)
			else
				pic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			end
		end
		cell.selected = cell:CreateTexture(nil, "OVERLAY")
		cell.selected:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		cell.selected:SetBlendMode("ADD")
		cell.selected:SetSize(CELL * 1.8, CELL * 1.8)
		cell.selected:SetPoint("CENTER")
		cell.selected:Hide()
		cell:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		cell:SetScript("OnEnter", function()
			window.name:SetText(label)
		end)
		cell:SetScript("OnLeave", function()
			window.name:SetText("")
		end)
		cell:SetScript("OnClick", function()
			ns.db.bagIcon = value
			ns.ApplyBagIcon()
			ns.UpdateIconPicker()
		end)
		window.cells[i] = cell
	end

	window:SetScript("OnShow", function()
		ns.UpdateIconPicker()
	end)
	return window
end

function ns.ToggleIconPicker()
	ns.CreateIconPicker()
	window:SetShown(not window:IsShown())
	-- the icon on the bags only exists while a bag window is open
	if window:IsShown() and ns.db.showBagButton and not ns.db.floatingBagButton then
		ns.Print("Open your bags to see the icon change, or turn on 'Keep the Ope icon on screen' in the settings.")
	end
end
