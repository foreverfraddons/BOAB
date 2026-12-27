-- B.O.A.B. - the layout of the loot windows (rev 58, user 2026-12-26: "Needs a edit layout button like ever arrow, including all the
-- loot based windows"). Settings > Looting > "Edit layout": every window stands there with an example in it and a box round it. Drag the
-- box to move it, its corner to resize it, click it for its choices. A small panel has the list, the grid and "Done".
-- The windows themselves: L.WINDOWS at the end of LootWindows.lua. A place is kept as { left, top } on the screen, a size as "..Size".
local _, own = ...
local S, K, L = own.S, own.K, own.Loot
if not (S and K and L and L.WINDOWS) then return end
local UI = own.UI or S.UI
local floor, max, min = math.floor, math.max, math.min
local clean, TH = K.clean, K.TH

local movers, panel, grid, back = {}, nil, nil, nil
local shown = {}                                       -- [key] = its box is up
local LO, HI = 0.6, 1.6
local TEAL, GOLD = { 0.31, 0.82, 0.77 }, { 0.94, 0.78, 0.35 }
local function isOff(e) return not L.c()[e.part] or e.off ~= nil and e.off() end

---------------------------------------------------------------------------
-- The grid: from the middle of the screen outwards, the two middle lines stronger
---------------------------------------------------------------------------
local function step() return max(8, min(64, tonumber(L.c().edStep) or 32)) end
local function drawGrid()
  if not grid then
    grid = CreateFrame("Frame", nil, UIParent); grid:SetAllPoints(UIParent); grid:SetFrameStrata("BACKGROUND"); grid.l = {}
  end
  for _, t in ipairs(grid.l) do t:Hide() end
  if not (L.editing and L.c().edGrid) then grid:Hide() return end
  local g, w, h, n = step(), UIParent:GetWidth(), UIParent:GetHeight(), 0
  local function line(up, off)
    n = n + 1
    local t = grid.l[n]
    if not t then t = grid:CreateTexture(nil, "BACKGROUND"); grid.l[n] = t end
    t:ClearAllPoints(); t:SetColorTexture(1, 1, 1, off == 0 and 0.32 or 0.1)
    if up then t:SetSize(1, h); t:SetPoint("TOP", UIParent, "TOP", off, 0) else t:SetSize(w, 1); t:SetPoint("LEFT", UIParent, "LEFT", 0, off) end
    t:Show()
  end
  for off = 0, w / 2, g do line(true, off); if off > 0 then line(true, -off) end end
  for off = 0, h / 2, g do line(false, off); if off > 0 then line(false, -off) end end
  grid:Show()
end
local function snap(v, mid)
  if not L.c().edSnap then return v end
  return mid + floor((v - mid) / step() + 0.5) * step()
end

---------------------------------------------------------------------------
-- The boxes. A box is as big as its window looks and isn't scaled itself; the window hangs on it meanwhile
---------------------------------------------------------------------------
local function extent(e)
  local f = e.frame()
  local w, h = f:GetWidth(), f:GetHeight()
  if e.size then w, h = e.size() end
  return w, h, e.top and e.top() or 0
end
local function paint(m)
  local e = m.e
  local s = L.sizeOf(e.key)
  local w, h, top = extent(e)
  local f = e.frame()
  m:SetSize(max(24, w * s), max(20, h * s))
  f:SetScale(s); f:ClearAllPoints(); f:SetPoint("TOPLEFT", m, "TOPLEFT", 0, -top)
  m.name:SetText(e.name .. (isOff(e) and "  |cff999999(switched off)|r" or "")); m.pct:SetText(floor(s * 100 + 0.5) .. "%")
end
-- the box round where its window is now
local function fit(m)
  local e = m.e
  local f = e.frame()
  local s = f:GetScale() or 1
  local _, _, top = extent(e)
  local l, t = f:GetLeft() or 100, f:GetTop() or 400
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * s, (t + top) * s)
  paint(m)
end
local function corner(m) return m:GetLeft() or 0, m:GetTop() or 0 end
-- kept: the window's own corner, as `place` in LootWindows.lua reads it
local function store(m, left, top)
  local e = m.e
  local _, _, up = extent(e)
  L.c()[e.key] = { left, top - up * L.sizeOf(e.key) }
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
  paint(m)
