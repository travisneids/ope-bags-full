# Changelog

## Unreleased

- Choose the picture on the Ope icon with `/ope icons`: our own bag artwork (the
  default), "number only", or a handful of game icons.
- The Ope icon now also sits on EllesmereUI Bags, ElvUI, AdiBags, ArkInventory,
  Baganator and Bagnon windows (before, only the default bags). For any other
  bag addon, **Keep the Ope icon on screen** shows it on its own and you can
  drag it anywhere.
- Ope's own settings window (**Options** button, bag icon right-click or
  `/ope options`): every setting in one place, applied live while the panel and
  lists stay visible. The Esc-menu entry keeps the same settings and has a
  button to open it.
- Keep and junk list manager: the new **Lists** button (or `/ope lists`) shows
  everything on each list, with **Remove** per item, add by item ID or link,
  **Clear list** and **Undo clear**. Also `/ope clear keep|junk` and
  `/ope undo`. `/ope lists print` still lists them in chat.
- Window background opacity slider (Options > Look) for the Classic, Modern and Dark themes.
- Themes: Automatic, Classic, Modern and Dark, plus skins that match ElvUI and
  EllesmereUI when you have them. Choose in Options or with `/ope theme`.
- The version now shows in Options, on the backpack icon's tooltip and with
  `/ope version`.
- If the game blocks Ope from moving items while combining stacks, Ope now
  stops, puts the item back, tells you once, and falls back to trashing
  instead of leaving an item stuck on your cursor.
- Ope no longer combines stacks while you are in combat.

## v0.1.1

- First release on Wago Addons.
- The addon is now called "Ope! Bag's Full".

## v0.1.0

- First release for WoW Forever (beta) and Classic Era / Hardcore.
- Make room: combine partial stacks, then get rid of the cheapest junk one
  click at a time until you reach your free-slot goal.
- A bag icon beside your backpack shows your free slots. Shift-click it, use a
  key binding or `/ope trash` to trash the cheapest item.
- Sells junk automatically at vendors.
- Alerts you when you loot with full bags and names what to trash.
- Optional: let white or green items go too; keep and junk lists; keeps
  crafting materials your professions use if Stash or Trash is installed.
