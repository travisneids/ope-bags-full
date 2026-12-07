local addonName, ns = ...

-- Ope! Bag's Full: frees bag space by combining stacks and getting rid of the
-- lowest-value junk first. Shared helpers, saved variables and events.

_G.OpeBagsFull = ns
ns.addonName = addonName
ns.TITLE = "Ope! Bag's Full"
-- Our own artwork (Media/OpeBag.tga, 128x128): a stuffed leather backpack, transparent background.
ns.CUSTOM_ICON = "Interface\\AddOns\\OpeBagsFull\\Media\\OpeBag.tga"
ns.ICON = ns.CUSTOM_ICON

ns.defaults = {
	goal = 5, -- free bag slots "Make room" aims for
	includeCommon = false, -- white items
	includeUncommon = false, -- green items
	keepConsumables = true, -- food, drink, potions, bandages... (only matters for white+)
	respectStashOrTrash = true, -- keep white+ items your professions use (needs Stash or Trash)
	combineStacks = true,
	autoSellJunk = true,
	alertWhenFull = true,
	lowSpaceWarning = 2, -- warn when this many free slots or fewer are left (0 = off)
	showBagButton = true,
	floatingBagButton = false, -- keep the icon on screen when no bag window is open
	bgOpacity = 100, -- window background opacity in percent (Classic, Modern, Dark)
	theme = "auto", -- "auto", "classic", "modern", "dark", "elvui" or "ellesmere"
	keep = {}, -- itemID -> true: never trash
	trash = {}, -- itemID -> true: always counts as junk
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

function ns.Print(...)
	print("|cffff9933Ope|r:", ...)
end

-- Yes/No popup. onAccept runs only if the player clicks yes. Returns false
-- (and does nothing) if the client has no StaticPopup, so callers can fall back.
function ns.Confirm(text, yes, no, onAccept)
	if not (StaticPopupDialogs and StaticPopup_Show) then
		return false
	end
	StaticPopupDialogs["OPEBAGSFULL_CONFIRM"] = StaticPopupDialogs["OPEBAGSFULL_CONFIRM"]
		or {
			text = "%s",
			timeout = 0,
			whileDead = true,
			hideOnEscape = true,
			exclusive = false,
			preferredIndex = 3,
			OnAccept = function(self, data)
				data = data or (self and self.data)
				if type(data) == "function" then
					data()
				end
			end,
		}
	local dialog = StaticPopupDialogs["OPEBAGSFULL_CONFIRM"]
	dialog.button1, dialog.button2 = yes, no
	StaticPopup_Show("OPEBAGSFULL_CONFIRM", text, nil, onAccept)
	return true
end

-- Every window and button we make goes through here so the theme (Themes.lua)
-- can style it. kind: "panel", "button", "close", "editbox", "checkbox", "menu" (dropdown list) or "bagbutton".
-- Returns the frame so calls can be chained.
function ns.Skin(kind, frame)
	if ns.RegisterSkin then
		ns.RegisterSkin(kind, frame)
	end
	return frame
end

-- The version from the .toc. The release packager stamps the tag in; a copy
-- straight from a checkout still has the placeholder, shown as "dev build".
function ns.Version()
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
	local version = get and get(addonName, "Version")
	if type(version) ~= "string" or version == "" or version:find("@", 1, true) then
		return "dev build"
	end
	return version
end

-- C_Item on both clients; the old global as a fallback.
function ns.GetItemInfo(item)
	local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if fn then
		return fn(item)
	end
end

function ns.RequestItem(itemID)
	if C_Item and C_Item.RequestLoadItemDataByID then
		C_Item.RequestLoadItemDataByID(itemID)
	end
end

-- "1g 2s 3c" with coin colors; empty denominations are left out.
function ns.FormatMoney(copper)
	copper = math.floor(copper or 0)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then
		parts[#parts + 1] = g .. "|cffffd700g|r"
	end
	if s > 0 then
		parts[#parts + 1] = s .. "|cffc7c7cfs|r"
	end
	if c > 0 or #parts == 0 then
		parts[#parts + 1] = c .. "|cffeda55fc|r"
	end
	return table.concat(parts, " ")
end

local function CopyDefaults(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then
				dst[k] = {}
			end
			CopyDefaults(dst[k], v)
		elseif dst[k] == nil or type(dst[k]) ~= type(v) then
			dst[k] = v
		end
	end
end

local function InitDB()
	if type(OpeBagsFullDB) ~= "table" then
		OpeBagsFullDB = {}
	end
	CopyDefaults(OpeBagsFullDB, ns.defaults)
	ns.db = OpeBagsFullDB
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local handlers = {}

-- Registering an event a client doesn't have throws; skip those quietly.
function ns.RegisterEvent(event, fn)
	if not handlers[event] then
		if not pcall(frame.RegisterEvent, frame, event) then
			return false
		end
		handlers[event] = {}
	end
	table.insert(handlers[event], fn)
	return true
end

frame:SetScript("OnEvent", function(_, event, ...)
	for _, fn in ipairs(handlers[event] or {}) do
		fn(event, ...)
	end
end)

ns.RegisterEvent("ADDON_LOADED", function(_, name)
	if name ~= addonName then
		return
	end
	InitDB()
	if ns.OnInitialize then
		ns.OnInitialize()
	end
end)

ns.RegisterEvent("PLAYER_LOGIN", function()
	if ns.OnLogin then
		ns.OnLogin()
	end
end)
