-- B.O.A.B. host: runs B.O.A.B. - Bag of All Bags inside Command Center when it is installed,
-- on its own otherwise (the Command Center module standard, claude/standalone-module-standard.md).
--
-- With Command Center: BOAB.lua runs inside Command Center's S exactly as it did when it lived
-- in its folder as BiB.lua (its data - bib, bibBank - is in CCBOABDB.global either way since
-- rev 29, see "One home" below; the tile,
-- Tools row, dock icon, Settings section, Guide chapter and /ccenter bib / boab / bank / gbank /
-- glog keep working).
-- On its own: this file builds the small part of Command Center it needs (events, messages,
-- saved settings in CCBOABDB, chat output, /boab, a minimap button with its own icon).
local ADDON, own = ...
own.ADDON = ADDON
own.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
-- One home for B.O.A.B.'s data (rev 29): its settings (bib) and the banks / bags / gold it
-- remembers (bibBank) always live in CCBOABDB.global - with Command Center or without it.
-- Before rev 29 they lived in CommandCenterDB.global while Command Center ran and in
-- CCBOABDB.global when it didn't, so turning Command Center off on a character "lost" the
-- tracked items, boxes, currencies, titles and other characters (user, 2026-12-20). The first
-- time B.O.A.B. runs inside Command Center, Command Center's copy is merged in once (it is
-- left as it was). BOAB.lua reads own.store() (nil until CCBOABDB is loaded).
local function copy(v) if type(v) ~= "table" then return v end local c = {} for k, x in pairs(v) do c[k] = copy(x) end return c end
local function num(v) return tonumber(v) or 0 end
-- id lists (tracked items, currencies): keep dst's order, add src's missing ones
local function union(d, s)
  d = type(d) == "table" and d or {}
  if type(s) ~= "table" then return d end
  local have = {}
  for _, x in ipairs(d) do have[x] = true end
  for _, x in ipairs(s) do if not have[x] then have[x] = true; d[#d + 1] = x end end
  return d
end
-- box lists: same name = the same box (items joined); src's other boxes are added with new
-- ids (ctr.n = the shared box id counter); returns the list and src id -> dst id
local function mergeBoxes(d, s, ctr)
  d = type(d) == "table" and d or {}
  local map = {}
  if type(s) ~= "table" then return d, map end
  local byName = {}
  for _, bx in ipairs(d) do if type(bx) == "table" and bx.name then byName[tostring(bx.name):lower()] = bx end end
  for _, sb in ipairs(s) do
    if type(sb) == "table" then
      local db = sb.name and byName[tostring(sb.name):lower()]
      if db then
        db.items = type(db.items) == "table" and db.items or {}
        db.out = type(db.out) == "table" and db.out or {}
        for k, v in pairs(type(sb.items) == "table" and sb.items or {}) do if v and not db.out[k] then db.items[k] = true end end
        for k, v in pairs(type(sb.out) == "table" and sb.out or {}) do if v and not db.items[k] then db.out[k] = true end end
      else
        db = copy(sb); ctr.n = ctr.n + 1; db.id = ctr.n
        d[#d + 1] = db
        if db.name then byName[tostring(db.name):lower()] = db end
      end
      if sb.id ~= nil then map[sb.id] = db.id end
    end
  end
  return d, map
end
local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
local function fillMissing(d, s) for k, v in pairs(s) do if d[k] == nil then d[k] = copy(v) end end end
-- settings: dst keeps its own choices; where dst only has the default (B.O.A.B. fills every
-- default on its first run) and src made a choice, src's choice wins (review, rev 29)
local function takeChoices(d, s, def, skip)
  for k, v in pairs(s) do
    if not (skip and skip[k]) then
      if d[k] == nil then d[k] = copy(v)
      elseif def and def[k] ~= nil and same(d[k], def[k]) and not same(v, def[k]) then d[k] = copy(v) end
    end
  end
end
local function remap(list, map)
  if type(list) ~= "table" then return list end
  local o = {}
  for _, x in ipairs(list) do o[#o + 1] = (map[x] ~= nil) and map[x] or x end
  return o
end
-- one remembered bank / character / guild: the newer copy of each part wins
local function mergeRec(d, s)
  local hasMoneyAt = s.moneyAt ~= nil or d.moneyAt ~= nil
  if num(s.at) > num(d.at) then
    for k, v in pairs(s) do
      if k ~= "inv" and k ~= "class" and k ~= "rules" and not (hasMoneyAt and (k == "money" or k == "moneyAt")) then d[k] = copy(v) end
    end
  end
  if type(s.inv) == "table" and (type(d.inv) ~= "table" or num(s.inv.at) > num(d.inv.at)) then d.inv = copy(s.inv) end
  if hasMoneyAt and num(s.moneyAt) > num(d.moneyAt) then d.money, d.moneyAt = s.money, s.moneyAt end
  fillMissing(d, s)
end
function own.MergeStores(dst, src)
  if type(dst) ~= "table" or type(src) ~= "table" then return dst end
  local sb = src.bib
  if type(sb) == "table" then
    dst.bib = type(dst.bib) == "table" and dst.bib or {}
    local b = dst.bib
    -- the box id counter stays above every box id either copy has used
    local ctr = { n = math.max(num(b.bankBoxNext), num(sb.bankBoxNext)) }
    local function bump(list) for _, bx in ipairs(type(list) == "table" and list or {}) do if type(bx) == "table" then ctr.n = math.max(ctr.n, num(bx.id)) end end end
    for _, t in ipairs({ b, sb }) do
      bump(t.gbankBoxes); bump(t.bankBoxes)
      for _, r in pairs(type(t.charBank) == "table" and t.charBank or {}) do if type(r) == "table" then bump(r.boxes) end end
    end
    for k, v in pairs(sb) do
      if k == "charBank" and type(v) == "table" then
        b.charBank = type(b.charBank) == "table" and b.charBank or {}
        for key, r in pairs(v) do
          if type(r) == "table" then
            local d = b.charBank[key]
            local rv = type(r.view) == "table" and r.view or nil
            if type(d) ~= "table" then
              d = copy(r); b.charBank[key] = d
              local map
              d.boxes, map = mergeBoxes({}, r.boxes, ctr)
              if type(d.view) == "table" then
                d.view.tabOrder = remap(d.view.tabOrder, map)
                if d.view.tab ~= nil and map[d.view.tab] ~= nil then d.view.tab = map[d.view.tab] end
              end
            else
              d.track = union(d.track, r.track)
              d.currencies = union(d.currencies, r.currencies)
              local map
              d.boxes, map = mergeBoxes(d.boxes, r.boxes, ctr)
              d.view = type(d.view) == "table" and d.view or {}
              if rv then
                if d.view.tabOrder == nil and type(rv.tabOrder) == "table" then d.view.tabOrder = remap(rv.tabOrder, map) end
                takeChoices(d.view, rv, own.BiBBankDEF, { tab = true, tabOrder = true })
              end
              for rk, rvv in pairs(r) do if d[rk] == nil then d[rk] = copy(rvv) end end
            end
          end
        end
      elseif k == "gbankTrack" then b.gbankTrack = union(b.gbankTrack, v)
      elseif k == "gbankBoxes" then
        local gmap
        b.gbankBoxes, gmap = mergeBoxes(b.gbankBoxes, v, ctr)
        -- the guild bank's tab order / open tab follow the boxes' new ids
        local sv = type(sb.gbankView) == "table" and sb.gbankView or nil
        b.gbankView = type(b.gbankView) == "table" and b.gbankView or {}
        if sv then
          if b.gbankView.tabOrder == nil and type(sv.tabOrder) == "table" then b.gbankView.tabOrder = remap(sv.tabOrder, gmap) end
          if b.gbankView.tab == nil and sv.tab ~= nil then b.gbankView.tab = (gmap[sv.tab] ~= nil) and gmap[sv.tab] or sv.tab end
          takeChoices(b.gbankView, sv, own.BiBBankDEF, { tab = true, tabOrder = true })
        end
      elseif k == "gbankView" then
        -- (handled with gbankBoxes; only when the source has no guild boxes at all)
        if type(sb.gbankBoxes) ~= "table" then
          b.gbankView = type(b.gbankView) == "table" and b.gbankView or {}
          if type(v) == "table" then takeChoices(b.gbankView, v, own.BiBBankDEF) end
        end
      elseif k == "titles" and type(v) == "table" then
        b.titles = type(b.titles) == "table" and b.titles or {}
        for tk, tv in pairs(v) do
          if type(tv) == "table" and type(b.titles[tk]) == "table" then fillMissing(b.titles[tk], tv)
          elseif b.titles[tk] == nil then b.titles[tk] = copy(tv) end
        end
      elseif k ~= "bankBoxNext" then
        if b[k] == nil then b[k] = copy(v)
        else
          local def = own.BiBDEF
          if def and def[k] ~= nil and same(b[k], def[k]) and not same(v, def[k]) then b[k] = copy(v) end
        end
      end
    end
    b.bankBoxNext = ctr.n
  end
  local sk = src.bibBank
  if type(sk) == "table" then
    dst.bibBank = type(dst.bibBank) == "table" and dst.bibBank or {}
    local st = dst.bibBank
    for k, v in pairs(sk) do
      if (k == "chars" or k == "guilds") and type(v) == "table" then
        st[k] = type(st[k]) == "table" and st[k] or {}
        for key, r in pairs(v) do
          if type(r) == "table" then
            if type(st[k][key]) ~= "table" then st[k][key] = copy(r) else mergeRec(st[k][key], r) end
          end
        end
      elseif k == "account" and type(v) == "table" then
        if type(st.account) ~= "table" then st.account = copy(v) else mergeRec(st.account, v) end
      elseif st[k] == nil then st[k] = copy(v) end
    end
  end
  return dst
end
local store
own.store = function() return store end

local CC = _G.CommandCenter
if type(CC) == "table" and CC.RegisterTool and CC.On and CC.Listen then
  own.withCC = true
  if CC.ShowBiB then
    -- A Command Center that still has the bags built in (its toc lists BiB.lua, e.g. an older
    -- release reinstalled by the CurseForge app): step aside so only one copy runs.
    -- own.S stays nil, so BOAB.lua and the UI copy return at once.
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
      if CC.Print then CC:Print("B.O.A.B.: this Command Center still has the bags built in, so the CCBOAB folder stays off.") end
    end)
    return
  end
  -- Command Center loaded first (OptionalDeps): run inside it - B.O.A.B.'s data still lives
  -- in CCBOABDB (one home, rev 29), with Command Center's old copy merged in once
  own.S = CC
  local f = CreateFrame("Frame")
  f:RegisterEvent("ADDON_LOADED")
  f:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    CCBOABDB = type(CCBOABDB) == "table" and CCBOABDB or {}
    CCBOABDB.global = type(CCBOABDB.global) == "table" and CCBOABDB.global or {}
    local g = CCBOABDB.global
    local cg = CC.db and CC.db.global
    if not g.ccMerged and type(cg) == "table" then
      local ok, err = pcall(own.MergeStores, g, cg)
      if ok then g.ccMerged = (time and time()) or true elseif geterrorhandler then geterrorhandler()(err) end
    end
    store = g
    if own.SyncTheme then pcall(own.SyncTheme, true) end      -- fonts + colours of B.O.A.B.'s own UI kit
  end)
  return
end

-- On its own -----------------------------------------------------------------------------
local S = {}
own.S = S
_G.CCBOAB = S
S.name, S.standalone = "B.O.A.B.", true
S.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
  or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or "?"
S.ACCENT_HEX = "4fd1c5"

local ev, handlers, bus = CreateFrame("Frame"), {}, {}
S.eventFrame = ev
local function report(err) local h = geterrorhandler and geterrorhandler(); if h then h(err) else print(err) end end
S.report = report
function S:On(event, fn)
  if not handlers[event] then handlers[event] = {}; pcall(ev.RegisterEvent, ev, event) end
  table.insert(handlers[event], fn)
end
ev:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do local ok, err = pcall(list[i], event, ...); if not ok then report(err) end end
end)
function S:Listen(msg, fn) bus[msg] = bus[msg] or {}; table.insert(bus[msg], fn) end
function S:Fire(msg, ...) for _, fn in ipairs(bus[msg] or {}) do local ok, err = pcall(fn, ...); if not ok then report(err) end end end
function S.PerfWrap(_, fn) return fn end
function S:ModuleRev() end
function S:RegisterTool() return false end
function S:IsOfficer() return false end
function S:Print(msg)
  local f = DEFAULT_CHAT_FRAME or ChatFrame1
  if f then f:AddMessage("|cff" .. (S.ACCENT_HEX or "4fd1c5") .. "B.O.A.B.|r: " .. tostring(msg)) end
