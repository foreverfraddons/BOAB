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
-- how big: "lwPoint" goes with "lwSize" and so on
local function size(key) return max(0.6, min(1.6, tonumber(L.c()[key:sub(1, 2) .. "Size"]) or 1)) end
local function place(f, key, dx, dy)
  local p = L.c()[key]
  f:SetScale(size(key)); f:ClearAllPoints()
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
-- a little round mark with a sign in it (what an item is for)
local function mark(parent, size)
  local m = CreateFrame("Frame", nil, parent); m:SetSize(size, size)
  m.t = m:CreateTexture(nil, "OVERLAY", nil, 1); m.t:SetAllPoints()
  function m:Set(t) t = L.TYPE[t]; self.t:SetTexture(t.pic); self.t:SetVertexColor(t.col[1], t.col[2], t.col[3], 1); self:Show() end
  return m
end
local function hex(q) local r, g, b = K.qColor(q or 1); r, g, b = own.Ink(r or 1, g or 1, b or 1); return string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255) end
-- (one that's picked: red, pale on a bright background so its name can be read)
local function rowBg(b, on, th)
  if not on then b.bg:SetColorTexture(th.panel[1], th.panel[2], th.panel[3], 1)
  elseif own.Bright() then b.bg:SetColorTexture(0.98, 0.72, 0.66, 1)
  else b.bg:SetColorTexture(0.42, 0.17, 0.12, 1) end
end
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
    if not e.want then why, col = (L.byHand and "You don't want it: " or "Will be deleted: ") .. e.why, { 1, 0.5, 0.4 } end
    b.why:SetText(why); if col then b.why:SetTextColor(own.Ink(col[1], col[2], col[3])) end
    b.price:SetText(worth > 0 and S.BiBMoney(worth) or ""); b.price:SetTextColor(own.Ink(0.94, 0.84, 0.54))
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
  lw.stay:SetTextColor(own.Ink(0.75, 0.68, 0.63)); lw.stay:SetShown(left[1] ~= nil); lw.rest:SetShown(left[1] ~= nil)
  lw.stay:ClearAllPoints(); lw.stay:SetPoint("TOPLEFT", 9, -(y + 4)); lw.rest:ClearAllPoints(); lw.rest:SetPoint("TOPRIGHT", -8, -(y + 22))
  if left[1] then y = y + 50 end
  lw.all:SetShown(c.lwAll and #want > 0)
  lw:SetSize(wide, y + 6)
end
function L.showLoot(auto, ex)
  local c = L.c()
  if ex then showing = example() elseif not c.lw or L.master() then park(false) return end
  if not ex then park(true); showing = nil end
  if not lw then buildLoot() end
  local function up()
    if not showing then
      local any
      for _, e in pairs(L.loot) do if not e.gone then any = true end end
      if not L.open or not any or c.lwShut and not L.byHand and L.done() then return end
    end
    lw:SetScale(size("lwPoint"))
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
  if type(f) == "table" and hooksecurefunc and type(f.Open) == "function" then hooksecurefunc(f, "Open", function() if S.db and L.c().lw and not L.master() then park(true) else park(false) end end) end
end

---------------------------------------------------------------------------
-- Boxes with rounded corners, the way Questicus draws them (user 2026-12-26: "rounded like questicus"; from Questicus\Theme.lua).
-- A fill is four corners, a strip at the top, one at the bottom and the middle; a border four lines of whole screen pixels and four
-- arcs. Media\UI\corners has every corner from 1 to 24 pixels in its own size, so nothing is blurred
---------------------------------------------------------------------------
local WHITE = "Interface\\Buttons\\WHITE8X8"
local MOST = 24
local FLIP = { TL = { false, false }, TR = { true, false }, BL = { false, true }, BR = { true, true } }
local FILL, EDGE = { "C", "T", "B", "TL", "TR", "BL", "BR" }, { "T", "B", "L", "R", "TL", "TR", "BL", "BR" }
-- as round as Questicus is set to while it's there (slight, round or square); slight without it, as it comes
local function corners()
  local q = rawget(_G, "Questicus")
  local ok, v = pcall(function() return type(q) == "table" and q.T and q.T.Corners and q.T.Corners() end)
  return ok and (v == "round" or v == "square") and v or "slight"
end
local function scaleOf(f) local s = f.GetEffectiveScale and clean(f:GetEffectiveScale()); return type(s) == "number" and s > 0 and s or 1 end
local function pixel(f)
  local h
  if GetPhysicalScreenSize then h = select(2, GetPhysicalScreenSize()) end
  return 768 / (type(h) == "number" and h > 0 and h or 768) / scaleOf(f)
end
local Box = {}
Box.__index = Box
function Box:Uses(k) if self.n > 0 then return true end if self.fill then return k == "C" end return #k == 1 end
function Box:SetVertexColor(r, g, b, a) self:Layout(); for _, t in pairs(self.p) do t:SetVertexColor(r, g, b, a or 1) end end
function Box:SetShown(on) self.on = on and true or false; for k, t in pairs(self.p) do t:SetShown(self.on and self:Uses(k)) end end
function Box:Layout()
  local f, i, p, how = self.f, self.inset, self.p, corners()
  local px, scale = pixel(f), scaleOf(f)
  local r = how == "square" and 0 or how == "slight" and (self.r0 >= 9 and 5 or min(4, self.r0)) or self.r0
  local k = min(3, max(1, math.floor(1 / px + 0.5)))        -- (a thin line: two or three pixels on a big screen)
  local one = k * px
  local n = r > 0 and max(2 * k, math.floor(r / px + 0.5)) or 0
  local w, h = clean(f:GetWidth()), clean(f:GetHeight())
  if type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then
    n = max(0, min(n, math.floor((min(w, h) / 2 - i) / px + 0.001)))
    if n < 2 * k then n = 0 end
  end
  if self.n == n and self.scale == scale and self.one == one then return end      -- (its pieces hang on the sides: another size alone changes nothing)
  self.n, self.scale, self.one = n, scale, one
  r = n * px
  local lines = n > 0 and n <= self.thick * k and 1 or self.thick
  local th = lines * one
  local m = max(1, min(n, MOST))
  local row = self.fill and 0 or max(1, min(7, math.floor(lines * k * m / max(n, 1) + 0.5)))
  local u0, v0 = (m * (m - 1) / 2 + 2 * (m - 1) + 1) / 512, (row * 32 + 1) / 256
  local u1, v1 = u0 + m / 512, v0 + m / 256
  for part, t in pairs(p) do
    t:ClearAllPoints()
    if FLIP[part] and n > 0 then
      local x, y = FLIP[part][1], FLIP[part][2]
      t:SetTexCoord(x and u1 or u0, x and u0 or u1, y and v1 or v0, y and v0 or v1)
      t:SetSize(r, r)
    end
  end
  if n > 0 then
    p.TL:SetPoint("TOPLEFT", f, "TOPLEFT", i, -i); p.TR:SetPoint("TOPRIGHT", f, "TOPRIGHT", -i, -i)
    p.BL:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", i, i); p.BR:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -i, i)
  end
  if self.fill then
    p.C:SetPoint("TOPLEFT", f, "TOPLEFT", i, -i - r); p.C:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -i, i + r)
    p.T:SetPoint("TOPLEFT", f, "TOPLEFT", i + r, -i); p.T:SetPoint("TOPRIGHT", f, "TOPRIGHT", -i - r, -i); p.T:SetHeight(max(one, r))
    p.B:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", i + r, i); p.B:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -i - r, i); p.B:SetHeight(max(one, r))
  else
    local e, x = n > 0 and r or th, n > 0 and r or 0        -- (square: the sides stand between the other two)
    p.T:SetPoint("TOPLEFT", f, "TOPLEFT", i + x, -i); p.T:SetPoint("TOPRIGHT", f, "TOPRIGHT", -i - x, -i); p.T:SetHeight(th)
    p.B:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", i + x, i); p.B:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -i - x, i); p.B:SetHeight(th)
    p.L:SetPoint("TOPLEFT", f, "TOPLEFT", i, -i - e); p.L:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", i, i + e); p.L:SetWidth(th)
    p.R:SetPoint("TOPRIGHT", f, "TOPRIGHT", -i, -i - e); p.R:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -i, i + e); p.R:SetWidth(th)
  end
  self:SetShown(self.on)
