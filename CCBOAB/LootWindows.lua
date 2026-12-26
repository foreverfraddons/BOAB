-- B.O.A.B. - Looting (rev 54): what the parts show - the loot window, the roll windows, the warnings, the full bag helper, the
-- clean-up list, the "Delete unwanted" button and the purpose card. What they decide with is in Looting.lua.
local _, own = ...
local S, K, L = own.S, own.K, own.Loot
if not S or not K or not L then return end
local UI = own.UI or S.UI
local clean, combat, TH = K.clean, K.combat, K.TH
local QMARK = "Interface\\Icons\\INV_Misc_QuestionMark"
local DISC, GLOW = own.MEDIA .. "UI\\disc", own.MEDIA .. "UI\\glow"
local floor, max, min = math.floor, math.max, math.min

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
-- a small window: a title bar to drag it by, its place kept in cfg().loot[key]
local function place(f, key, dx, dy)
  local p = L.c()[key]
  f:ClearAllPoints()
  if type(p) == "table" and tonumber(p[1]) and tonumber(p[2]) then
    local s = f:GetScale() or 1
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1] / s, p[2] / s)
  else f:SetPoint("CENTER", UIParent, "CENTER", dx or 0, dy or 0) end
end
local function keep(f, key)
  local l, t, s = f:GetLeft(), f:GetTop(), f:GetScale() or 1
  if l and t then L.c()[key] = { l * s, t * s } end
end
local function movable(f, grip, key)
  f:SetMovable(true); f:SetClampedToScreen(true)
  if f.SetDontSavePosition then f:SetDontSavePosition(true) end
  grip:EnableMouse(true); grip:RegisterForDrag("LeftButton")
  grip:SetScript("OnDragStart", function() f:StartMoving() end)
  grip:SetScript("OnDragStop", function() f:StopMovingOrSizing(); keep(f, key) end)
end
local function window(name, title, w, key)
  local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetFrameStrata("DIALOG"); f:SetToplevel(true); f:EnableMouse(true); f:SetSize(w, 100); f:Hide()
  UI:Skin(f, function(self, th) UI.Flat(self, th.bg, 0.96, th.gold, 1) end)
  local h = CreateFrame("Frame", nil, f); h:SetPoint("TOPLEFT", 2, -2); h:SetPoint("TOPRIGHT", -2, -2); h:SetHeight(26)
  h.bg = h:CreateTexture(nil, "BACKGROUND"); h.bg:SetAllPoints()
  UI:Skin(h.bg, function(self, th) self:SetColorTexture(th.head2[1], th.head2[2], th.head2[3], 1) end)
  f.head = h
  f.close = UI:CloseIcon(h, 22); f.close:SetPoint("RIGHT", -2, 0); f.close:SetScript("OnClick", function() f:Hide() end)
  f.title = UI:Text(h, title); f.title:SetPoint("LEFT", 8, 0); f.title:SetPoint("RIGHT", -30, 0); f.title:SetWordWrap(false)
  movable(f, h, key)
  return f
end
local function icon(parent, size)
  local t = CreateFrame("Frame", nil, parent)
  t:SetSize(size, size)
  t.tex = t:CreateTexture(nil, "ARTWORK"); t.tex:SetPoint("TOPLEFT", 1, -1); t.tex:SetPoint("BOTTOMRIGHT", -1, 1); t.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  K.edgeLines(t)
  t.n = t:CreateFontString(nil, "OVERLAY"); t.n:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE"); t.n:SetPoint("BOTTOMRIGHT", -1, 2)
  function t:Set(tex, q, n)
    self.tex:SetTexture(tex or QMARK)
    local r, g, b = K.qColor(q or 1)
    K.setEdge(self, r or 1, g or 1, b or 1, 1)
    self.n:SetText(n and n > 1 and n or "")
  end
  return t
end
-- a little round mark with a letter (what an item is for)
local function mark(parent, size)
  local m = CreateFrame("Frame", nil, parent); m:SetSize(size, size)
  m.t = m:CreateTexture(nil, "OVERLAY", nil, 1); m.t:SetAllPoints(); m.t:SetTexture(DISC)
  m.n = m:CreateFontString(nil, "OVERLAY"); m.n:SetFont("Fonts\\FRIZQT__.TTF", max(8, floor(size * 0.72)), ""); m.n:SetPoint("CENTER", 0, 0); m.n:SetTextColor(0.05, 0.05, 0.05)
  function m:Set(t) t = L.TYPE[t]; self.t:SetVertexColor(t.col[1], t.col[2], t.col[3], 1); self.n:SetText(t.mark); self:Show() end
  return m
end
local function hex(q) local r, g, b = K.qColor(q or 1); return string.format("|cff%02x%02x%02x", (r or 1) * 255, (g or 1) * 255, (b or 1) * 255) end
local function sound(kind) if PlaySound and kind then pcall(PlaySound, kind, "Master") end end
local KIT = SOUNDKIT or {}
local function tipFor(owner, link, slot)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if slot then pcall(GameTooltip.SetLootItem, GameTooltip, slot) elseif link then pcall(GameTooltip.SetHyperlink, GameTooltip, link) end
  GameTooltip:Show()
end
-- "always / never" for an item, from a right-click
local function listMenu(r)
  local c, id = L.c(), r and r.id
  if not id then return end
  local function set(t, o) return function() t[id] = not t[id] and (r.name or "Item " .. id) or nil; o[id] = nil; L.stale(); L.findBad(); L.redraw(); S.BiBOptionsRefresh() end end
  UI:Menu(nil, { { text = r.name or "Item " .. id, title = true },
    { text = "Always keep it", checked = c.keep[id] and true or false, func = set(c.keep, c.never), tip = "The filter always takes it, and it's never suggested to delete." },
    { text = "Never want it", checked = c.never[id] and true or false, func = set(c.never, c.keep), tip = "The filter leaves it (or deletes it), and it's the first to go when you need room." },
    c.ip and { text = "What is it for?", func = function() L.showCard(r) end } or nil })
end
L.listMenu = listMenu

---------------------------------------------------------------------------
-- Examples, for the "Show me" buttons: they look and behave like the real ones, but nothing happens to your items
---------------------------------------------------------------------------
local EX = { { 1210, 1, 2 }, { 2589, 3, 1 }, { 2447, 2, 1 }, { 5097, 1, 1 }, { 7074, 4, 0 }, { 3300, 2, 0 } }
local EXN = { [1210] = "Shadowgem", [2589] = "Linen Cloth", [2447] = "Peacebloom", [5097] = "Cats Eye Emerald", [7074] = "Chipped Claw", [3300] = "Rabbit's Foot" }
local function example()
  local l = {}
  for i, x in ipairs(EX) do
    local r = L.item(x[1], x[2]) or { id = x[1], count = x[2] }
    r.quality = r.quality or x[3]
    local e = { slot = i, r = r, link = r.link, name = r.name or EXN[x[1]], icon = r.icon, count = x[2], quality = r.quality, kind = "item", want = true, why = "" }
    if L.c().lf then e.want, e.why = L.wanted(r) end
    l[i] = e
  end
  return l
end

---------------------------------------------------------------------------
-- The loot window
---------------------------------------------------------------------------
local lw, showing                                      -- showing: the example's loot, instead of a body's
-- the game's own window stays open but off the screen, so everything it does (Escape, its sounds, closing) keeps working
local parked, spot
local function park(on)
  local f = rawget(_G, "LootFrame")
  if type(f) ~= "table" or not f.SetPoint then return end
  if on then
    if not parked then
      spot = {}
      for i = 1, f.GetNumPoints and f:GetNumPoints() or 0 do spot[i] = { f:GetPoint(i) } end
    end
    parked = true
    if f.SetClampedToScreen then f:SetClampedToScreen(false) end
    local clear, set = f.ClearAllPointsBase or f.ClearAllPoints, f.SetPointBase or f.SetPoint
    clear(f); set(f, "TOPRIGHT", UIParent, "TOPLEFT", -400, 300)
  elseif parked then parked = nil; if f.SetClampedToScreen then f:SetClampedToScreen(true) end end
end
-- closed again: back where it was, so Edit Mode finds it
local function unpark()
  C_Timer.After(0.5, function()
    local f = rawget(_G, "LootFrame")
    if L.open or not parked or type(f) ~= "table" or f:IsShown() then return end
    local clear, set = f.ClearAllPointsBase or f.ClearAllPoints, f.SetPointBase or f.SetPoint
    if spot and spot[1] then clear(f); for _, p in ipairs(spot) do set(f, p[1], p[2], p[3], p[4], p[5]) end end
    park(false)
  end)
end
-- master loot: only the game's window can hand things out
local function master()
  local ok, m = pcall(function() return C_PartyInfo and C_PartyInfo.GetLootMethod and C_PartyInfo.GetLootMethod() end)
  return ok and clean(m) == (Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter or 2)