end
function S:Debug(...) if S.db and S.db.global.debug then S:Print("|cff888888" .. table.concat({ tostringall(...) }, " ") .. "|r") end end
function S.now() return (GetServerTime and GetServerTime()) or time() end
function S.Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
function S.Copy(t)
  if type(t) ~= "table" then return t end
  local o = {}
  for k, v in pairs(t) do o[k] = S.Copy(v) end
  return o
end
-- copies of the two Command Center helpers B.O.A.B. uses (Core.lua)
function S.Short(name)
  if not name then return nil end
  return (name:match("^([^-]+)")) or name
end
function S.ClassHex(classFile)
  local c = classFile and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[classFile]
  if not c then return "ffffff" end
  return string.format("%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
end

---------------------------------------------------------------------------
-- Saved settings: CCBOABDB.global (same keys it uses inside Command Center: bib, bibBank)
---------------------------------------------------------------------------
S.defaults = {
  font = "Friz Quadrata", fontSize = 12, scale = 1.0, theme = "horde", anim = "smooth", debug = false,
  minimap = { angle = 230, hide = false },
}
function S:InitDB()
  CCBOABDB = type(CCBOABDB) == "table" and CCBOABDB or {}
  local db = CCBOABDB
  db.global = db.global or {}
  for k, v in pairs(S.defaults) do if db.global[k] == nil then db.global[k] = S.Copy(v) end end
  S.db = db
  store = db.global
end

local function toggle() if S.ToggleBiB then S:ToggleBiB() end end
local function toggleMinimap()
  local m = S.db.global.minimap
  m.hide = not m.hide
  if S.MinimapButton then S.MinimapButton:SetShown(not m.hide) end
  S:Print("Minimap button " .. (m.hide and "hidden - type /boab minimap to bring it back." or "shown."))
end

---------------------------------------------------------------------------
-- Slash commands: /boab (also /bag... no - only /boab, to stay out of other bag addons' way)
---------------------------------------------------------------------------
S.commands = {}
function S:AddCommand(cmd, args, desc, fn) table.insert(S.commands, { cmd = cmd, args = args, desc = desc, fn = fn }) end
local function run(cmd, rest)
  for _, c in ipairs(S.commands) do if c.cmd == cmd then c.fn(rest or "") return true end end
end
SLASH_CCBOAB1 = "/boab"
SlashCmdList.CCBOAB = function(input)
  input = S.Trim(input)
  local cmd, rest = input:match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()
  if not S.db then return end
  if cmd == "" or cmd == "show" or cmd == "toggle" then toggle() return end
  if cmd == "on" then if S.SetBiBOn then S:SetBiBOn(true) end return end
  if cmd == "off" then if S.SetBiBOn then S:SetBiBOn(false) end return end
  if cmd == "options" or cmd == "settings" then if S.ShowBiBOptions then S:ShowBiBOptions() end return end
  if cmd == "bank" or cmd == "gbank" or cmd == "glog" or cmd == "setup" then run(cmd, rest) return end
  if cmd == "minimap" then toggleMinimap() return end
  if cmd == "theme" then
    local t = rest:lower()
    for _, x in ipairs(own.THEMES or {}) do
      if x[1] == t and S.BiBSetTheme then S.BiBSetTheme(t); S:Print("Theme: " .. x[2] .. ".") return end
    end
    S:Print("Themes: boab, ellesmere, horde, classic, fel, own. You can also pick one in the settings: Look.")
    return
  end
  S:Print("Commands:")
  print("  |cffffff00/boab|r - open / close your bags")
  print("  |cffffff00/boab bank|r - your bank (and your other characters' banks), from anywhere")
  print("  |cffffff00/boab gbank|r - your guild bank, from anywhere")
  print("  |cffffff00/boab glog|r - the guild bank log")
  print("  |cffffff00/boab setup|r - the setup guide: everything B.O.A.B. does, one step at a time")
  print("  |cffffff00/boab options|r - look, sorting, what to show, when it opens")
  print("  |cffffff00/boab on|r / |cffffff00off|r - use B.O.A.B. or the game's own bags")
  print("  |cffffff00/boab minimap|r - show / hide the minimap button")
  print("  |cffffff00/boab theme|r boab / ellesmere / horde / classic / fel / own - the look of every window")
end

---------------------------------------------------------------------------
-- Minimap button (its own coloured icon - inside Command Center the dock shows the gold glyph)
---------------------------------------------------------------------------
local function makeMinimapButton()
  if not Minimap or S.MinimapButton then return end
  local m = S.db.global.minimap
  local b = CreateFrame("Button", "CCBOAB_MinimapButton", Minimap)
  b:SetSize(31, 31); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  local bg = b:CreateTexture(nil, "BACKGROUND", nil, -1)
  bg:SetSize(22, 22); bg:SetPoint("CENTER", 0, 1)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  local icon = b:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20); icon:SetPoint("CENTER", 0, 1)
  icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\icon")
  icon:SetTexCoord(0.04, 0.96, 0.04, 0.96)
  local ring = b:CreateTexture(nil, "OVERLAY")
  ring:SetSize(53, 53); ring:SetPoint("TOPLEFT")
  ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local function place()
    local a = math.rad(m.angle or 230)
    local r = (Minimap:GetWidth() / 2) + 10
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
  end
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local sc = Minimap:GetEffectiveScale()
      m.angle = math.deg(math.atan2(cy / sc - my, cx / sc - mx))
      place()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" then
      local on = S.BiBIsOn and S:BiBIsOn()
      local items = {
        { text = "B.O.A.B. - Bag of All Bags", title = true },
        { text = "Use B.O.A.B. for my bags", checked = on and true or false, func = function() if S.SetBiBOn then S:SetBiBOn(not on) end end },
        { text = "Your bank", func = function() if S.ToggleBiBBank then S:ToggleBiBBank() end end },
        { text = "Guild bank", func = function() if S.ShowBiBGuildBank then S:ShowBiBGuildBank() end end },
        { text = "Options", func = function() if S.ShowBiBOptions then S:ShowBiBOptions() end end },
        { text = "Hide this button", func = toggleMinimap },
      }
      if S.UI and S.UI.Menu then S.UI:Menu(self, items) end
    else
      toggle()
    end
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("B.O.A.B. - Bag of All Bags", 0.88, 0.69, 0.29)
    GameTooltip:AddLine("Left-click: open / close your bags", 1, 1, 1)
    GameTooltip:AddLine("Right-click: bank, guild bank, options", 1, 1, 1)
    GameTooltip:AddLine("Drag: move this button", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  place()
  b:SetShown(not m.hide)
  S.MinimapButton = b
end

---------------------------------------------------------------------------
-- Lifecycle (the same messages Command Center fires)
---------------------------------------------------------------------------
S:On("ADDON_LOADED", function(_, name)
  if name ~= ADDON then return end
  S:InitDB()
  if S.UI and S.UI.ApplyTheme then pcall(S.UI.ApplyTheme, S.UI) end
  S:Fire("DB_READY")
end)
S:On("PLAYER_LOGIN", function()
  if not S.db then S:InitDB() end
  -- first login on its own: a bag addon you installed starts switched on
  local g = S.db.global
  if not g.boabAsked then
    g.boabAsked = true
    if (own.newBib or not (type(g.bib) == "table" and g.bib.on ~= nil)) and S.SetBiBOn then pcall(S.SetBiBOn, S, true) end
  end
  S:Fire("LOGIN")
  pcall(makeMinimapButton)
end)