end
-- kind: "fill", or how thick the border is. on: the frame that draws it, where f is only the place
local function box(f, kind, layer, sub, radius, inset, on)
  local fill = kind == "fill"
  local s = setmetatable({ f = f, r0 = radius, inset = inset or 0, p = {}, fill = fill, thick = fill and 1 or kind, on = true, n = -1 }, Box)
  for _, k in ipairs(fill and FILL or EDGE) do
    local t = (on or f):CreateTexture(nil, layer, nil, sub)
    t:SetTexture(FLIP[k] and own.MEDIA .. "UI\\corners" or WHITE)
    s.p[k] = t
  end
  s:Layout()
  f:HookScript("OnSizeChanged", function() s:Layout() end)
  return s
end
-- a button of the same kind: :SetText, :Paint(colour of its text)
local function roundButton(parent, fn)
  local b = CreateFrame("Button", nil, parent)
  b.bg, b.edge = box(b, "fill", "BACKGROUND", 1, 6), box(b, 1, "BORDER", 7, 6)
  b.fs = UI:Text(b, ""); b.fs:SetPoint("CENTER"); b.fs:SetJustifyH("CENTER"); b.fs:SetWordWrap(false)
  function b:SetText(t) self.fs:SetText(t) end
  function b:GetText() return self.fs:GetText() end
  function b:Paint(col)
    if col then self.col = col end
    local th, on = TH(), self:IsEnabled()
    local e = on and self.hot and th.gold or th.edge
    self.bg:SetVertexColor(th.panel[1], th.panel[2], th.panel[3], 1); self.edge:SetVertexColor(e[1], e[2], e[3], 1)
    self.fs:SetTextColor(self.col[1], self.col[2], self.col[3]); self:SetAlpha(on and 1 or 0.4)
  end
  b:SetScript("OnEnter", function(self) self.hot = true; self:Paint() end)
  b:SetScript("OnLeave", function(self) self.hot = nil; self:Paint() end)
  b:SetScript("OnClick", function(self) if PlaySound and SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON then PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON) end fn(self) end)
  return b
end