end
local function pickSlot(b, btn)
  local e = b.e
  if not e then return end
  if btn == "RightButton" then if e.r and e.r.id then listMenu(e.r) end return end
  if showing then e.gone = true; L.drawLoot() return end
  if e.link and IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick then HandleModifiedItemClick(e.link) return end
  L.ownClick("loot")                                   -- (your click also deletes one thing you don't want: before the loot, it makes room)
  e.asked, L.took = true, true
  LootSlot(e.slot)
end
local function newSlot(i)
  local b = CreateFrame("Button", nil, lw)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
  b.icon = icon(b, 36)
  b.name, b.why, b.price = UI:Text(b, ""), UI:Text(b, "", "small"), UI:Text(b, "", "small", "RIGHT")
  b.price:SetTextColor(0.94, 0.84, 0.54)
  b.mark = mark(b, 16)
  b:SetScript("OnClick", pickSlot)
  b:SetScript("OnEnter", function(self) self.hot = true; self:Paint(); if self.e then tipFor(self, self.e.link, not showing and self.e.kind == "item" and self.e.slot or nil) end end)
  b:SetScript("OnLeave", function(self) self.hot = false; self:Paint(); GameTooltip:Hide() end)
  function b:Paint() local th = TH(); local p = self.hot and th.panel2 or th.panel; self.bg:SetColorTexture(p[1], p[2], p[3], 1) end
  lw.slots[i] = b
  return b
end
local function newLeft(i)
  local b = CreateFrame("Button", nil, lw); b:SetSize(24, 24)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.icon = icon(b, 24); b.icon:SetPoint("CENTER")
  b:SetScript("OnClick", pickSlot)
  b:SetScript("OnEnter", function(self) if self.e then tipFor(self, self.e.link, not showing and self.e.slot or nil); GameTooltip:AddLine("Stays: " .. (self.e.why or ""), 0.8, 0.7, 0.6); GameTooltip:Show() end end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  lw.lefts[i] = b
  return b
end
local function buildLoot()
  lw = window("CC_BOABLoot", "Loot", 300, "lwPoint")
  lw.slots, lw.lefts = {}, {}
  lw.close:SetScript("OnClick", function() if showing then showing = nil; lw:Hide() else CloseLoot() end end)
  lw.all = UI:Button(lw.head, "Take all", 70, 18, function()
    if showing then for _, e in ipairs(showing) do if e.want then e.gone = true end end L.drawLoot() return end
    L.ownClick("loot"); L.take()
  end, "Takes everything you want.")
  lw.all:SetPoint("RIGHT", lw.close, "LEFT", -4, 0)
  lw.title:ClearAllPoints(); lw.title:SetPoint("LEFT", 8, 0); lw.title:SetPoint("RIGHT", lw.all, "LEFT", -6, 0)
  lw.stay = UI:Text(lw, "Stays on the body", "small"); lw.stay:SetTextColor(0.75, 0.68, 0.63)
  lw.rest = UI:Button(lw, "Take it too", 80, 20, function()
    if showing then for _, e in ipairs(showing) do e.gone = true end L.drawLoot() return end
    L.take(true)
  end)
end
function L.drawLoot()
  if not lw or not lw:IsShown() then return end
  local c = L.c()
  local want, left = {}, {}
  local src = showing or L.loot
  local n = showing and #showing or tonumber(clean(GetNumLootItems())) or 0
  for i = 1, n do
    local e = src[i]
    if e and not e.gone then if e.want or c.lfDo == "delete" then want[#want + 1] = e else left[#left + 1] = e end end
  end
  if showing and not want[1] then showing = nil; lw:Hide() return end
  local look, sz, x, y, wide = c.lwLook, 36, 8, 34, 300
  local per, w, h = 1, 284, 42
  if look == "cards" then per, w, h, wide = max(2, min(3, #want)), 112, 128, 0; wide = per * (w + 6) + 10
  elseif look == "tiles" then sz = 44; per, w, h = max(4, min(6, #want)), 50, c.lwPrice and 64 or 50; wide = per * (w + 6) + 10 end
  if left[1] then wide = max(wide, 250) end
  for i, e in ipairs(want) do
    local b = lw.slots[i] or newSlot(i)
    b.e = e
    b:SetSize(w, h); b:ClearAllPoints(); b:SetPoint("TOPLEFT", x + (i - 1) % per * (w + 6), -(y + floor((i - 1) / per) * (h + 4)))
    b.icon:SetSize(look == "cards" and 42 or sz, look == "cards" and 42 or sz); b.icon:Set(e.icon, e.quality, e.count)
    b.icon:ClearAllPoints(); b.name:ClearAllPoints(); b.why:ClearAllPoints(); b.price:ClearAllPoints()
    b.name:SetText(hex(e.quality) .. e.name .. "|r"); b.name:SetWordWrap(look == "cards")
    local why, col = "", nil
    local worth = e.r and e.r.id and L.worth(e.r, "higher") or 0
    if e.kind == "item" and e.r and e.r.id then why, col = L.why(e.r) end
    if not e.want then why, col = "Will be deleted: " .. e.why, { 1, 0.5, 0.4 } end
    b.why:SetText(why); if col then b.why:SetTextColor(col[1], col[2], col[3]) end
    b.price:SetText(worth > 0 and S.BiBMoney(worth) or "")
    b.bg:SetShown(look ~= "tiles"); b:Paint()
    b.why:SetShown(c.lwWhy and look ~= "tiles"); b.price:SetShown(c.lwPrice); b.name:SetShown(look ~= "tiles")
    b.why:SetWordWrap(look == "cards")
    local u = c.lwWhy and look == "tiles" and e.r and e.r.id and L.uses(e.r)[1]
    b.mark:SetShown(u and true or false)
    if u then b.mark:Set(u[1]); b.mark:ClearAllPoints(); b.mark:SetPoint("TOPLEFT", b.icon, "TOPLEFT", -5, 5) end
    if look == "list" then
      b.icon:SetPoint("LEFT", 3, 0)
      b.price:SetPoint("RIGHT", -6, 0); b.price:SetJustifyH("RIGHT")
      b.name:SetJustifyH("LEFT"); b.why:SetJustifyH("LEFT")
      local up = c.lwWhy and why ~= "" and 7 or 0
      b.name:SetPoint("LEFT", b.icon, "RIGHT", 7, up); b.name:SetPoint("RIGHT", b.price, "LEFT", -6, up)
      b.why:SetPoint("LEFT", b.icon, "RIGHT", 7, -7); b.why:SetPoint("RIGHT", b.price, "LEFT", -6, -7)
    elseif look == "cards" then
      b.icon:SetPoint("TOP", 0, -7)
      b.name:SetJustifyH("CENTER"); b.why:SetJustifyH("CENTER"); b.price:SetJustifyH("CENTER")
      b.name:SetPoint("TOPLEFT", 4, -52); b.name:SetPoint("TOPRIGHT", -4, -52); if b.name.SetMaxLines then b.name:SetMaxLines(2); b.why:SetMaxLines(2) end
      b.why:SetPoint("TOPLEFT", 4, -82); b.why:SetPoint("TOPRIGHT", -4, -82)
      b.price:SetPoint("BOTTOM", 0, 5)
    else
      b.icon:SetPoint("TOP", 0, -3); b.price:SetJustifyH("CENTER"); b.price:SetPoint("BOTTOM", 0, 1)
    end
    b:Show()
  end
  for i = #want + 1, #lw.slots do lw.slots[i]:Hide() end
  y = y + math.ceil(#want / per) * (h + 4)
  for i, e in ipairs(left) do
    local b = lw.lefts[i] or newLeft(i)
    b.e = e; b.icon:Set(e.icon, e.quality, e.count); b:SetAlpha(0.75)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 8 + (i - 1) * 27, -(y + 20)); b:SetShown(i <= floor((wide - 100) / 27))
  end
  for i = #left + 1, #lw.lefts do lw.lefts[i]:Hide() end
  lw.stay:SetShown(left[1] ~= nil); lw.rest:SetShown(left[1] ~= nil)
  lw.stay:ClearAllPoints(); lw.stay:SetPoint("TOPLEFT", 9, -(y + 4)); lw.rest:ClearAllPoints(); lw.rest:SetPoint("TOPRIGHT", -8, -(y + 22))
  if left[1] then y = y + 50 end
  lw.all:SetShown(c.lwAll and #want > 0)
  lw:SetSize(wide, y + 6)
end
function L.showLoot(auto, ex)
  local c = L.c()
  if ex then showing = example() elseif not c.lw or master() then park(false) return end
  if not ex then park(true); showing = nil end
  if not lw then buildLoot() end
  local function up()
    if not showing then
      local any
      for _, e in pairs(L.loot) do if not e.gone then any = true end end
      if not L.open or not any or c.lwShut and not L.byHand and L.done() then return end
    end
    lw:SetScale(max(0.6, min(1.6, tonumber(c.lwSize) or 1)))
    local name = showing and "An example" or nil
    if not name then
      local ok, n = pcall(function() return clean(UnitIsDead("target")) and clean(UnitName("target")) or nil end)
      name = IsFishingLoot and IsFishingLoot() and "Fishing" or ok and n or "Loot"
    end
    lw.title:SetText(name)
    lw:Show(); L.drawLoot()
    if c.lwAt == "mouse" and GetCursorPosition then
      local s = lw:GetEffectiveScale() or 1
      local x, y = GetCursorPosition()
      lw:ClearAllPoints(); lw:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s - 26, y / s + 48)
    else place(lw, "lwPoint", 0, 80) end
    lw:Raise()
  end
  -- (the game's own auto loot empties the body in a moment: only what's left then is worth a window)
  if auto then C_Timer.After(0.35, up) else up() end
end
function L.hideLoot() if lw and not showing then lw:Hide() end; unpark() end
do
  local f = rawget(_G, "LootFrame")
  -- (after the game has put its window in place)
  if type(f) == "table" and hooksecurefunc and type(f.Open) == "function" then hooksecurefunc(f, "Open", function() if S.db and L.c().lw and not master() then park(true) else park(false) end end) end
end

---------------------------------------------------------------------------
-- Roll windows
---------------------------------------------------------------------------
local rw, rolls = nil, {}                              -- rolls: { id, link, r, name, icon, count, quality, need, greed, trans, left, max, me, who, won, gone, ex }
local TYPE_NAME = { [0] = "Pass", [1] = "Need", [2] = "Greed", [3] = "Disenchant", [4] = "Transmog" }
local BTN = { { 1, "Need", { 0.56, 0.81, 0.48 } }, { 2, "Greed", { 0.94, 0.84, 0.54 } }, { 0, "Pass", { 0.85, 0.65, 0.6 } } }
-- the game's own roll windows can't be seen or clicked while B.O.A.B.'s are on
local quiet = {}
local function mouseOff(f, l)
  if f.IsMouseEnabled and f:IsMouseEnabled() then l[#l + 1] = f; f:EnableMouse(false) end
  if f.GetChildren then for _, x in ipairs({ f:GetChildren() }) do mouseOff(x, l) end end
end
local function hush(f)
  local on = S.db and L.c().rw or false
  if on then quiet[f] = quiet[f] or {}; f:SetAlpha(0); mouseOff(f, quiet[f])
  elseif quiet[f] then f:SetAlpha(1); for _, x in ipairs(quiet[f]) do x:EnableMouse(true) end; quiet[f] = nil end
end
for i = 1, 4 do
  local f = rawget(_G, "GroupLootFrame" .. i)
  if type(f) == "table" and f.HookScript then f:HookScript("OnShow", function(self) pcall(hush, self) end) end
end
local adopt
function L.hushAll()
  if S.db and L.c().rw then adopt() end                  -- (switched on in the middle of a roll: ours first)
  for i = 1, 4 do local f = rawget(_G, "GroupLootFrame" .. i); if type(f) == "table" and f.IsShown and f:IsShown() then pcall(hush, f) end end
  if not L.c().rw then for i = #rolls, 1, -1 do if not rolls[i].ex then table.remove(rolls, i) end end; if L.drawRolls then L.drawRolls() end end
end
local function answer(x, how)
  if x.ex then
    x.me = { how, how == 0 and 0 or math.random(1, 100) }; L.drawRolls() return
  end
  if x.gone or x.done then return end
  x.me = { how }                                       -- (before the roll: a question about binding can come right with it)
  if RollOnLoot then RollOnLoot(x.id, how) end
  L.drawRolls()
end
local function newRoll(i)
  local f = CreateFrame("Frame", nil, rw)
  K.edgeLines(f)
  f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
  f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() rw:StartMoving() end)
  f:SetScript("OnDragStop", function() rw:StopMovingOrSizing(); keep(rw, "rwPoint") end)
  f.icon = icon(f, 36); f.icon:EnableMouse(true)
  f.icon:SetScript("OnEnter", function(self)
    if not f.x then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if f.x.ex or not pcall(GameTooltip.SetLootRollItem, GameTooltip, f.x.id) then pcall(GameTooltip.SetHyperlink, GameTooltip, f.x.link or "item:" .. (f.x.r and f.x.r.id or 0)) end
    GameTooltip:Show()
  end)
  f.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.name, f.hint, f.state, f.who, f.secs = UI:Text(f, ""), UI:Text(f, "", "small"), UI:Text(f, "", "small"), UI:Text(f, "", "small"), UI:Text(f, "", "small", "RIGHT")
  f.btns = {}
  for k, t in ipairs(BTN) do
    local b = UI:Button(f, t[2], 60, 22, function() if f.x then answer(f.x, t[1] == 2 and f.x.trans and 4 or t[1]) end end)
    b.col = t[3]; f.btns[k] = b
  end
  f.barBg = f:CreateTexture(nil, "ARTWORK"); f.barBg:SetPoint("BOTTOMLEFT", 2, 2); f.barBg:SetPoint("BOTTOMRIGHT", -2, 2); f.barBg:SetHeight(4)
  f.bar = f:CreateTexture(nil, "ARTWORK", nil, 1); f.bar:SetPoint("BOTTOMLEFT", 2, 2); f.bar:SetHeight(4)
  rw.rows[i] = f
  return f
end
local function tick()
  local now = GetTime()
  local c, redraw = L.c(), false
  for i = #rolls, 1, -1 do
    local x = rolls[i]
    local ms = x.ex and (x.ends - now) * 1000 or not x.done and GetLootRollTimeLeft and tonumber(clean(GetLootRollTimeLeft(x.id))) or 0
    x.left = max(0, min(x.max, ms))
    if x.ex then
      if not x.done and (now >= x.ends or x.me and #x.who >= 2) then
        x.done, x.won = now, x.me and x.me[1] ~= 0 and "You won it" or "Tamsin won with Need 62"; redraw = true
      elseif #x.who < 2 and now > x.ends - x.max / 1000 + 2 * (#x.who + 1) then x.who[#x.who + 1] = #x.who == 0 and { "Tamsin", 1, 62 } or { "Orrik", 2, 88 }; redraw = true end
    end
    if x.done and now - x.done > 6 then table.remove(rolls, i); redraw = true end
  end
  if redraw then L.drawRolls() end
  for _, f in ipairs(rw.rows) do
    local x = f.x
    if f:IsShown() and x then
      f.bar:SetWidth(max(1, (f:GetWidth() - 4) * (x.left or 0) / max(1, x.max)))
      f.secs:SetText(not x.done and c.rwBar and math.ceil((x.left or 0) / 1000) .. "s" or "")
    end
  end
end
function L.drawRolls()
  if not rw then return end
  local c = L.c()
  local look, n = c.rwLook, #rolls
  rw:SetShown(n > 0)
  if n == 0 then return end
  local th = TH()
  local W = max(180, min(460, tonumber(c.rwWide) or 300))
  if look == "cards" then W = max(170, W * 0.62) elseif look == "small" then W = max(210, W * 0.8) end
  local at = 0
  for i, x in ipairs(rolls) do
    local f = rw.rows[i] or newRoll(i)
    f.x = x
    local qr, qg, qb = K.qColor(x.quality)
    f.bg:SetColorTexture(th.bg[1], th.bg[2], th.bg[3], 0.96)
    if c.rwEdge and qr then K.setEdge(f, qr, qg, qb, 1) else K.setEdge(f, th.edge[1], th.edge[2], th.edge[3], 1) end
    f.barBg:SetColorTexture(th.field[1], th.field[2], th.field[3], 1); f.bar:SetColorTexture(th.gold[1], th.gold[2], th.gold[3], 1)
    f.barBg:SetShown(c.rwBar and not x.done); f.bar:SetShown(c.rwBar and not x.done)
    for _, t in ipairs({ f.icon, f.name, f.hint, f.state, f.who, f.secs }) do t:ClearAllPoints() end
    f.icon:Set(x.icon, x.quality, x.count)
    f.name:SetText(hex(x.quality) .. (x.name or "") .. "|r"); f.name:SetWordWrap(false)
    local why, col = "", { 0.7, 0.7, 0.7 }
    if x.r and x.r.id then why, col = L.why(x.r) end
    f.hint:SetText(why); f.hint:SetTextColor(col[1], col[2], col[3]); f.hint:SetWordWrap(look == "cards")
    f.hint:SetShown(c.rwHint and look ~= "small"); f.name:SetShown(look ~= "small")
    local ask = not x.me and not x.done
    local st = x.won or x.done and "The roll is over" or x.me and (x.me[1] == 0 and "You passed" or "You: " .. (TYPE_NAME[x.me[1]] or "?") .. (x.me[2] and x.me[2] > 0 and " " .. x.me[2] or "")) or ""
    f.state:SetText(st); f.state:SetShown(not ask); f.state:SetTextColor(1, 0.82, 0.48)
    local l = {}
    for _, k in ipairs({ 1, 4, 2, 0 }) do
      local t = {}
      for _, w in ipairs(x.who) do if w[2] == k then t[#t + 1] = w[1] .. (w[3] and w[3] > 0 and " " .. w[3] or "") end end
      if t[1] then l[#l + 1] = TYPE_NAME[k] .. ": " .. table.concat(t, ", ") end
    end
    f.who:SetText(table.concat(l, "\n")); f.who:SetShown(c.rwWho and look ~= "small" and l[1] ~= nil); f.who:SetTextColor(0.79, 0.72, 0.67)
    local wh = f.who:IsShown() and #l * 13 + 4 or 0
    f.btns[1]:SetEnabled(x.need ~= false); f.btns[2]:SetEnabled(x.greed ~= false or x.trans); f.btns[2]:SetText(x.trans and "Transmog" or "Greed")
    local h
    for k, b in ipairs(f.btns) do b:SetShown(ask); b:ClearAllPoints(); if b:IsEnabled() then b.fs:SetTextColor(b.col[1], b.col[2], b.col[3]) end end
    if look == "bars" then
      f.icon:SetSize(38, 38); f.icon:SetPoint("TOPLEFT", 8, -8)
      f.secs:SetPoint("TOPRIGHT", -8, -10)
      f.name:SetJustifyH("LEFT"); f.name:SetPoint("TOPLEFT", 54, c.rwHint and -10 or -19); f.name:SetPoint("RIGHT", -38, 0)
      f.hint:SetJustifyH("LEFT"); f.hint:SetPoint("TOPLEFT", 54, -27); f.hint:SetPoint("RIGHT", -8, 0)
      local bw = (W - 28) / 3
      for k, b in ipairs(f.btns) do b:SetSize(bw, 22); b:SetPoint("TOPLEFT", 8 + (k - 1) * (bw + 6), -52) end
      f.state:SetJustifyH("LEFT"); f.state:SetPoint("TOPLEFT", 8, -57); f.state:SetPoint("RIGHT", -8, 0)
      f.who:SetJustifyH("LEFT"); f.who:SetPoint("TOPLEFT", 8, -79); f.who:SetPoint("RIGHT", -8, 0)
      h = 84 + wh
    elseif look == "cards" then
      f.icon:SetSize(52, 52); f.icon:SetPoint("TOP", 0, -10); f.secs:SetPoint("TOPRIGHT", -8, -10)
      f.name:SetJustifyH("CENTER"); f.name:SetPoint("TOPLEFT", 6, -68); f.name:SetPoint("RIGHT", -6, 0)
      f.hint:SetJustifyH("CENTER"); f.hint:SetPoint("TOPLEFT", 6, -86); f.hint:SetPoint("RIGHT", -6, 0)
      local top = c.rwHint and 116 or 90
      local bw = (W - 20) / 3
      for k, b in ipairs(f.btns) do b:SetSize(bw, 22); b:SetPoint("TOPLEFT", 6 + (k - 1) * (bw + 4), -top) end
      f.state:SetJustifyH("CENTER"); f.state:SetPoint("TOPLEFT", 6, -(top + 5)); f.state:SetPoint("RIGHT", -6, 0)
      f.who:SetJustifyH("LEFT"); f.who:SetPoint("TOPLEFT", 8, -(top + 27)); f.who:SetPoint("RIGHT", -8, 0)
      h = top + 32 + wh
    else
      f.icon:SetSize(26, 26); f.icon:SetPoint("TOPLEFT", 4, -4); f.secs:SetPoint("TOPRIGHT", -6, -11)
      local bw = (W - 72) / 3
      for k, b in ipairs(f.btns) do b:SetSize(bw - 3, 22); b:SetPoint("TOPLEFT", 35 + (k - 1) * bw, -6) end
      f.state:SetJustifyH("LEFT"); f.state:SetPoint("LEFT", 36, 1); f.state:SetPoint("RIGHT", -8, 0)
      h = 38
    end
    f:SetSize(W, h); f:ClearAllPoints()
    if c.rwGrow == "up" then f:SetPoint("BOTTOMLEFT", rw, "BOTTOMLEFT", 0, at); at = at + h + 6
    elseif c.rwGrow == "side" then f:SetPoint("TOPLEFT", rw, "TOPLEFT", at, 0); at = at + W + 6
    else f:SetPoint("TOPLEFT", rw, "TOPLEFT", 0, -at); at = at + h + 6 end
    f:Show()
  end
  for i = n + 1, #rw.rows do rw.rows[i]:Hide(); rw.rows[i].x = nil end
end
local function rollFrame()
  if rw then return end
  rw = CreateFrame("Frame", "CC_BOABRolls", UIParent)
  rw:SetSize(200, 40); rw:SetFrameStrata("DIALOG"); rw:SetMovable(true); rw:SetClampedToScreen(true); rw.rows = {}
  if rw.SetDontSavePosition then rw:SetDontSavePosition(true) end
  place(rw, "rwPoint", 0, 200)
  local acc = 0
  rw:SetScript("OnUpdate", function(_, el) acc = acc + el; if acc > 0.05 then acc = 0; tick() end end)
end
local function addRoll(id, time)
  if not S.db or not L.c().rw then return end
  for _, x in ipairs(rolls) do if x.id == id and not x.ex then return end end
  local ok, tex, name, count, q, _, need, greed, _, _, _, _, _, trans = pcall(GetLootRollItemInfo, id)
  if not ok or not clean(name) then return end
  local link = GetLootRollItemLink and clean(GetLootRollItemLink(id))
  local r = link and L.item(link, clean(count)) or nil
  time = tonumber(clean(time)) or C_Loot and C_Loot.GetLootRollDuration and tonumber(clean(C_Loot.GetLootRollDuration(id))) or 60000
  rollFrame()
  local x = { id = id, link = link, r = r, name = clean(name), icon = clean(tex), count = clean(count), quality = clean(q), need = clean(need) and true or false, greed = clean(greed) and true or false,
    trans = clean(trans) and true or false, max = time, left = time, who = {} }
  rolls[#rolls + 1] = x
  if L.c().rwPass and not x.need and r and K.cant(r) then answer(x, 0) end
  L.drawRolls()
end
S:On("START_LOOT_ROLL", function(_, id, time) addRoll(id, time) end)
S:On("CANCEL_LOOT_ROLL", function(_, id) for _, x in ipairs(rolls) do if x.id == id and not x.ex and not x.done then x.done = GetTime() end end; L.drawRolls() end)
-- "it will bind to you": nothing is rolled until you say yes, so the buttons are back in case you don't
S:On("CONFIRM_LOOT_ROLL", function(_, id) for _, x in ipairs(rolls) do if x.id == id and not x.ex then x.me = nil end end; L.drawRolls() end)
S:On("CONFIRM_DISENCHANT_ROLL", function(_, id) for _, x in ipairs(rolls) do if x.id == id and not x.ex then x.me = nil end end; L.drawRolls() end)
if hooksecurefunc and type(rawget(_G, "ConfirmLootRoll")) == "function" then
  hooksecurefunc("ConfirmLootRoll", function(id, how) for _, x in ipairs(rolls) do if x.id == id and not x.ex then x.me = { tonumber(how) or 1 } end end; L.drawRolls() end)
end
S:On("CANCEL_ALL_LOOT_ROLLS", function() for i = #rolls, 1, -1 do if not rolls[i].ex then table.remove(rolls, i) end end; L.drawRolls() end)
function adopt()
  if not S.db or not L.c().rw or not GetActiveLootRollIDs then return end
  local ok, l = pcall(GetActiveLootRollIDs)
  for _, id in ipairs(ok and type(l) == "table" and l or {}) do addRoll(id) end
end
S:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(2, function() adopt() end) end)
-- who rolled what (the game only keeps that for bosses)
local STATE = { [0] = 1, [1] = 1, [2] = 4, [3] = 2, [5] = 0 }
S:On("LOOT_HISTORY_UPDATE_DROP", function(_, enc, key)
  if #rolls == 0 or not (C_LootHistory and C_LootHistory.GetSortedInfoForDrop) then return end
  local ok, d = pcall(C_LootHistory.GetSortedInfoForDrop, enc, key)
  if not ok or type(d) ~= "table" then return end
  local link, tag, x = clean(d.itemHyperlink), tostring(enc) .. ":" .. tostring(key), nil
  for _, o in ipairs(rolls) do if o.drop == tag then x = o end end
  if not x then for _, o in ipairs(rolls) do if not o.drop and not o.ex and o.link == link then x = o; o.drop = tag break end end end
  if not x then return end
  x.who = {}
  for _, p in ipairs(type(d.rollInfos) == "table" and d.rollInfos or {}) do
    local how, name = STATE[clean(p.state)], clean(p.playerName)
    if how and name then
      if clean(p.isSelf) then x.me = { how, tonumber(clean(p.roll)) } else x.who[#x.who + 1] = { S.Short(name), how, tonumber(clean(p.roll)) } end
    end
  end
  local w = type(d.winner) == "table" and d.winner
  if w and clean(w.playerName) then
    x.won = clean(w.isSelf) and "You won it" or S.Short(clean(w.playerName)) .. " won" .. (tonumber(clean(w.roll)) and " with " .. (TYPE_NAME[STATE[clean(w.state)] or -1] or "") .. " " .. clean(w.roll) or "")
    x.done = GetTime()
  elseif clean(d.allPassed) then x.won, x.done = "Everybody passed", GetTime() end
  L.drawRolls()
end)
function L.exampleRolls()
  rollFrame(); place(rw, "rwPoint", 0, 200)
  for i = #rolls, 1, -1 do if rolls[i].ex then table.remove(rolls, i) end end
  local l = example()
  for i = 1, 2 do local e = l[i]; rolls[#rolls + 1] = { ex = true, id = -i, r = e.r, link = e.link, name = e.name, icon = e.icon, count = e.count, quality = i == 1 and 2 or 3, max = 20000, left = 20000, ends = GetTime() + 20, who = {} } end
  L.drawRolls()
end

---------------------------------------------------------------------------
-- Bags almost full: a badge, a banner and a glow round the screen, in any mix
---------------------------------------------------------------------------
local wf, lastFree = nil, nil
local function buildWarn()
  wf = {}
  local b = CreateFrame("Button", "CC_BOABWarn", UIParent); wf.badge = b
  b:SetSize(44, 44); b:SetFrameStrata("HIGH"); b:Hide()
  b.icon = UI:Icon(b, "bag", 34); b.icon:SetPoint("CENTER")
  b.dot = b:CreateTexture(nil, "OVERLAY"); b.dot:SetTexture(DISC); b.dot:SetSize(22, 22); b.dot:SetPoint("TOPRIGHT", 4, 4)
  b.n = b:CreateFontString(nil, "OVERLAY", nil, 2); b.n:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE"); b.n:SetPoint("CENTER", b.dot, "CENTER", 0, 0)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(_, btn) if btn == "RightButton" or L.on("ds") then L.showClean() else S:ShowBiB() end end)
  UI:Tip(b, "Your bags are almost full", function() return { L.on("ds") and "Click: what could go." or "Click: open your bags.", "Drag it to put it somewhere else." } end)
  movable(b, b, "wfPoint")
  local n = CreateFrame("Frame", nil, UIParent); wf.banner = n
  n:SetSize(420, 44); n:SetPoint("TOP", 0, -150); n:SetFrameStrata("HIGH"); n:Hide()
  n.bg = n:CreateTexture(nil, "BACKGROUND"); n.bg:SetAllPoints()
  n.l1, n.l2 = n:CreateTexture(nil, "ARTWORK"), n:CreateTexture(nil, "ARTWORK")
  n.l1:SetPoint("TOPLEFT"); n.l1:SetPoint("TOPRIGHT"); n.l1:SetHeight(2); n.l2:SetPoint("BOTTOMLEFT"); n.l2:SetPoint("BOTTOMRIGHT"); n.l2:SetHeight(2)
  n.t = UI:Text(n, "", "large", "CENTER"); n.t:SetPoint("CENTER")
  n:SetScript("OnUpdate", function(self, el) self.left = self.left - el; if self.left <= 0 then self:Hide() else self:SetAlpha(min(1, self.left)) end end)
  local g = CreateFrame("Frame", nil, UIParent); wf.glow = g
  g:SetAllPoints(UIParent); g:SetFrameStrata("BACKGROUND"); g:Hide()
  g.e = {}
  for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT", 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 1 }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = g:CreateTexture(nil, "BACKGROUND"); t:SetPoint(p[1]); t:SetPoint(p[2]); if p[3] then t:SetHeight(90) else t:SetWidth(90) end
    g.e[i] = t
  end
  g:SetScript("OnUpdate", function(self, el)
    self.t = self.t + el
    if self.left then self.left = self.left - el; if self.left <= 0 then self:Hide() return end end
    self:SetAlpha((0.55 + 0.35 * math.sin(self.t * 3)) * (self.left and min(1, self.left) or 1))
  end)
end
local function glowLook(hard)
  local r, g, b = 0.94, 0.7, 0.27
  if hard then r, g, b = 1, 0.35, 0.22 end
  local e = wf.glow.e
  UI:Gradient(e[1], "VERTICAL", r, g, b, 0, r, g, b, 0.8); UI:Gradient(e[2], "VERTICAL", r, g, b, 0.8, r, g, b, 0)
  UI:Gradient(e[3], "HORIZONTAL", r, g, b, 0.8, r, g, b, 0); UI:Gradient(e[4], "HORIZONTAL", r, g, b, 0, r, g, b, 0.8)
end
-- free: how many (an example passes its own); loud: say it now
local function warn(free, loud, ex)
  local c = L.c()
  local on = (c.wf or ex) and free <= c.wfAt and (ex or not (c.wfCity and IsResting and clean(IsResting())))
  if not on and not wf then return end
  if not wf then buildWarn() end
  local hard = free <= 1
  local r, g, b = 0.94, 0.7, 0.27
  if hard then r, g, b = 0.85, 0.28, 0.17 end
  wf.badge:SetShown(on and c.wfBadge or false)
  if on then
    wf.badge.icon:SetVertexColor(r, g, b, 1); wf.badge.dot:SetVertexColor(r, g, b, 1); wf.badge.n:SetText(free)
    if not wf.badge.put then wf.badge.put = true; if L.c().wfPoint then place(wf.badge, "wfPoint") else wf.badge:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -120, 160) end end
  end
  if not on then wf.glow:Hide(); if not ex then wf.banner:Hide() end return end
  if loud then
    if c.wfBanner then
      local th, n = TH(), wf.banner
      n.bg:SetColorTexture(th.bg[1], th.bg[2], th.bg[3], 0.92); n.l1:SetColorTexture(r, g, b, 1); n.l2:SetColorTexture(r, g, b, 1)
      n.t:SetText(free == 0 and "Your bags are full" or free == 1 and "Only 1 free slot left" or "Only " .. free .. " free slots left")
      n.left = 4; n:SetAlpha(1); n:Show()
    end
    if c.wfSound then sound(hard and (KIT.ALARM_CLOCK_WARNING_2 or 12867) or KIT.IG_QUEST_LOG_OPEN or 844) end
    if c.wfGlow then glowLook(hard); wf.glow.t = 0; wf.glow.left = 5; wf.glow:Show() end
  end
end
function L.warnNow()
  local free, c = L.free(), L.c()
  local was = lastFree
  lastFree = free
  -- (when it drops to your limit, and once more at the last slot and when it's full)
  local loud = was ~= nil and free < was and (was > c.wfAt and free <= c.wfAt or c.wfLast and free <= 1)
  warn(free, loud)
end
function L.exampleWarn() warn(min(L.c().wfAt, 1), true, true); C_Timer.After(6, function() L.warnNow() end) end

---------------------------------------------------------------------------
-- "Delete unwanted": a button by your bags, or on the screen while they're closed. One click, one stack
---------------------------------------------------------------------------
local bin
local function buildBin()
  bin = UI:PrimaryButton(UIParent, "", 230, 26, function(self, btn)
    if btn == "RightButton" then wipe(L.pend); L.findBad(); L.drawBin() return end
    local r = L.bad[1]
    if not r then return end
    if (r.quality or 1) >= 2 and L.c().lfAsk and self.sure ~= r.bag .. ":" .. r.slot .. ":" .. r.id then self.sure = r.bag .. ":" .. r.slot .. ":" .. r.id; L.ask(); L.drawBin() return end
    if self.sure and L.tooFast() then return end
    self.sure = nil
    local ok, why = L.delete(r, "button")
    if not ok and why then L.say(why .. ".") end
  end)
  bin:SetFrameStrata("HIGH")
  UI:Tip(bin, "Delete what you don't want", function()
    local t = { "One click, one stack: that's the game's own rule." }
    for i = 1, min(8, #L.bad) do t[#t + 1] = (L.bad[i].link or L.bad[i].name or "?") .. (L.bad[i].count > 1 and " x" .. L.bad[i].count or "") end
    if #L.bad > 8 then t[#t + 1] = "and " .. (#L.bad - 8) .. " more" end
    t[#t + 1] = "Right-click: keep them this time. Drag: move this button."
    return t
  end)
  movable(bin, bin, "lfPoint")
  bin:SetScript("OnDragStop", function() bin:StopMovingOrSizing(); keep(bin, "lfPoint"); bin.at = nil; L.drawBin() end)
end
function L.drawBin()
  local on = L.c().lf and L.due() and not combat()
  if not on then if bin then bin:Hide(); bin.sure = nil end return end
  if not bin then buildBin() end
  local r = L.bad[1]
  local sure = bin.sure == r.bag .. ":" .. r.slot .. ":" .. r.id
  bin:SetText((sure and "Really delete " or "Delete ") .. (r.name or "it") .. (r.count > 1 and " x" .. r.count or "") .. (#L.bad > 1 and "  (+" .. (#L.bad - 1) .. ")" or ""))
  bin:SetWidth(max(150, min(320, (bin.fs:GetStringWidth() or 0) + 30)))
  local win = K.win()
  local at = L.c().lfPoint and "own" or win and win:IsShown() and "bags" or "screen"
  if bin.at ~= at then
    bin.at = at; bin:ClearAllPoints()
    if at == "own" then place(bin, "lfPoint") elseif at == "bags" then bin:SetPoint("BOTTOMRIGHT", win, "TOPRIGHT", 0, 6) else bin:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 230) end
  end
  bin:Show()
end

---------------------------------------------------------------------------
-- The full bag helper: "Which one do you want?" - what could go for it - one button for both
---------------------------------------------------------------------------
local fb
local want, pickAt, sureAt, waiting, exLoot, exBag
local function offers()                                -- what the body still has
  local l = {}
  if exLoot then for _, e in ipairs(exLoot) do if not e.gone then l[#l + 1] = e end end return l end
  for i = 1, tonumber(clean(GetNumLootItems())) or 0 do local e = L.loot[i]; if e and not e.gone and not e.locked and e.kind == "item" and not e.skip and (e.want or not L.c().lf) then l[#l + 1] = e end end
  return l
end
local function buildHelper()
  fb = window("CC_BOABFull", "Your bags are full. Which one do you want?", 340, "fbPoint")
  fb.close:SetScript("OnClick", function() L.hideHelper() end)
  fb.wants, fb.rows = {}, {}
  fb.wname, fb.wwhy = UI:Text(fb, ""), UI:Text(fb, "", "small")
  fb.line = UI:Text(fb, "Delete for it", "small"); fb.line:SetTextColor(0.79, 0.72, 0.67)
  fb.none = UI:Text(fb, "", "small"); fb.none:SetWordWrap(true)
  fb.hint = UI:Text(fb, "", "small"); fb.hint:SetWordWrap(true); fb.hint:SetTextColor(0.62, 0.85, 0.91)
  fb.go = UI:PrimaryButton(fb, "", 200, 30, function() L.helperGo() end)
  fb.leave = UI:Button(fb, "Leave it", 80, 24, function() L.helperLeave() end, "It stays on the body, and the next one is up.")
  fb.list = UI:Button(fb, "Whole list...", 90, 24, function() L.showClean() end, "Everything that could go, and what is safe.")
  fb.back = UI:Button(fb, "<", 24, 24, function() L.helperStep(-1) end); fb.next = UI:Button(fb, ">", 24, 24, function() L.helperStep(1) end)
end
local function wantBtn(i)
  local b = CreateFrame("Button", nil, fb); b:SetSize(40, 40)
  b.icon = icon(b, 36); b.icon:SetPoint("CENTER")
  b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetAllPoints()
  b:SetScript("OnClick", function(self) want, pickAt, sureAt = self.e, 1, nil; L.drawHelper() end)
  b:SetScript("OnEnter", function(self) tipFor(self, self.e.link, not exLoot and self.e.slot or nil) end); b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  fb.wants[i] = b
  return b
end
local function goRow(i)
  local b = CreateFrame("Button", nil, fb); b:SetHeight(32)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
  b.icon = icon(b, 26); b.icon:SetPoint("LEFT", 24, 0)
  b.num = UI:Text(b, i); b.num:SetPoint("LEFT", 8, 0); b.num:SetTextColor(1, 0.55, 0.42)
  b.price = UI:Text(b, "", "small", "RIGHT"); b.price:SetPoint("RIGHT", -8, 0)
  b.name = UI:Text(b, ""); b.name:SetPoint("LEFT", 58, 0); b.name:SetPoint("RIGHT", b.price, "LEFT", -6, 0); b.name:SetWordWrap(false)
  b:SetScript("OnClick", function(self, btn) if btn == "RightButton" then listMenu(self.r) else pickAt, sureAt = i, nil; L.drawHelper() end end)
  b:SetScript("OnEnter", function(self) tipFor(self, self.r.link or "item:" .. self.r.id) end); b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  fb.rows[i] = b
  return b
end
-- the numbers on the suggested items in your bags
L.numbered = {}
local function number(l)
  wipe(L.numbered)
  for i, r in ipairs(l or {}) do L.numbered[r.bag .. ":" .. r.slot] = i end
  if L.markAll then L.markAll() end
end
function L.drawHelper()
  if not fb or not fb:IsShown() then return end
  local c = L.c()
  local l = offers()
  if not l[1] then L.hideHelper() return end
  local has
  for _, e in ipairs(l) do if e == want then has = true end end
  if not has then want, pickAt, sureAt = l[1], 1, nil end
  local go = {}
  if L.on("ds") or exLoot then go = exBag or L.candidates() end
  for i = #go, max(1, floor(c.fbN)) + 1, -1 do go[i] = nil end
  pickAt = max(1, min(#go, pickAt or 1))
  local pick = go[pickAt]
  fb.pick, fb.go2 = pick, go
  local strip = c.fbLook ~= "window"
  local W = strip and 420 or 340
  fb.title:SetText(#l > 1 and "Your bags are full. Which one do you want?" or "Your bags are full")
  local y = 34
  local per = floor((W - 16) / 44)
  for i, e in ipairs(l) do
    local b = fb.wants[i] or wantBtn(i)
    b.e = e; b.icon:Set(e.icon, e.quality, e.count)
    local g = TH().gold; b.sel:SetColorTexture(g[1], g[2], g[3], e == want and 1 or 0)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 8 + (i - 1) % per * 44, -(y + floor((i - 1) / per) * 44)); b:Show()
  end
  for i = #l + 1, #fb.wants do fb.wants[i]:Hide() end
  y = y + math.ceil(#l / per) * 44 + 2
  fb.wname:SetText(hex(want.quality) .. want.name .. (want.count > 1 and " x" .. want.count or "") .. "|r")
  local why, col = L.why(want.r); fb.wwhy:SetText(why); fb.wwhy:SetTextColor(col[1], col[2], col[3])
  fb.wname:ClearAllPoints(); fb.wname:SetPoint("TOPLEFT", 10, -y); fb.wwhy:ClearAllPoints(); fb.wwhy:SetPoint("TOPLEFT", 10, -(y + 16)); fb.wwhy:SetPoint("RIGHT", -10, 0)
  y = y + 36
  local th = TH()
  fb.line:SetShown(not strip and pick ~= nil); fb.line:ClearAllPoints(); fb.line:SetPoint("TOPLEFT", 10, -y)
  if not strip and pick then y = y + 17 end
  for i, r in ipairs(go) do
    local b = fb.rows[i] or goRow(i)
    b.r = r; b.icon:Set(r.icon, r.quality, r.count); b.name:SetText(hex(r.quality) .. (r.name or "?") .. "|r"); b.price:SetText(L.money(r.worth))
    local on = i == pickAt
    b.bg:SetColorTexture(on and 0.42 or th.panel[1], on and 0.17 or th.panel[2], on and 0.12 or th.panel[3], 1)
    b:SetShown(not strip or on)
    b:ClearAllPoints()
    if strip then b:SetPoint("TOPLEFT", 36, -y); b:SetPoint("RIGHT", -36, 0) else b:SetPoint("TOPLEFT", 8, -(y + (i - 1) * 34)); b:SetPoint("RIGHT", -8, 0) end
  end
  for i = #go + 1, #fb.rows do fb.rows[i]:Hide() end
  fb.back:SetShown(strip and #go > 1); fb.next:SetShown(strip and #go > 1)
  fb.back:ClearAllPoints(); fb.back:SetPoint("TOPLEFT", 8, -(y + 4)); fb.next:ClearAllPoints(); fb.next:SetPoint("TOPRIGHT", -8, -(y + 4))
  if pick then y = y + (strip and 36 or #go * 34) + 2 end
  local none = not pick and (not L.on("ds") and "Switch \"Delete suggestions\" on (Settings > Looting) and B.O.A.B. says what could go." or "Nothing in your bags is safe to delete. Sell, mail or use something, or leave this one.") or ""
  fb.none:SetText(none); fb.none:SetShown(none ~= ""); fb.none:ClearAllPoints(); fb.none:SetPoint("TOPLEFT", 10, -y); fb.none:SetWidth(W - 20)
  if none ~= "" then y = y + 34 end
  local half = c.fbStack and not exLoot and L.halves()[1]
  fb.hint:SetText(half and "You have " .. half.n .. " part stacks of " .. half.name .. ": put them together yourself and you get a slot back." or ""); fb.hint:SetShown(half and true or false)
  fb.hint:ClearAllPoints(); fb.hint:SetPoint("TOPLEFT", 10, -y); fb.hint:SetWidth(W - 20)
  if half then y = y + 32 end
  local fight = combat() and not exLoot
  local sure = pick and sureAt == pick.bag .. ":" .. pick.slot .. ":" .. pick.id
  fb.go:SetShown(pick ~= nil); fb.go:SetEnabled(not fight)
  fb.go:SetText(fight and "After the fight" or pick and (sure and "Yes, delete " .. (pick.name or "it") or "Delete " .. (pick.name or "it") .. (c.fbTake and ", take " .. want.name or "")) or "")
  fb.go:ClearAllPoints(); fb.go:SetPoint("TOPLEFT", 8, -(y + 4)); fb.go:SetPoint("RIGHT", -8, 0)
  if pick then y = y + 38 end
  fb.leave:ClearAllPoints(); fb.leave:SetPoint("TOPLEFT", 8, -(y + 2)); fb.list:ClearAllPoints(); fb.list:SetPoint("TOPRIGHT", -8, -(y + 2)); fb.list:SetShown(L.on("ds"))
  y = y + 32
  fb:SetSize(W, y + 4)
  number(not exLoot and (c.fbMarks or c.fbLook == "bag") and go or nil)
end
function L.showHelper(ex)
  local c = L.c()
  if not fb then buildHelper() end
  exLoot, exBag = nil, nil
  if ex then
    exLoot, exBag = {}, {}
    for i, e in ipairs(example()) do if i <= 4 then exLoot[i] = e elseif e.r then local r = K.copy(e.r); r.bag, r.slot, r.name, r.icon, r.worth, r.count, r.quality = -9, i, e.name, e.icon, i * 7, e.count, 0; exBag[#exBag + 1] = r end end
  end
  if not fb:IsShown() then
    want, pickAt, sureAt, waiting = nil, 1, nil, nil
    fb:Show(); fb:Raise()
    fb:ClearAllPoints()
    local win = K.win()
    if c.fbLook == "bag" and not ex and not (win and win:IsShown()) and S:BiBIsOn() and not combat() then S:ShowBiB(); win = K.win() end
    L.drawHelper()
    if c.fbLook == "bag" and win and win:IsShown() then fb:SetPoint("BOTTOMRIGHT", win, "TOPRIGHT", 0, 6)
    elseif c.fbLook == "strip" and GetCursorPosition then local s = fb:GetEffectiveScale() or 1; local x, y = GetCursorPosition(); fb:SetPoint("TOP", UIParent, "BOTTOMLEFT", x / s, y / s - 16)
    else place(fb, "fbPoint", -260, 60) end
  end
  L.drawHelper()
end
function L.hideHelper() if fb then fb:Hide() end; exLoot, exBag, waiting = nil, nil, nil; number() end
function L.helperGo()
  local r = fb.pick
  if not r or not want then return end
  local k = r.bag .. ":" .. r.slot .. ":" .. r.id
  if (r.quality or 1) >= 2 and L.c().dsAsk and sureAt ~= k then sureAt = k; L.ask(); L.drawHelper() return end
  if sureAt and L.tooFast() then return end
  sureAt = nil
  if exLoot then want.gone = true; table.remove(exBag, pickAt); L.drawHelper() return end
  local before = waiting
  if L.c().fbTake then waiting = { slot = want.slot, link = want.link, till = GetTime() + 4 } end
  local ok, why = L.delete(r, "button")
  if not ok then if why then waiting = nil; L.say(why .. ".") else waiting = before end end      -- (no why: the second half of a double click)
end
function L.helperLeave() if want then if exLoot then want.gone = true else want.skip = true end end; want = nil; L.drawHelper() end
-- d: another suggestion (the strip's arrows); none: something changed on the body or in your bags
function L.helperStep(d)
  if d then local n = #(fb.go2 or {}); if n > 0 then pickAt = (pickAt - 1 + d) % n + 1 end; sureAt = nil; L.drawHelper() return end
  if not fb or not fb:IsShown() or exLoot then return end
  if not L.open then L.hideHelper() return end
  if waiting then
    if GetTime() > waiting.till then waiting = nil
    elseif L.free() > 0 then
      local e = L.loot[waiting.slot]
      if e and not e.gone and e.link == waiting.link then e.asked = true; LootSlot(waiting.slot) end
      waiting = nil
    end
  end
  L.drawHelper()
end

---------------------------------------------------------------------------
-- The clean-up list: what could go, and what is safe
---------------------------------------------------------------------------
local cl
local ROW, SHOW = 30, 11
local function buildClean()
  cl = window("CC_BOABClean", "What could go", 440, "clPoint")
  tinsert(UISpecialFrames, "CC_BOABClean")
  cl.tabs = {}
  for i, t in ipairs({ "Could go", "Safe" }) do
    local b = UI:Button(cl, t, 110, 22, function() cl.at, cl.off = i, 0; L.drawClean() end); b:SetPoint("TOPLEFT", 10 + (i - 1) * 116, -34); cl.tabs[i] = b
  end
  cl.sum = UI:Text(cl, "", "small", "RIGHT"); cl.sum:SetPoint("TOPRIGHT", -12, -39)
  cl.box = CreateFrame("Frame", nil, cl); cl.box:SetPoint("TOPLEFT", 10, -62); cl.box:SetSize(420, SHOW * ROW)
  cl.box:EnableMouseWheel(true); cl.box:SetScript("OnMouseWheel", function(_, d) cl.off = cl.off - d * 3; L.drawClean() end)
  cl.empty = UI:Text(cl.box, "", "normal", "CENTER"); cl.empty:SetPoint("CENTER"); cl.empty:SetWidth(380)
  cl.rows = {}
  for i = 1, SHOW do
    local b = CreateFrame("Button", nil, cl.box); b:SetSize(420, ROW - 2); b:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
    b.icon = icon(b, 24); b.icon:SetPoint("LEFT", 4, 0)
    b.keep = UI:Button(b, "Keep", 50, 20, function() local r = b.r; if r then L.c().keep[r.id] = r.name or "Item " .. r.id; L.c().never[r.id] = nil; L.stale(); L.drawClean(); S.BiBOptionsRefresh() end end, "Never suggest this again. It goes on your Always list (Settings > Looting > Loot filters).")
    b.keep:SetPoint("RIGHT", -4, 0)
    b.why = UI:Text(b, "", "small", "RIGHT"); b.why:SetPoint("RIGHT", -60, 0); b.why:SetWidth(170); b.why:SetWordWrap(false)
    b.name = UI:Text(b, ""); b.name:SetPoint("LEFT", 34, 0); b.name:SetPoint("RIGHT", b.why, "LEFT", -6, 0); b.name:SetWordWrap(false)
    b:SetScript("OnClick", function(self, btn) if btn == "RightButton" then listMenu(self.r) elseif cl.at == 1 then cl.pick = self.r.bag .. ":" .. self.r.slot; cl.sure = nil; L.drawClean() end end)
    b:SetScript("OnEnter", function(self) if self.r then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetBagItem, GameTooltip, self.r.bag, self.r.slot); GameTooltip:Show() end end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cl.rows[i] = b
  end
  cl.go = UI:PrimaryButton(cl, "", 300, 30, function()
    local r = cl.r
    if not r then return end
    local k = r.bag .. ":" .. r.slot .. ":" .. r.id
    if (r.quality or 1) >= 2 and L.c().dsAsk and cl.sure ~= k then cl.sure = k; L.ask(); L.drawClean() return end
    if cl.sure and L.tooFast() then return end
    cl.sure, cl.pick = nil, nil
    local ok, why = L.delete(r, "button")
    if not ok and why then L.say(why .. ".") end
  end)
  cl.go:SetPoint("BOTTOMLEFT", 10, 10); cl.go:SetPoint("BOTTOMRIGHT", -10, 10)
  cl:SetSize(440, 62 + SHOW * ROW + 48)
end
function L.drawClean()
  if not cl or not cl:IsShown() then return end
  local go, stay = {}, {}
  if L.on("ds") then go, stay = L.candidates() end
  local l = cl.at == 2 and stay or go
  cl.off = max(0, min(cl.off or 0, #l - SHOW))
  local th, sum = TH(), 0
  for _, r in ipairs(go) do sum = sum + r.worth end
  cl.tabs[1]:SetText("Could go (" .. #go .. ")"); cl.tabs[2]:SetText("Safe (" .. #stay .. ")")
  for i, b in ipairs(cl.tabs) do b.primary = i == (cl.at or 1); b:Paint() end
  cl.sum:SetText(sum > 0 and "Together " .. S.BiBMoney(sum) or "")
  cl.r = go[1]
  for _, r in ipairs(go) do if r.bag .. ":" .. r.slot == cl.pick then cl.r = r end end
  for i, b in ipairs(cl.rows) do
    local r = l[i + cl.off]
    b.r = r; b:SetShown(r ~= nil)
    if r then
      local on = cl.at ~= 2 and r == cl.r
      b.bg:SetColorTexture(on and 0.42 or th.panel[1], on and 0.17 or th.panel[2], on and 0.12 or th.panel[3], 1)
      b.icon:Set(r.icon, r.quality, r.count); b.name:SetText(hex(r.quality) .. (r.name or "?") .. "|r")
      b.keep:SetShown(cl.at ~= 2)
      b.why:ClearAllPoints(); b.why:SetPoint("RIGHT", cl.at == 2 and -8 or -60, 0); b.why:SetWidth(cl.at == 2 and 220 or 110)
      if cl.at == 2 then b.why:SetText(r.safe); b.why:SetTextColor(0.66, 0.86, 0.6) else b.why:SetText(L.money(r.worth)); b.why:SetTextColor(1, 1, 1) end
    end
  end
  cl.empty:SetText(l[1] and "" or not L.on("ds") and "Switch \"Delete suggestions\" on in Settings > Looting." or cl.at == 2 and "Nothing here." or "Nothing in your bags is worth so little that it should go.")
  local r, fight = cl.r, combat()
  cl.go:SetEnabled(r ~= nil and not fight)
  local sure = r and cl.sure == r.bag .. ":" .. r.slot .. ":" .. r.id
  cl.go:SetText(fight and "After the fight" or r and (sure and "Yes, delete " or "Delete ") .. (r.name or "it") .. (r.count and r.count > 1 and " x" .. r.count or "") or "Nothing to delete")
end
function L.showClean() if not cl then buildClean() end; cl.at, cl.off = 1, 0; place(cl, "clPoint", 0, 40); cl:Show(); cl:Raise(); L.drawClean() end

---------------------------------------------------------------------------
-- What an item is for: badges on your items, a row to pick one by, and a card with everything
---------------------------------------------------------------------------
-- on the slot buttons: called at the end of every paint (BOAB.lua). Pictures only: nothing on the button's clicks changes
function L.mark(b, r)
  local c = L.c()
  local n = 0
  if c.ip and c.ipMark and not r.empty and r.id and not b.bibBar then
    b.bibUses = b.bibUses or {}
    for _, u in ipairs(L.uses(r)) do
      if n >= 3 then break end
      n = n + 1
      local m = b.bibUses[n]
      if not m then
        m = { t = b:CreateTexture(nil, "OVERLAY", nil, 5), n = b:CreateFontString(nil, "OVERLAY") }
        m.t:SetTexture(DISC); m.t:SetSize(12, 12); m.t:SetPoint("BOTTOMLEFT", 1 + (n - 1) * 10, 1)
        m.n:SetFont("Fonts\\FRIZQT__.TTF", 9, ""); m.n:SetPoint("CENTER", m.t, "CENTER", 0, 0); m.n:SetTextColor(0.05, 0.05, 0.05)
        b.bibUses[n] = m
      end
      local t = L.TYPE[u[1]]
      m.t:SetVertexColor(t.col[1], t.col[2], t.col[3], 1); m.n:SetText(t.mark); m.t:Show(); m.n:Show()
    end
  end
  for i = n + 1, b.bibUses and #b.bibUses or 0 do b.bibUses[i].t:Hide(); b.bibUses[i].n:Hide() end
  L.numberOn(b, r)
end
function L.numberOn(b, r)
  local i = not r.empty and L.numbered[r.bag .. ":" .. r.slot]
  if i and not b.bibNum then
    b.bibNum = { t = b:CreateTexture(nil, "OVERLAY", nil, 6), n = b:CreateFontString(nil, "OVERLAY") }
    b.bibNum.t:SetTexture(DISC); b.bibNum.t:SetSize(20, 20); b.bibNum.t:SetPoint("CENTER"); b.bibNum.t:SetVertexColor(0.85, 0.25, 0.15, 1)
    b.bibNum.n:SetFont("Fonts\\FRIZQT__.TTF", 13, "OUTLINE"); b.bibNum.n:SetPoint("CENTER", b.bibNum.t, "CENTER", 0, 0)
  end
  if b.bibNum then b.bibNum.t:SetShown(i and true or false); b.bibNum.n:SetText(i or "") end
end
function L.markAll() for _, b in pairs(K.btns) do if b.rec and b:IsShown() then L.numberOn(b, b.rec) end end end
-- the row under your bags: pick a purpose and the rest goes dark
local row
function L.dims(r)
  if not L.only then return false end
  if r.empty then return true end
  for _, u in ipairs(L.uses(r)) do if u[1] == L.only then return false end end
  return true
end
function L.drawRow()
  local win, c = K.win(), L.c()
  local on = win and c.ip and c.ipRow
  if not on then if row then row:Hide() end; if L.only then L.only = nil; K.dimAll() end return end
  if not row then
    row = CreateFrame("Frame", nil, win); row.btns = {}
    row:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 0, -3); row:SetPoint("TOPRIGHT", win, "BOTTOMRIGHT", 0, -3)
    win:HookScript("OnHide", function() L.only = nil end)
  end
  local n = {}
  for _, b in pairs(K.btns) do local r = b.rec; if r and not r.empty and r.id and b:IsShown() and not b.bibBar then for _, u in ipairs(L.uses(r)) do n[u[1]] = (n[u[1]] or 0) + 1 end end end
  if L.only and not n[L.only] then L.only = nil; K.dimAll() end
  local i, x, y, W = 0, 0, 0, win:GetWidth() or 300
  local th = TH()
  for _, t in ipairs(L.TYPES) do
    if n[t[1]] then
      i = i + 1
      local b = row.btns[i]
      if not b then
        b = CreateFrame("Button", nil, row); b:SetSize(44, 22)
        b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); K.edgeLines(b)
        b.m = mark(b, 15); b.m:SetPoint("LEFT", 4, 0)
        b.n = UI:Text(b, "", "small"); b.n:SetPoint("LEFT", 23, 0)
        b:SetScript("OnClick", function(self) L.only = L.only ~= self.id and self.id or nil; K.dimAll(); L.drawRow() end)
        UI:Tip(b, function() return L.TYPE[b.id].name end, function() return L.only == b.id and "Click: light up everything again." or "Click: light up only these." end)
        row.btns[i] = b
      end
      b.id = t[1]; b.m:Set(t[1]); b.n:SetText(n[t[1]])
      b.bg:SetColorTexture(th.bg[1], th.bg[2], th.bg[3], 0.94)
      local e = L.only == t[1] and t[4] or th.edge; K.setEdge(b, e[1], e[2], e[3], 1)
      if x + 44 > W + 1 then x, y = 0, y + 25 end
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -y); x = x + 47; b:Show()
    end
  end
  for k = i + 1, #row.btns do row.btns[k]:Hide() end
  row:SetHeight(y + 22); row:SetShown(i > 0)
end
local card
function L.showCard(r)
  if not card then
    card = window("CC_BOABCard", "What is it for?", 320, "cdPoint"); tinsert(UISpecialFrames, "CC_BOABCard")
    card.icon = icon(card, 46); card.icon:SetPoint("TOPLEFT", 12, -38)
    card.name = UI:Text(card, "", "large"); card.name:SetPoint("TOPLEFT", 68, -40); card.name:SetPoint("RIGHT", -10, 0); card.name:SetWordWrap(false)
    card.ver = UI:Text(card, "", "small"); card.ver:SetPoint("TOPLEFT", 68, -60); card.pr = UI:Text(card, "", "small"); card.pr:SetPoint("TOPLEFT", 68, -74)
    card.rows = {}
    card.keep = UI:Button(card, "Always keep", 100, 22, function() listMenu(card.r) end, "Put it on your Always or Never list.")
  end
  card.r = r
  card.icon:Set(r.icon, r.quality, r.count); card.name:SetText(hex(r.quality) .. (r.name or "?") .. "|r")
  local safe = L.safe(r)
  card.ver:SetText(safe and "Keep it" or "Nothing needs it"); card.ver:SetTextColor(safe and 0.66 or 1, safe and 0.86 or 0.82, safe and 0.6 or 0.48)
  local a = L.auction(r)
  card.pr:SetText("Vendor " .. L.money(r.price) .. (a and ", auction " .. S.BiBMoney(a) or ""))
  local l = L.uses(r)
  if not l[1] then l = { { nil, safe or "No use found: only worth selling" } } end
  local y = 98
  for i, u in ipairs(l) do
    local f = card.rows[i]
    if not f then f = { m = mark(card, 18), t = UI:Text(card, ""), k = UI:Text(card, "", "small") }; f.k:SetTextColor(0.62, 0.58, 0.55); card.rows[i] = f end
    f.m:ClearAllPoints(); f.m:SetPoint("TOPLEFT", 14, -(y + 4)); if u[1] then f.m:Set(u[1]) else f.m:Hide() end
    f.t:SetText(u[2]); f.t:ClearAllPoints(); f.t:SetPoint("TOPLEFT", 40, -y); f.t:SetPoint("RIGHT", -10, 0); f.t:SetWordWrap(false); f.t:Show()
    f.k:SetText(u[1] and L.TYPE[u[1]].name or ""); f.k:ClearAllPoints(); f.k:SetPoint("TOPLEFT", 40, -(y + 14)); f.k:Show()
    y = y + 32
  end
  for i = #l + 1, #card.rows do card.rows[i].m:Hide(); card.rows[i].t:Hide(); card.rows[i].k:Hide() end
  card.keep:SetText("Keep or not..."); card.keep:ClearAllPoints(); card.keep:SetPoint("TOPLEFT", 12, -(y + 4))
  card:SetSize(320, y + 36)
  if not card:IsShown() then place(card, "cdPoint", 260, 80) end
  card:Show(); card:Raise()
end
-- Alt + left-click on an item in your bags (PostClick, so the click itself is the game's as always)
function L.click(b, btn)
  if btn ~= "LeftButton" or not S.db or not (IsAltKeyDown and IsAltKeyDown()) or IsControlKeyDown() or IsShiftKeyDown() then return end
  local c, r = L.c(), b.rec
  if c.ip and c.ipCard and r and not r.empty and r.id then L.showCard(r) end
end
S.ItemMenuExtras = S.ItemMenuExtras or {}
table.insert(S.ItemMenuExtras, function(add, id, link)
  if not S.db or not (L.c().ip and L.c().ipCard) or not tonumber(id) then return end
  add({ text = "What is it for?", tip = "Everything B.O.A.B. knows this item is good for.", func = function() local r = L.item(link or tonumber(id)); if r then L.showCard(r) end end })
end)

---------------------------------------------------------------------------
-- Something changed
---------------------------------------------------------------------------
function L.redraw()
  if not S.db then return end
  L.drawLoot(); L.drawRolls(); L.drawBin(); L.drawHelper(); L.drawClean()
  local win = K.win()
  if win and win:IsShown() then
    if L.c().ip or L.marked then L.marked = L.c().ip; S.BiBRepaint() end
    L.drawRow()
  elseif row then L.drawRow() end
end
function L.bagsMoved()
  if L.c().wf or wf then L.warnNow() end
  L.drawBin(); L.drawClean(); L.helperStep()
end
S:On("PLAYER_REGEN_ENABLED", function() if S.db then L.findBad(); L.drawBin(); L.drawHelper(); L.drawClean() end end)
S:On("PLAYER_REGEN_DISABLED", function() if S.db then if bin then bin:Hide() end; L.drawHelper(); L.drawClean() end end)
S:On("PLAYER_UPDATE_RESTING", function() if S.db and (L.c().wf or wf) then L.warnNow() end end)
S:Listen("LOGIN", function() C_Timer.After(3, function() if S.db and L.c().wf then L.warnNow() end end) end)
