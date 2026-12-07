local _, ns = ...

-- The keep / junk list manager: see every item on either list, remove single
-- items, add by item ID or link, clear a whole list (with one level of undo).
-- Lists live in ns.db.keep and ns.db.trash (itemID -> true).

local ROWS, ROW_HEIGHT = 10, 22
local window
local current = "keep" -- "keep" or "trash"
local offset = 0 -- how many entries are scrolled off the top

local LISTS = {
	keep = {
		label = "Keep",
		blurb = "Never trashed or sold, whatever their quality.",
		empty = "Nothing on your keep list yet. Use Keep in the Make room panel, or add an item below.",
	},
	trash = {
		label = "Junk",
		blurb = "Always counts as junk: trashed first and sold at vendors.",
		empty = "Nothing on your junk list yet. Add an item below or use /ope junk <item>.",
	},
}

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------

-- Items on a list, A to Z. Items the client hasn't loaded yet are requested
-- and sorted to the end by item ID until their names arrive.
function ns.ListEntries(list)
	local entries = {}
	for itemID in pairs(ns.db[list] or {}) do
		local name, link, _, _, _, _, _, _, _, icon = ns.GetItemInfo(itemID)
		if not name then
			ns.RequestItem(itemID)
		end
		entries[#entries + 1] = { itemID = itemID, name = name, link = link, icon = icon }
	end
	table.sort(entries, function(a, b)
		if (a.name ~= nil) ~= (b.name ~= nil) then
			return a.name ~= nil
		end
		if a.name and a.name:lower() ~= b.name:lower() then
			return a.name:lower() < b.name:lower()
		end
		return a.itemID < b.itemID
	end)
	return entries
end

-- Empties a list. The last clear can be undone with ns.UndoClear. Returns how
-- many items were removed.
function ns.ClearList(list)
	local ids = {}
	for itemID in pairs(ns.db[list]) do
		ids[#ids + 1] = itemID
	end
	if #ids == 0 then
		return 0
	end
	for _, itemID in ipairs(ids) do
		ns.db[list][itemID] = nil
	end
	ns.lastCleared = { list = list, ids = ids }
	if ns.Refresh then
		ns.Refresh()
	end
	return #ids
end

-- Puts back what the last ns.ClearList removed. Returns how many items.
function ns.UndoClear()
	local snapshot = ns.lastCleared
	if not snapshot then
		return 0
	end
	ns.lastCleared = nil
	for _, itemID in ipairs(snapshot.ids) do
		ns.SetListed(snapshot.list, itemID, true)
	end
	return #snapshot.ids
end

function ns.ListName(list)
	return LISTS[list] and LISTS[list].label or list
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local function CreateRow(parent, index)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(296, ROW_HEIGHT - 2)
	row:SetPoint("TOPLEFT", parent, "TOPLEFT", 20, -96 - (index - 1) * ROW_HEIGHT)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", 0, 0)

	row.remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	row.remove:SetSize(60, 18)
	row.remove:SetPoint("RIGHT", 0, 0)
	row.remove:SetText("Remove")
	ns.Skin("button", row.remove)
	row.remove:SetScript("OnClick", function()
		if row.entry then
			ns.SetListed(current, row.entry.itemID, false)
		end
	end)

	row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.text:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(false)

	row:SetScript("OnEnter", function(self)
		if self.entry then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetHyperlink("item:" .. self.entry.itemID)
			GameTooltip:Show()
		end
	end)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	row:Hide()
	return row
end

local function AddFromBox(box)
	local itemID = ns.ItemIDFrom(box:GetText())
	if not itemID then
		ns.Print("Type an item ID or shift-click an item into a chat message to copy its link, then paste it here.")
		return
	end
	ns.SetListed(current, itemID, true)
	box:SetText("")
	box:ClearFocus()
	ns.Print(ns.ItemName(itemID) .. (current == "keep" and " will never be trashed." or " will always count as junk."))
end

function ns.CreateLists()
	if window then
		return window
	end
	window = CreateFrame("Frame", "OpeBagsFullLists", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	window:SetSize(340, 424)
	local p = ns.db.listsPoint
	if type(p) == "table" and p[1] then
		window:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	end
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:EnableMouseWheel(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relativePoint, x, y = self:GetPoint()
		ns.db.listsPoint = { point, relativePoint, x, y }
	end)
	window:Hide()
	if UISpecialFrames then
		table.insert(UISpecialFrames, "OpeBagsFullLists") -- Esc closes it
	end

	window.title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	window.title:SetPoint("TOP", 0, -18)
	window.title:SetText("Keep and junk lists")
	ns.Skin("panel", window) -- after the title exists, so themes can color it

	window.close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
	window.close:SetPoint("TOPRIGHT", -6, -6)
	ns.Skin("close", window.close)

	-- tabs
	window.tabs = {}
	local x = 20
	for _, list in ipairs({ "keep", "trash" }) do
		local tab = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
		tab:SetSize(90, 22)
		tab:SetPoint("TOPLEFT", x, -44)
		ns.Skin("button", tab)
		tab:SetScript("OnClick", function()
			current, offset = list, 0
			ns.UpdateLists()
		end)
		window.tabs[list] = tab
		x = x + 94
	end

	window.count = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	window.count:SetPoint("TOPRIGHT", -22, -50)
	window.count:SetJustifyH("RIGHT")

	window.blurb = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	window.blurb:SetPoint("TOPLEFT", 22, -74)
	window.blurb:SetWidth(296)
	window.blurb:SetJustifyH("LEFT")

	window.rows = {}
	for i = 1, ROWS do
		window.rows[i] = CreateRow(window, i)
	end

	window.empty = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	window.empty:SetPoint("TOP", 0, -130)
	window.empty:SetWidth(270)

	window:SetScript("OnMouseWheel", function(_, delta)
		offset = offset - delta * 3
		ns.UpdateLists()
	end)

	-- add by ID or link
	window.box = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
	window.box:SetSize(206, 20)
	window.box:SetPoint("BOTTOMLEFT", 28, 56)
	window.box:SetAutoFocus(false)
	ns.Skin("editbox", window.box)
	window.box:SetScript("OnEnterPressed", AddFromBox)
	window.box:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)

	window.add = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	window.add:SetSize(70, 22)
	window.add:SetPoint("LEFT", window.box, "RIGHT", 8, 0)
	window.add:SetText("Add")
	ns.Skin("button", window.add)
	window.add:SetScript("OnClick", function()
		AddFromBox(window.box)
	end)

	window.hint = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	window.hint:SetPoint("BOTTOMLEFT", 24, 80)
	window.hint:SetText("Add by item ID or pasted item link")

	-- clear and undo
	window.clear = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	window.clear:SetSize(120, 24)
	window.clear:SetPoint("BOTTOMLEFT", 20, 18)
	ns.Skin("button", window.clear)
	window.clear:SetScript("OnClick", function()
		local list = current
		local count = 0
		for _ in pairs(ns.db[list]) do
			count = count + 1
		end
		if count == 0 then
			return
		end
		local function DoClear()
			local n = ns.ClearList(list)
			if n > 0 then
				ns.Print(("Cleared %d item%s from your %s list. Undo it with the Undo button or /ope undo."):format(n,
					n == 1 and "" or "s", LISTS[list].label:lower()))
			end
		end
		local text = ("Clear all %d item%s from your %s list?"):format(count, count == 1 and "" or "s",
			LISTS[list].label:lower())
		if not ns.Confirm(text, "Clear list", "Cancel", DoClear) then
			DoClear()
		end
	end)

	window.undo = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	window.undo:SetSize(120, 24)
	window.undo:SetPoint("LEFT", window.clear, "RIGHT", 8, 0)
	window.undo:SetText("Undo clear")
	ns.Skin("button", window.undo)
	window.undo:SetScript("OnClick", function()
		local n = ns.UndoClear()
		if n > 0 then
			ns.Print(("Restored %d item%s."):format(n, n == 1 and "" or "s"))
		end
	end)

	window:SetScript("OnShow", function()
		ns.UpdateLists()
	end)
	return window
end

function ns.UpdateLists()
	if not (window and window:IsShown()) then
		return
	end
	local entries = ns.ListEntries(current)
	local total = #entries
	offset = math.max(0, math.min(offset, math.max(0, total - ROWS)))

	for list, tab in pairs(window.tabs) do
		local n = 0
		for _ in pairs(ns.db[list]) do
			n = n + 1
		end
		tab:SetText(("%s (%d)"):format(LISTS[list].label, n))
		tab:SetEnabled(list ~= current) -- the open tab shows as pressed
	end
	window.blurb:SetText(LISTS[current].blurb)

	for i, row in ipairs(window.rows) do
		local entry = entries[offset + i]
		row.entry = entry
		if entry then
			row.icon:SetTexture(entry.icon or 134400) -- question mark until it loads
			row.text:SetText(entry.link or entry.name or ("item " .. entry.itemID))
			row:Show()
		else
			row:Hide()
		end
	end

	if total == 0 then
		window.empty:SetText(LISTS[current].empty)
		window.empty:Show()
		window.count:SetText("")
	else
		window.empty:Hide()
		window.count:SetText(("%d-%d of %d"):format(offset + 1, math.min(offset + ROWS, total), total))
	end

	window.clear:SetText(("Clear %s list"):format(LISTS[current].label:lower()))
	window.clear:SetEnabled(total > 0)
	window.undo:SetEnabled(ns.lastCleared ~= nil)
end

function ns.ShowLists(list)
	if list and LISTS[list] then
		current, offset = list, 0
	end
	ns.CreateLists()
	window:Show()
	ns.UpdateLists()
end

function ns.ToggleLists()
	ns.CreateLists()
	if window:IsShown() then
		window:Hide()
	else
		ns.ShowLists()
	end
end

-- Item names arrive a moment after the client is asked for them.
ns.RegisterEvent("GET_ITEM_INFO_RECEIVED", function()
	if window and window:IsShown() then
		ns.Refresh()
	end
end)