end
local function dropped(m)
  m:StopMovingOrSizing()
  if not (L.editing and m:IsShown()) then return end     -- (a fight began in the middle of a drag)
  local l, t = corner(m)
  if m.e.moved then m.e.moved() end
  store(m, snap(l, UIParent:GetWidth() / 2), snap(t, UIParent:GetHeight() / 2))
end
local function edge(m, col) for _, t in ipairs(m.edges) do t:SetColorTexture(col[1], col[2], col[3], 0.95) end end
local putUp
local function again(e)                                -- (another look: the example is made anew in the same place)
  local m = movers[e.key]
  local l, t = corner(m)
  e.hide(); e.show()
  if L.c()[e.key] then store(m, l, t) else fit(m) end
end
local LOOK = {
  lwPoint = { "lwLook", { "list", "List" }, { "cards", "Cards" }, { "tiles", "Tiles" } },
  rwPoint = { "rwLook", { "bars", "Bars" }, { "cards", "Cards" }, { "small", "Small" } },
}
local function menu(m)
  local e, c = m.e, L.c()
  local l = { { text = e.name, title = true } }
  local k = LOOK[e.key]
  if k then for i = 2, #k do l[#l + 1] = { text = k[i][2], checked = c[k[1]] == k[i][1], func = function() c[k[1]] = k[i][1]; again(e) end } end end
  if e.key == "rwPoint" then
    for _, g in ipairs({ { "down", "More rolls go down" }, { "up", "More rolls go up" }, { "side", "More rolls go beside" } }) do
      l[#l + 1] = { text = g[2], checked = c.rwGrow == g[1], func = function() c.rwGrow = g[1]; again(e) end }
    end
  end
  l[#l + 1] = { text = "Usual size", func = function() local x, y = corner(m); c[L.sizeKey(e.key)] = 1; if c[e.key] then store(m, x, y) else paint(m) end end }
  l[#l + 1] = { text = "Usual place and size", func = function() L.layoutReset(e) end }
  l[#l + 1] = { text = "All its settings...", func = function() back = e.part; L.layoutDone() end }
  l[#l + 1] = { text = "Hide it here", tip = "Only in this layout: click its name in the panel to bring it back.", func = function() putUp(e, false) end }
  UI:Menu(nil, l)
end
local function newMover(e)
  local m = CreateFrame("Button", "CC_BOABMover_" .. e.key, UIParent)
  m.e = e
  m:SetFrameStrata("FULLSCREEN"); m:SetMovable(true); m:SetClampedToScreen(true); m:EnableMouse(true); m:SetToplevel(true)
  if m.SetDontSavePosition then m:SetDontSavePosition(true) end
  m:RegisterForDrag("LeftButton"); m:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  m.fill = m:CreateTexture(nil, "BACKGROUND"); m.fill:SetAllPoints(); m.fill:SetColorTexture(TEAL[1], TEAL[2], TEAL[3], 0.08)
  m.edges = {}
  for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = m:CreateTexture(nil, "BORDER"); t:SetPoint(p[1]); t:SetPoint(p[2])
    if i <= 2 then t:SetHeight(2) else t:SetWidth(2) end
    m.edges[i] = t
  end
  edge(m, TEAL)
  m.name = m:CreateFontString(nil, "OVERLAY"); m.name:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE"); m.name:SetPoint("BOTTOMLEFT", m, "TOPLEFT", 1, 3)
  m.pct = m:CreateFontString(nil, "OVERLAY"); m.pct:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE"); m.pct:SetPoint("LEFT", m.name, "RIGHT", 6, 0); m.pct:SetTextColor(1, 0.85, 0.3)
  m:SetScript("OnDragStart", function(self) if not self.sizing then self:StartMoving() end end)
  m:SetScript("OnDragStop", dropped)
  m:SetScript("OnClick", function(self) self:Raise(); menu(self) end)
  m:SetScript("OnEnter", function(self)
    edge(self, GOLD)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(e.name, 1, 0.82, 0)
    GameTooltip:AddLine("Drag: move it", 1, 1, 1); GameTooltip:AddLine("Drag the corner: resize it", 1, 1, 1); GameTooltip:AddLine("Click: its choices", 1, 1, 1)
    if e.note and (not e.noted or e.noted()) then GameTooltip:AddLine(e.note, 0.7, 0.7, 0.7, true) end
    GameTooltip:Show()
  end)
  m:SetScript("OnLeave", function(self) edge(self, TEAL); GameTooltip:Hide() end)
  -- the corner: how far the mouse is from the upper left one decides the size (steps of 5 %); that one stays put
  local g = CreateFrame("Button", nil, m); m.grip = g
  g:SetSize(18, 18); g:SetPoint("BOTTOMRIGHT", 1, -1); g:SetFrameLevel((m:GetFrameLevel() or 1) + 5)
  g:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); g:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  local function far()
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    return math.sqrt((x / s - g.l) ^ 2 + (y / s - g.t) ^ 2)
  end
  g:SetScript("OnMouseDown", function(self)
    m.sizing = true
    self.l, self.t = corner(m)
    self.s0, self.d0 = L.sizeOf(e.key), 0
    self.d0 = max(20, far())
    self:SetScript("OnUpdate", function()
      local s = floor(max(LO, min(HI, self.s0 * far() / self.d0)) * 20 + 0.5) / 20
      if s ~= L.sizeOf(e.key) then
        L.c()[L.sizeKey(e.key)] = s
        -- (one that has no place of its own, as at the mouse, keeps none)
        if L.c()[e.key] or not (e.noted and e.noted()) then store(m, self.l, self.t) else paint(m) end
      end
    end)
  end)
  local function stop(self) self:SetScript("OnUpdate", nil); m.sizing = nil end
  g:SetScript("OnMouseUp", stop); g:SetScript("OnHide", stop)
  movers[e.key] = m
  return m
end
-- a window and its box, up or away
function putUp(e, on)
  local m = movers[e.key]
  shown[e.key] = on or nil
  if on then
    e.show()
    m = m or newMover(e)
    m:Show(); fit(m); m:Raise()
  elseif m then m:StopMovingOrSizing(); m:Hide(); e.hide() end
  if panel and panel.list then for _, b in ipairs(panel.list) do b.paint() end end
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------
local function build()
  panel = CreateFrame("Frame", "CC_BOABLayout", UIParent)
  panel:SetSize(420, 300); panel:SetPoint("BOTTOMLEFT", 20, 40); panel:SetFrameStrata("FULLSCREEN_DIALOG"); panel:SetMovable(true); panel:EnableMouse(true); panel:SetClampedToScreen(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", function(self) self:StartMoving() end); panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  local bg, line = L.boxes.box(panel, "fill", "BACKGROUND", -8, 8), L.boxes.box(panel, 2, "BORDER", 7, 8)
  local title = UI:Text(panel, "Edit layout: loot windows", "large"); title:SetPoint("TOP", 0, -14)
  local hint = UI:Text(panel, "Drag a box to move it, its corner to resize it. Click: choices.", "small", "CENTER"); hint:SetPoint("TOP", 0, -38); hint:SetWidth(390)
  -- the windows: click a name to see it or not
  panel.list = {}
  for i, e in ipairs(L.WINDOWS) do
    local b = L.boxes.button(panel, function() putUp(e, not shown[e.key]) end)
    b:SetSize(192, 24); b:SetPoint("TOPLEFT", 14 + (i - 1) % 2 * 200, -64 - floor((i - 1) / 2) * 28); b:SetText(e.name)
    function b.paint() local th = TH(); b:Paint(shown[e.key] and th.gold or th.muted) end
    UI:Tip(b, e.name, function() return { shown[e.key] and "Click: hide it here." or "Click: show it here.", isOff(e) and "It's switched off in the settings." or nil } end)
    b.e, panel.list[i] = e, b
  end
  local c = L.c()
  local y = -64 - math.ceil(#L.WINDOWS / 2) * 28 - 8
  panel.showGrid = UI:Check(panel, "Show grid", c.edGrid, function(v) L.c().edGrid = v and true or false; drawGrid() end); panel.showGrid:SetPoint("TOPLEFT", 16, y)
  panel.snap = UI:Check(panel, "Snap to grid", c.edSnap, function(v) L.c().edSnap = v and true or false end); panel.snap:SetPoint("TOPLEFT", 214, y)
  panel.step = UI:Slider(panel, 388, "Grid size", 8, 64, 4, step(), function(v) v = floor(v / 4 + 0.5) * 4; if v ~= L.c().edStep then L.c().edStep = v; drawGrid() end end, function(v) return floor(v + 0.5) .. " px" end)
  panel.step:SetPoint("TOPLEFT", 16, y - 28)
  panel.reset = L.boxes.button(panel, function() L.layoutReset() end); panel.reset:SetSize(192, 26); panel.reset:SetPoint("BOTTOMLEFT", 14, 14); panel.reset:SetText("Usual places and sizes")
  UI:Tip(panel.reset, "Usual places and sizes", "For all of them, also those you don't see here now.")
  panel.done = L.boxes.button(panel, function() L.layoutDone() end); panel.done:SetSize(192, 26); panel.done:SetPoint("BOTTOMRIGHT", -14, 14); panel.done:SetText("Done")
  function panel.paint()
    local th = TH()
    bg:SetVertexColor(th.bg[1], th.bg[2], th.bg[3], 0.97); line:SetVertexColor(th.gold[1], th.gold[2], th.gold[3], 1)
    title:SetTextColor(th.gold[1], th.gold[2], th.gold[3])
    panel.reset:Paint(th.muted); panel.done:Paint(th.gold)
    for _, b in ipairs(panel.list) do b.paint() end
  end
  if UISpecialFrames then tinsert(UISpecialFrames, "CC_BOABLayout") end
  panel:Hide()
  panel:SetScript("OnHide", function(self) if L.editing and not self:IsShown() then L.layoutDone() end end)      -- (Escape)
end

---------------------------------------------------------------------------
-- In and out
---------------------------------------------------------------------------
function L.layoutReset(only)
  for _, e in ipairs(L.WINDOWS) do
    if not only or only == e then
      local c = L.c()
      c[e.key], c[L.sizeKey(e.key)] = nil, 1
      if e.reset then e.reset() end
      if shown[e.key] then e.hide(); e.show(); fit(movers[e.key]) end
    end
  end
end
-- part: only the windows of that part to begin with
function L.layoutStart(part)
  if L.editing then return end
  if K.combat() then L.say("Not in a fight: try the layout again after it.") return end
  if L.open then L.say("Finish looting first, then try the layout again.") return end
  if L.rolling() then L.say("Finish rolling first, then try the layout again.") return end
  if not panel then build() end
  -- (from the settings: back to them afterwards)
  local D = S.BiBDrawer
  back = D and D.open and (part or true) or nil
  S:HideBiB()
  -- (the real ones away: a button that can delete something must never stand among the examples)
  for _, e in ipairs(L.WINDOWS) do e.hide() end
  L.editing = true
  for _, e in ipairs(L.WINDOWS) do
    local on = not isOff(e) and not e.later
    if part then on = e.part == part end
    putUp(e, on or false)
  end
  if not next(shown) then for _, e in ipairs(L.WINDOWS) do if not e.later then putUp(e, true) end end end
  panel.paint(); panel:Show(); drawGrid()
end
-- quiet: something is really going on (a fight, a body, a roll): no settings page afterwards
function L.layoutDone(quiet)
  if not L.editing then return end
  for _, e in ipairs(L.WINDOWS) do if shown[e.key] then putUp(e, false) end end
  L.editing = nil
  panel:Hide(); if grid then grid:Hide() end
  GameTooltip:Hide()
  if quiet ~= "fight" then L.drawBin() end               -- (after the fight it's drawn anyway)
  if L.c().wf then L.warnNow() end
  local to = back
  back = nil
  if not quiet and to and not K.combat() then
    S:ShowBiBOptions("Looting")
    local D = S.BiBDrawer
    if D and D.refresh and type(to) == "string" then D.lootPart = to; D.refresh() end
  end
end
S:On("PLAYER_REGEN_DISABLED", function() L.layoutDone("fight") end)
S:On("LOOT_READY", function() L.layoutDone(true) end)
S:On("START_LOOT_ROLL", function() L.layoutDone(true) end)
