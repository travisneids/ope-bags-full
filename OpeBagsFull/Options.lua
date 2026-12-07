local _, ns = ...

---------------------------------------------------------------------------
-- Settings panel (Esc > Options > AddOns > Ope! Bag's Full)
---------------------------------------------------------------------------

local function SectionHeader(layout, text)
	if layout and CreateSettingsListSectionHeaderInitializer then
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
	end
end

function ns.CreateSettings()
	if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then
		return
	end
	local db = ns.db
	local category, layout = Settings.RegisterVerticalLayoutCategory(ns.TITLE)

	local function Register(key, varType, name)
		local setting = Settings.RegisterAddOnSetting(category, "OPEBAGSFULL_" .. key:upper(), key, db,
			varType, name, ns.defaults[key])
		if setting and setting.SetValueChangedCallback then
			setting:SetValueChangedCallback(function()
				ns.Refresh()
			end)
		end
		return setting
	end
	local function Checkbox(key, name, tooltip)
		Settings.CreateCheckbox(category, Register(key, Settings.VarType.Boolean, name), tooltip)
	end
	local function Slider(key, name, min, max, tooltip, step)
		local options = Settings.CreateSliderOptions(min, max, step or 1)
		if MinimalSliderWithSteppersMixin then
			options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
		end
		local setting = Register(key, Settings.VarType.Number, name)
		Settings.CreateSlider(category, setting, options, tooltip)
		return setting
	end

	SectionHeader(layout, "Version " .. ns.Version())
	if layout and CreateSettingsButtonInitializer then
		layout:AddInitializer(CreateSettingsButtonInitializer("Settings window", "Open settings window", function()
			ns.ShowSettings()
		end, "Ope's own settings window stays open beside the game, so you can watch the Make room panel and lists change as you adjust things.", true))
	end
	SectionHeader(layout, "What can go")
	Checkbox("includeCommon", "Include white items",
		"Gray items always count as junk. Turn this on to also let white (common) items go, cheapest first. Bags, ammo, keys, class reagents and quest items are always kept.")
	Checkbox("includeUncommon", "Include green items",
		"Also let green (uncommon) items go, cheapest first. Careful: this includes Bind on Equip gear that could sell on the auction house.")
	Checkbox("keepConsumables", "Keep food, drink and potions",
		"When white or green items are allowed, never trash consumables like food, water, potions, bandages and scrolls.")
	Checkbox("respectStashOrTrash", "Keep crafting materials (Stash or Trash)",
		"If you also use the Stash or Trash addon: never trash white or green items that your professions, or your alts', can use.")

	SectionHeader(layout, "Making room")
	Slider("goal", "Free slots to aim for", 1, 20,
		"How many free bag slots Make room works toward. Also adjustable with + and - in the panel.")
	Checkbox("combineStacks", "Combine stacks first",
		"Before trashing anything, merge partial stacks of the same item (free bag space, nothing lost).")

	-- A button that opens the list manager (not on clients without the initializer).
	if layout and CreateSettingsButtonInitializer then
		layout:AddInitializer(CreateSettingsButtonInitializer("Keep and junk lists", "Manage lists", function()
			ns.ShowLists()
		end, "See every item on your keep and junk lists, remove items, or clear a list.", true))
	end

	SectionHeader(layout, "Look")
	if Settings.CreateDropdown and Settings.CreateControlTextContainer then
		local setting = Register("theme", Settings.VarType.String, "Theme")
		if setting and setting.SetValueChangedCallback then
			setting:SetValueChangedCallback(function()
				ns.ApplyTheme()
				ns.Refresh()
			end)
		end
		Settings.CreateDropdown(category, setting, function()
			local container = Settings.CreateControlTextContainer()
			for _, choice in ipairs(ns.ThemeChoices()) do
				container:Add(choice[1], choice[2])
			end
			return container:GetData()
		end, "How Ope's windows look. Automatic uses ElvUI or EllesmereUI if you have one, otherwise Classic. ElvUI and EllesmereUI only appear when installed; switching away from them needs a /reload. Also: /ope theme <name>.")
	end

	local opacity = Slider("bgOpacity", "Window background opacity (%)", 20, 100,
		"How see-through Ope's windows are. Applies to the Classic, Modern and Dark themes; ElvUI and EllesmereUI use their own transparency settings. Lower values show more of the game behind the window, which can make the text harder to read.",
		5)
	if opacity and opacity.SetValueChangedCallback then
		opacity:SetValueChangedCallback(function()
			ns.ApplyTheme()
		end)
	end

	SectionHeader(layout, "Vendors and alerts")
	Checkbox("autoSellJunk", "Sell junk at vendors automatically",
		"When you open a vendor, sell all gray items and anything on your junk list. You can buy them back from the vendor's Buyback tab.")
	Checkbox("alertWhenFull", "Alert when bags are full",
		"When you try to loot with full bags, play a sound, name the cheapest item to trash and open the Make room panel.")
	Slider("lowSpaceWarning", "Warn when this many slots are left", 0, 10,
		"Print a warning when your free bag slots drop to this number. 0 turns it off.")
	Checkbox("showBagButton", "Show the Ope icon on your backpack",
		"Adds a bag icon beside the default backpack window showing your free slots. Click it to make room, Shift-click to trash the cheapest item.")
	Checkbox("floatingBagButton", "Keep the Ope icon on screen (drag to move)",
		"For bag addons Ope can't sit on: shows the icon by itself, wherever you drag it, whether or not bags are open. Ope attaches on its own to the default bags, EllesmereUI Bags, ElvUI, AdiBags, ArkInventory, Baganator and Bagnon.")

	Settings.RegisterAddOnCategory(category)
	ns.settingsCategory = category
end

-- Ope's own window (SettingsWindow.lua); the game's Options entry mirrors it.
function ns.OpenSettings()
	ns.ToggleSettings()
end

-- Addon compartment (the minimap drop-down), declared in the .toc.
function OpeBagsFull_OnAddonCompartmentClick()
	ns.TogglePanel()
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function ListNames(list)
	local names = {}
	for itemID in pairs(list) do
		names[#names + 1] = ns.ItemName(itemID)
	end
	table.sort(names)
	return #names > 0 and table.concat(names, ", ") or "empty"
end

local function ListCommand(list, value, rest, done)
	local itemID = ns.ItemIDFrom(rest)
	if not itemID then
		ns.Print("Shift-click an item into the command, e.g. /ope " .. (value and "" or "un") .. list .. " [Linen Cloth]")
		return
	end
	ns.SetListed(list == "junk" and "trash" or list, itemID, value)
	ns.Print(ns.ItemName(itemID) .. " " .. done .. ".")
end

local HELP = {
	"/ope - show the Make room panel",
	"/ope trash - trash the cheapest item (one per use; works in a macro)",
	"/ope room - combine stacks, then trash the next item toward your goal",
	"/ope goal <n> - free slots to aim for",
	"/ope stack - combine partial stacks",
	"/ope sell - sell junk (at a vendor)",
	"/ope keep <item> / unkeep <item> - never trash an item",
	"/ope junk <item> / unjunk <item> - always treat an item as junk",
	"/ope lists - manage your keep and junk lists (/ope lists print shows them in chat)",
	"/ope clear keep|junk - empty a list; /ope undo brings it back",
	"/ope options - settings",
	"/ope icons - pick the picture on the bag icon",
	"/ope theme [name] - list or change the look (classic, modern, dark, elvui, ellesmere, auto)",
	"/ope version - which version is installed, plus status",
}

local function Status()
	ns.Print("Version " .. ns.Version() .. (ns.StacksBlocked() and " (stack combining is off: the game blocked it on this client build)" or "") .. ".")
	local plan = ns.Plan()
	ns.Print(("%d free slots, goal %d. %d item%s can go."):format(plan.free, plan.goal, plan.available,
		plan.available == 1 and "" or "s"))
	local next = ns.Candidates()[1]
	if next then
		ns.Print("Cheapest: " .. ns.ItemLabel(next) .. " (" .. ns.FormatMoney(next.value) .. ")")
	end
	if ns.session.trashed > 0 or ns.session.sold > 0 then
		ns.Print(("This session: trashed %d (%s), sold %d (%s)."):format(ns.session.trashed,
			ns.FormatMoney(ns.session.lost), ns.session.sold, ns.FormatMoney(ns.session.earned)))
	end
end

SLASH_OPEBAGSFULL1 = "/ope"
SLASH_OPEBAGSFULL2 = "/opebagsfull"
SlashCmdList.OPEBAGSFULL = function(msg)
	msg = msg or ""
	local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
	cmd = (cmd or ""):lower()
	if cmd == "" then
		ns.TogglePanel()
	elseif cmd == "trash" or cmd == "next" then
		ns.TrashNext()
	elseif cmd == "room" or cmd == "make" then
		ns.MakeRoom()
	elseif cmd == "goal" then
		if tonumber(rest) then
			ns.SetGoal(rest)
		end
		ns.Print("Goal: " .. ns.db.goal .. " free slots.")
	elseif cmd == "stack" or cmd == "stacks" then
		if #ns.PlanStacks() == 0 then
			ns.Print("No partial stacks to combine.")
		else
			ns.CombineStacks()
		end
	elseif cmd == "sell" then
		if ns.AtMerchant() then
			ns.SellJunk()
		else
			ns.Print("Open a vendor first.")
		end
	elseif cmd == "keep" then
		ListCommand("keep", true, rest, "will never be trashed")
	elseif cmd == "unkeep" then
		ListCommand("keep", false, rest, "removed from your keep list")
	elseif cmd == "junk" then
		ListCommand("junk", true, rest, "will always count as junk")
	elseif cmd == "unjunk" then
		ListCommand("junk", false, rest, "removed from your junk list")
	elseif cmd == "lists" or cmd == "list" then
		if rest:lower() == "print" then
			ns.Print("Keep: " .. ListNames(ns.db.keep))
			ns.Print("Junk: " .. ListNames(ns.db.trash))
		else
			ns.ToggleLists()
		end
	elseif cmd == "clear" then
		local which = rest:lower()
		local list = (which == "keep" and "keep") or ((which == "junk" or which == "trash") and "trash") or nil
		if not list then
			ns.Print("Say which list: /ope clear keep or /ope clear junk. (/ope undo restores the last one.)")
		else
			local n = ns.ClearList(list)
			if n == 0 then
				ns.Print("Your " .. ns.ListName(list):lower() .. " list is already empty.")
			else
				ns.Print(("Cleared %d item%s from your %s list. /ope undo restores them."):format(n, n == 1 and "" or "s",
					ns.ListName(list):lower()))
			end
		end
	elseif cmd == "theme" then
		local want = rest:lower()
		if want == "" then
			local names = {}
			for _, choice in ipairs(ns.ThemeChoices()) do
				names[#names + 1] = choice[1]
			end
			ns.Print(("Theme: %s (in use: %s). Choose with /ope theme <%s>."):format(ns.db.theme, ns.activeTheme or ns.ResolveTheme(),
				table.concat(names, "|")))
		elseif ns.SetTheme(want) then
			ns.Print("Theme set to " .. want .. " (in use: " .. ns.activeTheme .. ").")
		else
			ns.Print("No theme called \"" .. rest .. "\" is available. Try /ope theme to list them.")
		end
	elseif cmd == "undo" then
		local n = ns.UndoClear()
		if n == 0 then
			ns.Print("Nothing to undo.")
		else
			ns.Print(("Restored %d item%s."):format(n, n == 1 and "" or "s"))
		end
	elseif cmd == "options" or cmd == "config" or cmd == "settings" then
		ns.OpenSettings()
	elseif cmd == "icons" or cmd == "icon" then
		ns.ToggleIconPicker()
	elseif cmd == "status" or cmd == "version" then
		Status()
	else
		for _, line in ipairs(HELP) do
			ns.Print(line)
		end
	end
end

function ns.OnInitialize()
	ns.CreateSettings()
end