---------------------------------------------------------------------------
-- Roll windows
---------------------------------------------------------------------------
local NOBODY = "Everybody passed"
local rw, rolls = nil, {}                              -- rolls: { id, link, r, name, icon, count, quality, need, greed, trans, left, max, me, who, won, gone, ex }
local TYPE_NAME = { [0] = "Pass", [1] = "Need", [2] = "Greed", [3] = "Disenchant", [4] = "Transmog" }
local BTN = { { 1, "Need", { 0.56, 0.81, 0.48 } }, { 2, "Greed", { 0.94, 0.84, 0.54 } }, { 0, "Pass", { 0.85, 0.65, 0.6 } } }
-- the game's own roll windows can't be seen or clicked while B.O.A.B.'s are on
-- (user 2026-12-29: "In game loot roll is showing up sometimes for a second then disappearing and our is appearing after": it was only
-- hidden once B.O.A.B.'s own was drawn. Now it's hidden at once, and only comes back if B.O.A.B. hasn't got one up by then)
local quiet, had, wait, over = {}, {}, {}, {}          -- had: the rolls B.O.A.B. has shown; wait: until when it may take to show one; over: ended before it could
local LATE = 0.8
local function mouseOff(f, l)
  if f.IsMouseEnabled and f:IsMouseEnabled() then l[#l + 1] = f; f:EnableMouse(false) end
  if f.GetChildren then for _, x in ipairs({ f:GetChildren() }) do mouseOff(x, l) end end
end
local function hush(f)
  -- (one that B.O.A.B. doesn't show stays: there must always be a window to roll in)
  local id = clean(f.rollID)
  local on = S.db and L.c().rw and (id == nil or had[id] or (wait[id] or 0) > GetTime()) or false
  if on then quiet[f] = quiet[f] or {}; f:SetAlpha(0); mouseOff(f, quiet[f])
  elseif quiet[f] then f:SetAlpha(1); for _, x in ipairs(quiet[f]) do x:EnableMouse(true) end; quiet[f] = nil end
end
local adopt, addRoll
local function hushFrames()
  for i = 1, 4 do local f = rawget(_G, "GroupLootFrame" .. i); if type(f) == "table" and f.IsShown and f:IsShown() then pcall(hush, f) end end
end
-- a roll begins: the game's window is out of sight now, ours is asked for a few times, and if there's none in the end the game's is back
local function expect(id, time)
  if not id or had[id] or wait[id] or not (S.db and L.c().rw) then return end
  wait[id] = GetTime() + LATE
  -- (the late ones: the game has no window either while it doesn't know the item)
  for _, s in ipairs({ 0, 0.15, 0.4, 1, 2, 4, 8, 15 }) do
    C_Timer.After(s, function()
      if had[id] or over[id] then return end
      if s >= 1 and (not GetLootRollTimeLeft or (tonumber(clean(GetLootRollTimeLeft(id))) or 0) <= 0) then return end
      addRoll(id, time)
    end)
  end
  C_Timer.After(LATE + 0.05, hushFrames)
end
for i = 1, 4 do
  local f = rawget(_G, "GroupLootFrame" .. i)
  if type(f) == "table" and f.HookScript then f:HookScript("OnShow", function(self) pcall(expect, clean(self.rollID), clean(self.rollTime)); pcall(hush, self) end) end
end
function L.hushAll()
  if S.db and L.c().rw then adopt() end                  -- (switched on in the middle of a roll: ours first)
  hushFrames()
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
-- names in the colour of their class; the winner's has a border round it (user 2026-12-28)
local PLAIN, WON = { 0.79, 0.72, 0.67 }, { 1, 0.82, 0.48 }
local NUMBER, DARKER = { 0.6, 0.66, 0.72 }, { 0, 0, 0 }                    -- (what somebody rolled: no class has this one)
local function classCol(class)
  local c = type(class) == "string" and ((rawget(_G, "CUSTOM_CLASS_COLORS") or {})[class] or (RAID_CLASS_COLORS or {})[class])
  if type(c) == "table" and c.r then return c.r, c.g, c.b, true end
  return PLAIN[1], PLAIN[2], PLAIN[3], false
end
local function classHex(class) local r, g, b = own.Ink(classCol(class)); return string.format("|cff%02x%02x%02x", r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5) end
local function ring(parent)
  local m = CreateFrame("Frame", nil, parent)
  m.fill, m.edge = box(m, "fill", "BACKGROUND", 2, 5), box(m, 1, "BORDER", 7, 5)
  function m:Paint() local r, g, b = own.Ink(WON[1], WON[2], WON[3]); self.fill:SetVertexColor(r, g, b, 0.14); self.edge:SetVertexColor(r, g, b, 1) end
  m:Hide()
  return m
end
-- who rolled: every name a piece of its own, put one after the other, on as many lines as it takes
local function whoList(f)
  local w = CreateFrame("Frame", nil, f); w.fs, w.text = {}, ""
  w.ring = ring(w)
  function w:GetText() return self.text end
  -- lines: { { "Greed", { name, class, won, number }, ... }, ... }. How high it is
  function w:Put(lines, width)
    local n, y, all = 0, 0, {}
    self.ring:Hide()
    local function piece(text, r, g, b, x, gap)
      n = n + 1
      local t = self.fs[n]
      if not t then t = UI:Text(self, "", "small"); t:SetWordWrap(false); self.fs[n] = t end
      t:SetText(text); t:SetTextColor(r, g, b)
      local long = tonumber(clean(t:GetStringWidth())) or #text * 6
      if x > 0 and x + gap + long > width then x, y, gap = 0, y + 15, 0 end
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", x + gap, -y); t:Show()
      return x + gap + long, t
    end
    for i, l in ipairs(lines) do
      if i > 1 then y = y + 15 end
      local r, g, b = own.Ink(1, 0.82, 0.48)
      local x, t = piece(l[1], r, g, b, 0, 0)
      local gap, words = 8, {}
      local num = own.Bright() and DARKER or NUMBER
      local tint = string.format("|cff%02x%02x%02x", num[1] * 255 + 0.5, num[2] * 255 + 0.5, num[3] * 255 + 0.5)
      for k = 2, #l do
        local p, more = l[k], k < #l
        r, g, b = own.Ink(classCol(p[2]))
        local said = p[1] .. (p[4] and " " .. tint .. p[4] .. "|r" or "")
        if p[3] then
          x, t = piece(said, r, g, b, x, max(gap, 7))
          self.ring:ClearAllPoints(); self.ring:SetPoint("TOPLEFT", t, "TOPLEFT", -4, 2); self.ring:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 4, -2)
          self.ring:Paint(); self.ring:Show()
          gap = 9
        else
          x = piece(said .. (more and "," or ""), r, g, b, x, gap)
          gap = 4
        end
        words[#words + 1] = p[1] .. (p[4] and " " .. p[4] or "")
      end
      all[#all + 1] = l[1] .. "  " .. table.concat(words, ", ")
    end
    for i = n + 1, #self.fs do self.fs[i]:Hide() end
    self.text = table.concat(all, "\n")
    local h = n > 0 and y + 15 or 1
    self:SetSize(width, h)
    return h
  end
  return w
end
local function newRoll(i)
  local f = CreateFrame("Frame", nil, rw)
  -- as a window of Questicus: a soft shadow, a rounded body, a border two thick and a black hairline round it
  local sh = CreateFrame("Frame", nil, f); sh:SetPoint("TOPLEFT", -14, 14); sh:SetPoint("BOTTOMRIGHT", 14, -16); sh:SetFrameLevel(max(0, f:GetFrameLevel() - 1))
  sh.t = sh:CreateTexture(nil, "BACKGROUND"); sh.t:SetAllPoints(); sh.t:SetTexture(own.MEDIA .. "UI\\glow"); sh.t:SetVertexColor(0, 0, 0, 0.6)
  f.bg, f.edge = box(f, "fill", "BACKGROUND", -8, 8), box(f, 2, "BORDER", 7, 8)
  local o = CreateFrame("Frame", nil, f); o:SetPoint("TOPLEFT", -1, 1); o:SetPoint("BOTTOMRIGHT", 1, -1)
  box(o, 1, "BORDER", 6, 9):SetVertexColor(0, 0, 0, 1)
  f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() rw:StartMoving() end)
  f:SetScript("OnDragStop", function() rw:StopMovingOrSizing(); keep(rw, "rwPoint") end)
  -- everybody's full name and number
  f:SetScript("OnEnter", function(self)
    if not (self.x and self.x.who[1]) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(self.x.name or "", K.qColor(self.x.quality))
    for _, w in ipairs(self.x.who) do local r, g, b = classCol(w[4]); GameTooltip:AddDoubleLine(w[1] .. (w[5] and "  |cffffd27a(won)|r" or ""), (TYPE_NAME[w[2]] or "") .. (w[3] and w[3] > 0 and " " .. w[3] or ""), r, g, b, 0.8, 0.8, 0.8) end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- the item: its picture with rounded corners and the border of its quality
  local ic = CreateFrame("Frame", nil, f)
  ic.tex = ic:CreateTexture(nil, "ARTWORK"); ic.tex:SetPoint("TOPLEFT", 1, -1); ic.tex:SetPoint("BOTTOMRIGHT", -1, 1); ic.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  ic.edge = box(ic, 1, "OVERLAY", 2, 6)
  ic.n = ic:CreateFontString(nil, "OVERLAY"); ic.n:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE"); ic.n:SetPoint("BOTTOMRIGHT", -2, 3)
  if ic.CreateMaskTexture and ic.tex.AddMaskTexture then
    local ok, m = pcall(ic.CreateMaskTexture, ic)
    if ok and m and pcall(m.SetTexture, m, own.MEDIA .. "UI\\box", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") then m:SetAllPoints(ic.tex); ic.mask = m end
  end
  function ic:Set(tex, q, n)
    self.tex:SetTexture(tex or QMARK)
    local want = self.mask and corners() ~= "square" or false
    if want ~= (self.masked or false) and pcall(want and self.tex.AddMaskTexture or self.tex.RemoveMaskTexture, self.tex, self.mask) then self.masked = want end
    local r, g, b = K.qColor(q or 1)
    self.edge:SetVertexColor(r or 1, g or 1, b or 1, 1)
    self.n:SetText(n and n > 1 and n or "")
  end
  f.icon = ic; ic:EnableMouse(true); ic:RegisterForDrag("LeftButton")
  local moved                                           -- (letting go after moving the window isn't a click)
  ic:SetScript("OnDragStart", function(self) moved = true; f:GetScript("OnDragStart")(self) end); ic:SetScript("OnDragStop", f:GetScript("OnDragStop"))
  -- Shift-click: a link in the chat, Ctrl-click: try it on, whatever the game has for it (user 2026-12-29: "Can't preview or link items")
  ic.hasItem = 1
  ic:SetScript("OnMouseDown", function() moved = nil end)
  ic:SetScript("OnMouseUp", function(self, btn)
    local x = f.x
    if moved or btn ~= "LeftButton" or not x or not self:IsMouseOver() or not (IsModifiedClick and IsModifiedClick()) or not HandleModifiedItemClick then return end
    local link = x.link or not x.ex and GetLootRollItemLink and clean(GetLootRollItemLink(x.id))
    if link then HandleModifiedItemClick(link) end
  end)
  -- (filled again while the mouse is there, as the game's own: another roll moved up, or Shift to compare)
  function ic:UpdateTooltip()
    if not f.x then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    -- (a roll you've answered or that is over: the game may not know it any more, and shows nothing)
    local ok = not (f.x.ex or f.x.kept or f.x.me or f.x.done) and pcall(GameTooltip.SetLootRollItem, GameTooltip, f.x.id)
    if ok and GameTooltip.NumLines and clean(GameTooltip:NumLines()) == 0 then ok = false; GameTooltip:SetOwner(self, "ANCHOR_RIGHT") end
    if not ok then pcall(GameTooltip.SetHyperlink, GameTooltip, f.x.link or "item:" .. (f.x.r and f.x.r.id or 0)) end
    GameTooltip:Show()
  end
  ic:SetScript("OnEnter", function(self)
    self:UpdateTooltip()
    if CursorOnUpdate then self:SetScript("OnUpdate", CursorOnUpdate) end      -- (the magnifying glass while Ctrl is held)
  end)
  ic:SetScript("OnLeave", function(self) self:SetScript("OnUpdate", nil); GameTooltip:Hide(); if ResetCursor then ResetCursor() end end)
  f.name, f.hint, f.state, f.who, f.secs = UI:Text(f, ""), UI:Text(f, "", "small"), UI:Text(f, "", "small"), whoList(f), UI:Text(f, "", "small", "RIGHT")
  f.state:SetWordWrap(false); f.ring = ring(f)
  f.btns = {}
  for k, t in ipairs(BTN) do
    local b = roundButton(f, function() if f.x then answer(f.x, t[1] == 2 and f.x.trans and 4 or t[1]) end end)
    b.col = t[3]; b:SetText(t[2]); f.btns[k] = b
  end
  -- the time left: a thin bar with round ends, in a place of its own
  f.barBg = CreateFrame("Frame", nil, f); f.barBg:SetHeight(4)
  f.barBg.b = box(f.barBg, "fill", "ARTWORK", 0, 2)
  f.bar = CreateFrame("Frame", nil, f.barBg); f.bar:SetPoint("TOPLEFT"); f.bar:SetPoint("BOTTOMLEFT")
  f.bar.b = box(f.bar, "fill", "ARTWORK", 1, 2, 0, f.barBg)
  rw.rows[i] = f
  return f
end
local function tick()
  local now = GetTime()
  local c, redraw = L.c(), false
  for i = #rolls, 1, -1 do
    local x = rolls[i]
    local ms = x.ex and (x.ends - now) * 1000 or not x.done and GetLootRollTimeLeft and tonumber(clean(GetLootRollTimeLeft(x.id))) or 0
    -- (from before a /reload, or you have rolled and the others haven't: the game doesn't say any more, so by the clock)
    if (x.kept or x.me) and not x.ex and not x.done and ms <= 0 then ms = (x.ends - now) * 1000 end
    if not x.ex and not x.done and now > x.ends + 3 and ms <= 0 then x.done = now; redraw = true end      -- (nobody told us it's over)
    x.left = max(0, min(x.max, ms))
    if x.ex then
      if x.still then x.left = x.max * 0.7
      elseif not x.done and (now >= x.ends or x.me and #x.who >= 2) then
        x.done, redraw = now, true
        if x.me and x.me[1] ~= 0 then x.won = "You won it"
        else x.won, x.wonBy = "Tamsin won with Need 62", { "Tamsin", "PRIEST" }; for _, w in ipairs(x.who) do w[5] = w[1] == "Tamsin" end end
      elseif #x.who < 2 and now > x.ends - x.max / 1000 + 2 * (#x.who + 1) then x.who[#x.who + 1] = #x.who == 0 and { "Tamsin", 1, 62, "PRIEST" } or { "Orrik", 2, 88, "WARRIOR" }; redraw = true end
    end
    if x.done and now - x.done > 6 then table.remove(rolls, i); redraw = true end
  end
  if redraw then L.drawRolls() end
  for _, f in ipairs(rw.rows) do
    local x = f.x
    if f:IsShown() and x then
      local part = (x.left or 0) / max(1, x.max)
      f.bar:SetWidth(max(0.001, (f:GetWidth() - 20) * part)); f.bar.b:SetShown(part > 0)
      f.secs:SetText(not x.done and c.rwBar and math.ceil((x.left or 0) / 1000) .. "s" or "")
    end
  end
  L.drawRollWarn()
end
-- The last ten seconds of a roll you haven't chosen anything in (user 2026-12-28): words across the screen until you do, or it's over
local rn, said, saidAt = nil, nil, 0
local function putRollWarn()
  if L.c().rnPoint then place(rn, "rnPoint") else rn:SetScale(size("rnPoint")); rn:ClearAllPoints(); rn:SetPoint("TOP", UIParent, "TOP", 0, -66) end          -- (above the banner of the full bags)
end
local function rollWarn(secs, names)
  if not rn then
    rn = CreateFrame("Frame", "CC_BOABRollWarn", UIParent)
    rn:SetSize(560, 76); rn:SetFrameStrata("HIGH"); rn:Hide()
    if rn.SetDontSavePosition then rn:SetDontSavePosition(true) end
    rn.bg, rn.edge = box(rn, "fill", "BACKGROUND", -8, 8), box(rn, 2, "BORDER", 7, 8)
    rn.t, rn.names = UI:Text(rn, "", "large", "CENTER"), UI:Text(rn, "", nil, "CENTER")
    rn.t:SetPoint("TOPLEFT", 12, -11); rn.t:SetPoint("RIGHT", -12, 0); rn.t:SetWordWrap(false)
    rn.names:SetPoint("BOTTOMLEFT", 12, 11); rn.names:SetPoint("RIGHT", -12, 0); rn.names:SetWordWrap(false)
    local at = 0
    rn:SetScript("OnUpdate", function(self, el) at = at + el; local a = 0.6 + 0.4 * math.abs(math.cos(at * 3)); for _, t in pairs(self.edge.p) do t:SetAlpha(a) end end)
    putRollWarn()
  end
  -- (half as big again as the usual ones, in the font you have)
  for t, o in pairs({ [rn.t] = UI.fLarge, [rn.names] = UI.fNormal }) do
    local ok, file, high, how = pcall(o.GetFont, o)
    if ok and file and high and (t.file ~= file or t.high ~= high) and t:SetFont(file, high * 1.5, how or "") ~= false then t.file, t.high = file, high end
  end
  local th = TH()
  rn.bg:SetVertexColor(th.bg[1], th.bg[2], th.bg[3], 0.94); if not rn:IsShown() then rn.edge:SetVertexColor(1, 0.35, 0.22, 1) end
  rn.t:SetTextColor(own.Ink(1, 0.5, 0.36)); rn.names:SetTextColor(th.text[1], th.text[2], th.text[3])
  rn.t:SetText(secs == 1 and "1 second left to roll!" or secs .. " seconds left to roll!"); rn.names:SetText(names)
  rn:Show()
end
function L.drawRollWarn()
  if L.editing then return end                           -- (the layout has an example of it up)
  local due, soon = {}, nil
  if S.db and L.c().rw and L.c().rwWarn then
    for _, x in ipairs(rolls) do
      local ms = x.left or 0
      -- (nothing to warn about when Pass is all you could choose)
      if not x.me and not x.done and not x.still and ms > 0 and ms <= 10000 and (x.need ~= false or x.greed ~= false or x.trans) then
        due[#due + 1] = x; soon = min(soon or ms, ms)
      end
    end
  end
  if not soon then if rn then rn:Hide() end return end
  local l = {}
  for i = 1, min(#due, 2) do l[i] = hex(due[i].quality) .. (due[i].name or "?") .. "|r" end
  local secs = math.ceil(soon / 1000)
  -- the countdown of a raid's pull timer, once a second (user 2026-12-28)
  local now = GetTime()
  if L.c().rwSound and (said ~= secs or now - saidAt > 1.5) and now - saidAt > 0.5 then said, saidAt = secs, now; sound(KIT.UI_COUNTDOWN_TIMER or 158565) end
  rollWarn(secs, table.concat(l, ", ") .. (#due > 2 and " and " .. #due - 2 .. " more" or ""))
end
local again = 0                                        -- draws that failed, one after the other
local function drawRolls()
  if not rw then return end
  local c = L.c()
  local look, n = c.rwLook, #rolls
  rw.want = n > 0
  rw:SetShown(n > 0)
  L.drawRollWarn()
  if n == 0 then return end
  local th = TH()
  local W = max(180, min(460, tonumber(c.rwWide) or 300))
  if look == "cards" then W = max(170, W * 0.62) elseif look == "small" then W = max(210, W * 0.8) end
  local at, high = 0, 0
  local function one(i, x)
    -- (new: the window first, what it's for right after. Looking that up can take a moment, so before anything here is touched)
    local why, col = "", { 0.7, 0.7, 0.7 }
    if x.r and x.r.id and not x.new then
      local ok, w, wc = pcall(L.why, x.r)
      if ok then why, col = w, wc else S.report(w) end
    end
    local f = rw.rows[i] or newRoll(i)
    f.x = x
    local qr, qg, qb = K.qColor(x.quality)
    f.bg:SetVertexColor(th.bg[1], th.bg[2], th.bg[3], 0.97)
    if c.rwEdge and qr then f.edge:SetVertexColor(qr, qg, qb, 1) else f.edge:SetVertexColor(th.edge[1], th.edge[2], th.edge[3], 1) end
    f.barBg.b:SetVertexColor(th.field[1], th.field[2], th.field[3], 1); f.bar.b:SetVertexColor(th.gold[1], th.gold[2], th.gold[3], 1)
    local bar = c.rwBar and not x.done
    f.barBg:SetShown(bar); f.barBg:ClearAllPoints(); f.barBg:SetPoint("BOTTOMLEFT", 10, 8); f.barBg:SetPoint("BOTTOMRIGHT", -10, 8)
    for _, t in pairs(f.bar.b.p) do t:SetAlpha(bar and 1 or 0) end
    for _, t in ipairs({ f.icon, f.name, f.hint, f.state, f.who, f.secs }) do t:ClearAllPoints() end
    f.icon:Set(x.icon, x.quality, x.count)
    f.name:SetText(hex(x.quality) .. (x.name or "") .. "|r"); f.name:SetWordWrap(false)
    f.hint:SetText(why); f.hint:SetTextColor(own.Ink(col[1], col[2], col[3])); f.hint:SetWordWrap(look == "cards")
    f.hint:SetShown(c.rwHint and look ~= "small"); f.name:SetShown(look ~= "small")
    local ask = not x.me and not x.done
    local st = x.won or x.me and (x.me[1] == 0 and "You passed" or "You: " .. (TYPE_NAME[x.me[1]] or "?") .. (x.me[2] and x.me[2] > 0 and " " .. x.me[2] or "")) or x.done and "The roll is over" or ""
    -- (the winner's full name if there's room, else the first, else without "won with")
    local by = x.won and x.wonBy
    if by and st:sub(1, #by[1]) == by[1] then
      local rest, first, room = st:sub(#by[1] + 1), tostring(by[1]):match("^%S+") or by[1], look == "small" and W - 84 or W - 38
      local tint = select(4, classCol(by[2])) and classHex(by[2]) or nil
      for _, t in ipairs({ { by[1], rest }, { first, rest }, { first, (rest:gsub("^ won with", ":")) }, { first, (rest:gsub("^ won with .-(%d*)$", ": %1")) } }) do
        st = (tint and tint .. t[1] .. "|r" or t[1]) .. t[2]
        f.state:SetText(st)
        if (tonumber(clean(f.state:GetStringWidth())) or 0) <= room then break end
      end
    end
    f.state:SetText(st); f.state:SetShown(not ask); f.state:SetTextColor(own.Ink(1, 0.82, 0.48))
    -- who rolled: first names (all of it is in the tooltip), as many lines as it needs
    local l, marked = {}, false
    for _, k in ipairs({ 1, 4, 2, 0 }) do
      local t = { TYPE_NAME[k] }
      for _, w in ipairs(x.who) do if w[2] == k then t[#t + 1] = { tostring(w[1]):match("^%S+") or tostring(w[1]), w[4], w[5], w[3] and w[3] > 0 and w[3] or nil }; if w[5] then marked = true end end end
      if t[2] then l[#l + 1] = t end
    end
    local list = c.rwWho and look ~= "small" and l[1] ~= nil
    f.who:SetShown(list)
    local wh = f.who:Put(l, W - 20) + 8
    if not list then wh = 0 end
    -- the winner has a border: the name in the list, or what it says about the winner when it isn't there (it's you, or there's no list)
    f.ring:SetShown((x.won and x.won ~= NOBODY and not (list and marked)) and true or false)
    if f.ring:IsShown() then
      f.ring:Paint(); f.ring:ClearAllPoints()
      f.ring:SetSize(min(look == "small" and W - 44 or W - 20, (tonumber(clean(f.state:GetStringWidth())) or #st * 6) + 18), 20)
      if look == "small" then f.ring:SetPoint("LEFT", f.state, "LEFT", -8, 0) else f.ring:SetPoint("CENTER", f.state, "CENTER", 0, 0) end
    end
    local foot = c.rwBar and 20 or 10                      -- (kept when the roll is over: the window doesn't jump)
    f.btns[1]:SetEnabled(x.need ~= false); f.btns[2]:SetEnabled(x.greed ~= false or x.trans); f.btns[2]:SetText(x.trans and "Transmog" or "Greed")
    local h
    for k, b in ipairs(f.btns) do b:SetShown(ask); b:ClearAllPoints(); b:Paint() end
    if look == "bars" then
      f.icon:SetSize(40, 40); f.icon:SetPoint("TOPLEFT", 10, -10)
      f.secs:SetPoint("TOPRIGHT", -11, -12)
      f.name:SetJustifyH("LEFT"); f.name:SetPoint("TOPLEFT", 60, c.rwHint and -13 or -22); f.name:SetPoint("RIGHT", -42, 0)
      f.hint:SetJustifyH("LEFT"); f.hint:SetPoint("TOPLEFT", 60, -32); f.hint:SetPoint("RIGHT", -10, 0)
      local bw = (W - 32) / 3
      for k, b in ipairs(f.btns) do b:SetSize(bw, 24); b:SetPoint("TOPLEFT", 10 + (k - 1) * (bw + 6), -58) end
      f.state:SetJustifyH("CENTER"); f.state:SetPoint("TOPLEFT", 10, -64); f.state:SetPoint("RIGHT", -10, 0)
      f.who:SetPoint("TOPLEFT", 10, -90)
      h = 82 + wh + foot
    elseif look == "cards" then
      f.icon:SetSize(52, 52); f.icon:SetPoint("TOP", 0, -12); f.secs:SetPoint("TOPRIGHT", -11, -12)
      f.name:SetJustifyH("CENTER"); f.name:SetPoint("TOPLEFT", 10, -71); f.name:SetPoint("RIGHT", -10, 0)
      f.hint:SetJustifyH("CENTER"); f.hint:SetPoint("TOPLEFT", 10, -89); f.hint:SetPoint("RIGHT", -10, 0)
      local top = c.rwHint and 120 or 93
      local bw = (W - 28) / 3
      for k, b in ipairs(f.btns) do b:SetSize(bw, 24); b:SetPoint("TOPLEFT", 10 + (k - 1) * (bw + 4), -top) end
      f.state:SetJustifyH("CENTER"); f.state:SetPoint("TOPLEFT", 10, -(top + 6)); f.state:SetPoint("RIGHT", -10, 0)
      f.who:SetPoint("TOPLEFT", 10, -(top + 32))
      h = top + 24 + wh + foot
    else
      f.icon:SetSize(28, 28); f.icon:SetPoint("TOPLEFT", 8, -8); f.secs:SetPoint("TOPRIGHT", -10, -16)
      local bw = (W - 82) / 3
      for k, b in ipairs(f.btns) do b:SetSize(bw - 4, 24); b:SetPoint("TOPLEFT", 42 + (k - 1) * bw, -10) end
      f.state:SetJustifyH("LEFT"); f.state:SetPoint("TOPLEFT", 44, -16); f.state:SetPoint("RIGHT", -40, 0)
      h = c.rwBar and 54 or 44
    end
    f:SetSize(W, h); f:ClearAllPoints(); high = max(high, h)
    if c.rwGrow == "up" then f:SetPoint("BOTTOMLEFT", rw, "BOTTOMLEFT", 0, at); at = at + h + 6
    elseif c.rwGrow == "side" then f:SetPoint("TOPLEFT", rw, "TOPLEFT", at, 0); at = at + W + 6
    else f:SetPoint("TOPLEFT", rw, "TOPLEFT", 0, -at); at = at + h + 6 end
    f:Show()
    if not x.ex then had[x.id] = true end
  end
  -- (each by itself: one that can't be drawn is hidden, and its roll is the game's window's again)
  local bad
  for i, x in ipairs(rolls) do
    local ok, err = pcall(one, i, x)
    if not ok then
      bad = bad or err
      if rw.rows[i] then rw.rows[i]:Hide(); rw.rows[i].x = nil end
      if not x.ex then
        had[x.id] = nil
        -- (the first time: out of sight while it's tried again)
        if again == 0 then wait[x.id] = GetTime() + LATE; C_Timer.After(LATE + 0.05, hushFrames) end
      end
    end
  end
  for i = n + 1, #rw.rows do rw.rows[i]:Hide(); rw.rows[i].x = nil end
  -- (all of them together, for the layout)
  if c.rwGrow == "side" then rw.w, rw.h = at - 6, high else rw.w, rw.h = W, at - 6 end
  hushFrames()
  if bad then error(bad, 0) end
end
-- if a window can't be drawn, it's tried again
function L.drawRolls()
  local ok, err = pcall(drawRolls)
  if ok then again = 0 return end
  pcall(hushFrames)
  again = again + 1
  if again <= 3 then C_Timer.After(0.2 * again, function() L.drawRolls() end) end
  S.report(err)
end
local function rollFrame()
  if rw then return end
  rw = CreateFrame("Frame", "CC_BOABRolls", UIParent)
  rw:SetSize(200, 40); rw:SetFrameStrata("DIALOG"); rw:SetMovable(true); rw:SetClampedToScreen(true); rw.rows = {}
  if rw.SetDontSavePosition then rw:SetDontSavePosition(true) end
  place(rw, "rwPoint", 0, 200)
  local acc = 0
  rw:SetScript("OnUpdate", function(_, el) acc = acc + el; if acc > 0.05 then acc = 0; tick() end end)
  -- (user 2026-12-26: "Escape closed loot roll, shouldn't.") Nothing but the end of the rolls closes it: if anything else does, it comes back
  rw:HookScript("OnHide", function(self) if self.want and not self:IsShown() then C_Timer.After(0, function() if self.want and #rolls > 0 then L.drawRolls() end end) end end)
end
function addRoll(id, time)
  if not S.db or not L.c().rw then return end
  expect(id, time)
  local at
  for i, x in ipairs(rolls) do if x.id == id and not x.ex then if not x.kept then return end; at = i end end
  local ok, tex, name, count, q, _, need, greed, _, _, _, _, _, trans = pcall(GetLootRollItemInfo, id)
  if not ok or not clean(name) then return end
  local link = GetLootRollItemLink and clean(GetLootRollItemLink(id))
  -- (kept from before a /reload, and now the game knows it too: the same roll goes on. Another item under that number: the new one)
  if at then
    if not link or link == rolls[at].link then return end
    table.remove(rolls, at)
  end
  local r = link and L.item(link, clean(count)) or nil
  time = tonumber(clean(time)) or C_Loot and C_Loot.GetLootRollDuration and tonumber(clean(C_Loot.GetLootRollDuration(id))) or 60000
  rollFrame()
  local x = { id = id, link = link, r = r, name = clean(name), icon = clean(tex), count = clean(count), quality = clean(q), need = clean(need) and true or false, greed = clean(greed) and true or false,
    trans = clean(trans) and true or false, max = time, left = time, who = {}, new = true }
  local left = GetLootRollTimeLeft and tonumber(clean(GetLootRollTimeLeft(id))) or 0
  x.ends = GetTime() + (left > 0 and min(left, time) or time) / 1000
  rolls[#rolls + 1] = x
  L.drawRolls()
  if L.c().rwPass and not x.need and r and K.cant(r) then answer(x, 0) end
  C_Timer.After(0, function() x.new = nil; L.drawRolls() end)
end
S:On("START_LOOT_ROLL", function(_, id, time) if over[id] then over[id], wait[id], had[id] = nil, nil, nil end; addRoll(id, time) end)
-- The game says this as soon as YOU have rolled, not only when the roll is over: while the others still can, it stays (if you wanted it
-- and the game tells who rolls what, see below), until somebody has won it or the time is up
local function waits(x) return x.me and x.me[1] ~= 0 and x.drop and not x.won and x.ends > GetTime() or false end
S:On("CANCEL_LOOT_ROLL", function(_, id) over[id] = true; for _, x in ipairs(rolls) do if x.id == id and not x.ex and not x.done and not waits(x) then x.done = GetTime() end end; L.drawRolls() end)
-- "it will bind to you": nothing is rolled until you say yes, so the buttons are back in case you don't
S:On("CONFIRM_LOOT_ROLL", function(_, id) for _, x in ipairs(rolls) do if x.id == id and not x.ex then x.me = nil end end; L.drawRolls() end)
S:On("CONFIRM_DISENCHANT_ROLL", function(_, id) for _, x in ipairs(rolls) do if x.id == id and not x.ex then x.me = nil end end; L.drawRolls() end)
if hooksecurefunc and type(rawget(_G, "ConfirmLootRoll")) == "function" then
  hooksecurefunc("ConfirmLootRoll", function(id, how) for _, x in ipairs(rolls) do if x.id == id and not x.ex then x.me = { tonumber(how) or 1 } end end; L.drawRolls() end)
end
S:On("CANCEL_ALL_LOOT_ROLLS", function() for id in pairs(wait) do over[id] = true end; for i = #rolls, 1, -1 do if not rolls[i].ex then table.remove(rolls, i) end end; L.drawRolls() end)
function adopt()
  if not S.db or not L.c().rw or not GetActiveLootRollIDs then return end
  local ok, l = pcall(GetActiveLootRollIDs)
  for _, id in ipairs(ok and type(l) == "table" and l or {}) do addRoll(id) end
  return ok and type(l) == "table" and #l or nil
end
-- A /reload in the middle of a roll (user 2026-12-26: "it disappeared after reload when roll wa still going"). The game is asked for the
-- rolls going on at once and again for a while; and what was on screen is written down before, so it's back even if the game doesn't say
S:On("PLAYER_LOGOUT", function()
  if not S.db then return end
  local l = {}
  for _, x in ipairs(rolls) do
    local left = x.ends and x.ends - GetTime() or 0
    if not x.ex and not x.done and left > 2 then
      l[#l + 1] = { id = x.id, link = x.link, name = x.name, icon = x.icon, count = x.count, quality = x.quality, need = x.need, greed = x.greed, trans = x.trans, max = x.max, ends = time() + left, me = x.me, who = x.who, drop = x.drop, enc = x.enc, key = x.key }
    end
  end
  K.G().rollsKept = l[1] and { who = K.charKey(), l = l } or nil
end)
S:On("PLAYER_ENTERING_WORLD", function(_, _, reload)
  local first = true
  local function look()
    if not S.db then return end
    local n = adopt()
    if first then
      first = nil
      local g = K.G()
      local was = g.rollsKept
      g.rollsKept = nil
      if clean(reload) and L.c().rw and type(was) == "table" and was.who == K.charKey() then
        for _, x in ipairs(type(was.l) == "table" and was.l or {}) do
          local left, there = (tonumber(x.ends) or 0) - time(), false
          for _, y in ipairs(rolls) do if y.id == x.id then there = true; y.me, y.who = y.me or x.me, y.who[1] and y.who or x.who or {}; y.drop, y.enc, y.key = y.drop or x.drop, y.enc or x.enc, y.key or x.key end end
          if not there and left > 1 and x.id and left * 1000 <= (tonumber(x.max) or 0) + 2000 then
            x.kept, x.left, x.ends, x.who, x.r = true, left * 1000, GetTime() + left, x.who or {}, x.link and L.item(x.link, x.count) or nil
            rollFrame(); rolls[#rolls + 1] = x
          end
        end
        g.rollReload = { kept = #(was.l or {}), game = n or -1 }      -- (what the game knew, for finding out why one went missing)
        -- (who rolled in the meantime)
        for _, x in ipairs(rolls) do if x.enc then L.rollNews(x.enc, x.key) end end
        L.drawRolls()
      end
    end
  end
  look()
  for _, s in ipairs({ 0.5, 1, 2, 4, 7, 12 }) do C_Timer.After(s, look) end
end)
-- who rolled what (the game only keeps that for bosses)
local STATE = { [0] = 1, [1] = 1, [2] = 4, [3] = 2, [5] = 0 }
local function news(enc, key, d)
  local link = clean(d.itemHyperlink)
  if type(link) ~= "string" then return end
  local over = type(d.winner) == "table" and clean(d.winner.playerName) and true or clean(d.allPassed) and true or false
  -- (two bodies' things can have the same number, so the item is part of the name)
  local tag, x = tostring(enc) .. ":" .. tostring(key) .. ":" .. (link:match("item:(%d+)") or link), nil
  for _, o in ipairs(rolls) do if o.drop == tag then x = o end end
  -- (one that is over while you can still choose is an older one of the same item)
  if not x then for _, o in ipairs(rolls) do if not o.drop and not o.ex and o.link == link and (not over or o.me or o.done) then x = o; o.drop, o.enc, o.key = tag, enc, key break end end end
  if not x then return end
  x.who = {}
  local w = type(d.winner) == "table" and d.winner
  local first, guid = w and clean(w.playerName), w and clean(w.playerGUID)
  for _, p in ipairs(type(d.rollInfos) == "table" and d.rollInfos or {}) do
    local how, name = STATE[clean(p.state)], clean(p.playerName)
    if how and name then
      if clean(p.isSelf) then x.me = { how, tonumber(clean(p.roll)) }
      else
        local id = clean(p.playerGUID)
        local won = first and (guid and id and guid == id or not (guid and id) and first == name) or false
        x.who[#x.who + 1] = { S.Short(name), how, tonumber(clean(p.roll)), clean(p.playerClass), won }
      end
    end
  end
  if first then
    x.wonBy = not clean(w.isSelf) and { S.Short(first), clean(w.playerClass) } or nil
    x.won = clean(w.isSelf) and "You won it" or S.Short(clean(w.playerName)) .. " won" .. (tonumber(clean(w.roll)) and " with " .. (TYPE_NAME[STATE[clean(w.state)] or -1] or "") .. " " .. clean(w.roll) or "")
    x.done = GetTime()
  elseif clean(d.allPassed) then x.won, x.done = NOBODY, GetTime()
  elseif x.done and waits(x) then x.done = nil end       -- (you had rolled before this told us the others still can)
end
function L.rollNews(enc, key)
  enc, key = clean(enc), clean(key)
  if #rolls == 0 or not C_LootHistory or enc == nil or key == nil then return end
  local all, l = C_LootHistory.GetSortedDropsForEncounter, {}
  local ok, t
  if all then ok, t = pcall(all, enc) end
  if ok and type(t) == "table" then for _, d in ipairs(t) do if type(d) == "table" and (clean(d.lootListID) or clean(d.lootListKey)) == key then l[#l + 1] = d end end end
  if not l[1] and C_LootHistory.GetSortedInfoForDrop then
    ok, t = pcall(C_LootHistory.GetSortedInfoForDrop, enc, key)
    if ok and type(t) == "table" then l[1] = t end
  end
  for _, d in ipairs(l) do news(enc, key, d) end
  L.drawRolls()
end
S:On("LOOT_HISTORY_UPDATE_DROP", function(_, enc, key) L.rollNews(enc, key) end)
function L.rolling() for _, x in ipairs(rolls) do if not x.ex and not x.done then return true end end return false end
function L.exampleRolls(still)
  rollFrame(); place(rw, "rwPoint", 0, 200)
  for i = #rolls, 1, -1 do if rolls[i].ex then table.remove(rolls, i) end end
  local l = example()
  for i = 1, 2 do local e = l[i]; rolls[#rolls + 1] = { ex = true, id = -i, r = e.r, link = e.link, name = e.name, icon = e.icon, count = e.count, quality = i == 1 and 2 or 3, max = 20000, left = 20000, ends = GetTime() + 20, still = still, who = still and i == 1 and { { "Tamsin", 1, 62, "PRIEST" }, { "Orrik", 2, 88, "WARRIOR" }, { "Baresh", 2, 41, "SHAMAN" }, { "Moogo", 2, 7, "DRUID" } } or {} } end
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
local function putBadge()
  local b = wf.badge
  b.put = true
  if L.c().wfPoint then place(b, "wfPoint") else b:SetScale(size("wfPoint")); b:ClearAllPoints(); b:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -120, 160) end
end
local function putBanner()
  local n = wf.banner
  if L.c().wnPoint then place(n, "wnPoint") else n:SetScale(size("wnPoint")); n:ClearAllPoints(); n:SetPoint("TOP", UIParent, "TOP", 0, -150) end
end
-- free: how many (an example passes its own); loud: say it now
local function warn(free, loud, ex)
  if L.editing then return end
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
    if not wf.badge.put then putBadge() end
  end
  if not on then wf.glow:Hide(); if not ex then wf.banner:Hide() end return end
  if loud then
    if c.wfBanner then
      local th, n = TH(), wf.banner
      n.bg:SetColorTexture(th.bg[1], th.bg[2], th.bg[3], 0.92); n.l1:SetColorTexture(r, g, b, 1); n.l2:SetColorTexture(r, g, b, 1)
      n.t:SetText(free == 0 and "Your bags are full" or free == 1 and "Only 1 free slot left" or "Only " .. free .. " free slots left")
      putBanner(); n.left = 4; n:SetAlpha(1); n:Show()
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
  if L.editing then return end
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
    bin.at = at; bin:SetScale(size("lfPoint")); bin:ClearAllPoints()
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
  local why, col = L.why(want.r); fb.wwhy:SetText(why); fb.wwhy:SetTextColor(own.Ink(col[1], col[2], col[3]))
  fb.line:SetTextColor(own.Ink(0.79, 0.72, 0.67)); fb.hint:SetTextColor(own.Ink(0.62, 0.85, 0.91))
  fb.wname:ClearAllPoints(); fb.wname:SetPoint("TOPLEFT", 10, -y); fb.wwhy:ClearAllPoints(); fb.wwhy:SetPoint("TOPLEFT", 10, -(y + 16)); fb.wwhy:SetPoint("RIGHT", -10, 0)
  y = y + 36
  local th = TH()
  fb.line:SetShown(not strip and pick ~= nil); fb.line:ClearAllPoints(); fb.line:SetPoint("TOPLEFT", 10, -y)
  if not strip and pick then y = y + 17 end
  for i, r in ipairs(go) do
    local b = fb.rows[i] or goRow(i)
    b.r = r; b.icon:Set(r.icon, r.quality, r.count); b.name:SetText(hex(r.quality) .. (r.name or "?") .. "|r"); b.price:SetText(L.money(r.worth))
    local on = i == pickAt
    rowBg(b, on, th)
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
    fb:SetScale(size("fbPoint")); fb:ClearAllPoints()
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
      rowBg(b, on, th)
      b.icon:Set(r.icon, r.quality, r.count); b.name:SetText(hex(r.quality) .. (r.name or "?") .. "|r")
      b.keep:SetShown(cl.at ~= 2)
      b.why:ClearAllPoints(); b.why:SetPoint("RIGHT", cl.at == 2 and -8 or -60, 0); b.why:SetWidth(cl.at == 2 and 220 or 110)
      if cl.at == 2 then b.why:SetText(r.safe); b.why:SetTextColor(own.Ink(0.66, 0.86, 0.6)) else b.why:SetText(L.money(r.worth)); b.why:SetTextColor(own.Ink(1, 1, 1)) end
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
    -- a stack: its number has the bottom right corner, so they go up the left side, from above the number if that is a long one
    -- (user 2026-12-29: "I can't see how many cloth I have")
    local up, most = nil, 3
    local num = b.bibCount
    if (tonumber(r.count) or 1) > 1 and num then
      local text = tostring(num:GetText() or "")
      local long = max(tonumber(clean(num:GetStringWidth())) or 0, #text * 6)
      up = (b:GetWidth() or 36) - 5 - long < 15 and 13 or 1       -- (the game has it 5 in from the right)
      most = max(1, min(3, math.floor(((b:GetHeight() or 36) + 1 - up - 14) / 10) + 1))
      -- (the top left corner has the coin of junk, or the item level)
      if most > 1 and (b.bibCoin and b.bibCoin:IsShown() or (tostring(b.bibLvl and b.bibLvl:GetText() or "") ~= "")) then most = most - 1 end
    end
    for _, u in ipairs(L.uses(r)) do
      if n >= most then break end
      n = n + 1
      local m = b.bibUses[n]
      if not m then
        m = b:CreateTexture(nil, "OVERLAY", nil, 5)
        m:SetSize(14, 14)
        b.bibUses[n] = m
      end
      m:ClearAllPoints()
      if up then m:SetPoint("BOTTOMLEFT", 1, up + (n - 1) * 10) else m:SetPoint("BOTTOMLEFT", 1 + (n - 1) * 10, 1) end
      local t = L.TYPE[u[1]]
      m:SetTexture(t.pic); m:SetVertexColor(t.col[1], t.col[2], t.col[3], 1); m:Show()
    end
  end
  for i = n + 1, b.bibUses and #b.bibUses or 0 do b.bibUses[i]:Hide() end
  -- (and the number is always on top of them)
  if n > 0 and b.bibCount and not b.bibOver then b.bibOver = true; pcall(b.bibCount.SetDrawLayer, b.bibCount, "OVERLAY", 6) end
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

---------------------------------------------------------------------------
-- The layout (LootLayout.lua): every window of the looting parts, with an example in it. show() puts it up, hide() takes it away
-- and back to where it belongs, off() says when its part is switched off, top() how far its picture stands above its own corner
---------------------------------------------------------------------------
L.WINDOWS = {
  { key = "lwPoint", part = "lw", name = "Loot window", note = "It opens at the mouse now. Move it and it opens where you put it.",
    noted = function() return L.c().lwAt == "mouse" end, frame = function() return lw end,
    show = function() showing = example(); if not lw then buildLoot() end; lw.title:SetText("An example"); lw:Show(); place(lw, "lwPoint", 0, 80); L.drawLoot() end,
    hide = function() if lw and showing then showing = nil; lw:Hide() end end, moved = function() L.c().lwAt = "own" end, reset = function() L.c().lwAt = "mouse" end },
  { key = "rwPoint", part = "rw", name = "Roll windows", frame = function() return rw end,
    show = function() L.exampleRolls(true) end,
    hide = function() for i = #rolls, 1, -1 do if rolls[i].ex then table.remove(rolls, i) end end; if rw then place(rw, "rwPoint", 0, 200); L.drawRolls() end end,
    reset = function() if rw then place(rw, "rwPoint", 0, 200) end end,
    size = function() return rw.w or 300, rw.h or 100 end, top = function() return L.c().rwGrow == "up" and (rw.h or 40) - 40 or 0 end },
  { key = "rnPoint", part = "rw", name = "Roll about to end", off = function() return not L.c().rwWarn end, frame = function() return rn end,
    show = function() rollWarn(10, hex(3) .. "Your item|r"); putRollWarn() end,
    hide = function() if rn then rn:Hide(); putRollWarn() end end, reset = function() if rn then putRollWarn() end end },
  { key = "wfPoint", part = "wf", name = "Bags almost full: badge", off = function() return not L.c().wfBadge end, frame = function() return wf and wf.badge end,
    show = function() if not wf then buildWarn() end; putBadge(); wf.badge.icon:SetVertexColor(0.94, 0.7, 0.27, 1); wf.badge.dot:SetVertexColor(0.94, 0.7, 0.27, 1); wf.badge.n:SetText(5); wf.badge:Show() end,
    hide = function() if wf then wf.badge:Hide(); putBadge() end end, reset = function() if wf then putBadge() end end },
  { key = "wnPoint", part = "wf", name = "Bags almost full: banner", off = function() return not L.c().wfBanner end, frame = function() return wf and wf.banner end,
    show = function()
      if not wf then buildWarn() end
      local n, th = wf.banner, TH()
      putBanner(); n.bg:SetColorTexture(th.bg[1], th.bg[2], th.bg[3], 0.92); n.l1:SetColorTexture(0.94, 0.7, 0.27, 1); n.l2:SetColorTexture(0.94, 0.7, 0.27, 1)
      n.t:SetText("Only 5 free slots left"); n.left = math.huge; n:SetAlpha(1); n:Show()
    end,
    hide = function() if wf then wf.banner.left = 0; wf.banner:Hide(); putBanner() end end },
  { key = "fbPoint", part = "fb", name = "Full bag helper", note = "With the look it has now it opens at your bags or the mouse. This place is for the look \"Window\"; the size is for all three.",
    noted = function() return L.c().fbLook ~= "window" end, frame = function() return fb end,
    show = function() L.hideHelper(); L.showHelper(true); place(fb, "fbPoint", -260, 60) end, hide = function() L.hideHelper() end },
  { key = "lfPoint", part = "lf", name = "\"Delete...\" button", off = function() return L.c().lfDo ~= "delete" end, note = "It sits by your bags now. Move it and it stays where you put it.",
    noted = function() return not L.c().lfPoint end, frame = function() return bin end,
    show = function() if not bin then buildBin() end; bin:SetText("Delete Chipped Claw x2  (+1)"); bin:SetWidth(210); bin:SetScale(size("lfPoint")); bin:ClearAllPoints(); if L.c().lfPoint then place(bin, "lfPoint") else bin:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 230) end; bin:Show() end,
    hide = function() if bin then bin:Hide(); bin.at = nil end end, reset = function() if bin then bin.at = nil end end },
  { key = "clPoint", part = "ds", name = "What could go", later = true, frame = function() return cl end,
    show = function() L.showClean() end, hide = function() if cl then cl:Hide() end end },
  { key = "cdPoint", part = "ip", name = "What is it for?", later = true, off = function() return not L.c().ipCard end, frame = function() return card end,
    show = function() local e = example()[2]; if card then card:Hide() end; L.showCard(e.r) end, hide = function() if card then card:Hide() end end },
}
L.sizeKey = function(key) return key:sub(1, 2) .. "Size" end
L.sizeOf = size
L.boxes = { box = box, button = roundButton }
