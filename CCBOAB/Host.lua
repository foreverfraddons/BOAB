-- B.O.A.B. host: runs B.O.A.B. - Bag of All Bags inside Command Center when it is installed,
-- on its own otherwise (the Command Center module standard, claude/standalone-module-standard.md).
--
-- With Command Center: BOAB.lua runs inside Command Center's S exactly as it did when it lived
-- in its folder as BiB.lua (settings stay in CommandCenterDB.global: bib, bibBank; the tile,
-- Tools row, dock icon, Settings section, Guide chapter and /ccenter bib / boab / bank / gbank /
-- glog keep working).
-- On its own: this file builds the small part of Command Center it needs (events, messages,
-- saved settings in CCBOABDB, chat output, /boab, a minimap button with its own icon).
local ADDON, own = ...
own.ADDON = ADDON
own.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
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
  -- Command Center loaded first (OptionalDeps): run inside it
  own.S = CC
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
  if cmd == "bank" or cmd == "gbank" or cmd == "glog" then run(cmd, rest) return end
  if cmd == "minimap" then toggleMinimap() return end
  if cmd == "theme" then
    local t = rest:lower()
    if S.UI and type(S.UI.THEMES) == "table" and rawget(S.UI.THEMES, t) and t ~= "custom" then
      S.db.global.theme = t
      if S.UI.ApplyTheme then pcall(S.UI.ApplyTheme, S.UI) end
      S:Print("Theme: " .. S.UI.THEMES[t].name .. ".")
    else
      S:Print("Themes: horde, classic, fel.")
    end
    return
  end
  S:Print("Commands:")
  print("  |cffffff00/boab|r - open / close your bags")
  print("  |cffffff00/boab bank|r - your bank (and your other characters' banks), from anywhere")
  print("  |cffffff00/boab gbank|r - your guild bank, from anywhere")
  print("  |cffffff00/boab glog|r - the guild bank log")
  print("  |cffffff00/boab options|r - look, sorting, what to show, when it opens")
  print("  |cffffff00/boab on|r / |cffffff00off|r - use B.O.A.B. or the game's own bags")
  print("  |cffffff00/boab minimap|r - show / hide the minimap button")
  print("  |cffffff00/boab theme|r horde / classic / fel - window colours")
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
    if not (type(g.bib) == "table" and g.bib.on ~= nil) and S.SetBiBOn then pcall(S.SetBiBOn, S, true) end
  end
  S:Fire("LOGIN")
  pcall(makeMinimapButton)
end)
