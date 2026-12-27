-- B.O.A.B. - the first-time setup (rev 60, user 2026-12-27: "New characters should get a fresh set of settings and a first time setup
-- intro, walking them through all the features, while setting up the features and settings along the way."). A panel beside your bags,
-- one feature a step. Every switch in it is the settings' own (S.BiBDrawer.kit), so your bags show at once what it does.
-- cfg().intro = the step a character is at ("welcome" for a new one, own.Sets in BOAB.lua), nil once it's through: /reload or logging out
-- in the middle goes on there. It waits for Questicus' and EyeKneed's own first-time pages, films and fights, and steps aside for a fight,
-- the settings and the loot windows' layout. Again: Settings > General > "Setup guide...".
local _, own = ...
local S, K, L = own.S, own.K, own.Loot
if not (S and K and L and L.boxes and S.BiBDrawer and S.BiBDrawer.kit) then return end
local UI, TH, cfg = own.UI or S.UI, K.TH, K.cfg
local D = S.BiBDrawer
local kit, HS, CS = D.kit, S.BiBHearth, S.BiBSec
local floor, max, min = math.floor, math.max, math.min
local I = {}
own.Intro = I

local PADX, BODY, W = 20, 330, kit.IW + 20 * 2 + 18
local TOP, FOOT = 78, 56
local panel, at                                         -- at: the step's number while it's on (also while it stands aside)
local pages = {}
local function class() local _, c = UnitClass("player"); return K.clean(c) end
local function loaded(n) return rawget(_G, n) ~= nil end

---------------------------------------------------------------------------
-- The steps: id, its short name, picture, title, make(p), spot() = what to point at, bank = the bank window instead of the bags
---------------------------------------------------------------------------
-- words as high as they need
local function say(p, text, when)
  local f = CreateFrame("Frame", nil, p.frame); f:SetSize(kit.IW, 20)
  local t = UI:Text(f, ""); t:SetPoint("TOPLEFT", 0, 0); t:SetWidth(kit.IW); t:SetJustifyH("LEFT"); t:SetWordWrap(true)
  if t.SetSpacing then t:SetSpacing(2) end
  local h = 20
  kit.add(p, f, function() return h + 12 end, when, function()
    t:SetText(type(text) == "function" and text() or text)
    h = max(14, t:GetStringHeight() or 14); f:SetHeight(h)
  end)
end
local function lootTick(p, k)
  local x; for _, q in ipairs(L.PARTS) do if q[1] == k then x = q end end
  local none = function() return k == "li" and not L.hasDB() end
  kit.tick(p, x[2], function() return L.c()[k] and not none() end, function(v) L.set(k, v) end, nil, nil, none)
  kit.note(p, x[4] .. (k == "li" and " Needs the ForeverDB addon." or ""), 34)
end
local function o(v, t, w, tip) return { value = v, text = t, w = w, tip = tip } end
local function bagKeys() return #CS.bagKeys() > 0 end
local function openBank() if S.BiBBankShown and not S.BiBBankShown() then I.bank = true; S:ShowBiBBank() end end
local function hideBank() local f = rawget(_G, "CC_BiBBank"); if f then f:Hide() end; I.bank = nil end

local STEPS = {
  { id = "welcome", name = "Welcome", icon = "set_general", title = "Welcome to B.O.A.B.", make = function(p)
    say(p, "All your bags in one window, and a lot more. This shows you what it can do and sets it up with you, one thing at a time.")
    say(p, function() return "Every switch in here is the real one: look at your bags while you try them. Whatever you pick counts for " .. (cfg().shareAll and "|cffffffffall your characters|r (they share one set-up)" or "|cffffffffthis character|r only") .. ", and all of it can be changed later behind the gear at the top of your bags." end)
    say(p, "|cffffffffB.O.A.B. never moves your items by itself.|r It only shows them in another order.")
    local function others() return not cfg().shareAll and #own.Sets.others() > 0 end
    kit.head(p, "Been here before?", others)
    say(p, "Take over the settings of another character and you're done.", others)
    kit.buttons(p, { { "Copy settings from...", 170, function(self)
      local l = { { text = "Take over the settings of", title = true } }
      for _, k in ipairs(own.Sets.others()) do
        l[#l + 1] = { text = k:gsub("%-$", ""), func = function()
          UI:Confirm("Give this character the settings of " .. k:gsub("%-$", "") .. "?\n\nThe setup ends here, and the interface reloads.", function() own.Sets.take(k) end, "Copy, reload")
        end }
      end
      UI:Menu(self, l)
    end } }, others)
  end },
  { id = "layout", name = "Layout", icon = "set_layout", title = "How your bags look", spot = function() return K.win() end, make = function(p)
    say(p, "Three ways to show the same items. Try them:")
    kit.choice(p, "Layout", D.LAYOUTS, D.layout, D.setLayout)
    say(p, function()
      local l = D.layout()
      return l == "sections" and "|cff999999Gear, food, quest items, junk... each in a section of its own. You can make your own sections in a later step.|r"
        or l == "bag" and "|cff999999Every bag you wear is a box, with its slots in the game's order.|r" or "|cff999999Everything together in one big bag.|r"
    end)
    kit.slide(p, "Slots per row", 4, 30, 1, D.perRow, D.setPerRow)
    kit.slide(p, "Slot size", 24, 60, 1, kit.val("size"), kit.put("size", kit.both), kit.px)
    kit.select(p, "Free slots", D.FREE, function() return cfg().noSort and "all" or cfg().empty end, kit.put("empty"), nil, kit.val("noSort"))
    kit.tick(p, "My bags along the top", kit.val("bagBar"), D.setBagBar, "Hover a bag to light up its slots, click it to see only that bag.")
    say(p, "Drag the window by its title, and pull its lower right corner to make it bigger or smaller. A click on the pencil beside its name gives it a name of your own.")
  end },
  { id = "look", name = "Look", icon = "set_look", title = "Colours and shapes", spot = function() return K.win() end, make = function(p)
    say(p, function() return S.BiBEllesmere and S.BiBEllesmere() and "It follows EllesmereUI's look, or pick your own." or "It follows your theme, or pick your own." end)
    kit.choice(p, nil, { o(false, "Match my UI", 194), o(true, "My own colours", 194) }, D.ownStyle, D.setStyle)
    kit.swatch(p, "Background colour", kit.val("bgColor"), function() S:RefreshBiB(true) end, D.ownStyle)
    kit.swatch(p, "Slot colour", kit.val("slotColor"), function() cfg().slot = "custom"; kit.both() end, D.ownStyle)
    kit.slide(p, "Slot corners", 0, 5, 1, kit.val("round"), kit.put("round", kit.both), function(v) return kit.round[floor(v + 0.5)] or "" end)
    kit.slide(p, "Between slots", 0, 12, 1, kit.val("spacing"), kit.put("spacing", kit.both), kit.px)
    kit.slide(p, "Background opacity", 0, 1, 0.05, kit.val("bgAlpha"), kit.put("bgAlpha"), kit.pct)
    kit.slide(p, "Window size", 0.6, 1.6, 0.05, kit.val("scale"), kit.put("scale"), kit.pct)
  end },
  { id = "marks", name = "Marks", icon = "set_marks", title = "What your items tell you", spot = function() return K.win() end, make = function(p)
    say(p, "Small marks on your items, so you see what matters without pointing at each one.")
    kit.tick(p, "Border in the item's quality", kit.val("quality"), kit.put("quality", kit.both))
    kit.tick(p, "Item level on gear", kit.val("ilvl"), kit.put("ilvl", kit.both))
    kit.tick(p, "New items glow", kit.val("newGlow"), kit.put("newGlow"))
    kit.tick(p, "Red on what I can't use", kit.val("markBad"), kit.put("markBad", kit.both), "Food, recipes, gear... your level, class or skill doesn't allow.")
    kit.tick(p, "Red on recipes I know", kit.val("markKnown"), kit.put("markKnown", kit.both))
    kit.tick(p, "Quest items", kit.val("questMark"), kit.put("questMark"), "A mark on quest items (! = it starts a quest).")
    kit.tick(p, "Coin on junk", kit.val("junk"), kit.put("junk", kit.both))
    kit.tick(p, "Cooldowns", kit.val("cool"), kit.put("cool"))
    say(p, "|cff999999Every colour and how strong it is: the gear, then Marks.|r")
  end },
  { id = "sort", name = "Sorting", icon = "set_layout", title = "Sorting", spot = function() local w = K.win(); return w and (cfg().sortButton and w.quickSort or w.sortBtn) end, make = function(p)
    kit.tick(p, "Sorting", function() return not cfg().noSort end, function(v) cfg().noSort = not v; S.BiBOrderChanged() end, D.SORT_TIP)
    say(p, function() return cfg().noSort and "|cff999999Off: your items stay where you put them. Drag them wherever you like.|r" or "|cff999999On: what you see is always in order. Your real bags aren't touched.|r" end)
    say(p, "|cff999999You can still keep a few sections with Sorting off: the gear, Layout.|r", function() return cfg().noSort and not cfg().split end)
    kit.select(p, "Sort by", S.BiBSorts, kit.val("sort"), function(v) cfg().sort = v; S.BiBOrderChanged() end)
    kit.tick(p, "Sort button by the search box", kit.val("sortButton"), kit.put("sortButton", S.BiBOrderChanged), "Sorts what you see when you press it, also with Sorting off.")
    kit.buttons(p, { { "Never move...", 120, function() CS.keepWindow() end, "Items the Sort button leaves where they are: your hearthstone, totems..." },
      { "Order of item types...", 170, function() S:ShowBiBTypeOrder() end, "Drag the kinds of items into your own order, and make types of your own." } })
  end },
  { id = "sections", name = "Sections", icon = "set_layout", title = "Sections of your own", spot = function() return K.win() end, make = function(p)
    say(p, "Make a section for anything: raid potions, a second set of gear, things for a friend. Drag items onto it, or give it words and it fills by itself.")
    kit.buttons(p, { { "New section...", 130, function() CS.create(nil, D.layout() ~= "sections") end } })
    say(p, "|cff999999They show in the layout \"Sections\".|r", function() return D.layout() ~= "sections" end)
    kit.select(p, "Section names", { { value = "show", text = "Always show them" }, { value = "hover", text = "Fade in on mouse-over" }, { value = "hide", text = "Hide them" } },
      function() return cfg().headers == false and "hide" or cfg().headerFade and "hover" or "show" end,
      function(v) cfg().headers, cfg().headerFade = v ~= "hide", v == "hover"; kit.both() end)
    kit.head(p, "A box for one of your bags", bagKeys)
    say(p, "Your quiver, ammo pouch, soul bag or any other bag can stand by itself and say when it's full or runs low. Tick \"Own box\", then drag it wherever you like in your bags.", bagKeys)
    kit.bagRows(p)
    p.rows[#p.rows].when = bagKeys
    kit.choice(p, "Show it as", CS.LOOKS, function() local x = CS.boxOfKey(D.bagKey); return x and CS.look(x) end, function(v)
      local x = CS.boxOfKey(D.bagKey)
      if x then x.look = v ~= "slots" and v or nil; CS.opened[x.id] = nil; S:RefreshBiB(true) end
    end, function() return bagKeys() and CS.boxOfKey(D.bagKey) ~= nil end)
    kit.tick(p, "Reagent bag in its own box", kit.val("reagentSplit"), kit.put("reagentSplit"), "Keeps the reagent bag's slots apart from your other bags.", function() return (K.numSlots(5) or 0) > 0 end)
    kit.tick(p, "Overfill Protection", kit.val("overfill"), function(v) cfg().overfill = v; if v then CS.guardBuying() end end, "Stops you from buying more arrows or bullets than your quiver or ammo pouch has room for.",
      function() local c = class(); return c == "HUNTER" or c == "WARRIOR" or c == "ROGUE" or cfg().overfill end)
  end },
  { id = "search", name = "Search", icon = "set_search", title = "Find anything", spot = function() local w = K.win(); return w and cfg().search and w.search or w end, make = function(p)
    kit.tick(p, "Search box in my bags", kit.val("search"), kit.put("search", function() S.BiBFind.clear(not cfg().search); S:RefreshBiB(true) end))
    say(p, "Type a name or a kind (cloth, potion), or one of: |cffffffffepic, boe, bound, new, quest, junk, ilvl>30|r. Try it now.", kit.val("search"))
    kit.tick(p, "Search box in my bank", kit.val("bankSearch"), kit.put("bankSearch", function() S.BiBFind.clear(nil, not cfg().bankSearch); if S.RefreshBiBBank then S:RefreshBiBBank() end end))
    kit.tick(p, "Search both at once", kit.val("searchBoth"), kit.put("searchBoth"), "What you type in one box goes in the other one too, while both windows are open.", function() return cfg().search and cfg().bankSearch end)
    local function list() return cfg().search and cfg().findList ~= false end
    kit.tick(p, "List what the search finds", function() return cfg().findList ~= false end, kit.put("findList", function() S.BiBFind.hide() end), "In your bags, your bank and on your other characters. Click one and it lights up.", kit.val("search"))
    kit.tick(p, "Look in my bank", kit.val("searchBank"), kit.put("searchBank", function() S.BiBFind.refresh() end), nil, list)
    kit.tick(p, "Look on my other characters", kit.val("searchAlts"), kit.put("searchAlts", function() S.BiBFind.refresh() end), nil, list)
    kit.tick(p, "Guide me to the bank", kit.val("searchGuide"), kit.put("searchGuide", function() S.BiBFind.refresh() end), "EverArrow leads you to the nearest banker.", function() return list() and loaded("EverArrow") end)
    kit.tick(p, "Order from my other characters", kit.val("searchOrder"), kit.put("searchOrder", function() S.BiBFind.refresh() end), "AltOrders tells that character to mail it to you.", function() return list() and loaded("AltOrders") end)
  end },
  { id = "bar", name = "Active bar", icon = "set_actbar", title = "The active bar", spot = function() return cfg().barFloat and rawget(_G, "CCBOAB_ActiveBar") or K.win() end, make = function(p)
    local function bar(k) return kit.put(k, HS.redraw) end
    say(p, "Your hearthstone, and anything else you use from your bags: potions, flasks, food, trinkets. It shows how many you have, the cooldown, and whether the buff is on.")
    kit.select(p, "Hearthstone", { { value = "bar", text = "On the active bar" }, { value = "title", text = "Small, in the title bar" }, { value = "foot", text = "Button at the bottom" },
      { value = "tile", text = "Big tile above your items" }, { value = "off", text = "A normal slot" } }, HS.mode, bar("hearth"))
    kit.itemList(p)
    kit.buttons(p, { { "Add from my bags...", 160, function(self) HS.bagMenu(self) end, "Tick the items you want on the bar. You can drag them onto it too." } })
    kit.tick(p, "Show it on the screen too", kit.val("barFloat"), bar("barFloat"), "It stays there with your bags closed, and works in a fight. Move it by the grip at its left end, resize it by its corner.")
    kit.tick(p, "Tell me when a buff is missing", kit.val("barAlert"), bar("barAlert"), "Which items: the Buff alert ticks beside them.")
  end },
  { id = "loot", name = "Looting", icon = "set_loot", title = "Looting", make = function(p)
    say(p, "Eight parts you can switch on one by one, on this page and the next. With all of them off, the game does what it always did.")
    lootTick(p, "lw"); lootTick(p, "lf")
    kit.choice(p, "What I don't want", { o("leave", "Leave behind", 100, "It stays on the body."), o("delete", "Delete", 80, "It goes in your bags and gets deleted: one click, one stack.") },
      function() return L.c().lfDo end, function(v) L.c().lfDo = v; L.apply() end, function() return L.c().lf end)
    say(p, "|cffffd27aDeleted items are gone for good.|r Quest items, keys, bags and purple items are always kept. What counts as wanted: the gear, Looting, Loot filters.", function() return L.c().lf and L.c().lfDo == "delete" end)
    lootTick(p, "rw"); lootTick(p, "wf")
  end },
  { id = "loot2", name = "Full bags", icon = "set_loot", title = "Full bags, and what things are for", make = function(p)
    for _, k in ipairs({ "fb", "ds", "ip", "li" }) do lootTick(p, k) end
    kit.head(p, "Where the windows stand")
    kit.buttons(p, { { "Edit layout...", 130, function() L.editLayout() end, "Move and resize every loot window. This guide waits until you're done." } })
  end },
  { id = "bank", name = "Bank", icon = "set_bank", title = "Your bank, from anywhere", bank = true, spot = function() return rawget(_G, "CC_BiBBank") end, make = function(p)
    say(p, "Visit a banker once, and from then on you can look into your bank wherever you are. The same goes for your other characters' banks and your guild's.")
    kit.tick(p, "B.O.A.B.'s window at the banker", kit.val("bankWindow"), kit.put("bankWindow", function() if S.BiBApplyBankTakeover then S.BiBApplyBankTakeover() end end), "Instead of the game's own bank window.")
    kit.tick(p, "See my bank from anywhere", kit.val("bankMemory"), kit.put("bankMemory", function() end))
    kit.tick(p, "Bank bags along the top", kit.val("bankBagRow"), kit.put("bankBagRow", function() if S.RefreshBiBBank then S:RefreshBiBBank() end end))
    kit.buttons(p, { { "Boxes...", 100, function(self) openBank(); S.BiBBoxesMenu(self) end, "Your own boxes and tabs for sets, materials, collectables: drag items onto them." }, { "Open my bank", 130, openBank } })
    say(p, "Keep count of something: Ctrl + right-click an item in your bags, and the bank shows how many you have along its lower edge. Tabs can be dragged into the order you like.")
    say(p, "Your guild bank has a button of its own at the top of your bags: the vault. It keeps its gold and its log too.")
  end },
  { id = "gold", name = "Gold", icon = "set_window", title = "Gold, currencies and keys", spot = function() return K.win() end, make = function(p)
    kit.tick(p, "Gold", kit.val("gold"), kit.put("gold"))
    say(p, "Point at your gold to see what all your characters have together.", kit.val("gold"))
    kit.tick(p, "Free slots count", kit.val("free"), kit.put("free"))
    kit.buttons(p, { { "Currencies to show...", 170, function(self) if S.BiBCurrencyMenu then S.BiBCurrencyMenu(self) end end, "They stand next to your gold." } })
    say(p, "The key in the lower left corner lists all your keys. The button in the lower right corner opens your other characters' bags, as they were when you last played them.")
  end },
  { id = "open", name = "Opening", icon = "set_general", title = "When your bags open", make = function(p)
    say(p, "B, Shift-B and the bag buttons open them. By themselves they open at:")
    for _, x in ipairs({ { "openVendor", "Vendors" }, { "openMail", "The mailbox" }, { "openBank", "The bank" }, { "openAH", "The auction house" }, { "openTrade", "Trading with a player" } }) do kit.tick(p, x[2], kit.val(x[1]), kit.put(x[1], function() end)) end
    kit.head(p, "And at a vendor")
    kit.tick(p, "Sell junk by itself", kit.val("autoJunk"), kit.put("autoJunk", function() end), "Grey items, as soon as you open a vendor.")
    kit.head(p, "Once they stand where you want them")
    kit.tick(p, "Lock the windows in place", kit.val("lock"), kit.put("lock"), "Your bags and your bank can't be moved or resized.")
  end },
  { id = "done", name = "Done", icon = "set_general", title = "That's it", spot = function() local w = K.win(); return w and w.setBtn end, make = function(p)
    say(p, "Good to know:")
    say(p, "|cffffffffCtrl + right-click|r an item: put it in a section, keep count of it, and more\n|cffffffffAlt + left-click|r an item: what is it for? (with Item Purpose on)\n|cffffffffHold Shift|r over an item: where it drops and what it sells for (with Loot Information on)\n|cffffffffDrag|r an item onto a section, a box or the active bar")
    say(p, "Everything you saw here, and more, is behind the |cffffffffgear|r at the top of your bags. The box at the top of the settings finds any of them by name.")
    say(p, "Want the same on every character? The gear, General, \"Same set-up on all my characters\". Or copy one character's settings to another, right below it.", function() return not cfg().shareAll end)
    say(p, "To see this again: the gear, General, \"Setup guide...\".")
  end },
}
I.STEPS = STEPS

---------------------------------------------------------------------------
-- A frame round what a step is about
---------------------------------------------------------------------------
local ring
local function point(f)
  if not ring then
    ring = CreateFrame("Frame", nil, UIParent); ring:SetFrameStrata("FULLSCREEN"); ring:EnableMouse(false); ring.l = {}
    for i, q in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
      local t = ring:CreateTexture(nil, "OVERLAY"); t:SetPoint(q[1]); t:SetPoint(q[2])
      if i <= 2 then t:SetHeight(2) else t:SetWidth(2) end
      ring.l[i] = t
    end
    ring:SetScript("OnUpdate", function(self, el)
      self.t = (self.t or 0) + el
      -- (a few beats, then it's quiet)
      self:SetAlpha(self.t < 5 and 0.55 + 0.45 * math.cos(self.t * 4) or max(0, 1 - (self.t - 5)))
      if self.t > 6 or not (self.on and self.on:IsVisible()) then self:Hide() end
    end)
  end
  if not (f and f.IsVisible and f:IsVisible()) then ring:Hide() return end
  local g = TH().gold
  for _, t in ipairs(ring.l) do t:SetColorTexture(g[1], g[2], g[3], 1) end
  ring.on, ring.t = f, 0
  ring:ClearAllPoints(); ring:SetPoint("TOPLEFT", f, "TOPLEFT", -4, 4); ring:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 4, -4)
  ring:Show()
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------
-- beside the window the step is about, on the side with room; where you dragged it once you did
local function place()
  if panel.moved then return end
  local s = STEPS[at]
  local f = s and s.bank and rawget(_G, "CC_BiBBank") or K.win()
  local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
  local w, h = panel:GetWidth(), panel:GetHeight()
  local x, y = (sw - w) / 2, (sh + h) / 2
  if f and f:IsShown() and f:GetLeft() then
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local l, r, t = f:GetLeft() * k, f:GetRight() * k, f:GetTop() * k
    if l >= w + 12 then x = l - w - 12 elseif sw - r >= w + 12 then x = r + 12 elseif l >= sw - r then x = 0 else x = sw - w end
    y = min(sh - 8, max(h + 8, t))
  end
  x, y = floor(x + 0.5), floor(y + 0.5)
  if panel.x == x and panel.y == y then return end
  panel.x, panel.y = x, y
  panel:ClearAllPoints(); panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end
local function build()
  panel = CreateFrame("Frame", "CC_BOABIntro", UIParent)
  panel:SetSize(W, TOP + BODY + FOOT); panel:SetFrameStrata("HIGH"); panel:SetToplevel(true); panel:EnableMouse(true); panel:SetMovable(true); panel:SetClampedToScreen(true)
  if panel.SetDontSavePosition then panel:SetDontSavePosition(true) end
  panel:Hide()
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", function(self) self.moved = true; self:StartMoving() end)
  panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  local bg, line = L.boxes.box(panel, "fill", "BACKGROUND", -8, 8), L.boxes.box(panel, 2, "BORDER", 7, 8)
  panel.icon = panel:CreateTexture(nil, "ARTWORK"); panel.icon:SetSize(28, 28); panel.icon:SetPoint("TOPLEFT", PADX, -32)
  panel.title = UI:Text(panel, "", "large"); panel.title:SetPoint("LEFT", panel.icon, "RIGHT", 10, 0); panel.title:SetWidth(W - PADX * 2 - 38 - 70); panel.title:SetJustifyH("LEFT"); panel.title:SetWordWrap(false)
  panel.count = UI:Text(panel, "", "small", "RIGHT"); panel.count:SetPoint("TOPRIGHT", -PADX, -40)
  -- where you are: one mark per step, click it to go there
  panel.pips = {}
  local gap = 4
  local pw = (W - PADX * 2 - gap * (#STEPS - 1)) / #STEPS
  for i, s in ipairs(STEPS) do
    local b = CreateFrame("Button", nil, panel); b:SetSize(pw, 18); b:SetPoint("TOPLEFT", PADX + (i - 1) * (pw + gap), -8)
    b.t = b:CreateTexture(nil, "ARTWORK"); b.t:SetPoint("LEFT"); b.t:SetPoint("RIGHT"); b.t:SetHeight(4)
    UI:Tip(b, s.name, s.title)
    b:SetScript("OnClick", function() I.go(i) end)
    panel.pips[i] = b
  end
  panel.scroll, panel.child = UI:Scroll(panel, kit.IW + 24, BODY)
  panel.scroll.scrollBarHideable = true
  panel.scroll:SetPoint("TOPLEFT", PADX, -TOP)
  local function button(w) return function(fn) local b = L.boxes.button(panel, fn); b:SetSize(w, 28); return b end end
  panel.skip = button(150)(function() I.skip() end); panel.skip:SetPoint("BOTTOMLEFT", PADX, 14)
  panel.next = button(120)(function() if at >= #STEPS then I.finish() else I.go(at + 1) end end); panel.next:SetPoint("BOTTOMRIGHT", -PADX, 14)
  panel.back = button(90)(function() I.go(at - 1) end); panel.back:SetPoint("RIGHT", panel.next, "LEFT", -8, 0)
  function panel.paint()
    local th = TH()
    local g, m, e = th.gold, th.muted, th.edge
    bg:SetVertexColor(th.bg[1], th.bg[2], th.bg[3], 0.97); line:SetVertexColor(e[1], e[2], e[3], 1)
    panel.icon:SetVertexColor(g[1], g[2], g[3], 1); panel.title:SetTextColor(g[1], g[2], g[3]); panel.count:SetTextColor(m[1], m[2], m[3])
    panel.skip:Paint(m); panel.back:Paint(th.text); panel.next:Paint(g)
    for i, b in ipairs(panel.pips) do b.t:SetColorTexture(i <= at and g[1] or e[1], i <= at and g[2] or e[2], i <= at and g[3] or e[3], i == at and 1 or i < at and 0.55 or 1) end
  end
  UI:Skin(panel, function() if at then panel.paint() end end)
end
-- up to date: the rows of the step, as D.refresh does for the settings
local function draw()
  if not (at and panel and panel:IsShown()) or I.busy then return end
  I.busy = true
  local p = pages[at]
  local ok, err = pcall(function()
    kit.flow(p)
    panel.child:SetHeight(max(1, p.height))
    if panel.scroll.UpdateScrollChildRect then panel.scroll:UpdateScrollChildRect() end
    local most = max(0, p.height - BODY)
    if (panel.scroll:GetVerticalScroll() or 0) > most then panel.scroll:SetVerticalScroll(most) end
    panel.paint()
  end)
  I.busy = nil
  if not ok and geterrorhandler then geterrorhandler()(err) end
end
D.guide = draw

---------------------------------------------------------------------------
-- Through the steps
---------------------------------------------------------------------------
-- something else comes first right now (the panel is away until it's over)
local function shown(n) local f = rawget(_G, n); return type(f) == "table" and f.IsShown and f:IsShown() and true or false end
local function aside()
  if K.combat() or L.editing or D.open or not UIParent:IsVisible() then return true end
  for _, n in ipairs({ "WelcomeMatScreen", "MovieFrame", "CinematicFrame", "QuesticusWelcome", "QuesticusSurvey", "QuesticusNews", "EyeKneedIntro" }) do if shown(n) then return true end end
  return InCinematic and InCinematic() and true or false
end
local function windows()
  local s = STEPS[at]
  local b = rawget(_G, "CC_BiBBank")
  if s.bank then openBank(); b = b or rawget(_G, "CC_BiBBank")
  elseif I.bank then hideBank() end          -- (only the one opened here)
  -- (one you closed or opened yourself isn't the guide's any more)
  if b and not b.introSees then b.introSees = true; b:HookScript("OnHide", function(self) if not self:IsShown() then I.bank = nil end end) end
  if not (K.win() and K.win():IsShown()) then S:ShowBiB() end
end
function I.go(n)
  if not S.db or not S:BiBIsOn() then return end
  if not panel then build() end
  at = max(1, min(#STEPS, n))
  local s = STEPS[at]
  if not cfg().shareAll then cfg().intro = s.id end
  if at > 1 then I.fresh = nil end
  if not pages[at] then pages[at] = kit.page(panel.child); s.make(pages[at]) end
  for i, p in pairs(pages) do p.frame:SetShown(i == at) end
  panel.icon:SetTexture(UI.ICON[s.icon]); panel.title:SetText(s.title); panel.count:SetText(at .. " of " .. #STEPS)
  panel.skip:SetText(I.fresh and "Use standard settings" or "Close the guide"); panel.skip:SetShown(at < #STEPS)
  panel.back:SetText("Back"); panel.back:SetShown(at > 1)
  panel.next:SetText(at == 1 and "Set it up" or at == #STEPS and "Finish" or "Next")
  panel.scroll:SetVerticalScroll(0)
  I.watch()
  I.due = aside()
  if I.due then panel:Hide() return end
  windows()
  panel:Show(); panel:Raise(); draw(); place()
  point(s.spot and s.spot())
end
-- after something else had the screen: as it was, your bags too if you had closed them
function I.back()
  if I.due then I.go(at) return end
  panel:Show(); draw(); place()
end
local function close()
  at, I.fresh = nil, nil
  if ring then ring:Hide() end
  if panel then panel:Hide() end
  if I.bank then hideBank() end
end
function I.finish() close(); cfg().intro = nil; I.waiting = nil end
function I.skip()
  I.finish()
  S:Print("All of it is in the settings (the gear at the top of your bags). To see the setup guide again: General, \"Setup guide...\".")
end
-- by hand: from the start, with the settings as they are
function I.start()
  if not S:BiBIsOn() then S:Print("Switch B.O.A.B. on first, then try again.") return end
  if D.open then D.close(); if D.gone then D.gone() end end
  I.waiting = nil
  I.go(1)
end
function I.on() return at ~= nil end

---------------------------------------------------------------------------
-- Whose turn is it: other addons' first-time pages, films and fights come first (as EyeKneed's guide does it)
---------------------------------------------------------------------------
-- (Questicus says itself when its first-time pages are still to come; not for ever, should it never say it's through)
local function busy(d)
  if aside() then return true end
  local Q = rawget(_G, "Questicus")
  if type(Q) == "table" and type(Q.SetupBusy) == "function" and (I.trust or 0) < 240 then
    local ok, b = pcall(Q.SetupBusy, Q)
    if ok and b == true then I.trust = (I.trust or 0) + d return true end
  end
  return false
end
local QUIET = 10                                        -- seconds of nothing in the way (EyeKneed's comes 5 s after Questicus'; one that opens later: this steps aside)
local eye
function I.watch()
  if not eye then
    eye = CreateFrame("Frame")
    eye:SetScript("OnUpdate", function(self, el)
      self.t = (self.t or 0) + el
      if self.t < 0.25 then return end
      local d = self.t
      self.t = 0
      if at then
        if not S:BiBIsOn() then close() self:Hide() return end      -- (switched off meanwhile: it goes on where it was, once it's on again)
        if aside() then
          if panel:IsShown() then panel:Hide(); if ring then ring:Hide() end end
        elseif not panel:IsShown() then I.back()
        elseif not (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then place() end
      elseif I.waiting then
        if busy(d) then self.quiet = 0 return end
        self.quiet = (self.quiet or 0) + d
        if self.quiet < QUIET then return end
        I.waiting = nil
        if not cfg().intro then self:Hide() return end       -- (shared with the others meanwhile, or copied)
        I.fresh = cfg().intro == "welcome"
        local n = 1
        for i, s in ipairs(STEPS) do if s.id == cfg().intro then n = i end end
        I.go(n)
      else self:Hide() end
    end)
  end
  eye:Show()
end
-- a new character, or one that was in the middle of it
function I.maybe()
  if at or I.waiting or not S.db or not S:BiBIsOn() or not cfg().intro then return end
  I.waiting = true
  I.watch(); eye.quiet = 0
end
S:On("BANKFRAME_OPENED", function() I.bank = nil end)
S:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(3, I.maybe) end)
if S.standalone then S:AddCommand("setup", "", "B.O.A.B.: the setup guide", function() I.start() end) end
