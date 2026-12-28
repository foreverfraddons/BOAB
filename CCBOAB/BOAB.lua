-- B.O.A.B. - Bag of All Bags (AddOns\CCBOAB since 2026-12-09: its own addon, runs inside Command
-- Center when that is installed - Host.lua). Was BiB, Built-in Bag (renamed 2026-12-07 - code, saved
-- settings, window names and S.BiB... functions keep the old name): optional. All your bags in one window - sorted, grouped into
-- sections, searchable and styled the way you like. When it's on it takes over the
-- game's bag windows (B / Shift-B, the bag buttons, vendors, mail, the bank...).
--
-- Item slots use the game's own bag-slot template, so clicking, right-click to use,
-- drag and drop, tooltips and selling all behave exactly like the game's bags - and
-- work in combat. Sorting only changes how the window shows them - nothing in your
-- real bags is moved.
local _, own = ...
local S = own.S          -- Command Center's S when it is installed, B.O.A.B.'s own otherwise (Host.lua)
if not S then return end  -- Host stepped aside (a Command Center that still has BiB.lua built in)
if S.ModuleRev then S:ModuleRev("BiB", 65) end
local UI = own.UI or S.UI                 -- B.O.A.B.'s own copy of the UI kit, inside Command Center too (rev 31)

local CC = C_Container
local HEAD, SEARCH_H, FOOT, BAGBAR_H, HDR_H = 26, 26, 24, 28, 15
local QMARK = "Interface\\Icons\\INV_Misc_QuestionMark"

-- B.O.A.B.'s data lives in CCBOABDB.global with or without Command Center (rev 29, Host.lua
-- own.store); Command Center's own global table only until CCBOABDB has loaded
local function G() return (own.store and own.store()) or S.db.global end
local function combat() return InCombatLockdown and InCombatLockdown() end
local function clean(v) if issecretvalue and issecretvalue(v) then return nil end return v end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
local DEF = {
  on = false,
  -- look
  cols = 12, size = 36, spacing = 4, pad = 10, gap = 10, scale = 1,
  bg = "theme", bgColor = { 0.06, 0.06, 0.07 }, texColor = { 0.5, 0.5, 0.5 }, bgAlpha = 0.94, edgeColor = { 0.32, 0.32, 0.36 }, edgeTheme = true,
  slot = "theme", slotColor = { 0.13, 0.13, 0.15 }, slotAlpha = 0.9, round = 0,
  -- sorting
  sortButton = false,                -- a button by the search box that sorts what you see (rev 41 / 48)
  overfill = false,                  -- Overfill Protection: no more ammo than the quiver has room for (rev 50)
  noSort = false,                    -- sorting off: items stay in your bags' own order, in any layout (rev 38 / 44)
  -- the search (rev 53): the bank's box, both boxes at once, keep the text, where the list looks, its buttons and size
  bankSearch = true, searchBoth = false, searchKeep = false, searchBank = true, searchAlts = true, searchAll = false,
  searchGuide = true, searchOrder = true, searchFrom = 2, searchRows = 10, searchDim = 0.7, searchGlow = 10,
  keepSecs = {},                     -- sorting off, in one grid: the sections that still show (rev 52)
  sort = "type", desc = false, group = true, flow = true, headers = true, split = false,
  empty = "one", reagentSplit = true, reagentColor = { 0.25, 0.75, 0.45 }, newFirst = true, junkLast = true, cats = {},
  -- show
  quality = true, ilvl = true, junk = true, newGlow = true, gold = true, free = true, bagBar = false,
  search = true, cool = true, questMark = true,
  -- behaviour
  hold = false, lock = false, autoJunk = false,
  openVendor = true, openMail = true, openBank = true, openAH = true, openTrade = true,
  bankMemory = true,                 -- remember the bank so it can be seen from anywhere
  bankWindow = true,                 -- at the banker: BiB's bank window instead of the game's
  bankBagRow = true,                 -- the bank's bag slots in the bank window, at the banker (rev 39)
  theme = "boab",                    -- the look of every B.O.A.B. window (rev 64, own.Look); "own" = these four, bgColor, edgeColor and slotColor
  ownAccent = { 0.863, 0.655, 0.498 }, ownText = { 0.95, 0.95, 0.95 },
  ellesmere = true,                  -- (before rev 64: with EllesmereUI running its look)
  hearth = "bar",                    -- the hearthstone's own button: bar (the active bar) / title / foot / tile / off
  emptyWith = "empty",               -- the section the free slots join ("empty" = a section of their own)
  headerFade = false,                -- section names only while the mouse is over their section
  barFloat = false, barFloatLock = false, barFloatSize = 1, barFloatRow = 12,     -- the active bar on the screen (rev 35)
  barFloatRows = 0,                  -- rows on the screen (0 = by tiles in a row)
  barBorder = 1, barBorderBuff = true,   -- its tiles' border in pixels (0 = none), coloured by the buff (rev 37)
  barAlertText = "all",              -- the buff's text: all (times, ON / OFF) / times / none
  barGlowStyle = "outer", barGlowWidth = 6, newGlowStyle = "full",     -- glows: outer / inner / both / full (over the icon)
  barRound = 0, barGap = 4,          -- the active bar's roundness and the space between its tiles (rev 36)
  barAlert = true, barAlertWhen = "always", barAlertGlow = "low", barAlertLow = 5, barAlertSound = "none",
  markBad = true, markKnown = true,  -- items you can't use / recipes you already know in red
  colors = {}, bright = {},          -- your own colours and brightness (Options > Colours); empty = the usual ones
  barTimers = "strip",               -- the active bar's buff times: strip (under the icon) / one (one number at a time) / wide (beside it)
}
own.BiBDEF = DEF                       -- for Host.lua's merge (rev 29): a default doesn't beat a choice
local function copy(v) if type(v) ~= "table" then return v end local c = {} for k, x in pairs(v) do c[k] = copy(x) end return c end
-- Every character has its own settings (rev 59, user 2026-12-27: "Bag settings should be per character."). cfg() stays the one
-- table everything reads and writes: G().bib, the set-up of the character you're on. Logging out puts it away under the character's
-- name in G().bibSets, logging in (the first cfg() of a session) takes that character's out again. A character without one is
-- new: it starts fresh, and Intro.lua walks it through everything (rev 60: "New characters should get a fresh set of settings and a
-- first time setup intro"); b.intro is the step it's at, nil once it's through. "Same set-up on all my characters" uses the set "*" for everybody.
-- SHARED stays in bib for all: what is kept by character anyway, the guild banks' set-up, what B.O.A.B. has learned, and counters.
do
  local SHARED = {}
  for k in ("activeBar bagSections charBank place gridAt bagSectionNext bankBoxNext gbankView gbankBoxes gbankTrack seen seenInit buffLasts "
    .. "shareAll shareFrom charBankMoved currMoved currencies bankView bankBoxes bankTrack"):gmatch("%S+") do SHARED[k] = true end
  local P = {}
  own.Sets = P
  -- (nil as long as the game doesn't know who you are)
  function P.me()
    -- (not under a wrong name: that would be a new character, and its fresh settings the real one's)
    local n, r = clean(UnitName and UnitName("player")), clean(GetRealmName and GetRealmName())
    if type(n) ~= "string" or n == "" or n == "Unknown" or n == UNKNOWNOBJECT or type(r) ~= "string" then return nil end
    if S.BiBCharKey then return S.BiBCharKey() end
    return n .. "-" .. r
  end
  -- the settings in it, without what is shared (your names for guild banks are, those for your bags and bank aren't)
  function P.of(b)
    local o = {}
    for k, v in pairs(b) do
      if k == "titles" and type(v) == "table" then o.titles = { bags = v.bags, bank = v.bank } elseif not SHARED[k] then o[k] = copy(v) end
    end
    return o
  end
  function P.put(b, set)
    local guild = type(b.titles) == "table" and b.titles.guild or nil
    local kot = type(b.loot) == "table" and b.loot.kotWas or nil
    for k in pairs(b) do if not SHARED[k] then b[k] = nil end end
    for k, v in pairs(P.of(set)) do b[k] = v end
    b.titles = type(b.titles) == "table" and b.titles or {}
    b.titles.guild = guild
    if kot and type(b.loot) ~= "table" then b.loot = {} end
    if type(b.loot) == "table" then b.loot.kotWas = kot end    -- (whether B.O.A.B. holds a switch of Keep or Toss down: true now, whoever's settings these are)
    for k, v in pairs(DEF) do if b[k] == nil then b[k] = copy(v) end end      -- (a set from before a setting was there)
  end
  -- every character B.O.A.B. has seen without a set of its own gets this one
  function P.give(b, set)
    local g, all = G(), P.all()
    for _, t in ipairs({ type(g.bibBank) == "table" and g.bibBank.chars or 0, b.bagSections or 0, b.charBank or 0, b.activeBar or 0, b.place or 0, b.gridAt or 0, g.lootAuto or 0 }) do
      for k in pairs(type(t) == "table" and t or {}) do
        if type(k) == "string" and k ~= "*" and k ~= "?" and k ~= "account" and not k:find("^guild:") and type(all[k]) ~= "table" then all[k] = P.of(set); all[k].intro = nil end
      end
    end
  end
  function P.all() local g = G(); g.bibSets = type(g.bibSets) == "table" and g.bibSets or {}; return g.bibSets end
  function P.load(b)
    local me = P.me()
    if not me then return end
    P.live = b
    local g = G()
    if type(g.bibSets) ~= "table" then
      -- the first time: every character known so far starts with the settings they had together
      local all = P.all()
      if next(b) ~= nil then
        P.give(b, b)
        if type(all[me]) ~= "table" then all[me] = P.of(b) end      -- (never noted, or really new: nobody can tell, so nothing is reset)
        if b.shareAll then all["*"] = P.of(b) end
      end
    end
    local set = P.all()[b.shareAll and "*" or me]
    if type(set) == "table" then P.put(b, set)
    elseif not b.shareAll then
      local on = b.on
      for _, x in pairs(P.all()) do if type(x) == "table" and x.on then on = true end end
      P.put(b, {})
      b.on, b.r44, b.r64, b.intro = on, true, true, "welcome"             -- (used on any other one: used here too)
    end
  end
  function P.save()
    local b, me = G().bib, P.me()
    if type(b) == "table" and P.live == b and me then
      local o = P.of(b)
      if b.shareAll then o.intro = nil end                   -- (the guide is one character's)
      P.all()[b.shareAll and "*" or me] = o
    end
  end
  S:On("PLAYER_LOGOUT", function() if S.db and own.store and own.store() then P.save() end end)
  function P.reload() if C_UI and C_UI.Reload then C_UI.Reload() elseif ReloadUI then ReloadUI() end end
  -- the characters whose settings you can take over: their keys, by name
  function P.others()
    local l, me = {}, P.me()
    for k, v in pairs(P.all()) do if k ~= "*" and k ~= me and type(v) == "table" then l[#l + 1] = k end end
    table.sort(l)
    return l
  end
  -- what isn't a setting but kept by character: copied too when it's ticked (user 2026-12-27: "Copy settings from.. didn't work": it
  -- had, but his bank tabs, active bar and tracked items stayed behind). own(key) = how many that character has
  local function rec(t, key) t = G().bib[t]; t = type(t) == "table" and t[key]; return type(t) == "table" and t or {} end
  local function many(t) local n = 0; for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end return n end
  P.PARTS = {
    { id = "secs", name = "Sections of its own", n = function(k) return many(rec("bagSections", k)) end },
    { id = "bar", name = "Active bar", n = function(k) return many(rec("activeBar", k)) end },
    { id = "bank", name = "Bank boxes, tabs and sorting", n = function(k) return many(rec("charBank", k).boxes) end,
      -- (the bank's own layout and sorting, once it isn't the usual one)
      more = function(k)
        local v, d = rec("charBank", k).view, own.BiBBankDEF or {}
        if type(v) ~= "table" then return false end
        -- (one that follows the bags still has these two of its own)
        for q, x in pairs(v) do if (not v.like or q == "noSort" or q == "free") and d[q] ~= nil and type(x) ~= "table" and x ~= d[q] and q ~= "tab" and q ~= "r44" then return true end end
        return false
      end },
    { id = "track", name = "Tracked items and currencies", n = function(k) local r = rec("charBank", k); return many(r.track) + many(r.currencies) end },
  }
  -- parts = { [id of PARTS] = true }: these are replaced by the other character's
  function P.take(key, parts)
    local b, set, me = G().bib, P.all()[key], P.me()
    if type(b) ~= "table" or type(set) ~= "table" or not me or key == me or b.shareAll then return end
    parts = parts or {}
    -- (whether this character uses B.O.A.B. at all stays, and what belongs to its own sections)
    local keep = copy({ on = b.on, order = b.order, emptyWith = b.emptyWith, keepSecs = b.keepSecs })
    P.put(b, set)
    b.on, b.intro = keep.on, nil
    if parts.secs then
      -- (new numbers: a section belongs to one character, and its number stands in these settings)
      local l, new = copy(rec("bagSections", key)), {}
      for _, x in ipairs(l) do
        if type(x) == "table" and x.id then
          b.bagSectionNext = (tonumber(b.bagSectionNext) or 0) + 1
          new[x.id] = "s" .. b.bagSectionNext; x.id = new[x.id]
        end
      end
      b.bagSections = type(b.bagSections) == "table" and b.bagSections or {}
      b.bagSections[me] = l
      if type(b.order) == "table" then for i, id in ipairs(b.order) do b.order[i] = new[id] or id end end
      b.emptyWith = new[b.emptyWith] or b.emptyWith
      if type(b.keepSecs) == "table" then
        local t = {}
        for id, v in pairs(b.keepSecs) do t[new[id] or id] = v end
        b.keepSecs = t
      end
      if type(b.gridAt) == "table" then b.gridAt[me] = nil end
    elseif P.PARTS[1].n(me) > 0 then b.order, b.emptyWith, b.keepSecs = keep.order, keep.emptyWith, keep.keepSecs
    else
      -- (no sections of its own here: the usual ones in the other's order, without the other's own)
      local not_ = {}
      for _, x in ipairs(rec("bagSections", key)) do if type(x) == "table" and x.id then not_[x.id] = true end end
      if type(b.order) == "table" then for i = #b.order, 1, -1 do if not_[b.order[i]] then table.remove(b.order, i) end end end
      if not_[b.emptyWith] then b.emptyWith = "empty" end
      if type(b.keepSecs) == "table" then for id in pairs(not_) do b.keepSecs[id] = nil end end
    end
    if parts.bar then
      b.activeBar = type(b.activeBar) == "table" and b.activeBar or {}
      b.activeBar[me] = copy(rec("activeBar", key))
    end
    if parts.bank or parts.track then
      if S.BiBPerChar then S.BiBPerChar(me) end             -- (its record is there)
      b.charBank = type(b.charBank) == "table" and b.charBank or {}
      local mine, theirs = type(b.charBank[me]) == "table" and b.charBank[me] or {}, copy(rec("charBank", key))
      b.charBank[me] = mine
      if parts.bank then
        mine.boxes, mine.view = theirs.boxes or {}, theirs.view or {}
        mine.view.tab = "main"
      end
      if parts.track then mine.track, mine.currencies = theirs.track or {}, theirs.currencies or {} end
    end
    local t = { "settings" }
    for _, x in ipairs(P.PARTS) do if parts[x.id] then t[#t + 1] = x.name:lower() end end
    G().bibTold = { me = me, from = key, what = table.concat(t, ", ") }      -- (said after the reload)
    P.reload()
  end
  S:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(4, function()
    local t = S.db and own.store and own.store() and G().bibTold
    if type(t) ~= "table" or t.me ~= P.me() then return end
    G().bibTold = nil
    S:Print("Copied from " .. (P.names()[t.from] or S.Short(tostring(t.from))) .. ": " .. t.what .. ".")
  end) end)
  -- the names, with the realm where two are the same
  function P.names()
    local n, out = { [S.Short(P.me() or "?")] = 1 }, {}
    for _, k in ipairs(P.others()) do n[S.Short(k)] = (n[S.Short(k)] or 0) + 1 end
    for _, k in ipairs(P.others()) do out[k] = n[S.Short(k)] > 1 and k or S.Short(k) end
    return out
  end
  function P.menu(anchor)
    local l, names = { { text = "Take over the settings of", title = true } }, P.names()
    for _, k in ipairs(P.others()) do l[#l + 1] = { text = names[k], func = function() P.ask(k) end } end
    if #l == 1 then l[2] = { text = "|cff888888No other character yet: log in on it once.|r", title = true } end
    (own.UI or S.UI):Menu(anchor, l)
  end
  function P.state(x, k) return x.n(k) .. (x.more and x.more(k) and "+" or "") end
  local win
  function P.ask(key)
    local UI, me = own.UI or S.UI, P.me()
    if not me then return end
    if not win then
      win = UI:Window("CC_BOABCopy", "Copy settings", 360, 300)
      win.text = UI:Text(win, ""); win.text:SetPoint("TOPLEFT", 18, -42); win.text:SetWidth(324); win.text:SetJustifyH("LEFT"); win.text:SetWordWrap(true)
      win.ticks = {}
      for i, x in ipairs(P.PARTS) do
        local c = UI:Check(win, x.name, false)
        c.note = UI:Text(win, "", "small"); c.note:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 26, 2); c.note:SetWidth(296); c.note:SetJustifyH("LEFT"); c.note:SetWordWrap(true)
        win.ticks[i] = c
      end
      win.yes = UI:PrimaryButton(win, "Copy, reload", 130, 26, function()
        local parts, now = {}, P.me()
        if G().bib.shareAll then win:Hide(); S:Print("Nothing copied: all your characters share one set-up now.") return end
        -- (something put on the bar or in the bank since it opened: ask again, with what's there now)
        for i, x in ipairs(P.PARTS) do if win.ticks[i].mine ~= P.state(x, now) then P.ask(win.key) return end end
        for i, x in ipairs(P.PARTS) do if win.ticks[i]:IsShown() and win.ticks[i]:GetChecked() then parts[x.id] = true end end
        win:Hide(); P.take(win.key, parts)
      end)
      win.yes:SetPoint("BOTTOMRIGHT", win, "BOTTOM", -6, 16)
      win.no = UI:Button(win, "Cancel", 130, 26, function() win:Hide() end); win.no:SetPoint("BOTTOMLEFT", win, "BOTTOM", 6, 16)
    end
    win.key = key
    local from, to = P.names()[key] or S.Short(key), S.Short(me)
    local any
    for _, x in ipairs(P.PARTS) do if P.state(x, key) ~= "0" or x.more and x.more(me) then any = true end end
    win.text:SetText("Give " .. to .. " the settings of " .. from .. ": look, layout, sorting, looting and everything else in the settings. " .. to .. "'s own ones are replaced." .. (P.PARTS[1].n(me) > 0 and P.PARTS[1].n(key) == 0 and " Its own sections and their order stay." or "") .. (any and "\n\nAlso copy:" or ""))
    local y = -42 - math.max(28, win.text:GetStringHeight() or 28) - 8
    for i, x in ipairs(P.PARTS) do
      local c, theirs, mine = win.ticks[i], x.n(key), x.n(me)
      local tm, mm = x.more and x.more(key), x.more and x.more(me)
      local on = theirs > 0 or tm or mm or false
      c.mine = P.state(x, me)
      c:SetShown(on); c.note:SetShown(on)
      if on then
        c:ClearAllPoints(); c:SetPoint("TOPLEFT", 18, y)
        c:SetChecked(mine == 0 and not mm)
        local a = from .. " has " .. (theirs > 0 and theirs .. (tm and " and its own sorting" or "") or tm and "its own sorting" or "the usual sorting")
        c.note:SetText((mine > 0 or mm) and "|cffffd27a" .. a .. ". Replaces " .. (mine > 0 and "the " .. mine .. (mm and " and the sorting " or " ") .. to .. " has" or to .. "'s own sorting") .. ".|r"
          or "|cff999999" .. a .. ", " .. to .. " has none.|r")
        y = y - 24 - math.max(14, c.note:GetStringHeight() or 14)
      end
    end
    win:SetHeight(-y + 58); win:Show(); win:Raise()
  end
end
local filled, filledAt                 -- (asked for a thousand times in one drawing: the defaults are looked through once a frame)
local function cfg()
  local g = G()
  if type(g.bib) ~= "table" then g.bib = {}; own.newBib = true end      -- (nothing there before: a first install, Host.lua switches it on)
  local b = g.bib
  if own.Sets.live ~= b and own.store and own.store() == g then own.Sets.load(b) end
  local now = GetTime()
  if filled ~= b or filledAt ~= now then
    for k, v in pairs(DEF) do if b[k] == nil then b[k] = copy(v) end end
    filled, filledAt = b, now
  end
  if not b.r64 then b.r64 = true; own.ThemeFrom(b, g) end
  if not b.r44 then
    -- rev 44: sorting off keeps the layout now. It used to drop the sections, and they came back with the sorting:
    -- groupWas does that for a set-up from then, until a layout is picked
    b.r44 = true
    if b.noSort and b.group and not b.split then b.group, b.groupWas = false, true end
  end
  if b.groupWas and not b.noSort then b.groupWas = nil; if not b.split then b.group = true end end
  if b.newFirst == false then b.newFirst = true; b.cats = type(b.cats) == "table" and b.cats or {}; b.cats.new = false end      -- (one tick for new items now)
  if b.junkLast == false then b.junkLast = true end
  if b.sort == "bag" then b.sort, b.noSort = "type", true end      -- (the "Bag order" sort: sorting off)
  return b
end
S.BiBConfig = cfg

function S:BiBIsOn() return S.db ~= nil and cfg().on == true end

---------------------------------------------------------------------------
-- The look (rev 64, user 2026-12-27: "The ellesmere look baelgore uses is supposed to be the main look of boab, also there is not
-- theme selector in the look settings and my own colors only affects inside the bag"). cfg().theme, for every B.O.A.B. window and
-- everything in them (own.Theme is what B.O.A.B.'s UI kit draws with, UI.lua):
--   "boab"       the main look, with or without EllesmereUI: dark flat panels, soft bronze, zoomed icons
--   "ellesmere"  the same, but following EllesmereUI's own accent and panel colour while it runs
--   "horde", "classic", "fel"   the kit's own themes
--   "own"        your own colours: bgColor, edgeColor, slotColor, ownAccent, ownText
-- The first two and your own colours are "flat": thin accent line under the title, white titles, EllesmereUI's font if it's there.
---------------------------------------------------------------------------
own.THEMES = { { "boab", "B.O.A.B." }, { "ellesmere", "EllesmereUI" }, { "horde", "Horde" }, { "classic", "Classic" }, { "fel", "Fel" }, { "own", "My own colours" } }
local function eui()
  if rawget(_G, "EUI_CLIENT_BLOCKED") then return nil end
  local e = rawget(_G, "EllesmereUI")
  return type(e) == "table" and e or nil
end
local BRONZE, DARK = { 0.863, 0.655, 0.498 }, { 0.069, 0.058, 0.047 }
local function flatTheme(key, name, bg, acc, x)
  -- (a bright background gets darker panels instead of brighter ones)
  local way = bg[1] * 0.3 + bg[2] * 0.6 + bg[3] * 0.1 > 0.6 and -1 or 1
  local function up(v) local o = {}; for i = 1, 3 do o[i] = math.max(0, math.min(1, bg[i] + v * way)) end return o end
  local function mix(p, q, v) return { p[1] + (q[1] - p[1]) * v, p[2] + (q[2] - p[2]) * v, p[3] + (q[3] - p[3]) * v } end
  local t = { key = key, name = name, flat = true }
  t.bg, t.panel, t.panel2 = { bg[1], bg[2], bg[3] }, up(0.03), up(0.06)
  t.head1, t.head2 = up(0.035), { bg[1], bg[2], bg[3] }
  t.edge, t.field = x and x.edge or { 0.2, 0.2, 0.2 }, x and x.field or { 0.1, 0.1, 0.1 }
  t.line = x and mix(t.edge, bg, 0.4) or { 0.14, 0.14, 0.14 }
  t.gold, t.live = { acc[1], acc[2], acc[3] }, { acc[1], acc[2], acc[3] }
  t.ribbon = { acc[1] * 0.45, acc[2] * 0.45, acc[3] * 0.45 }
  t.text = x and x.text or { 0.95, 0.95, 0.95 }
  t.muted = x and mix(t.text, bg, 0.38) or { 0.62, 0.62, 0.62 }
  return t
end
local function kitTheme(id) return type(UI.THEMES) == "table" and id and id ~= "custom" and rawget(UI.THEMES, id) or nil end
-- any of the themes, for the tiles in the settings too. Asked for every slot: a new table only when a number changed
do
local made = {}                                        -- [theme] = { the numbers it's made of, t = the theme }
local NONE, now = {}, {}
local function three(at, t, d)
  t = type(t) == "table" and t or NONE
  for i = 1, 3 do now[at + i] = tonumber(t[i]) or d[i] end
end
local GREY, FIELD, WHITE = { 0.2, 0.2, 0.2 }, { 0.1, 0.1, 0.1 }, { 0.95, 0.95, 0.95 }
function own.Look(id)
  local kit = (id == "horde" or id == "classic" or id == "fel") and kitTheme(id)
  if kit then return kit end
  local e = id == "ellesmere" and eui()
  if id ~= "own" and not e then
    if not made.boab then made.boab = { t = flatTheme("boab", "B.O.A.B.", DARK, BRONZE) } end
    return made.boab.t
  end
  local n = 6
  if e then
    local a, d = type(e.ELLESMERE_GREEN) == "table" and e.ELLESMERE_GREEN or NONE, type(e.DARK_BG) == "table" and e.DARK_BG or NONE
    now[1], now[2], now[3] = tonumber(d.r) or DARK[1], tonumber(d.g) or DARK[2], tonumber(d.b) or DARK[3]
    now[4], now[5], now[6] = tonumber(a.r) or BRONZE[1], tonumber(a.g) or BRONZE[2], tonumber(a.b) or BRONZE[3]
  else
    local c = cfg()
    n = 15
    three(0, c.bgColor, DARK); three(3, c.ownAccent, BRONZE); three(6, c.edgeColor, GREY); three(9, c.slotColor, FIELD); three(12, c.ownText, WHITE)
  end
  local m = made[id]
  if m then
    local same = true
    for i = 1, n do if m[i] ~= now[i] then same = false; break end end
    if same then return m.t end
  end
  m = {}
  for i = 1, n do m[i] = now[i] end
  local function at(i) return { m[i + 1], m[i + 2], m[i + 3] } end
  m.t = flatTheme(id, e and "EllesmereUI" or "My own colours", at(0), at(3), not e and { edge = at(6), field = at(9), text = at(12) } or nil)
  made[id] = m
  return m.t
end
end
local function themeId()
  local id = S.db and cfg().theme or "boab"
  for _, t in ipairs(own.THEMES) do if t[1] == id then return id end end
  return "boab"
end
own.ThemeId = themeId
local function TH() return own.Look(themeId()) end
-- EllesmereUI's font with the flat looks: while it runs, or from its folder when it's only switched off. nil: the usual fonts
local EFONT, fontAt = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\EUI Highway.ttf", nil
local function euiFont()
  if not TH().flat then return nil end
  local e = eui()
  if e and type(e.EXPRESSWAY) == "string" and e.EXPRESSWAY ~= "" then return e.EXPRESSWAY end
  if fontAt == nil then
    local loc = GetLocale and GetLocale() or "enUS"
    -- (it has no letters for these)
    fontAt = not (loc == "ruRU" or loc == "koKR" or loc:find("^zh")) and UI.FontWorks ~= nil and UI:FontWorks(EFONT) and EFONT or false
  end
  return fontAt or nil
end
S.BiBTheme = TH
own.Theme, own.Font = TH, euiFont
-- your own bright background: item names, prices and white words get dark enough to read on it
function own.Bright() local b = TH(); if not b.flat then return false end b = b.bg; return b[1] * 0.3 + b[2] * 0.6 + b[3] * 0.1 > 0.5 end
function own.Ink(r, g, b)
  if not own.Bright() then return r, g, b end
  local l = r * 0.3 + g * 0.6 + b * 0.1
  if l <= 0.35 then return r, g, b end
  l = 0.3 / l
  return r * l, g * l, b * l
end
function own.InkText(s) return own.Bright() and type(s) == "string" and (s:gsub("|cffffffff", "|cff141414")) or s end
-- a set-up from before: its own colours stay its own, a theme picked with /boab theme stays, everything else gets the main look
function own.ThemeFrom(c, g)
  local ok, there = pcall(function() return eui() ~= nil or C_AddOns.DoesAddOnExist("EllesmereUI") end)
  there = ok and there
  local ok2, runs = pcall(function() return eui() ~= nil or (there and C_AddOns.GetAddOnEnableState("EllesmereUI", UnitName("player")) > 0) end)
  runs = ok2 and runs
  local kitNow = UI:BaseTheme()
  -- what the windows looked like until now
  local th = c.ellesmere ~= false and runs and own.Look("ellesmere") or kitNow
  local saved = type(c.ownLook) == "table" and c.ownLook
  local off = c.ownStyle == false
  local colours = c.bg ~= "theme" or c.slot ~= "theme" or c.edgeTheme == false
  local function colour(bg, slot, edgeTheme)
    c.ownAccent, c.ownText = copy(th.gold), copy(th.text)
    c.slotAlpha = slot == "custom" and c.slotAlpha or 0.85
    if bg ~= "solid" then
      -- (a texture has a tint of its own now; the windows keep the background they had)
      if bg ~= "theme" then c.texColor = copy(c.bgColor) end
      c.bgColor = copy(th.bg)
    end
    if edgeTheme ~= false then c.edgeColor = copy(th.edge) end
    if slot ~= "custom" then c.slotColor = copy(th.field) end
    local b = c.bgColor
    if b[1] * 0.3 + b[2] * 0.6 + b[3] * 0.1 > 0.5 then            -- (it's behind every text now: dark ones on a bright one)
      c.ownText = { 0.08, 0.08, 0.08 }
      c.ownAccent = { th.gold[1] * 0.5, th.gold[2] * 0.5, th.gold[3] * 0.5 }
    end
    c.bg, c.slot = bg == "solid" and "theme" or bg, slot == "custom" and "theme" or slot
    c.ownSet = true
    if runs and not eui() then c.accentLater = true end      -- (it loads after B.O.A.B.)
  end
  if not off and colours then
    colour(c.bg, c.slot, c.edgeTheme)
    c.theme = "own"
  else
    -- (own colours put away with "Match my UI": still there under "My own colours")
    if saved then colour(saved.bg or "theme", saved.slot or "theme", saved.edgeTheme)
    else c.bg, c.slot = "theme", "theme" end
    local kit = kitTheme(kitNow.key) and kitNow.key or nil      -- (by name: Command Center has its own copy of them)
    if c.ellesmere == false and there then
      -- EllesmereUI's look switched off: the theme they saw stays
      if kit then c.theme = kit
      else
        c.theme = "own"
        if not c.ownSet then colour("theme", "theme", true) end
      end
    else
      c.theme = (kit == "classic" or kit == "fel") and not there and kit or "boab"
    end
  end
  c.ownStyle, c.ownLook, c.edgeTheme = nil, nil, true
end
-- EllesmereUI was still to load when the colours were taken over: its accent, unless you picked another meanwhile
S:On("PLAYER_LOGIN", function()
  C_Timer.After(1, function()
    local c = S.db and cfg()
    if not c or not c.accentLater then return end
    c.accentLater = nil
    local a = c.ownAccent
    if not eui() or type(a) ~= "table" then return end
    for i = 1, 3 do if a[i] ~= BRONZE[i] then return end end
    c.ownAccent = copy(own.Look("ellesmere").gold)
    own.SyncTheme()
  end)
end)
-- pick one. Your own colours begin with the ones you see now, the first time
function S.BiBSetTheme(id)
  local c = cfg()
  if id == themeId() then return end
  if id == "own" and not c.ownSet then
    local th = TH()
    c.bgColor, c.edgeColor, c.slotColor, c.ownAccent, c.ownText = copy(th.bg), copy(th.edge), copy(th.field), copy(th.gold), copy(th.text)
    c.ownSet, c.slotAlpha = true, 0.85
  end
  c.theme = id
  S.BiBRestyle()
end
-- every B.O.A.B. window (UI:Window calls this): the header band, the accent line under it with
-- EllesmereUI's look, and the title - white with that look, the theme's gold without
function own.StyleWindow(w)
  if not w or w.bibStyled then return end
  w.bibStyled = true
  -- set on the header, so it replaces the kit's own header skin (which paints the line in the edge colour)
  if w.header then
    UI:Skin(w.header, function(self, th)
      UI:Gradient(self, "VERTICAL", th.head2[1], th.head2[2], th.head2[3], 1, th.head1[1], th.head1[2], th.head1[3], 1)
      if w.headCap then for _, k in ipairs({ "TL", "T", "TR" }) do if w.headCap[k] then w.headCap[k]:SetVertexColor(th.head1[1], th.head1[2], th.head1[3]) end end end
      if w.headLine then
        if th.flat then w.headLine:SetColorTexture(th.gold[1], th.gold[2], th.gold[3], 0.8) else w.headLine:SetColorTexture(th.edge[1], th.edge[2], th.edge[3], 1) end
      end
      if w.title then local c = th.flat and th.text or th.gold; w.title:SetTextColor(c[1], c[2], c[3]) end
    end)
  end
end
-- put the current look on everything when it changed: Command Center's (or /boab) theme, custom
-- fonts or size, EllesmereUI's accent, or the theme picked here. Cheap when nothing changed.
local lastLook, lookQueued
local function lookKey()
  local th, t = TH(), {}
  for _, k in ipairs({ "gold", "bg", "panel", "panel2", "edge", "text", "muted", "field", "head1", "head2", "ribbon", "line" }) do
    local c = th[k]
    t[#t + 1] = c and string.format("%.3f,%.3f,%.3f", c[1], c[2], c[3]) or "-"
  end
  local g = S.db.global
  local kit = own.withCC and S.UI or UI                -- the font files too: SharedMedia fonts can arrive late
  t[#t + 1] = table.concat({ tostring(euiFont()), tostring(g.font), tostring(g.fontSize),
    tostring(type(kit.fonts) == "table" and kit.fonts[g.font or ""]), tostring(kit.HEAD), tostring(kit.BOLD) }, "|")
  return table.concat(t, ";")
end
function own.SyncTheme(force)
  if not own.UI or not S.db or (own.store and not own.store()) then return false end
  local k = lookKey()
  if k == lastLook and not force then return false end
  local first = lastLook == nil
  lastLook = k
  own.UI:ApplyTheme()
  -- slots, section names and bank boxes are painted by the layouts: do those again too
  if not force and not first and not lookQueued then
    lookQueued = true
    C_Timer.After(0, own.LookRefresh)
  end
  return true
end
-- (never in combat: slot buttons can't be laid out then - PLAYER_REGEN_ENABLED does it)
function own.LookRefresh()
  if not lookQueued or combat() then return end
  lookQueued = false
  if S.BiBHearth then S.BiBHearth.floatDraw() end
  if S.RefreshBiB then S:RefreshBiB(true) end
  if S.RefreshBiBBank then S:RefreshBiBBank() end
  if own.Loot and own.Loot.redraw then own.Loot.redraw() end      -- (the loot windows paint their rows when they're drawn)
end
S:On("PLAYER_REGEN_ENABLED", function() own.LookRefresh() end)
S.BiBRestyle = function()
  own.SyncTheme(true)
  if S.BiBHearth then S.BiBHearth.floatDraw() end
  if S.RefreshBiB then S:RefreshBiB(true) end
  if S.RefreshBiBBank then S:RefreshBiBBank() end
  if own.Loot and own.Loot.redraw then own.Loot.redraw() end
end
-- Command Center's theme / font changed while B.O.A.B. is open
if own.withCC and own.UI and S.UI and S.UI.ApplyTheme and hooksecurefunc then
  hooksecurefunc(S.UI, "ApplyTheme", function()
    own.SyncTheme()
  end)
end

---------------------------------------------------------------------------
-- Reading the bags
---------------------------------------------------------------------------
local function numSlots(bag)
  local ok, n = pcall(function()
    return (CC and CC.GetContainerNumSlots and CC.GetContainerNumSlots(bag)) or (GetContainerNumSlots and GetContainerNumSlots(bag)) or 0
  end)
  return ok and tonumber(clean(n)) or 0
end
local function bagFamily(bag)
  local ok, _, fam = pcall(function()
    if CC and CC.GetContainerNumFreeSlots then return CC.GetContainerNumFreeSlots(bag) end
    if GetContainerNumFreeSlots then return GetContainerNumFreeSlots(bag) end
    return 0, 0
  end)
  return ok and tonumber(clean(fam)) or 0
end
local function bagList()
  local out = {}
  local n = tonumber(NUM_BAG_SLOTS) or 4
  for b = 0, n do out[#out + 1] = b end
  local rb = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
  if rb and rb > n and numSlots(rb) > 0 then out[#out + 1] = rb end
  return out
end
S.BiBBags = bagList

local function slotInfo(bag, slot)
  local ok, r = pcall(function()
    if CC and CC.GetContainerItemInfo then
      local i = CC.GetContainerItemInfo(bag, slot)
      if type(i) ~= "table" then return nil end
      return { icon = clean(i.iconFileID), count = clean(i.stackCount), locked = clean(i.isLocked), quality = clean(i.quality),
        link = clean(i.hyperlink), id = clean(i.itemID), bound = clean(i.isBound), noValue = clean(i.hasNoValue), lootable = clean(i.hasLoot) }
    elseif GetContainerItemInfo then
      local tex, count, locked, quality, _, lootable, link, _, noValue, id = GetContainerItemInfo(bag, slot)
      if not tex then return nil end
      return { icon = tex, count = count, locked = locked, quality = quality, link = link, id = id, noValue = noValue, lootable = lootable }
    end
  end)
  if ok then return r end
end
local function pickup(bag, slot)
  if CC and CC.PickupContainerItem then CC.PickupContainerItem(bag, slot) elseif PickupContainerItem then PickupContainerItem(bag, slot) end
end
local function isNew(bag, slot)
  local ok, v = pcall(function() return C_NewItems and C_NewItems.IsNewItem and C_NewItems.IsNewItem(bag, slot) end)
  return ok and clean(v) and true or false
end
local function questInfo(bag, slot)
  local ok, q, qid, active = pcall(function()
    if CC and CC.GetContainerItemQuestInfo then
      local t = CC.GetContainerItemQuestInfo(bag, slot)
      if type(t) == "table" then return t.isQuestItem, t.questID, t.isActive end
    elseif GetContainerItemQuestInfo then return GetContainerItemQuestInfo(bag, slot) end
  end)
  if not ok then return false end
  return (clean(q) or clean(qid)) and true or false, clean(qid) and not clean(active)
end

local GII = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GIII = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GDIL = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
local missing = false            -- some item info wasn't loaded yet (refresh when it arrives)
local function itemData(r)
  local ok, name, _, _, ilvl, _, typ, sub, maxStack, equipLoc, _, price, classID, subID = pcall(GII, r.link or r.id)
  if not ok or not name then
    missing = true
    if C_Item and C_Item.RequestLoadItemDataByID and r.id then pcall(C_Item.RequestLoadItemDataByID, r.id) end
    ok = false
  end
  if ok then
    r.name, r.ilvl, r.typ, r.sub, r.maxStack, r.equipLoc, r.price, r.classID, r.subID = name, ilvl, typ, sub, maxStack, equipLoc, price, classID, subID
  end
  if (not r.classID) and GIII then
    local ok2, _, t2, s2, el, _, c, sc = pcall(GIII, r.link or r.id)
    if ok2 then r.typ = r.typ or t2; r.sub = r.sub or s2; r.equipLoc = r.equipLoc or el; r.classID = c; r.subID = sc end
  end
  if GDIL and r.link and (r.classID == 2 or r.classID == 4) then
    local ok3, v = pcall(GDIL, r.link); if ok3 and tonumber(v) then r.ilvl = v end
  end
end

---------------------------------------------------------------------------
-- Sections and sorting
---------------------------------------------------------------------------
local CATS = {
  { id = "new", name = "New items", tip = "Things you just picked up." },
  { id = "class", name = "Class items", tip = "Your class's reagents and tools (soul shards, totems, poisons, symbols...) and items only your class can use - in a box with your class colour." },
  { id = "equip", name = "Equipment", tip = "Weapons and armour you can wear." },
  { id = "cons", name = "Consumables", tip = "Food, drink, potions, scrolls, bandages..." },
  { id = "quest", name = "Quest items" },
  { id = "trade", name = "Trade goods", tip = "Crafting materials and reagents." },
  { id = "recipe", name = "Recipes" },
  { id = "gem", name = "Gems & enchants", tip = "Gems, item enhancements and glyphs." },
  { id = "bags", name = "Bags & ammo", tip = "Bags, quivers, ammo pouches and ammunition." },
  { id = "misc", name = "Everything else" },
  { id = "junk", name = "Junk", tip = "Grey items - sell them." },
}
local CAT_RANK, CAT_NAME = {}, {}
for i, c in ipairs(CATS) do CAT_RANK[c.id] = i; CAT_NAME[c.id] = c.name end
CAT_RANK.empty = 99; CAT_NAME.empty = "Free slots"

-- your own sections (rev 35): CS.list() = this character's, each like a bank box: { id = "s1", name,
-- color, border, rule, text, items, out }. The rest of CS is with the bank's boxes (same fill rules).
local CS = {}
S.BiBSec = CS
local NO_SECS, secOk = {}, setmetatable({}, { __mode = "k" })
-- one set-up for all your characters (rev 35): sections, active bar, bank boxes and sorting, tracked items
-- and currencies are then kept under "*" instead of the character's name, and since rev 59 every setting is
-- too (own.Sets). Every character's own set-up stays saved. (Not the warband bank's and the guild banks': never per character.)
function S.BiBShareKey(key)
  if key and key ~= "account" and cfg().shareAll and not key:find("^guild:") then return "*" end
  return key
end
function S.BiBSetShare(on)
  local c, me = cfg(), S.BiBCharKey and S.BiBCharKey()
  on = on and true or nil
  if not me or c.shareAll == on then return end
  if S.BiBPerChar then S.BiBPerChar(me) end                -- (there before it's copied)
  -- on: this character's set-up is the one for all. Off: the character it came from keeps it as it is now,
  -- every other one gets its own back (one without any, made meanwhile, keeps the shared one too).
  for _, k in ipairs({ "activeBar", "bagSections", "charBank" }) do
    local t = type(c[k]) == "table" and c[k] or {}
    c[k] = t
    if on then t["*"] = type(t[me]) == "table" and copy(t[me]) or nil
    else
      if type(t["*"]) == "table" then
        if type(t[me]) ~= "table" then t[me] = copy(t["*"]) end
        if c.shareFrom then t[c.shareFrom] = copy(t["*"]) end
      end
      t["*"] = nil
    end
  end
  -- the settings the same way. True when this character's own ones came back: they need a /reload to show everywhere
  local P, back = own.Sets, false
  local all = P.all()
  if on then c.intro = nil; all[me] = P.of(c)
  else
    -- (characters first played while it was shared keep the shared one, not whatever is played next)
    local had = type(all[me]) == "table"
    P.give(c, c)
    if c.shareFrom and c.shareFrom ~= me then
      all[c.shareFrom] = P.of(c)
      if had then P.put(c, all[me]); back = true end
    end
    all["*"] = nil
  end
  c.shareAll, c.shareFrom = on, on and me or nil
  if back then return true end                             -- (nothing is drawn with half of it: the reload does that)
  wipe(secOk)
  S.BiBOrderChanged()
  if S.BiBHearth then S.BiBHearth.floatDraw(); if S.BiBHearth.drawSetup then S.BiBHearth.drawSetup() end end
  if S.BiBUpdateCurrencies then S.BiBUpdateCurrencies() end
  return back
end
function CS.list()
  local key = S.BiBShareKey(CS.view or (S.BiBCharKey and S.BiBCharKey()))
  local all = cfg().bagSections
  local l = key and type(all) == "table" and all[key]
  if type(l) ~= "table" then return NO_SECS end
  if not secOk[l] then
    secOk[l] = true
    for i = #l, 1, -1 do if type(l[i]) ~= "table" or type(l[i].id) ~= "string" then table.remove(l, i) end end
    for _, x in ipairs(l) do
      x.name = type(x.name) == "string" and x.name or "Section"
      x.items = type(x.items) == "table" and x.items or {}
      -- (a dial you had moved and then gave another look: it stays where that look was; x.any: placed since rev 53)
      if x.at and not x.any then if x.look == "dial" then x.any = true else x.at = nil end end
      x.out = type(x.out) == "table" and x.out or {}
      x.color = type(x.color) == "table" and tonumber(x.color[3]) and x.color or { 0.9, 0.75, 0.3 }
      if x.bag and not (type(x.bag) == "string" and x.bag:find("^[fb]%d+$")) then x.bag = nil end       -- (a box for one of your bags, rev 45)
      CAT_NAME[x.id] = x.name
    end
  end
  return l
end
function CS.byId(id) for _, x in ipairs(CS.list()) do if x.id == id then return x end end end
function CS.of(r)
  local l = CS.list()
  if #l > 0 and S.BiBBoxOf then return S.BiBBoxOf(r, l) end
end
-- save a section order; sections of your other characters keep their place in it
function S.BiBSaveOrder(ord)
  local c = cfg()
  local out, has, theirs = {}, {}, {}
  for i, id in ipairs(ord) do out[i] = id; has[id] = true end
  for _, l in pairs(type(c.bagSections) == "table" and c.bagSections or {}) do
    if type(l) == "table" then for _, x in ipairs(l) do if type(x) == "table" and x.id then theirs[x.id] = true end end end
  end
  local prev
  for _, id in ipairs(type(c.order) == "table" and c.order or {}) do
    if not has[id] and theirs[id] then
      local at = 1
      for i, x in ipairs(out) do if x == prev then at = i + 1 end end
      table.insert(out, at, id); has[id] = true
    end
    if has[id] then prev = id end
  end
  c.order = out
end
-- the section the free slots are shown in, or nil when they have their own
function S.BiBFreeIn()
  local id = cfg().emptyWith
  if type(id) == "string" and id ~= "empty" and (CAT_RANK[id] or (CS.byId(id) and not CS.byId(id).bag)) then return id end
end

-- your section order (Options > Sections): ids top to bottom. "empty" (Free slots) is in it too
-- since rev 30 (last by default), so a section can go under the free slots - like the class box
-- moved to the Bottom (user 2026-12-23: "Not sorting class section down like intended").
function S.BiBOrder()
  local c = cfg()
  local out, seen = {}, {}
  for _, id in ipairs(type(c.order) == "table" and c.order or {}) do if (CAT_RANK[id] or CS.byId(id)) and not seen[id] then seen[id] = true; out[#out + 1] = id end end
  -- a section that isn't in your saved order yet (new in an update) goes in after the one before
  -- it in the default order, not to the end
  for i, cat in ipairs(CATS) do
    if not seen[cat.id] then
      seen[cat.id] = true
      local at = 1
      for j = i - 1, 1, -1 do
        local prev = CATS[j].id
        for k, x in ipairs(out) do if x == prev then at = k + 1 break end end
        if at > 1 then break end
      end
      table.insert(out, at, cat.id)
    end
  end
  -- your own sections that aren't in it yet: at the top, under New items
  local spot = 0
  for i, x in ipairs(out) do if x == "new" then spot = i end end
  for _, x in ipairs(CS.list()) do if not seen[x.id] then seen[x.id] = true; spot = spot + 1; table.insert(out, spot, x.id) end end
  -- no "empty" in it yet (no order of your own, or one saved before rev 30): free slots go last,
  -- with the sections of types ticked "Bottom" (Type order) under them - and the class section
  -- under those when your saved order ends with it (you sent it to the Bottom)
  if not seen.empty then
    local saved = type(c.order) == "table" and c.order or nil
    local bot, top, low = {}, {}, {}
    for _, id in ipairs(S.BiBBottomSections()) do bot[id] = true end
    if saved and saved[#saved] == "class" and out[#out] == "class" then bot.class = true end
    for _, id in ipairs(out) do local t = bot[id] and low or top; t[#t + 1] = id end
    top[#top + 1] = "empty"
    for _, id in ipairs(low) do top[#top + 1] = id end
    out = top
  end
  return out
end
-- sections whose item types are all ticked "Bottom" in the Type order window
local SEC_TYPES = { equip = { 2, 4 }, cons = { 0 }, quest = { 12 }, trade = { 7, 5 }, recipe = { 9 }, gem = { 3, 8, 16 }, bags = { 1, 11, 6 }, misc = { 15 } }
function S.BiBBottomSections()
  local out, bot = {}, cfg().typeBottom
  if type(bot) ~= "table" then return out end
  for _, cat in ipairs(CATS) do
    local ids = SEC_TYPES[cat.id]
    if ids then
      local all = true
      for _, t in ipairs(ids) do if not bot[t] then all = false end end
      if all then out[#out + 1] = cat.id end
    end
  end
  return out
end
-- bags, bank and the open options page all show the new order
function S.BiBOrderChanged()
  S:RefreshBiB(true)
  if S.RefreshBiBBank then S:RefreshBiBBank() end
  if S.BiBOptionsRefresh then S.BiBOptionsRefresh() end
end
function S.BiBMoveSection(id, how)
  local ord = S.BiBOrder()
  local at; for i, x in ipairs(ord) do if x == id then at = i end end
  if not at then return end
  table.remove(ord, at)
  local to = (how == "top" and 1) or (how == "bottom" and #ord + 1) or math.max(1, math.min(#ord + 1, at + how))
  table.insert(ord, to, id)
  S.BiBSaveOrder(ord)
  S.BiBOrderChanged()
end
S.BiBCategories = CATS

-- Class items (rev 29, user 2026-12-22: "Class related category with class colored border"): your
-- class's reagents and tools (item ids checked against ForeverDB) and anything whose tooltip says
-- "Classes: <your class>". Shown in a box with a border in your class colour.
local CLASS_ITEMS = {
  WARLOCK = { 6265, 5565, 16583, 5509, 5510, 5511, 5512, 9421, 19004, 19005, 19006, 19007, 19008, 19009, 19010, 19011, 19012, 19013,
    5232, 16892, 16893, 16895, 16896, 5522, 13602, 13603, 1254, 13699, 13700, 13701 },
  MAGE = { 17020, 17031, 17032, 5513, 5514, 8007, 8008 },
  PRIEST = { 17056, 17028, 17029 },
  PALADIN = { 17033, 21177 },
  SHAMAN = { 17030, 5175, 5176, 5177, 5178, 17057, 17058 },
  DRUID = { 17021, 17026, 17034, 17035, 17036, 17037, 17038 },
  ROGUE = { 5140, 5060, 5530, 6947, 6949, 6950, 8926, 8927, 8928, 2892, 2893, 8984, 8985, 20844, 3775, 3776, 5237, 6951, 9186,
    10918, 10920, 10921, 10922 },
}
local classSet, classOnly = nil, {}
local function myClass()
  local ok, name, token = pcall(UnitClass, "player")
  if ok then return clean(token), clean(name) end
end
-- true when the item's tooltip lists your class under "Classes:" (cached per item once known)
local function forMyClass(id)
  local v = classOnly[id]
  if v ~= nil then return v end
  if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then classOnly[id] = false; return false end
  local ok, tip = pcall(C_TooltipInfo.GetItemByID, id)
  if not ok or type(tip) ~= "table" or type(tip.lines) ~= "table" or #tip.lines < 2 then return false end   -- not loaded yet: ask again later
  local token, name = myClass()
  local names = {}
  if name then names[name] = true end
  if token and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token] then names[LOCALIZED_CLASS_NAMES_MALE[token]] = true end
  if token and LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE[token] then names[LOCALIZED_CLASS_NAMES_FEMALE[token]] = true end
  local pre = tostring(ITEM_CLASSES_ALLOWED or "Classes: %s"):match("^(.-)%%s") or "Classes: "
  v = false
  for _, ln in ipairs(tip.lines) do
    local t = clean(type(ln) == "table" and ln.leftText)
    if type(t) == "string" then
      t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      if t:sub(1, #pre) == pre then
        for one in t:sub(#pre + 1):gmatch("[^,]+") do
          if names[(one:gsub("^%s+", ""):gsub("%s+$", ""))] then v = true end
        end
        break
      end
    end
  end
  classOnly[id] = v
  return v
end
local function classItem(r)
  local id = tonumber(r.id)
  if not id then return false end
  if not classSet then
    local token = myClass()
    if not token then return false end
    classSet = {}
    for _, x in ipairs(CLASS_ITEMS[token] or {}) do classSet[x] = true end
  end
  if classSet[id] then return true end
  return forMyClass(id)
end
S.BiBIsClassItem = classItem
local function classColor()
  local token = myClass()
  local cc = token and ((C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(token)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]))
  if type(cc) == "table" and tonumber(cc.r) then return { cc.r, cc.g, cc.b } end
  return { 0.9, 0.75, 0.3 }
end

-- Colours and glows (rev 36, user 2026-12-24 "make glows and colors adjustable in color and brightness"),
-- and the items you can't use ("things like patterns and food that is unusable need to be highlighted red").
local COL = {}
S.BiBCol = COL
do
  local USUAL = { bad = { 1, 0.15, 0.1 }, quest = { 1, 0.82, 0 }, up = { 0.5, 0.86, 0.35 }, low = { 1, 0.6, 0.2 }, off = { 1, 0.3, 0.25 }, cd = { 1, 0.82, 0 } }
  function COL.base(k)                       -- the colour as picked (new items: the theme's until you pick one)
    local t = cfg().colors; t = type(t) == "table" and t[k]
    if type(t) == "table" and tonumber(t[1]) and tonumber(t[2]) and tonumber(t[3]) then return t end
    return USUAL[k] or (k == "border" and TH().edge) or TH().gold
  end
  local STRONG = { bad = 0.8 }               -- how strong a colour is until you move its slider (the others: 100%)
  function COL.bright(k)
    local t = cfg().bright
    return math.max(0.1, math.min(2, type(t) == "table" and tonumber(t[k]) or STRONG[k] or 1))
  end
  function COL.mix(r, g, bl, n)              -- under 100% darker, over it towards white
    if n <= 1 then return r * n, g * n, bl * n end
    n = n - 1
    return r + (1 - r) * n, g + (1 - g) * n, bl + (1 - bl) * n
  end
  function COL.get(k) local t = COL.base(k); return COL.mix(t[1], t[2], t[3], COL.bright(k)) end
  function COL.set(k, t, n)
    local c = cfg()
    c.colors = type(c.colors) == "table" and c.colors or {}; c.bright = type(c.bright) == "table" and c.bright or {}
    if t then c.colors[k] = { t[1], t[2], t[3] } end
    if n then c.bright[k] = n end
  end
  -- A glow in the shape of the icon: rings (Media\UI\rring, one per roundness) next to each other that get
  -- fainter away from the edge - outside it, inside it or both - or the soft light over the whole icon.
  -- Works like a texture for the code that shows and pulses it.
  function COL.glowSet(owner)
    local g = { rings = {}, on = false, n = 0 }
    local function tex()
      local t = owner:CreateTexture(nil, "OVERLAY", nil, 5)
      t:SetBlendMode("ADD"); t:Hide()
      pcall(function() t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end)
      return t
    end
    local function each(fn) if g.whole then if g.full then fn(g.full, 1) end else for i = 1, g.n do fn(g.rings[i], g.rings[i].part) end end end
    -- size = the tile's; inset = where its icon starts (the inner glow begins inside the border)
    function g:Look(kind, width, lvl, size, inset)
      kind = (kind == "outer" or kind == "inner" or kind == "both") and kind or "full"
      width = math.max(2, math.min(14, tonumber(width) or 6)); lvl = tonumber(lvl) or 0
      size, inset = math.max(12, tonumber(size) or 38), tonumber(inset) or 0
      local k = kind .. width .. "/" .. lvl .. "/" .. size .. "/" .. inset
      if self.k == k then return end
      each(function(t) t:Hide() end)
      self.k, self.whole, self.n = k, kind == "full", 0
      if self.whole then
        if not self.full then
          self.full = tex(); self.full:SetTexture(UI.ART.glow)
          self.full:SetPoint("TOPLEFT", -6, 6); self.full:SetPoint("BOTTOMRIGHT", 6, -6)
        end
      else
        -- each ring half a ring's width from the last one: every spot is lit twice, so no stripes
        local function add(off, part)
          self.n = self.n + 1
          local t = self.rings[self.n] or tex(); self.rings[self.n] = t
          t:SetTexture(own.MEDIA .. "UI\\rring" .. lvl)
          t:ClearAllPoints(); t:SetPoint("TOPLEFT", -off, off); t:SetPoint("BOTTOMRIGHT", off, -off)
          t.part = part
        end
        local function thick(off) return math.max(0.8, (size + 2 * off) * 6.5 / 128) / 2 end
        if kind ~= "inner" then
          local d = thick(0)
          while d < width do add(d, 0.55 * (1 - d / width) ^ 1.4); d = d + thick(d) end
        end
        if kind ~= "outer" then
          local d = 0
          while d < width and inset + d < size * 0.45 do
            add(-inset - d, (d == 0 and 0.88 or 0.55) * (1 - d / width) ^ 1.4); d = d + thick(-inset - d)
          end
        end
      end
      self:Color(self.r or 1, self.gr or 1, self.b or 1, self.a or 1)
      self:SetShown(self.on)
    end
    function g:Color(r, gr, bl, a)
      self.r, self.gr, self.b, self.a = r, gr, bl, a
      each(function(t, part) local m = math.min(1, a * part); t:SetVertexColor(r * m, gr * m, bl * m) end)   -- (added light: dimmer = fainter; SetAlpha only pulses)
    end
    function g:SetShown(v) self.on = v and true or false; each(function(t) t:SetShown(self.on) end) end
    function g:Hide() self:SetShown(false) end
    function g:IsShown() return self.on end
    function g:SetAlpha(a) each(function(t) t:SetAlpha(a) end) end
    return g
  end
  -- the colour window: the Messenger's when it's there, else the game's
  function COL.pick(t, done)
    if S.UI and S.UI.PickColor then S.UI.PickColor(t, done) return end
    local P = ColorPickerFrame
    if not (P and P.SetupColorPickerAndShow) then return end
    P:SetupColorPickerAndShow({ r = t[1], g = t[2], b = t[3], hasOpacity = false,
      swatchFunc = function() t[1], t[2], t[3] = P:GetColorRGB(); done() end,
      cancelFunc = function(old) if type(old) == "table" and old.r then t[1], t[2], t[3] = old.r, old.g, old.b; done() end end })
    if P.Raise then P:Raise() end
  end

  -- red lines in an item's tooltip = something about it isn't met: level, skill, class, armour type,
  -- reputation, or a recipe you know. false = fine, 1 = can't use, 2 = already known.
  local seen, tries, asking = {}, {}, false
  -- a recipe that wasn't all there: paint again each second for a while (one round at a time)
  local function again(n)
    if n == 1 and asking then return end
    asking = true
    C_Timer.After(1, function()
      if S.db and S.BiBRepaint then S.BiBRepaint() end
      if n < 6 then again(n + 1) else asking = false end
    end)
  end
  -- "Requires %s (%d)", as a pattern (some languages number them: %1$s)
  local SKILL = "^" .. (ITEM_MIN_SKILL or "Requires %s (%d)"):gsub("%%%d%$", "%%"):gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", ".+"):gsub("%%d", "%%d+") .. "$"
  local function red(c)
    if type(c) ~= "table" then return false end
    local r, g, bl = clean(c.r), clean(c.g), clean(c.b)
    return type(r) == "number" and type(g) == "number" and type(bl) == "number" and r > 0.95 and g < 0.2 and bl < 0.2
  end
  local function plain(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")) end
  local function head(fmt) return type(fmt) == "string" and fmt:match("^([^%%]*)") or "" end
  local function skip(t)                     -- red, but not about whether you can use it
    if t == "" or t == LOCKED or t == ITEM_DISENCHANT_NOT_DISENCHANTABLE then return true end
    for _, f in ipairs({ DURABILITY_TEMPLATE or "", ITEM_DISENCHANT_MIN_SKILL or "" }) do
      local h = head(f)
      if #h > 3 and t:sub(1, #h) == h then return true end
    end
    return false
  end
  local function look(r)
    local TI = C_TooltipInfo
    if not (TI and (TI.GetHyperlink or TI.GetItemByID)) then
      local ok, _, _, _, _, need = pcall(GII, r.link or r.id)
      local lvl = clean(UnitLevel and UnitLevel("player"))
      return ok and tonumber(need) and tonumber(lvl) and need > lvl and 1 or false
    end
    local ok, tip
    if r.link and TI.GetHyperlink then ok, tip = pcall(TI.GetHyperlink, r.link) elseif r.id and TI.GetItemByID then ok, tip = pcall(TI.GetItemByID, r.id) end
    local lines = ok and type(tip) == "table" and tip.lines
    if type(lines) ~= "table" or not lines[1] then return nil end
    -- A recipe also shows the item it makes, from a line that starts a new paragraph on: what that item needs
    -- doesn't count. This client puts it first and the recipe's own needs after its "Use: Teaches you..." - the last
    -- Use line (rev 42; before, only the needs above the item were read, so most recipes weren't marked).
    local known, from, use, skill, trade
    if r.classID == 9 then
      local word = plain(ITEM_SPELL_TRIGGER_ONUSE or "Use:")
      for i, ln in ipairs(lines) do
        local t = type(ln) == "table" and clean(ln.leftText)
        if i > 1 and type(t) == "string" then
          if t:sub(1, 1) == "\n" then from = from or i end
          if plain(t):sub(1, #word) == word then use = i end
          if plain(t):find(SKILL) then trade = true end
        end
      end
      -- its profession line is always one of its own: when they all look like the item's, the last one is it
      if from then
        for i, ln in ipairs(lines) do
          local t = type(ln) == "table" and clean(ln.leftText)
          if i > 1 and type(t) == "string" and plain(t):find(SKILL) then
            if i < from or use and use > from and i > use then skill = nil break end
            skill = i
          end
        end
      end
    end
    local function its(i) return from and i >= from and i ~= skill and not (use and use > from and i > use) end
    local secret = issecretvalue or function() return false end
    for i, ln in ipairs(lines) do
      if type(ln) == "table" then
        for _, side in ipairs({ "left", "right" }) do
          local t, tc = ln[side .. "Text"], ln[side .. "Color"]
          if secret(t) or (type(tc) == "table" and secret(tc.r)) then return nil end    -- (can't be read now: later)
          if type(t) == "string" then
            if plain(t) == RETRIEVING_ITEM_INFO then missing = true return nil end          -- (not loaded yet: ask again)
            if i > 1 and (red(ln[side .. "Color"]) or t:lower():find("^|cffff20?20") or t:lower():find("^|cffff0000")) then
              t = plain(t)
              if t == ITEM_SPELL_KNOWN then known = true elseif not its(i) and not skip(t) then return 1 end
            end
          end
        end
      end
    end
    if r.classID == 9 and not known and not (use and (trade or r.subID == 0)) then           -- (not all there yet: look again for 5 seconds)
      local k = r.link or r.id
      tries[k] = tries[k] or GetTime()
      if GetTime() - tries[k] < 5 then missing = true; again(1) return nil end
    end
    return known and 2 or false
  end
  function COL.cant(r)
    if r.empty or r.quality == 0 or not (r.link or r.id) then return false end        -- (junk is for selling anyway)
    local k = r.link or r.id
    local v = seen[k]
    if v == nil then
      v = look(r)
      if v == nil then return false end
      seen[k] = v
    end
    return v == 1 or (v == 2 and cfg().markKnown ~= false)
  end
  -- a level, a skill point, a recipe learned: look again
  local queued
  function COL.forget()
    if queued then return end
    queued = true
    C_Timer.After(1, function() queued = false; wipe(seen); wipe(tries); if S.db and cfg().markBad ~= false and S.BiBRepaint then S.BiBRepaint() end end)
  end
  for _, e in ipairs({ "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED", "LEARNED_SPELL_IN_SKILL_LINE", "LEARNED_SPELL_IN_TAB", "PLAYER_ENTERING_WORLD" }) do
    S:On(e, function() COL.forget() end)
  end
  local rep                                  -- reputation comes with every kill: once, after the fight
  S:On("UPDATE_FACTION", function() if combat() then rep = true else COL.forget() end end)
  S:On("PLAYER_REGEN_ENABLED", function() if rep then rep = nil; COL.forget() end end)
  function COL.changed()
    S:RefreshBiB(true)
    if S.RefreshBiBBank then S:RefreshBiBBank() end
    if S.BiBHearth then S.BiBHearth.floatDraw() end
  end
end

local function builtIn(r, c, noNew)
  if r.new and c.newFirst and c.cats.new ~= false and not noNew then return "new" end
  if r.quality == 0 and c.cats.junk ~= false then return "junk" end
  if c.cats.class ~= false and classItem(r) then return "class" end
  local cl, id = r.classID, "misc"
  if r.quest or cl == 12 then id = "quest"
  elseif cl == 2 or cl == 4 then id = (r.equipLoc and r.equipLoc ~= "" and not tostring(r.equipLoc):find("BAG")) and "equip" or "misc"
  elseif cl == 0 then id = "cons"
  elseif cl == 7 or cl == 5 then id = "trade"
  elseif cl == 9 then id = "recipe"
  elseif cl == 3 or cl == 8 or cl == 16 then id = "gem"
  elseif cl == 1 or cl == 11 or cl == 6 then id = "bags" end
  if c.cats[id] == false then id = "misc" end
  return id
end
local function category(r, c, noNew)
  local own1 = CS.of(r)                                   -- your own sections come before everything
  if own1 then return own1.id end
  return builtIn(r, c, noNew)
end
-- Sorting off with sections (rev 52, user 2026-12-26: "I like how it works now with sorting off, but I'd like to be able to
-- use a section still, can we make it so I can use sections and have the bag function on one grid/sorting off"):
-- cfg().keepSecs = { [section] = true }, the ones that still show. Everything else, and every free slot, stays in the one
-- grid where you put it. None picked (the usual): one grid, as before. Not with one box per bag.
do
  local KEEP = { newFirst = true, cats = setmetatable({}, { __index = function(_, id) return CS.kept[id] and true or false end }) }
  CS.kept = {}
  function CS.keeps(c)
    c = c or cfg()
    if not c.noSort or c.split or type(c.keepSecs) ~= "table" then return end
    for id in pairs(c.keepSecs) do if id ~= "misc" and id ~= "empty" and (CAT_RANK[id] or CS.byId(id)) then return c.keepSecs end end
  end
  -- the picked section an item goes in; nil: it stays in the grid
  function CS.keptOf(r, kept)
    if r.empty then return end
    CS.kept = kept
    local x = CS.of(r)
    if x and not x.bag and kept[x.id] then return x.id end
    local id = builtIn(r, KEEP)
    return id ~= "misc" and kept[id] and id or nil
  end
  function CS.keep(id, on)
    local c = cfg()
    c.keepSecs = type(c.keepSecs) == "table" and c.keepSecs or {}
    if (c.keepSecs[id] and true or false) == (on and true or false) then return end
    c.keepSecs[id] = on and true or nil
    if c.shareAll then c.gridAt = nil elseif type(c.gridAt) == "table" then c.gridAt[S.BiBCharKey and S.BiBCharKey() or ""] = nil end          -- (other sections: the grid starts from your bags' order again)
  end
  -- An item that joins or leaves a picked section takes its slot out of the grid or puts it back. The others don't move
  -- up for that: a free slot from the end takes the empty square, and one that comes back goes at the end.
  -- cfg().gridAt[whose] = { "bag:slot", ... }, the squares as they were
  function CS.steady(items)
    local whose = S.BiBCharKey and S.BiBCharKey()
    if not whose then return items end
    local c = cfg()
    c.gridAt = type(c.gridAt) == "table" and c.gridAt or {}
    local was = type(c.gridAt[whose]) == "table" and c.gridAt[whose] or nil
    local out = items
    if was then
      local by, new = {}, {}
      for _, r in ipairs(items) do by[CS.placeKey(r)] = r end
      local sq, n = {}, #was
      for i, k in ipairs(was) do sq[i] = by[k] or false; by[k] = nil end
      for _, r in ipairs(items) do if by[CS.placeKey(r)] then new[#new + 1] = r end end
      local at = 1
      for i = 1, n do
        if not sq[i] then
          if new[at] then sq[i] = new[at]; at = at + 1
          else
            local last, free1
            for j = n, i + 1, -1 do if sq[j] then last = last or j; if sq[j].empty then free1 = j break end end end
            last = free1 or last                                  -- (no free one: the last item, rather than all of them moving up)
            if last then sq[i], sq[last] = sq[last], false end
          end
        end
      end
      out = {}
      for i = 1, n do if sq[i] then out[#out + 1] = sq[i] end end
      for i = at, #new do out[#out + 1] = new[i] end
    end
    local keys = {}
    for i, r in ipairs(out) do keys[i] = CS.placeKey(r) end
    c.gridAt[whose] = keys
    return out
  end
  -- the Sort button starts from the squares as they are, and what it makes is where the grid goes on from
  function CS.steadySort(whose, kept)
    local c = cfg()
    local g = whose and type(c.gridAt) == "table" and c.gridAt[whose]
    if type(g) ~= "table" then return end
    if not kept then c.gridAt[whose] = nil return end
    local out, seen = {}, {}
    for i, k in ipairs(g) do out[i] = k; seen[k] = true end
    for _, k in ipairs(type(c.place) == "table" and type(c.place[whose]) == "table" and c.place[whose] or {}) do if not seen[k] then out[#out + 1] = k end end
    c.place = type(c.place) == "table" and c.place or {}
    c.place[whose], c.gridAt[whose] = out, nil
  end
end

local SORTS = {
  { value = "type", text = "Type", tip = "Weapons, armour, consumables, trade goods... then quality and name." },
  { value = "quality", text = "Quality", tip = "Best quality first." },
  { value = "name", text = "Name", tip = "A to Z." },
  { value = "ilvl", text = "Item level", tip = "Highest item level first." },
  { value = "price", text = "Sell value", tip = "What the stack sells for at a vendor - most first." },
  { value = "count", text = "Stack size", tip = "Biggest stacks first." },
  { value = "newest", text = "Newest", tip = "The last things you picked up first." },
  { value = "id", text = "Item ID", tip = "The game's item number." },
}
S.BiBSorts = SORTS
-- item types (the game's item classes), default order
local TYPES = {
  { id = 2, name = "Weapons" }, { id = 4, name = "Armour" }, { id = 0, name = "Consumables" }, { id = 12, name = "Quest items" },
  { id = 7, name = "Trade goods" }, { id = "tools", name = "Profession tools" }, { id = 5, name = "Reagents" }, { id = 3, name = "Gems" }, { id = 8, name = "Item enhancements" },
  { id = 16, name = "Glyphs" }, { id = 9, name = "Recipes" }, { id = 1, name = "Bags" }, { id = 11, name = "Quivers & pouches" },
  { id = 6, name = "Ammo" }, { id = 15, name = "Miscellaneous" }, { id = 13, name = "Keys" }, { id = 17, name = "Battle pets" },
}
local TYPE_NAME = {}
for _, t in ipairs(TYPES) do TYPE_NAME[t.id] = t.name end
S.BiBTypes = TYPES
-- Types of your own (rev 49, user 2026-12-26: "add option to make custom type ... allows you to add specific items to that
-- type"): cfg().ownTypes = { { id = "t1", name, items = { [item] = name } }, ... }. And the tools of the professions, which
-- the game counts as weapons, trade goods...: picks, knives, hammers, rods, poles (every fishing pole, by its kind).
local NO_TYPES, typesOk, TYPE_OF = {}, setmetatable({}, { __mode = "k" }), {}
local TOOLS = { [2901] = true, [7005] = true, [269716] = true, [5956] = true, [6219] = true, [10498] = true, [4471] = true, [6218] = true, [6339] = true,
  [11130] = true, [11145] = true, [16207] = true, [9149] = true, [271965] = true, [280317] = true, [5060] = true, [15846] = true, [4598] = true }
function CS.types()
  local l = cfg().ownTypes
  if type(l) ~= "table" then return NO_TYPES end
  if not typesOk[l] then
    typesOk[l] = true
    for i = #l, 1, -1 do if type(l[i]) ~= "table" or type(l[i].id) ~= "string" then table.remove(l, i) end end
    for _, t in ipairs(l) do t.name = type(t.name) == "string" and t.name or "Type"; t.items = type(t.items) == "table" and t.items or {} end
  end
  return l
end
function CS.typeById(id) for _, t in ipairs(CS.types()) do if t.id == id then return t end end end
function CS.typeName(id) local t = CS.typeById(id); return t and t.name or TYPE_NAME[id] or tostring(id) end
-- the type an item is sorted as
function CS.typeOf(r)
  local id = tonumber(r.id)
  return id and TYPE_OF[id] or r.classID == 2 and r.subID == 20 and "tools" or r.classID or -1
end
-- your type order (sort by Type): class ids first to last
function S.BiBTypeOrder()
  local c = cfg()
  local out, seen = {}, {}
  for _, id in ipairs(type(c.typeOrder) == "table" and c.typeOrder or {}) do if (TYPE_NAME[id] or CS.typeById(id)) and not seen[id] then seen[id] = true; out[#out + 1] = id end end
  for _, t in ipairs(TYPES) do
    if not seen[t.id] then
      local at = #out + 1
      if t.id == "tools" then for i, id in ipairs(out) do if id == 7 then at = i + 1 end end end      -- (new in rev 49: under Trade goods)
      table.insert(out, at, t.id)
    end
  end
  -- your own ones that have no place yet: at the top
  local n = 0
  for _, t in ipairs(CS.types()) do if not seen[t.id] then n = n + 1; table.insert(out, n, t.id) end end
  return out
end
local TYPE_RANK = {}
local function rebuildTypeRank()
  wipe(TYPE_RANK)
  for i, id in ipairs(S.BiBTypeOrder()) do TYPE_RANK[id] = i end
  wipe(TYPE_OF)
  for id in pairs(TOOLS) do TYPE_OF[id] = "tools" end
  for _, t in ipairs(CS.types()) do for id in pairs(t.items) do TYPE_OF[id] = t.id end end
end
function S.BiBMoveType(id, how)
  local ord = S.BiBTypeOrder()
  local at; for i, x in ipairs(ord) do if x == id then at = i end end
  if not at then return end
  table.remove(ord, at)
  local to = (how == "top" and 1) or (how == "bottom" and #ord + 1) or (type(how) == "table" and how[1]) or math.max(1, math.min(#ord + 1, at + how))
  to = math.max(1, math.min(#ord + 1, to))
  table.insert(ord, to, id)
  cfg().typeOrder = ord
  rebuildTypeRank()
  S:RefreshBiB(true)
end
-- types you keep at the bottom of the bag (after the free slots)
local function atBottom(r)
  local b = cfg().typeBottom
  if type(b) ~= "table" or r.empty then return false end
  local t = CS.typeOf(r)
  if b[t] then return true end
  if r.quest and b[12] and not CS.typeById(t) then return true end
  return false
end
-- change the "Bottom" ticks and keep your own section order in step (rev 31): a section whose
-- types are now all ticked goes under the free slots (above a class section you keep last); one
-- that isn't any more goes back just above them, if it's still under them
local function bottomChange(change)
  local c = cfg()
  local before, after = {}, {}
  for _, s in ipairs(S.BiBBottomSections()) do before[s] = true end
  local ord = type(c.order) == "table" and S.BiBOrder() or nil
  change()
  if ord then
    for _, s in ipairs(S.BiBBottomSections()) do after[s] = true end
    local function at(id) for i, x in ipairs(ord) do if x == id then return i end end end
    for _, cat in ipairs(CATS) do
      local s = cat.id
      if after[s] and not before[s] and at(s) < at("empty") then
        table.remove(ord, at(s))
        table.insert(ord, ord[#ord] == "class" and at("class") > at("empty") and #ord or #ord + 1, s)
      elseif before[s] and not after[s] and at(s) > at("empty") then
        table.remove(ord, at(s)); table.insert(ord, at("empty"), s)
      end
    end
    S.BiBSaveOrder(ord)
  end
end
S.BiBBottomChange = bottomChange
function S.BiBSetTypeBottom(id, on)
  local c = cfg()
  c.typeBottom = type(c.typeBottom) == "table" and c.typeBottom or {}
  bottomChange(function() c.typeBottom[id] = on and true or nil end)
  S.BiBOrderChanged()
end

local function seenAt(r)
  local s = cfg().seen
  return (s and r.id and s[r.id]) or 0
end
local function primary(r, mode)
  if mode == "type" then
    local t = CS.typeOf(r)
    return (TYPE_RANK[t] or 50) * 1000 + (t ~= r.classID and (r.classID or 0) * 25 or 0) + (r.subID or 0)      -- (a mixed type: kind by kind in it)
  end
  if mode == "quality" then return -(r.quality or 0) end
  if mode == "name" then return (r.name or ""):lower() end
  if mode == "ilvl" then return -(r.ilvl or 0) end
  if mode == "price" then return -((r.price or 0) * (r.count or 1)) end
  if mode == "count" then return -(r.count or 1) end
  if mode == "newest" then return -seenAt(r) end
  if mode == "id" then return r.id or 0 end
  return 0
end
local TIES = { "type", "quality", "ilvl", "name", "count", "id" }
-- sort keys are worked out once per item, not on every comparison
local function key(r, mode)
  local k = r._keys
  if not k then k = {}; r._keys = k end
  local v = k[mode]
  if v == nil then v = primary(r, mode); k[mode] = v end
  return v
end
-- Sorting off (rev 47, user 2026-12-26: "Sorting off is not actually turning sorting off, my users can't move items
-- around freely"): no sections and no order, every slot of your bags where it is, free ones too, so an item goes
-- wherever you drag it. One box per bag stays a choice. Your own settings are kept for when sorting is on again.
function S.BiBPlain(c)
  return setmetatable({ plain = true, spots = true, group = false, sort = "bag", desc = false, junkLast = false, empty = "all" }, { __index = c })
end
local function less(a, b, c)
  if c.plain then
    if a.pos and b.pos and a.pos ~= b.pos then return a.pos < b.pos end      -- (where the Sort button put that slot)
    local ba, bb = a.ord or a.bag, b.ord or b.bag        -- (ord: the banker's own order of bags)
    if ba ~= bb then return ba < bb end
    return a.slot < b.slot
  end
  if a.empty ~= b.empty then return b.empty and true or false end
  if not a.empty then
    if c.junkLast and ((a.quality == 0) ~= (b.quality == 0)) then return b.quality == 0 end
    if c.sort ~= "bag" then
      local ka, kb = key(a, c.sort), key(b, c.sort)
      if ka ~= kb then if c.desc then return ka > kb end return ka < kb end
      for _, m in ipairs(TIES) do
        if m ~= c.sort then
          local x, y = key(a, m), key(b, m)
          if x ~= y then return x < y end
        end
      end
      local la, lb = a.link or "", b.link or ""
      if la ~= lb then return la < lb end
    end
  end
  if a.bag ~= b.bag then return a.bag < b.bag end
  return a.slot < b.slot
end
S.BiBLess = less
-- The Sort button with sorting off (rev 48, user 2026-12-26: "Sort button should be sorting the bag not turning
-- sorting on and off ... visually sort the bag do not physically move the items"). What's remembered is only the
-- order the slots are drawn in, cfg().place[whose] = { "bag:slot", ... }: every square on the screen stays one real
-- slot, so an item dragged to another square lands, and stays, there.
function CS.placeKey(r) return (r.rb or r.bag) .. ":" .. r.slot end        -- (rb: the real bag of a remembered bank slot)
function CS.arrange(whose, recs)
  local all = cfg().place
  local p = whose and type(all) == "table" and all[whose]
  if type(p) ~= "table" then return end
  local at, n = {}, #p
  for i, k in ipairs(p) do at[k] = i end
  for i, r in ipairs(recs) do r.pos = at[CS.placeKey(r)] or n + i end       -- (a new bag's slots: at the end)
end
-- group(r): the part of the window a slot is drawn in (a box, a bag...), for the items that keep their square
function CS.sortSlots(whose, recs, c, group)
  if not whose then return end
  rebuildTypeRank()
  local keep = type(cfg().sortKeep) == "table" and next(cfg().sortKeep) ~= nil and cfg().sortKeep or nil
  local function by(a, b) return less(a, b, c) end
  local out = {}
  local function sorted(l)
    local items, bottom, free, special = {}, {}, {}, {}
    for _, r in ipairs(l) do
      local t = r.empty and ((r.family or 0) == 0 and free or special) or not r.empty and atBottom(r) and bottom or items
      t[#t + 1] = r
    end
    local all = {}
    for _, p in ipairs({ items, free, special, bottom }) do                -- (as sorting does it: "Bottom" kinds after the free slots)
      table.sort(p, by)
      for _, r in ipairs(p) do all[#all + 1] = r end
    end
    return all
  end
  if not keep then for _, r in ipairs(sorted(recs)) do out[#out + 1] = CS.placeKey(r) end
  else
    -- where everything is now; the ones on the list stay on their square, the rest is sorted into the others
    CS.arrange(whose, recs)
    local now, PLAIN = {}, { plain = true }
    for i, r in ipairs(recs) do now[i] = r end
    table.sort(now, function(a, b) return less(a, b, PLAIN) end)
    local parts, order = {}, {}
    for _, r in ipairs(now) do
      local g = group and group(r) or "main"
      if not parts[g] then parts[g] = {}; order[#order + 1] = g end
      table.insert(parts[g], r)
    end
    for _, g in ipairs(order) do
      local rest = {}
      for _, r in ipairs(parts[g]) do if r.empty or not keep[tonumber(r.id)] then rest[#rest + 1] = r end end
      rest = sorted(rest)
      local n = 0
      for _, r in ipairs(parts[g]) do
        if r.empty or not keep[tonumber(r.id)] then n = n + 1; r = rest[n] end
        out[#out + 1] = CS.placeKey(r)
      end
    end
  end
  cfg().place = type(cfg().place) == "table" and cfg().place or {}
  cfg().place[whose] = out
end

local function bagName(bag)
  if bag == 0 then return BACKPACK_TOOLTIP or "Backpack" end
  local ok, n = pcall(function()
    return (CC and CC.GetBagName and CC.GetBagName(bag)) or (GetBagName and GetBagName(bag))
  end)
  return (ok and clean(n)) or ("Bag " .. bag)
end

-- everything in the bags, one record per slot
local function scan(noNew)
  local c = cfg()
  local list, total, free = {}, 0, 0
  c.seen = type(c.seen) == "table" and c.seen or {}
  local firstScan = not c.seenInit
  for _, bag in ipairs(bagList()) do
    local fam = CS.family(bag)
    for slot = 1, numSlots(bag) do
      total = total + 1
      local r = { bag = bag, slot = slot, family = fam }
      local info = slotInfo(bag, slot)
      if info and (info.link or info.id or info.icon) then
        for k, v in pairs(info) do r[k] = v end
        r.count = tonumber(r.count) or 1
        itemData(r)
        r.quality = r.quality or 1
        r.new = isNew(bag, slot)
        r.quest, r.questStart = questInfo(bag, slot)
        if r.id and not c.seen[r.id] then c.seen[r.id] = firstScan and 1 or time() end
        r.cat = category(r, c, noNew)
      else
        free = free + 1
        r.empty = true; r.cat = "empty"
      end
      list[#list + 1] = r
    end
  end
  c.seenInit = true
  return list, total, free
end
S.BiBScan = scan

local REAGENT_NAME = "Reagent bag"

-- the sections to draw, in order: { id, name, items }
local function sections(list, c, onlyBag, holes)
  local out, byId = {}, {}
  local ranks = {}
  for i, id in ipairs(S.BiBOrder()) do ranks[id] = i end
  rebuildTypeRank()
  local reagentBag = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
  local function sec(id, name, rank)
    local s = byId[id]
    if not s then s = { id = id, name = name, rank = rank, items = {}, empties = {} }; byId[id] = s; out[#out + 1] = s end
    return s
  end
  local function mine(x)
    local s = sec(x.id, x.name, ranks[x.id] or 50)
    s.name, s.custom, s.color, s.box = x.name, x, x.color, x.border and true or false
    return s
  end
  local function inOwn(id)
    local s = sec(id, CAT_NAME[id] or id, ranks[id] or 50)
    if not s.color and not CAT_RANK[id] then local x = CS.byId(id); if x then mine(x) end end
    if id == "class" and not s.color then
      s.box = true
      local _, cname = myClass()
      s.name = cname and (cname .. " items") or s.name
      s.color = classColor()
    end
    return s
  end
  -- (sorting off: over the grid, or under it when you put them under it in the list)
  local kept = c.plain and c.kept or nil
  local function place(id) local k = ranks[id] or 50; return k / 1000 + (k > (ranks.empty or 99) and 1 or 0) end
  for _, r in ipairs(list) do
    if onlyBag == nil or r.bag == onlyBag then
      local s
      local bx, extra                                       -- a box for this bag (rev 45): in the bag window, in any layout
      if holes then bx, extra = CS.boxFor(r) end
      if bx then
        s = mine(bx); s.bagbox = true; r.extra = extra or false
        if not s.at and not r.extra then s.at = r.bag end
        if c.split then s.rank = s.at or 100 elseif kept then s.rank = place(bx.id) elseif not c.group then s.rank = (ranks[bx.id] or 50) / 1000 end
      elseif c.reagentSplit and reagentBag and r.bag == reagentBag and (c.split or not c.group or CAT_RANK[r.cat]) then s = sec("reagent", REAGENT_NAME, 200)
      elseif c.split then s = sec("bag" .. r.bag, bagName(r.bag), r.bag)
      elseif c.group then
        if r.empty then s = sec("empty", CAT_NAME.empty, ranks.empty or 99) else s = inOwn(r.cat) end
      else
        local id = kept and CS.keptOf(r, kept)
        if id then s = inOwn(id); s.rank = place(id) else s = sec("all", "", 1) end
      end
      if r.empty and not s.bagbox and not (c.spots and c.empty == "all") then s.empties[#s.empties + 1] = r else s.items[#s.items + 1] = r end
    end
  end
  if kept and holes and onlyBag == nil then
    for _, x in ipairs(CS.list()) do if not x.bag and kept[x.id] then local s = mine(x); s.hole, s.rank = true, place(x.id) end end
  end
  if c.group and not c.split then
    -- your own sections show in the bags even while nothing is in them: a tile to drop items on
    if holes and onlyBag == nil then for _, x in ipairs(CS.list()) do if not x.bag then mine(x).hole = true end end end
    -- free slots that join another section; in its place while nothing is in it
    local to, e = S.BiBFreeIn(), byId.empty
    if to and e then
      if byId[to] then byId[to].empties, e.empties = e.empties, {} else e.rank = ranks[to] or e.rank end
    end
  end
  table.sort(out, function(a, b) return a.rank < b.rank end)
  for _, s in ipairs(out) do
    table.sort(s.items, function(a, b)
      if s.bagbox and a.extra ~= b.extra then return b.extra end        -- (what isn't in that bag goes last)
      return less(a, b, c)
    end)
    if kept and holes and s.id == "all" then s.items = CS.steady(s.items) end
    -- "keep at the bottom" types go after the free slots
    local bottom = {}
    for i = #s.items, 1, -1 do if not c.plain and not s.bagbox and atBottom(s.items[i]) then table.insert(bottom, 1, table.remove(s.items, i)) end end
    s.bottom = bottom
    -- free slots: all of them, one per kind of bag (with a count), or none
    if c.empty == "all" then
      for _, e in ipairs(s.empties) do s.items[#s.items + 1] = e end
    elseif c.empty == "one" then
      local byFam = {}
      for _, e in ipairs(s.empties) do
        local f = byFam[e.family]
        if not f then f = e; f.freeCount = 0; byFam[e.family] = f; s.items[#s.items + 1] = f end
        f.freeCount = f.freeCount + 1
      end
    end
    for _, r in ipairs(s.bottom) do s.items[#s.items + 1] = r end
    -- one box per bag: a bag holding only bottom types goes to the end of the window. With sections
    -- your section order alone decides (rev 31: this used to push Quest items / Everything else
    -- under the sections you had put last - user 2026-12-23 "this is not sorting properly at all")
    if c.split and #s.bottom > 0 and #s.bottom == #s.items then s.rank = s.rank + 1000 end
  end
  table.sort(out, function(a, b) return a.rank < b.rank end)
  for i = #out, 1, -1 do if #out[i].items == 0 and not out[i].hole then table.remove(out, i) end end
  return out
end
S.BiBSections = sections

---------------------------------------------------------------------------
-- Search: name, type, section, quality ("epic"), "boe", "bound", "junk", "new",
-- "quest", "ilvl>100" / "ilvl<50"
---------------------------------------------------------------------------
local QNAMES = { poor = 0, grey = 0, gray = 0, common = 1, white = 1, uncommon = 2, green = 2, rare = 3, blue = 3, epic = 4, purple = 4, legendary = 5, orange = 5, artifact = 6, heirloom = 7 }
local function matches(r, q)
  if r.empty then return false end
  if r.name and r.name:lower() == q then return true end       -- (its whole name: words like "new" in it mean nothing else then)
  for word in q:gmatch("%S+") do
    local hit = false
    local op, num = word:match("^ilvl([<>=])(%d+)$")
    if op then
      local l = r.ilvl or 0; num = tonumber(num)
      hit = (op == ">" and l > num) or (op == "<" and l < num) or (op == "=" and l == num)
    elseif QNAMES[word] then hit = r.quality == QNAMES[word]
    elseif word == "boe" then hit = (r.classID == 2 or r.classID == 4) and not r.bound
    elseif word == "bound" or word == "soulbound" then hit = r.bound and true or false
    elseif word == "junk" then hit = r.quality == 0
    elseif word == "new" then hit = r.new
    elseif word == "quest" then hit = r.quest
    else
      for _, field in ipairs({ r.name, r.typ, r.sub, CAT_NAME[r.cat] }) do
        if field and tostring(field):lower():find(word, 1, true) then hit = true break end
      end
    end
    if not hit then return false end
  end
  return true
end
S.BiBMatches = matches

---------------------------------------------------------------------------
-- Item buttons (the game's own bag-slot template)
---------------------------------------------------------------------------
local win, opts
local btns, holders, headers = {}, {}, {}
local nextBtn = 0
local layoutDirty, paintDirty = false, false
local onlyBag, hoverBag

local function holder(bag)
  local h = holders[bag]
  if not h then
    h = CreateFrame("Frame", "CC_BiBBag" .. (bag < 0 and ("M" .. -bag) or bag), win.content)
    h:SetID(bag); h:SetSize(1, 1); h:SetPoint("TOPLEFT")
    holders[bag] = h
  end
  return h
end

local function edgeLines(b)
  b.edge = {}
  for i = 1, 4 do b.edge[i] = b:CreateTexture(nil, "OVERLAY", nil, 6) end
  local e, t = b.edge, 1.5
  e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(t)
  e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(t)
  e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(t)
  e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(t)
end
local function setEdge(b, r, g, bl, a)
  local round = b.bibRing and b.bibRound and b.bibRound > 0
  for _, t in ipairs(b.edge) do
    if r and not round then t:SetColorTexture(r, g, bl, a or 1); t:Show() else t:Hide() end
  end
  if b.bibRing then
    if r and round then b.bibRing:SetVertexColor(r, g, bl, a or 1); b.bibRing:Show() else b.bibRing:Hide() end
  end
end

-- Roundness: 0 = square ... 5 = circle (rounded masks on the icon / slot, a rounded border)
local RMASK = own.MEDIA .. "UI\\rmask"
local RRING = own.MEDIA .. "UI\\rring"
local function maskable(t) return type(t) == "table" and type(t.AddMaskTexture) == "function" end
local function applyRound(b, lvl)
  lvl = math.max(0, math.min(5, math.floor(tonumber(lvl) or 0)))
  if b.bibRound == lvl then return end
  b.bibRound = lvl
  if not b.bibRing then
    b.bibRing = b:CreateTexture(nil, "OVERLAY", nil, 6); b.bibRing:SetAllPoints(); b.bibRing:Hide()
  end
  b.bibRing:SetTexture(RRING .. lvl)
  if b.CreateMaskTexture then
    if not b.bibMask then
      local ok, m = pcall(b.CreateMaskTexture, b)
      if ok and m then
        b.bibMask = m; m:SetAllPoints()
        local hl = b.GetHighlightTexture and b:GetHighlightTexture()
        local pu = b.GetPushedTexture and b:GetPushedTexture()
        for _, t in ipairs({ b.bibIcon, b.bibBg, b.bibDim, b.bibBad, hl, pu }) do if maskable(t) then pcall(t.AddMaskTexture, t, m) end end
      end
    end
    if b.bibMask then
      pcall(b.bibMask.SetTexture, b.bibMask, RMASK .. lvl, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    end
  end
  -- cooldown sweep follows the shape too
  if b.bibCool and b.bibCool.SetSwipeTexture then
    if lvl > 0 then pcall(b.bibCool.SetSwipeTexture, b.bibCool, RMASK .. lvl) else pcall(b.bibCool.SetSwipeTexture, b.bibCool, "Interface\\Buttons\\WHITE8X8") end
  end
end

-- the game's own bag-slot overlays (quality border, new-item glow, junk coin...): ours
-- replace them, and they must never linger on a slot whose item moved away
local TEMPLATE_BITS = { "IconBorder", "IconOverlay", "IconOverlay2", "JunkIcon", "NewItemTexture", "BattlepayItemTexture",
  "ItemContextOverlay", "UpgradeIcon", "ExtendedSlot", "ExtendedOverlay", "ExtendedOverlay2" }
local function quietTemplate(b)
  for _, k in ipairs(TEMPLATE_BITS) do
    local v = b[k]
    if type(v) == "table" and type(v.Hide) == "function" then v:Hide() end
  end
  for _, k in ipairs({ "flashAnim", "newitemglowAnim" }) do
    local a = b[k]
    if type(a) == "table" and type(a.Stop) == "function" then pcall(a.Stop, a) end
  end
end

local function region(b, key, suffix)
  for _, v in ipairs({ rawget(b, key) or b[key], b:GetName() and _G[b:GetName() .. suffix] }) do
    if type(v) == "table" and type(v.Hide) == "function" then return v end
  end
end

local function makeButton(bag, slot, parent)
  nextBtn = nextBtn + 1
  local name = "CC_BiBItem" .. nextBtn
  parent = parent or holder(bag)
  local ok, b = pcall(CreateFrame, "ItemButton", name, parent, "ContainerFrameItemButtonTemplate")
  if not ok or not b then ok, b = pcall(CreateFrame, "Button", name, parent, "ContainerFrameItemButtonTemplate") end
  if not ok or not b then
    -- no bag-slot template: a plain button that picks up / uses the item
    -- (using an item is protected, so right-click goes through the game's secure
    -- "use item" action for this bag slot instead of Command Center calling it)
    b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    b.plain = true
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetAttribute("type2", "item")
    b:SetAttribute("item2", bag .. " " .. slot)
    b:HookScript("PreClick", function(self, btn)
      if btn ~= "RightButton" then pickup(self.bag, self.slot) end
    end)
    b:SetScript("OnDragStart", function(self) pickup(self.bag, self.slot) end)
    b:SetScript("OnReceiveDrag", function(self) pickup(self.bag, self.slot) end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if GameTooltip.SetBagItem then GameTooltip:SetBagItem(self.bag, self.slot) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  b.bag, b.slot = bag, slot
  b:SetID(slot)
  -- No SetBagID here: the template keeps the bag in an attribute -> self.bagID, and set from
  -- addon code that value is tainted, so the game's own right-click "use item" (UseContainerItem)
  -- was blocked (bug T-0001, ADDON_ACTION_FORBIDDEN 'CCBOAB'). With bagID unset the template
  -- reads the bag from the parent's ID (holder frames: SetID(bag)), which stays clean.
  -- the template's pieces (named differently across game versions)
  b.bibIcon = region(b, "icon", "IconTexture") or region(b, "Icon", "Icon")
  if not b.bibIcon then b.bibIcon = b:CreateTexture(nil, "BORDER"); b.bibIcon:SetAllPoints() end
  b.bibCount = region(b, "Count", "Count")
  if not b.bibCount then b.bibCount = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); b.bibCount:SetPoint("BOTTOMRIGHT", -2, 2) end
  b.bibCool = region(b, "Cooldown", "Cooldown")
  if not b.bibCool and not b.plain then
    local okc, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate"); if okc then b.bibCool = cd; cd:SetAllPoints() end
  end
  b.bibQuest = region(b, "IconQuestTexture", "IconQuestTexture")
  -- our own pieces
  b.bibBg = b:CreateTexture(nil, "BACKGROUND", nil, -7); b.bibBg:SetAllPoints()
  edgeLines(b)
  b.bibLvl = b:CreateFontString(nil, "OVERLAY"); b.bibLvl:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE"); b.bibLvl:SetPoint("TOPLEFT", 2, -2)
  b.bibFree = b:CreateFontString(nil, "OVERLAY"); b.bibFree:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE"); b.bibFree:SetPoint("CENTER")
  b.bibCoin = b:CreateTexture(nil, "OVERLAY", nil, 7); b.bibCoin:SetTexture("Interface\\Buttons\\UI-GroupLoot-Coin-Up")
  b.bibCoin:SetSize(13, 13); b.bibCoin:SetPoint("TOPLEFT", 1, -1)
  b.bibBang = b:CreateTexture(nil, "OVERLAY", nil, 7); b.bibBang:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
  b.bibBang:SetSize(14, 14); b.bibBang:SetPoint("TOPRIGHT", 0, 0)
  b.bibGlow = COL.glowSet(b)
  b.bibDim = b:CreateTexture(nil, "OVERLAY", nil, 7); b.bibDim:SetAllPoints(); b.bibDim:SetColorTexture(0, 0, 0, 0.7); b.bibDim:Hide()
  b.bibBad = b:CreateTexture(nil, "OVERLAY", nil, 4); b.bibBad:SetAllPoints(); b.bibBad:Hide()       -- can't be used (rev 36)
  -- hovering a new item makes it old (like the game's bags)
  b:HookScript("OnEnter", function(self)
    if self.rec and self.rec.new then
      pcall(function() if C_NewItems and C_NewItems.RemoveNewItem then C_NewItems.RemoveNewItem(self.bag, self.slot) end end)
      self.rec.new = false; self.bibGlow:Hide()
    end
  end)
  return b
end

-- Ctrl+right-click a bag item: track how many you have in the bank window (rev 29). Left to
-- ItemMenu when it is on with Ctrl as its key (its menu has the same "Track" line). Ctrl makes
-- it a modified click, so the game doesn't use the item. Runs as PostClick and keeps no state
-- on the button (writing on a slot button from its click taints the game's "use item").
local function trackMenu(self, btn)
  if btn ~= "RightButton" or not (IsControlKeyDown and IsControlKeyDown()) then return end
  if (IsAltKeyDown and IsAltKeyDown()) or (IsShiftKeyDown and IsShiftKeyDown()) then return end
  local im = S.ItemMenuIsOn and S:ItemMenuIsOn() and S.ItemMenuCfg and S.ItemMenuCfg()
  if type(im) == "table" and (im.mod == nil or im.mod == "ctrl") then return end
  local r = self.rec
  local id = r and not r.empty and tonumber(r.id)
  if not id or not S.BiBTrack then return end
  local on = S.BiBIsTracked(id)
  local nm = (GII and GII(id)) or ("Item " .. id)
  UI:Menu(self, {
    { text = nm, title = true },
    { text = on and "Stop tracking in the bank window" or "Track how many I have (bottom of the bank window)", func = function()
      S.BiBTrack(id, not on)
      S:Print(on and "No longer tracked." or ("Tracked - see the bottom of your bank window (" .. (S.standalone and "/boab bank" or "/ccenter bank") .. ")."))
    end },
    { text = "Put it in a section...", func = function() C_Timer.After(0, function() CS.itemMenu(self, id) end) end },
    id ~= 6948 and { text = S.BiBHearth.find(id) and "Take it off the active bar" or "Put it on the active bar", func = function()
      if S.BiBHearth.find(id) then S.BiBHearth.remove(id) else S.BiBHearth.add(id) end
    end } or nil,
  })
end
-- Slot buttons are only ever made out of combat (rev 29): one made in combat is tainted for the
-- whole session, so using items from it (or casting a spell on them) is blocked - "can't use
-- items out of the bags sometimes" (user 2026-12-22; BugGrabber: ADDON_ACTION_FORBIDDEN 'CCBOAB'
-- UseContainerItem). warmSlots() builds them all ahead; in combat a missing one is skipped and
-- PLAYER_REGEN_ENABLED lays the window out again.
local slotsShort = false
local function getButton(bag, slot)
  local key = bag .. ":" .. slot
  local b = btns[key]
  if not b then
    if combat() then slotsShort = true; return nil end
    b = makeButton(bag, slot); btns[key] = b
    b:HookScript("PostClick", trackMenu)
    b:HookScript("PostClick", function(self, btn) if own.Loot and own.Loot.click then own.Loot.click(self, btn) end end)
  end
  return b
end

local function qColor(q)
  if q == nil then return end
  local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  if qc then return qc.r, qc.g, qc.b end
  if GetItemQualityColor then local ok, r, g, b = pcall(GetItemQualityColor, q); if ok and r then return r, g, b end end
  local fall = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 }, { 0.9, 0.8, 0.5 }, { 0, 0.8, 1 } }
  local f = fall[q]; if f then return f[1], f[2], f[3] end
end

local function slotLook(b, c)
  local th = TH()
  local nt = b.GetNormalTexture and b:GetNormalTexture()
  if type(nt) ~= "table" or type(nt.SetAlpha) ~= "function" then nt = nil end
  local mine = c.theme == "own"                         -- (kinds of slots and backgrounds belong to your own colours)
  if mine and c.slot == "blizzard" and not b.bibBar then
    b.bibBg:SetTexture("Interface\\Buttons\\UI-EmptySlot-Disabled"); b.bibBg:SetTexCoord(0.14, 0.86, 0.14, 0.86); b.bibBg:SetVertexColor(1, 1, 1, 1); b.bibBg:Show()
    if nt then nt:SetAlpha(1); local s = c.size * 64 / 37; nt:ClearAllPoints(); nt:SetPoint("CENTER"); nt:SetSize(s, s) end
  else
    if nt then nt:SetAlpha(0) end
    if mine and c.slot == "none" then b.bibBg:Hide()
    else
      local col = th.field
      b.bibBg:SetTexCoord(0, 1, 0, 1)
      b.bibBg:SetColorTexture(col[1], col[2], col[3], mine and c.slotAlpha or 0.85); b.bibBg:Show()
    end
  end
end

local function paint(b, r, c)
  b.rec = r
  local th = TH()
  applyRound(b, b.bibBar and c.barRound or c.round)
  slotLook(b, c)
  quietTemplate(b)
  if r.empty then
    b.bibIcon:SetTexture(nil); b.bibIcon:Hide()
    b.bibCount:SetText(""); b.bibCount:Hide()
    b.bibLvl:SetText(""); b.bibCoin:Hide(); b.bibBang:Hide(); b.bibGlow:Hide()
    if b.bibQuest then b.bibQuest:Hide() end
    if b.bibCool and b.bibCool.Clear then pcall(b.bibCool.Clear, b.bibCool) elseif b.bibCool then b.bibCool:Hide() end
    b.bibFree:SetText((c.empty == "one" and (r.freeCount or 0) > 1) and ("|cff888888" .. r.freeCount .. "|r") or "")
    setEdge(b)                              -- free slots: no border, nothing lit up
    b.bibDim:Hide(); b.bibBad:Hide()
    b.bibHas = nil
    if own.Loot and own.Loot.mark then own.Loot.mark(b, r) end
    return
  end
  b.bibHas = true
  local ef = euiFont() or ""
  local flat = th.flat and true or false
  local ek = ef .. (b.bibBar and "#" or "") .. (flat and "+" or "")
  if b.bibFontK ~= ek then
    b.bibFontK = ek
    local z = (flat or b.bibBar) and 0.08 or 0      -- (on the active bar always without the frame drawn in the icon)
    pcall(b.bibIcon.SetTexCoord, b.bibIcon, z, 1 - z, z, 1 - z)
    pcall(b.bibLvl.SetFont, b.bibLvl, ef ~= "" and ef or "Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    if ef ~= "" then pcall(b.bibCount.SetFont, b.bibCount, ef, 11, "OUTLINE")
    elseif NumberFontNormal and b.bibCount.SetFontObject then pcall(b.bibCount.SetFontObject, b.bibCount, NumberFontNormal) end
  end
  b.bibFree:SetText("")
  b.bibIcon:SetTexture(r.icon or QMARK); b.bibIcon:Show()
  b.bibIcon:SetDesaturated(r.locked and true or false)
  if r.count and r.count > 1 then b.bibCount:SetText(r.count > 9999 and (math.floor(r.count / 1000) .. "k") or r.count); b.bibCount:Show()
  else b.bibCount:SetText(""); b.bibCount:Hide() end
  -- quality edge (quest items gold)
  local qr, qg, qb = nil, nil, nil
  local bad = c.markBad ~= false and COL.cant(r)
  -- (can't be used: only a red layer inside the border - the border keeps its own colour, user 2026-12-25)
  if r.quest and c.questMark then qr, qg, qb = COL.get("quest")
  elseif c.quality and (r.quality or 1) >= 2 then
    qr, qg, qb = qColor(r.quality)
    if qr then qr, qg, qb = COL.mix(qr, qg, qb, COL.bright("quality")) end
  elseif c.theme ~= "own" or c.slot == "theme" then qr, qg, qb = th.edge[1], th.edge[2], th.edge[3] end
  if bad then
    local br, bg, bb = COL.get("bad")
    b.bibBad:SetColorTexture(br, bg, bb, math.min(0.8, 0.38 * COL.bright("bad")))
    local inset = qr and not b.bibBar and 1.5 or 0                  -- (the border's thickness; no border = all of it)
    if b.bibBadIn ~= inset then
      b.bibBadIn = inset
      b.bibBad:ClearAllPoints(); b.bibBad:SetPoint("TOPLEFT", inset, -inset); b.bibBad:SetPoint("BOTTOMRIGHT", -inset, inset)
    end
  end
  b.bibBad:SetShown(bad)
  if b.bibBar then setEdge(b) else setEdge(b, qr, qg, qb, 1) end     -- (tiles on the active bar have their own)
  b.bibLvl:SetText((c.ilvl and (r.classID == 2 or r.classID == 4) and r.equipLoc and r.equipLoc ~= "" and (r.ilvl or 0) > 1) and r.ilvl or "")
  if c.quality and r.quality then local rr, gg, bb = qColor(r.quality); if rr then b.bibLvl:SetTextColor(rr, gg, bb) end end
  b.bibCoin:SetShown(c.junk and r.quality == 0 and not r.noValue and true or false)
  b.bibBang:SetShown(c.questMark and r.questStart and true or false)
  if b.bibQuest then b.bibQuest:Hide() end
  if c.newGlow and r.new then b.bibGlow:Look(c.newGlowStyle, 6, b.bibRound, b.bibBar and 38 - 2 * S.BiBHearth.px() or c.size) end
  b.bibGlow:SetShown(c.newGlow and r.new and true or false)
  local gl = COL.base("new")
  b.bibGlow:Color(gl[1], gl[2], gl[3], math.min(1, 0.6 * math.max(1, COL.bright("new"))))
  -- cooldown
  if b.bibCool and c.cool then
    local ok, st, du, en = pcall(function()
      if CC and CC.GetContainerItemCooldown then return CC.GetContainerItemCooldown(r.bag, r.slot) end
      if GetContainerItemCooldown then return GetContainerItemCooldown(r.bag, r.slot) end
    end)
    st, du, en = ok and clean(st), ok and clean(du), ok and clean(en)
    if st and du and du > 0 then
      if CooldownFrame_Set then pcall(CooldownFrame_Set, b.bibCool, st, du, en) elseif b.bibCool.SetCooldown then b.bibCool:SetCooldown(st, du) end
      b.bibCool:Show()
    elseif b.bibCool.Clear then pcall(b.bibCool.Clear, b.bibCool) end
  elseif b.bibCool and b.bibCool.Clear then pcall(b.bibCool.Clear, b.bibCool) end      -- (switched off while one was running)
  if own.Loot and own.Loot.mark then own.Loot.mark(b, r) end          -- (what it's for, rev 54: LootWindows.lua)
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
local function header(i)
  local h = headers[i]
  if not h then
    h = win.content:CreateFontString(nil, "OVERLAY")
    h:SetFontObject(UI.fSmall); h:SetJustifyH("LEFT"); h:SetWordWrap(false)
    headers[i] = h
  end
  return h
end

-- section names that only show while the mouse is over their section: names = { { fs, id, x, y, w, h } }
-- in host's coordinates, alpha = { [id] = how visible } (kept over a new layout)
function S.BiBFadeNames(host, scroll, names, alpha, el)
  local left, top = host:GetLeft(), host:GetTop()
  if not left or not top or not GetCursorPosition then return end
  local over = scroll:IsMouseOver()
  local s = host:GetEffectiveScale() or 1
  local mx, my = GetCursorPosition()
  mx, my = mx / s - left, top - my / s
  for _, n in ipairs(names) do
    local want = over and mx >= n.x and mx <= n.x + n.w and my >= n.y and my <= n.y + n.h and 1 or 0
    local a = alpha[n.id] or 0
    if a ~= want then
      a = want == 1 and math.min(1, a + el * 6) or math.max(0, a - el * 3)
      alpha[n.id] = a
      n.fs:SetAlpha(a)
    end
  end
end

local function applyBackground(c)
  local th = TH()
  local edge = th.edge
  local tex = c.theme == "own" and ({ marble = "Interface\\FrameGeneral\\UI-Background-Marble", rock = "Interface\\FrameGeneral\\UI-Background-Rock",
    dialog = "Interface\\DialogFrame\\UI-DialogBox-Background", dark = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    tooltip = "Interface\\Tooltips\\UI-Tooltip-Background" })[c.bg]
  if not tex then
    win.bibTex:Hide()
    UI.Flat(win, th.bg, c.bgAlpha, edge, 1, 2)
  else
    UI.Flat(win, { 0, 0, 0 }, 0, edge, 1, 2)
    if tex then
      win.bibTex:SetTexture(tex, true, true)
      if win.bibTex.SetHorizTile then win.bibTex:SetHorizTile(true); win.bibTex:SetVertTile(true) end
      win.bibTex:SetVertexColor(c.texColor[1], c.texColor[2], c.texColor[3], c.bgAlpha)
      win.bibTex:Show()
    else win.bibTex:Hide() end
  end
end

local function slotSig()
  local t = {}
  for _, bag in ipairs(bagList()) do t[#t + 1] = bag .. "=" .. numSlots(bag) .. ":" .. CS.family(bag) end
  return table.concat(t, ",")
end

local function searchText() return (win and win.search and win.search:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "") end

-- how dark what doesn't fit gets (rev 53)
function CS.shade(t, on)
  local a = math.max(0.1, math.min(1, tonumber(cfg().searchDim) or 0.7))
  if on and t.shade ~= a then t.shade = a; t:SetColorTexture(0, 0, 0, a) end
  t:SetShown(on and true or false)
end
local function dimAll()
  local q = searchText()
  local lit = CS.find and CS.find.lit
  for _, b in pairs(btns) do
    local r = b.rec
    if b:IsShown() and r then
      local dim = false
      if q ~= "" then dim = not matches(r, q) end
      if lit then dim = r.empty or not r.name or (r.id or "?") .. ":" .. r.name ~= lit end      -- (picked in the search's list, rev 46)
      if hoverBag ~= nil and r.bag ~= hoverBag then dim = true end
      if own.Loot and own.Loot.only and own.Loot.dims(r) then dim = true end
      CS.shade(b.bibDim, dim)
    end
  end
  CS.dim(q, hoverBag)
  if CS.find then CS.find.draw() end
end

local HS = {}             -- the hearthstone's own button (filled in below, before layout)
-- quick refresh: same buttons, new contents (in combat, or "keep the order while open").
-- false when an item landed in a slot that isn't on screen (then it needs a full layout)
local function repaint()
  local c = cfg()
  local list, total, free = scan()
  if not HS.still(list) then return false end
  CS.count(list)
  for _, r in ipairs(list) do
    local b = btns[r.bag .. ":" .. r.slot]
    if not r.empty and not (b and b:IsShown()) and (onlyBag == nil or onlyBag == r.bag) and not CS.hidden(r) then return false end
  end
  for _, r in ipairs(list) do
    local b = btns[r.bag .. ":" .. r.slot]
    if b and b:IsShown() then
      if r.empty and b.rec and b.rec.empty then r.freeCount = b.rec.freeCount end
      paint(b, r, c)
      local t = btns[r.bag .. ":" .. r.slot .. "+"]          -- (it's on the active bar: its slot in the bags)
      if t and t:IsShown() then paint(t, r, c) end
    end
  end
  win.freeText:SetText(c.free and (free .. " / " .. total .. " free") or "")
  HS.text()
  CS.redraw()
  dimAll()
  if own.Loot and own.Loot.drawRow then own.Loot.drawRow() end
  return true
end

-- money as gold / silver / copper in their own colours ("79g 50s 55c")
function S.BiBMoney(m)
  m = math.floor(tonumber(m) or 0)
  local neg = m < 0
  if neg then m = -m end
  local g, sv, c = math.floor(m / 10000), math.floor(m / 100) % 100, m % 100
  local out = {}
  local function n(v) return BreakUpLargeNumbers and BreakUpLargeNumbers(v) or tostring(v) end
  if g > 0 then out[#out + 1] = "|cffffd100" .. n(g) .. "g|r" end
  if sv > 0 or (g > 0 and c > 0) then out[#out + 1] = "|cffc7c7cf" .. sv .. "s|r" end
  if c > 0 or #out == 0 then out[#out + 1] = "|cffeda55f" .. c .. "c|r" end
  return (neg and "-" or "") .. table.concat(out, " ")
end
local function moneyText()
  return S.BiBMoney(GetMoney and GetMoney() or 0)
end

local refreshBagBar

---------------------------------------------------------------------------
-- The hearthstone's own button (rev 32, user 2026-12-23: "Make hearthstone its own unique button",
-- then "Add all as options in settings but make c default"). cfg().hearth:
--   "bar"   on the active bar under the search box (home, ready / time left)
--   "title" small button in the title bar     "foot" home button on a row above the bottom line
--   "tile"  big tile at the top of the items   "off"  a normal slot
-- The icon is the item's REAL slot button (right-click uses it like anywhere in the bags, its click
-- area covers the whole card). Left-click needs a secure button on top: those are never on the
-- window in combat - PLAYER_REGEN_DISABLED (still before the lockdown) takes them off, or the game
-- would refuse to open / close / move the bags in a fight. A hearthstone can't be used then anyway.
--
-- The active bar (rev 33, user 2026-12-23: "Make this a configurable active bar ... usable items /
-- items with cooldowns ... flasks they check for time remaining, show how many you have left or if
-- the buff is missing ... with nothing set it is just used for the hearth stone"):
-- cfg().activeBar[character] = { { id = item, warn = true / false / nil (automatic) }, ... }.
-- Each item is a tile: how many you have (all stacks), its cooldown, and its buff's time left or
-- "OFF" in red. The tile holds the smallest stack's real slot button (so right-click works in a
-- fight too); other stacks stay in their sections. Items you've run out of stay on the bar, grey.
-- Buffs can't be read in combat on Forever: the bar remembers when they end and watches your casts.
---------------------------------------------------------------------------
do
  local HEARTH = 6948
  local MAX = 16
  -- food and drink that leave a buff: buff spell -> items (from ForeverDB 2026-12-23: the buff isn't
  -- the item's own spell, that one is "Food" / "Drink")
  local FOOD, WEAPON = {}, {}
  local CURE = { [3386] = true }            -- elixirs that only cure something: no buff to miss
  for spell, ids in pairs({
    [19705] = { 7806, 7807, 7808, 11584, 17197, 17198, 17199 },
    [19709] = { 12211 },
    [19710] = { 16971 },
    [25661] = { 21023 },
    [1225779] = { 238638 },
    [1248406] = { 3663, 3665, 3666, 3729, 5472, 5474, 5479, 5525, 5526, 5527, 6038, 6888, 12213, 12214, 12215, 12218, 16766, 17222, 250068, 250078, 250080, 250081, 263509, 268912, 268913 },
    [1248420] = { 1017, 2680, 2684, 3662, 3664, 3727, 3728, 12209, 12212, 13851, 18045, 20074, 250069, 250072, 287973 },
    [1248421] = { 1082, 2682, 2683, 4457, 5477, 12210, 12216, 12224, 18254, 250066, 250067, 250073, 250075, 250076, 250077, 250079, 263512 },
    [1248422] = { 724, 2681, 2685, 2687, 2888, 3220, 3726, 5480, 6890, 20452, 250065, 250070, 250071, 250074, 274976 },
    [1248688] = { 733 },
    [1249519] = { 787, 4592, 6290, 8364, 13927, 13932, 13934 },
    [1249520] = { 5095, 6887, 13931, 13933, 13935, 21072, 21217, 274971 },
    [1249521] = { 4593, 4594, 5476, 6316, 8957, 13930 },
    [1249523] = { 13928, 13929, 287974 },
    [1249907] = { 10841 },
    [1249926] = { 249871, 249872, 249873, 249874, 249875, 249876 },
    [1249927] = { 249865, 249866, 249867, 249868, 249869, 249870 },
    [1294007] = { 267341 },
    [1319310] = { 286152 },
  }) do for _, id in ipairs(ids) do FOOD[id] = spell end end
  -- sharpening stones, weightstones, oils, poisons: they go on your weapon, not on you
  for _, id in ipairs({ 2862, 2863, 2871, 2892, 2893, 3239, 3240, 3241, 3775, 3776, 3824, 3829, 5237, 6947, 6949, 6950, 6951, 7964, 7965, 8926, 8927, 8928, 8984, 8985, 9186, 10918, 10920, 10921, 10922, 12404, 12643, 18262, 20744, 20745, 20748, 20749, 20750, 20844, 23122, 23123, 217345, 217346, 217347, 226374, 234444, 287978, 287980 }) do WEAPON[id] = true end
  local BAR_H = 38
  local cards, used, want, overs = {}, {}, {}, {}
  local READY, WAIT, OFF = { 0.5, 0.86, 0.35 }, { 1, 0.82, 0 }, { 1, 0.3, 0.25 }
  local LOW = { 1, 0.6, 0.2 }               -- a buff about to run out (yellow is for cooldowns)
  local WHITE, GREY = { 1, 1, 1 }, { 0.72, 0.72, 0.72 }
  local function colours()                  -- your colours (Options > Colours); the tables stay the same ones
    for k, t in pairs({ up = READY, cd = WAIT, off = OFF, low = LOW }) do t[1], t[2], t[3] = COL.get(k) end
  end
  function HS.px() return math.max(0, math.min(6, math.floor(tonumber(cfg().barBorder) or 1))) end
  function HS.gap() return math.max(0, math.min(20, math.floor(tonumber(cfg().barGap) or 4))) end
  -- buff alerts: on at all, and here?
  function HS.alerts()
    local c = cfg()
    if c.barAlert == false then return false end
    local w = c.barAlertWhen
    if w == "group" then return IsInGroup and clean(IsInGroup()) and true or false
    elseif w == "instance" then
      local ok, _, kind = pcall(function() return IsInInstance() end)
      return ok and (kind == "party" or kind == "raid") or false
    elseif w == "notrest" then return not (IsResting and clean(IsResting())) end
    return true
  end
  local quiet = {}                          -- slot buttons whose own cooldown number is switched off
  HS.items = {}

  function HS.mode()
    local m = cfg().hearth
    return (m == "title" or m == "foot" or m == "tile" or m == "off") and m or "bar"
  end
  -- how the tiles show their times (user's pick 2026-12-23: strip by default, one / wide as options)
  function HS.timers()
    local m = cfg().barTimers
    return (m == "one" or m == "wide") and m or "strip"
  end
  local style = "strip"                     -- the one drawn now (wide needs the room for a tile)
  local function tileSize(inner)
    local m = HS.timers()
    if m == "wide" and inner < 102 then m = "strip" end
    if m == "strip" and cfg().barAlertText == "none" then m = "one" end      -- (nothing to write on the strip)
    style = m
    if m == "wide" then return 102, BAR_H elseif m == "strip" then return BAR_H, BAR_H + 14 end
    return BAR_H, BAR_H
  end
  -- the game writes a number of its own on cooldowns ("Show Numbers for Cooldowns"): not on the bar,
  -- which has its own - two on top of each other can't be read
  local function numbers(cool, on)
    if cool and cool.SetHideCountdownNumbers then pcall(cool.SetHideCountdownNumbers, cool, not on) end
  end
  -- the secure left-click buttons come off the window
  function HS.release()
    if combat() then return end
    for _, o in ipairs(overs) do o:Hide(); o:SetParent(UIParent); o:ClearAllPoints(); o.rec = nil end
  end
  local function makeOver()
    local o = CreateFrame("Button", "CCBOAB_Hearth" .. (#overs + 1), UIParent, "SecureActionButtonTemplate")
    o:RegisterForDrag("LeftButton")
    o:SetAttribute("useOnKeyDown", false)
    o:SetAttribute("type1", "item")                                       -- plain clicks only
    -- right-clicks go through to the real slot button (bank, trade, item menu... as always)
    if o.SetPassThroughButtons and pcall(o.SetPassThroughButtons, o, "RightButton") then
      o:RegisterForClicks("LeftButtonUp")
    else
      o:RegisterForClicks("LeftButtonUp", "RightButtonUp"); o:SetAttribute("type2", "item")
    end
    -- holding an item: put it down there, don't use the hearthstone
    o:SetScript("OnReceiveDrag", function(self) if self.rec and self.rec.bag and not combat() then pickup(self.rec.bag, self.rec.slot) end end)
    o:SetScript("PreClick", function(self, btn)
      if btn == "LeftButton" and self.rec and self.rec.bag and not combat() and CursorHasItem and CursorHasItem() then
        self:SetAttribute("type1", nil); self.held = true
        pickup(self.rec.bag, self.rec.slot)
      end
    end)
    -- no new layout between press and release: it would swallow the click (HS.busy)
    o:SetScript("OnMouseDown", function() HS.pressed = GetTime() end)
    o:SetScript("OnMouseUp", function() HS.pressed = nil end)
    o.hl = o:CreateTexture(nil, "HIGHLIGHT"); o.hl:SetAllPoints(); o.hl:SetColorTexture(1, 1, 1, 0.08)
    o:SetScript("OnEnter", function(self)
      local rec = self.rec
      if not rec then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if rec.bag and GameTooltip.SetBagItem then GameTooltip:SetBagItem(rec.bag, rec.slot)
      elseif GameTooltip.SetItemByID then GameTooltip:SetItemByID(tonumber(rec.id)) end
      if rec.tile then HS.tipLines(rec.tile) end
      GameTooltip:AddLine("|cff888888Click to use." .. (rec.bag and " Drag it to an action bar." or "") .. "|r")
      GameTooltip:Show()
    end)
    o:SetScript("OnLeave", function() GameTooltip:Hide() end)
    o:SetScript("OnDragStart", function(self) if self.rec and self.rec.bag and not combat() then pickup(self.rec.bag, self.rec.slot) end end)
    -- Shift-click (link), and the item menu's key: the same as on any slot
    o:SetScript("PostClick", function(self)
      HS.pressed = nil
      if self.held then
        self.held = nil
        if not combat() then self:SetAttribute("type1", "item") end
        return
      end
      local rec = self.rec
      if not rec or not rec.bag or not (IsModifiedClick and IsModifiedClick()) or not HandleModifiedItemClick then return end
      local link = CC and CC.GetContainerItemLink and CC.GetContainerItemLink(rec.bag, rec.slot)
      local loc = ItemLocation and ItemLocation.CreateFromBagAndSlot and ItemLocation:CreateFromBagAndSlot(rec.bag, rec.slot)
      if link then pcall(HandleModifiedItemClick, link, loc) end
    end)
    overs[#overs + 1] = o
    return o
  end
  function HS.busy() return HS.pressed ~= nil and GetTime() - HS.pressed < 1 end
  function HS.attach()
    if combat() or HS.fighting then return end
    HS.release()
    for i, w in ipairs(want) do
      local o = overs[i] or makeOver()
      o:SetParent(w.card); o:ClearAllPoints(); o:SetAllPoints(w.card)
      o:SetFrameLevel(w.card:GetFrameLevel() + 8)
      o:SetAttribute("item", "item:" .. tonumber(w.rec.id))
      o.rec = w.rec
      o:Show()
    end
  end

  -- everything back to normal slots; every layout starts with this
  local function reset()
    HS.release()
    for _, b in ipairs(used) do b.bibBar = nil; b:SetHitRectInsets(0, 0, 0, 0); b:SetParent(holder(b.bag)) end
    for i = #quiet, 1, -1 do numbers(quiet[i], true); quiet[i] = nil end
    wipe(used); wipe(want)
    for _, f in pairs(cards) do f:Hide() end
    HS.rec, HS.main = nil, nil
    wipe(HS.items)
    if HS.gear then HS.gear:Hide(); HS.catch:Hide() end
    HS.height = 0
  end

  -- your items on the bar -------------------------------------------------
  function HS.list()
    local c = cfg()
    c.activeBar = type(c.activeBar) == "table" and c.activeBar or {}
    local key = S.BiBShareKey(S.BiBCharKey and S.BiBCharKey())
    if not key then return {} end                        -- (not known yet while logging in)
    if type(c.activeBar[key]) ~= "table" then c.activeBar[key] = {} end
    return c.activeBar[key]
  end
  function HS.find(id)
    id = tonumber(id)
    for i, e in ipairs(HS.list()) do if e.id == id then return i, e end end
  end
  function HS.changed()
    S:RefreshBiB(true)
    HS.floatDraw()
    if HS.drawSetup then HS.drawSetup() end
  end
  function HS.add(id)
    id = tonumber(id)
    if not id or id == HEARTH or HS.find(id) then return false end
    local l = HS.list()
    if #l >= MAX then S:Print("The active bar is full (" .. MAX .. " items). Take one off first.") return false end
    l[#l + 1] = { id = id }
    HS.changed()
    return true
  end
  function HS.remove(id)
    local i = HS.find(id)
    if i then table.remove(HS.list(), i); HS.changed() end
  end
  function HS.move(id, by)
    local l, i = HS.list(), HS.find(id)
    local to = i and i + by
    if to and to >= 1 and to <= #l then l[i], l[to] = l[to], l[i]; HS.changed() end
  end
  -- an item dropped from the cursor
  function HS.drop()
    local kind, id
    if GetCursorInfo then kind, id = GetCursorInfo() end
    if kind ~= "item" then return end
    if ClearCursor then ClearCursor() end
    HS.add(id)
  end

  -- buffs ------------------------------------------------------------------
  local memo = {}                          -- item id -> { up = , ends = , known = } as last seen
  local function useSpell(id)
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not f then return end
    local ok, name, spell = pcall(f, id)
    if ok then return clean(name), clean(spell) end
  end
  local function class(id)
    if not GIII then return end
    local ok, _, _, _, _, _, cl, sub = pcall(GIII, id)
    if ok then return cl, sub end
  end
  local function lasts() local c = cfg(); c.buffLasts = type(c.buffLasts) == "table" and c.buffLasts or {}; return c.buffLasts end
  -- should a missing buff be pointed out? your own choice, else: elixirs, flasks, food that leaves a
  -- buff, weapon oils / stones / poisons, and anything else once it was seen giving a buff of 5 min +
  -- (potions never by themselves)
  function HS.warns(e)
    if e.warn ~= nil then return e.warn end
    if FOOD[e.id] or WEAPON[e.id] then return true end
    local cl, sub = class(e.id)
    if cl == 0 and (sub == 2 or sub == 3) and not CURE[e.id] then return true end
    return not (cl == 0 and sub == 1) and (tonumber(lasts()[e.id]) or 0) >= 300
  end
  local function hidden()
    if combat() then return true end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
      local ok, v = pcall(C_Secrets.ShouldAurasBeSecret)
      if ok and not (issecretvalue and issecretvalue(v)) and v then return true end
    end
    return false
  end
  local function nameOfSpell(s)
    local ok, n = pcall(function() return (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(s)) or (GetSpellInfo and (GetSpellInfo(s))) end)
    return ok and clean(n) or nil
  end
  local function aura(spell, name)
    local A = C_UnitAuras
    if not A then return nil, false end
    local ok, d = false, nil
    if spell and A.GetPlayerAuraBySpellID then ok, d = pcall(A.GetPlayerAuraBySpellID, spell) end
    if not d and name and A.GetAuraDataBySpellName then
      local ok2, d2 = pcall(A.GetAuraDataBySpellName, "player", name, "HELPFUL")
      ok, d = ok or ok2, ok2 and d2 or nil
    end
    return d, ok
  end
  -- returns up (true / false / nil = can't tell), seconds left (nil = no limit / unknown)
  local function buff(id)
    local m = memo[id] or {}; memo[id] = m
    local now = GetTime()
    if WEAPON[id] then
      local ok, main, mainT, _, _, off, offT = pcall(function()
        local f = C_Item and C_Item.GetWeaponEnchantInfo
        if not (f and Enum and Enum.WeaponSlot) then return GetWeaponEnchantInfo() end      -- (the old one: only there with the game's own fallbacks)
        local on, t
        for _, slot in pairs(Enum.WeaponSlot) do for _, e in pairs(f(slot) or {}) do
          if clean(e.hasEnchant) then on = true; local l = tonumber(clean(e.timeLeft)); if l and l > 0 then t = math.min(t or math.huge, l) end end
        end end
        return on or false, t
      end)
      if ok and not (issecretvalue and (issecretvalue(main) or issecretvalue(mainT) or issecretvalue(off) or issecretvalue(offT))) then
        -- (main / off hand: the first one to run out counts)
        local t
        if main and tonumber(mainT) then t = mainT / 1000 end
        if off and tonumber(offT) then t = math.min(t or math.huge, offT / 1000) end
        m.known, m.up, m.ends = true, (main or off) and true or false, t and now + t or nil
      end
    elseif not hidden() then
      local uname, uspell = useSpell(id)
      local spell = FOOD[id] or uspell
      local d, ok = aura(spell, FOOD[id] and nameOfSpell(spell) or uname)
      if ok then
        local ends, du = d and clean(d.expirationTime) or nil, d and clean(d.duration) or nil
        m.known, m.up, m.ends = true, d and true or false, type(ends) == "number" and ends > 0 and ends or nil
        if type(du) == "number" and du > 0 then lasts()[id] = du end
      end
    end
    if not m.known then return nil end
    if m.up and m.ends then
      if m.ends <= now then return false end
      return true, m.ends - now
    end
    return m.up
  end
  -- keep every item's buff in mind while it can be read, bags open or not: a fight can start any time
  local peekQueued
  local function peek()
    peekQueued = false
    if not S.db or combat() or HS.fighting or hidden() then return end
    for _, e in ipairs(HS.list()) do buff(e.id) end
  end
  local function peekSoon(wait)
    if peekQueued then return end
    peekQueued = true
    C_Timer.After(wait, peek)
  end
  S:On("UNIT_AURA", function(_, unit) if clean(unit) == "player" and not combat() and S.db and #HS.list() > 0 then peekSoon(0.5) end end)
  S:On("UNIT_INVENTORY_CHANGED", function(_, unit) if clean(unit) == "player" and not combat() and S.db and #HS.list() > 0 then peekSoon(0.5) end end)
  S:On("PLAYER_ENTERING_WORLD", function() peekSoon(3) end)
  S:On("PLAYER_REGEN_ENABLED", function() peekSoon(0.5) end)      -- what changed during the fight
  -- your own casts can be read in a fight, the buffs they give can't
  S:On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spell)
    spell = clean(spell)
    if clean(unit) ~= "player" or not spell or not S.db then return end
    for _, e in ipairs(HS.list()) do
      if WEAPON[e.id] then
        local _, s = useSpell(e.id)
        if s == spell then memo[e.id] = { known = true, up = true } end
      elseif not FOOD[e.id] then
        local _, s = useSpell(e.id)
        local du = tonumber(lasts()[e.id])
        if s == spell and (du or HS.warns(e)) then memo[e.id] = { known = true, up = true, ends = du and GetTime() + du or nil } end
      end
    end
  end)
  local function cooldown(id)
    local ok, st, du = pcall(function()
      if CC and CC.GetItemCooldown then return CC.GetItemCooldown(id) end
      if C_Item and C_Item.GetItemCooldown then return C_Item.GetItemCooldown(id) end
      return GetItemCooldown(id)
    end)
    st, du = ok and clean(st) or nil, ok and clean(du) or nil
    if type(st) ~= "number" or type(du) ~= "number" or st <= 0 or du <= 2 then return nil end
    local t = st + du - GetTime()
    if t > 0 then return t, st, du end
  end
  -- a cooldown: 1:48 while it's short enough to watch
  local short
  local function clock(t)
    t = math.ceil(t)
    if t >= 60 and t < 600 then return string.format("%d:%02d", math.floor(t / 60), t % 60) end
    return short(t)
  end
  function short(t)
    if t >= 5400 then return math.floor(t / 3600 + 0.5) .. "h" end
    if t >= 60 then return math.ceil(t / 60) .. "m" end
    return math.ceil(t) .. "s"
  end
  local function long(t)
    if t >= 5400 then return string.format("%.1f hours", t / 3600) end
    if t >= 60 then return math.ceil(t / 60) .. " min" end
    return math.ceil(t) .. " sec"
  end
  local function worn(id)
    local f = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
    local ok, v = pcall(function() return f and f(id) end)
    return ok and clean(v) and true or false
  end

  -- take the hearthstone and your bar's items out of the list (one stack each, the smallest)
  function HS.pull(list, w)
    reset()
    local m, l = HS.mode(), HS.list()
    if m == "off" and #l == 0 then return list end
    local pick, total, gone = {}, {}, {}
    for _, e in ipairs(l) do total[e.id] = 0 end
    for _, r in ipairs(list) do
      local id = not r.empty and tonumber(r.id) or nil
      if id == HEARTH and m ~= "off" and not HS.rec then HS.rec = r; gone[r] = true
      elseif id and total[id] then
        total[id] = total[id] + (r.count or 1)
        if not pick[id] or (r.count or 1) < (pick[id].count or 1) then pick[id] = r end
      end
    end
    local c = cfg()
    if not combat() then                     -- (their other stacks too: one of them goes on the bar when this one is used up in a fight)
      for _, r in ipairs(list) do
        local id = not r.empty and tonumber(r.id) or nil
        if id and total[id] and (c.noSort or CS.boxHas(r)) then HS.twin(r.bag, r.slot) end
      end
    end
    for _, e in ipairs(l) do
      HS.items[#HS.items + 1] = { e = e, id = e.id, r = pick[e.id], total = total[e.id] }
      if pick[e.id] then gone[pick[e.id]] = true end
    end
    local out = {}
    local keep = c.noSort      -- (sorting off: it's in its slot in the bags too)
    for _, r in ipairs(list) do
      if not gone[r] then out[#out + 1] = r
      elseif keep or CS.boxHas(r) then out[#out + 1] = setmetatable({ onBar = true }, { __index = r }) end
    end
    return out
  end
  -- An item on the bar is shown in its slot in the bags as well where every slot has its place (user 2026-12-26: "items
  -- should not be greyed out and locked if on the active bar"). The bar has the slot's button, so the bags get a second
  -- one for the same slot, like any other. Those are never made in a fight either: until it's over a plain picture stands in.
  function HS.twin(bag, slot)
    local key = bag .. ":" .. slot .. "+"
    local b = btns[key]
    if not b then
      if combat() then slotsShort = true; return nil end
      b = makeButton(bag, slot); btns[key] = b
      b:HookScript("PostClick", trackMenu)
      b:HookScript("PostClick", function(self, btn) if own.Loot and own.Loot.click then own.Loot.click(self, btn) end end)
      b:Hide()
    end
    return b
  end
  local ghosts, ghostN = {}, 0
  function HS.noGhosts() ghostN = 0; for _, f in ipairs(ghosts) do f:Hide() end end
  function HS.ghost(r, x, y, size)
    ghostN = ghostN + 1
    local f = ghosts[ghostN]
    if not f then
      f = CreateFrame("Frame", nil, win.content); ghosts[ghostN] = f
      f:SetFrameLevel(win.content:GetFrameLevel() + 3)
      f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetAllPoints(); f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      f.count = UI:Text(f, "", "small", "RIGHT"); f.count:SetPoint("BOTTOMRIGHT", -2, 2)
      f:EnableMouse(true)
      f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetBagItem then pcall(GameTooltip.SetBagItem, GameTooltip, self.bag, self.slot) end
        GameTooltip:Show()
      end)
      f:SetScript("OnLeave", function() GameTooltip:Hide() end)
      local function holding() return CursorHasItem and CursorHasItem() end
      local function drop(self)
        if self.dropped == GetTime() then return end           -- (one drop can come in twice)
        self.dropped = GetTime(); pickup(self.bag, self.slot)
      end
      f:RegisterForDrag("LeftButton")
      f:SetScript("OnReceiveDrag", drop)
      f:SetScript("OnMouseUp", function(self) if holding() then drop(self) end end)
      f:SetScript("OnDragStart", function(self) if not holding() then pickup(self.bag, self.slot) end end)
    end
    f.bag, f.slot = r.bag, r.slot
    f.what, f.at = r.name, r.bag .. ":" .. r.slot
    f.icon:SetTexture(r.icon); f.count:SetText((r.count or 1) > 1 and r.count or "")
    f:SetSize(size, size); f:ClearAllPoints(); f:SetPoint("TOPLEFT", win.content, "TOPLEFT", x, -y); f:Show()
  end
  -- are they still in the same slots? (a quick repaint would draw another item in the card)
  -- also brings the counts up to date
  function HS.still(list)
    if HS.mode() == "off" and #HS.items == 0 then return true end
    local at, total = {}, {}
    for _, r in ipairs(list) do
      local id = not r.empty and tonumber(r.id) or nil
      at[r.bag .. ":" .. r.slot] = id
      if id then total[id] = (total[id] or 0) + (r.count or 1) end
    end
    if HS.mode() ~= "off" and (total[HEARTH] ~= nil) ~= (HS.rec ~= nil) then return false end
    if HS.rec and at[HS.rec.bag .. ":" .. HS.rec.slot] ~= HEARTH then return false end
    for _, t in ipairs(HS.items) do
      if (total[t.id] ~= nil) ~= (t.r ~= nil) then return false end
      if t.r and at[t.r.bag .. ":" .. t.r.slot] ~= t.id then return false end
    end
    for _, t in ipairs(HS.items) do
      t.total = total[t.id] or 0
      if t.total == 0 and t.f and worn(t.id) ~= (t.worn and true or false) then return false end
    end
    return true
  end

  local floats = {}                         -- the tiles of the bar on the screen (reset() leaves them alone)
  local function card(key, parent, store)
    store = store or cards
    local f = store[key]
    if not f then
      f = CreateFrame("Frame", nil, parent)
      f.holders = {}
      f.name = UI:Text(f, "", "normal"); f.home = UI:Text(f, "", "small"); f.state = UI:Text(f, "", "small", "RIGHT")
      for _, t in ipairs({ f.name, f.home, f.state }) do t:SetWordWrap(false) end
      UI:Skin(f, function(self, th) local a = self.bare and 0 or 1; UI.Flat(self, th.panel2, a, th.edge, self.thin and 0 or a) end)
      store[key] = f
    end
    f:SetFrameLevel(parent:GetFrameLevel() + 4)
    f:ClearAllPoints(); f:Show()
    return f
  end
  -- the item's real slot button inside a card; its click area covers the card
  local function slotIn(f, r, size, x, y, w, h)
    if r then want[#want + 1] = { card = f, rec = r } end
    local b = getButton(r.bag, r.slot)
    if not b then return end
    local hold = f.holders[r.bag]
    if not hold then
      hold = CreateFrame("Frame", nil, f); hold:SetID(r.bag); hold:SetAllPoints()
      f.holders[r.bag] = hold
    end
    b:SetParent(hold); b:SetSize(size, size); b:ClearAllPoints()
    b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
    b:SetFrameLevel(f:GetFrameLevel() + 3)
    b:SetHitRectInsets(-x, -math.max(0, w - x - size), -y, -math.max(0, h - y - size))
    b:Show()
    b.bibBar = f.kind == "item" or nil
    paint(b, r, cfg())
    if b.bibCool and (f.kind == "item" or f.kind == "bar") then numbers(b.bibCool, false); quiet[#quiet + 1] = b.bibCool end
    used[#used + 1] = b
    return b
  end

  -- time left: nil = ready, false = the game doesn't say
  local function left(r)
    local ok, st, du = pcall(function()
      if CC and CC.GetContainerItemCooldown then return CC.GetContainerItemCooldown(r.bag, r.slot) end
      return GetContainerItemCooldown(r.bag, r.slot)
    end)
    st, du = ok and clean(st) or nil, ok and clean(du) or nil
    if type(st) ~= "number" or type(du) ~= "number" then return false end
    if st <= 0 or du <= 2 then return nil end                 -- (2: the global cooldown)
    local t = st + du - GetTime()
    return t > 0 and t or nil
  end
  local texts
  function HS.text()
    colours()
    for _, t in ipairs(HS.items) do if t.f then texts(t) end end
    local f, r = HS.main, HS.rec
    if not f or not r then return end
    local ok, home = pcall(function() return GetBindLocation and GetBindLocation() end)
    home = ok and clean(home) or nil
    if type(home) ~= "string" or home == "" then home = "Home" end
    local t = left(r)
    local short = t and (t >= 60 and (math.ceil(t / 60) .. " min") or (math.ceil(t) .. " sec"))
    local col = t and WAIT or READY
    f.state:SetText(t == false and "" or t and (f.kind == "bar" and not f.tight and ("Ready in " .. short) or short) or "Ready")
    f.state:SetTextColor(col[1], col[2], col[3])
    f.home:SetText(home)
    if f.kind == "bar" then f.name:SetText(r.name or "Hearthstone") end
    if f.kind == "foot" then
      local w = math.min(math.max(80, (win:GetWidth() or 300) - 20), 27 + (f.home:GetStringWidth() or 40) + 10 + (f.state:GetStringWidth() or 30) + 10)
      f:SetWidth(w)
      if f.slotBtn then f.slotBtn:SetHitRectInsets(-3, -math.max(0, w - 21), -3, -3) end
    end
  end

  -- one item's tile ----------------------------------------------------------
  local function tile(i, parent)
    local f = card("item" .. i, parent or win, parent and floats or nil)
    f.kind = "item"
    if not f.top then
      f.name:Hide(); f.home:Hide(); f.state:Hide()
      f.icon = f:CreateTexture(nil, "ARTWORK"); 
      f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      -- texts and the coloured edge sit above the slot button
      f.top = CreateFrame("Frame", nil, f); f.top:SetPoint("TOPLEFT"); f.top:SetSize(BAR_H, BAR_H)
      edgeLines(f.top)
      f.strip = f:CreateTexture(nil, "ARTWORK"); f.strip:SetPoint("TOPLEFT", 0, -BAR_H); f.strip:SetPoint("BOTTOMRIGHT", 0, 0)
      f.time = f.top:CreateFontString(nil, "OVERLAY", nil, 7)
      f.cd = f.top:CreateFontString(nil, "OVERLAY", nil, 7)
      f.what = f.top:CreateFontString(nil, "OVERLAY", nil, 7)       -- "wide": the words in front of the times
      f.what2 = f.top:CreateFontString(nil, "OVERLAY", nil, 7)
      -- a worn trinket has no slot button to show its cooldown on
      local okc, cool = pcall(CreateFrame, "Cooldown", nil, f, "CooldownFrameTemplate")
      if okc and cool then f.cool = cool; cool:ClearAllPoints(); cool:SetAllPoints(f.icon); cool:Hide(); numbers(cool, false) end
      f.n = f.top:CreateFontString(nil, "OVERLAY", nil, 7); f.n:SetPoint("BOTTOMRIGHT", -3, 3)
      -- the glow of a buff alert (pulses by itself while it's shown)
      f.light = CreateFrame("Frame", nil, f); f.light:SetAllPoints(f.top); f.light:Hide()
      f.glow = COL.glowSet(f.light); f.glow:SetShown(true)
      pcall(function()
        local ag = f.light:CreateAnimationGroup()
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(0.25); a:SetToAlpha(1); a:SetDuration(0.7); ag:SetLooping("BOUNCE")
        f.pulse = ag
      end)
      f.bibIcon, f.bibCool = f.icon, f.cool               -- (for applyRound)
      -- (only reached when nothing lies on top: an item you've run out of, or in a fight)
      f:EnableMouse(true)
      f:SetScript("OnEnter", function(self)
        if not self.t then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.t.id) end
        HS.tipLines(self.t)
        GameTooltip:AddLine("|cff888888Right-click: take it off the bar|r")
        GameTooltip:Show()
      end)
      f:SetScript("OnLeave", function() GameTooltip:Hide() end)
      f:SetScript("OnMouseUp", function(self, btn)
        if btn ~= "RightButton" or not self.t then return end
        local id = self.t.id
        UI:Menu(self, { { text = (GII and GII(id)) or ("Item " .. id), title = true },
          { text = "Take it off the active bar", func = function() HS.remove(id) end },
          { text = "Set up the active bar...", func = function() HS.setup() end } })
      end)
    end
    local font = euiFont() or "Fonts\\FRIZQT__.TTF"
    local m = style
    if f.fontK ~= font .. m then
      f.fontK = font .. m
      f.style = m
      f.time:ClearAllPoints(); f.cd:ClearAllPoints(); f.what:ClearAllPoints(); f.what2:ClearAllPoints()
      if m == "wide" then
        f.what:SetPoint("LEFT", f, "LEFT", BAR_H + 5, 0); f.what2:SetPoint("LEFT", f, "LEFT", BAR_H + 5, -7)
      else
        f.cd:SetPoint("CENTER", f.top, "CENTER", 0, 4)
        if m == "strip" then f.time:SetPoint("CENTER", f.strip, "CENTER", 0, 0) else f.time:SetPoint("CENTER", f.top, "CENTER", 0, 4) end
      end
      f.lines = nil
      for fs, size in pairs({ [f.time] = m == "one" and 13 or 11, [f.cd] = m == "wide" and 11 or 13, [f.n] = 11, [f.what] = 10, [f.what2] = 10 }) do
        fs:SetFont("Fonts\\FRIZQT__.TTF", size, "OUTLINE")          -- (always loads; then the look's own)
        pcall(fs.SetFont, fs, font, size, "OUTLINE")
      end
    end
    -- roundness: the icon and the shade by a mask, the border by rings; only the wide style has a card behind it
    local lvl = math.max(0, math.min(5, math.floor(tonumber(cfg().barRound) or 0)))
    applyRound(f, lvl)
    f.lvl = lvl
    local px = HS.px()
    f.icon:ClearAllPoints(); f.icon:SetPoint("TOPLEFT", px, -px); f.icon:SetSize(BAR_H - 2 * px, BAR_H - 2 * px)
    f.glow:Look(cfg().barGlowStyle or "outer", cfg().barGlowWidth, lvl, BAR_H, px)
    if f.bibMask and not f.maskAt then f.maskAt = true; f.bibMask:ClearAllPoints(); f.bibMask:SetAllPoints(f.icon) end
    local bare, thin = m ~= "wide", px == 0
    if f.bare ~= bare or f.thin ~= thin then
      f.bare, f.thin = bare, thin
      local th, a = UI:Theme(), bare and 0 or 1
      UI.Flat(f, th.panel2, a, th.edge, thin and 0 or a)
    end
    f.light:SetFrameLevel(f:GetFrameLevel() + 5); f.top:SetFrameLevel(f:GetFrameLevel() + 6)
    return f
  end
  -- a tile's border: as many pixels as you want, square by lines, rounded by rings (each about 2 px)
  function HS.edge(f, r, g, bl, a)
    local px, lvl = HS.px(), f.lvl or 0
    local k = px .. "/" .. lvl
    f.ring = f.ring or {}
    if f.edgeK ~= k then
      f.edgeK = k
      local e = f.top.edge
      if px > 0 then e[1]:SetHeight(px); e[2]:SetHeight(px); e[3]:SetWidth(px); e[4]:SetWidth(px) end
      for i = 1, 4 do e[i]:SetShown(px > 0 and lvl == 0) end
      local n = (px == 0 or lvl == 0) and 0 or math.max(1, math.floor(px / 1.8 + 0.5))
      for i = 1, math.max(n, #f.ring) do
        local t = f.ring[i]
        if not t then t = f.top:CreateTexture(nil, "OVERLAY", nil, 6); f.ring[i] = t end
        t:SetShown(i <= n)
        if i <= n then
          local off = n > 1 and (i - 1) * (px - 1.8) / (n - 1) or 0
          t:SetTexture(own.MEDIA .. "UI\\rring" .. lvl)
          t:ClearAllPoints(); t:SetPoint("TOPLEFT", off, -off); t:SetPoint("BOTTOMRIGHT", -off, off)
        end
      end
    end
    if px == 0 then return end
    if lvl == 0 then for i = 1, 4 do f.top.edge[i]:SetColorTexture(r, g, bl, a or 1) end
    else for _, t in ipairs(f.ring) do t:SetVertexColor(r, g, bl, a or 1) end end
  end
  local function put(fs, text, col)
    fs:SetText(text or "")
    if col then fs:SetTextColor(col[1], col[2], col[3]) end
  end
  texts = function(t)
    local f = t.f
    local up, secs = buff(t.id)
    local c = cfg()
    local warn = HS.warns(t.e) and HS.alerts()
    local cd, st, du = cooldown(t.id)
    t.up, t.secs, t.cd, t.missing = up, secs, cd, warn and up == false
    -- the buff: time left, "ON" (no time known), or OFF when it should be there
    local low = up and secs and secs < (tonumber(c.barAlertLow) or 5) * 60 or false
    local col = up and (low and LOW or READY) or t.missing and OFF or nil
    local lit = warn and (c.barAlertGlow == "low" and (low or t.missing) or c.barAlertGlow == "missing" and t.missing) or false
    if lit then f.glow:Color(col[1], col[2], col[3], math.min(1, (f.glow.whole and 0.7 or 1) * COL.bright("alert"))) end
    if f.lit ~= lit then f.lit = lit; f.light:SetShown(lit); if f.pulse and not lit then f.pulse:Stop() end end
    if lit and f.pulse and not f.pulse:IsPlaying() then f.pulse:Play() end          -- (hiding a tile stops it)
    local words = c.barAlertText ~= "times" and c.barAlertText ~= "none"
    local btext = up and (secs and c.barAlertText ~= "none" and short(secs) or not secs and words and "ON") or t.missing and words and "OFF" or nil
    local tint = c.barBorderBuff ~= false
    if col and tint then HS.edge(f, col[1], col[2], col[3], 1) else HS.edge(f, COL.get("border")) end
    -- how many: every stack together (worn trinkets and other single things: no number)
    local cl = class(t.id)
    local none = t.total == 0 and not t.worn
    put(f.n, (none or t.total > 1 or (cl == 0 and t.total > 0)) and tostring(t.total) or "", none and OFF or WHITE)
    if f.slotBtn then f.slotBtn.bibCount:SetText("") end       -- (that one is just this stack)
    -- the cooldown's shade on worn trinkets
    if f.cool then
      if cd and not f.slotBtn and cfg().cool then
        if f.coolAt ~= st + du then f.coolAt = st + du; pcall(f.cool.SetCooldown, f.cool, st, du) end
        f.cool:Show()
      else f.coolAt = nil; f.cool:Hide() end
    end
    local m = f.style
    f.strip:SetShown(m == "strip")
    if m == "wide" then
      -- beside the icon, two lines at most: buff, none left, cooldown
      local w1, t1, c1, w2, t2, c2
      local function line(w, x, c)
        if not w1 then w1, t1, c1 = w, x, c elseif not w2 then w2, t2, c2 = w, x, c end
      end
      if btext then line("Buff", btext, col) elseif col and c.barAlertText == "times" then line("Buff", "", col) end
      if none then line("None left", "", OFF) end
      if cd then line("CD", clock(cd), WAIT) end
      if not w1 and t.missing then w1, t1 = "", ""                  -- (a missing buff with its text off)
      elseif not w1 then line("Ready", "", READY) end
      local lines = w2 and 2 or 1
      if f.lines ~= lines then
        f.lines = lines
        f.what:ClearAllPoints(); f.what:SetPoint("LEFT", f, "LEFT", BAR_H + 5, lines == 2 and 7 or 0)
        f.time:ClearAllPoints(); f.time:SetPoint("RIGHT", f, "RIGHT", -6, lines == 2 and 7 or 0)
        f.cd:ClearAllPoints(); f.cd:SetPoint("RIGHT", f, "RIGHT", -6, -7)
      end
      put(f.what, w1, t1 == "" and c1 or GREY); put(f.time, t1, c1)
      put(f.what2, w2, t2 == "" and c2 or GREY); put(f.cd, t2, c2)
      return
    end
    put(f.what, ""); put(f.what2, "")
    if m == "one" then
      -- one number: the buff while it's up, then the cooldown, then OFF ("ON" gives way to a real time)
      if btext and up and (secs or not cd) then put(f.time, btext, col); put(f.cd, "")
      elseif cd then
        put(f.time, ""); put(f.cd, clock(cd), WAIT)
        if not col and tint then HS.edge(f, WAIT[1], WAIT[2], WAIT[3], 1) end
      else put(f.time, btext, col); put(f.cd, "") end
      return
    end
    -- the cooldown on the icon, the buff on the strip under it
    put(f.cd, cd and clock(cd), WAIT); put(f.time, btext, col)
    if col then f.strip:SetColorTexture(col[1] * 0.25, col[2] * 0.25, col[3] * 0.25, 1) else f.strip:SetColorTexture(0, 0, 0, 0.25) end
  end
  function HS.tipLines(t)
    if not t.f then return end
    if t.worn and t.total == 0 then GameTooltip:AddLine("Equipped", 1, 1, 1)
    else GameTooltip:AddLine("You have " .. t.total .. " in your bags", 1, 1, 1) end
    if t.up then GameTooltip:AddLine(t.secs and ("Buff: " .. long(t.secs) .. " left") or "Buff: active", READY[1], READY[2], READY[3])
    elseif t.missing then GameTooltip:AddLine(WEAPON[t.id] and "Not on your weapon" or "Its buff is missing", OFF[1], OFF[2], OFF[3]) end
    if t.cd then GameTooltip:AddLine("Ready in " .. long(t.cd), WAIT[1], WAIT[2], WAIT[3]) end
  end

  -- the bar: y0 = from the top of the window; returns the height it takes. The hearthstone's card
  -- fills what the items leave free in the first row; more items go on rows below.
  local GEAR = 18
  function HS.bar(y0, w)
    local stone = HS.mode() == "bar" and HS.rec
    local n = #HS.items
    if not stone and n == 0 then return 0 end
    local pad, inner = cfg().pad, w - GEAR
    local tw, tall = tileSize(inner)
    local gap = HS.gap()
    local TILE_W = tw + gap
    local first = math.max(0, math.floor((inner - (stone and 130 or -gap)) / TILE_W))
    local perRow = math.max(1, math.floor((inner + gap) / TILE_W))
    first = math.min(first, n)
    local x = 0
    if stone then
      local f = card("bar", win); f.kind = "bar"
      local cw = inner - first * TILE_W
      f.tight = cw < 230
      f:SetSize(cw, BAR_H); f:SetPoint("TOPLEFT", win, "TOPLEFT", pad, -y0)
      f.state:ClearAllPoints(); f.state:SetPoint("RIGHT", -10, 0)
      f.name:ClearAllPoints(); f.name:SetPoint("TOPLEFT", 42, -5); f.name:SetPoint("RIGHT", f.state, "LEFT", -6, 0)
      f.home:ClearAllPoints(); f.home:SetPoint("BOTTOMLEFT", 42, 5); f.home:SetPoint("RIGHT", f.state, "LEFT", -6, 0)
      slotIn(f, HS.rec, 30, 4, 4, cw, BAR_H)
      HS.main, x = f, cw + gap
    end
    local rows = (stone or first > 0) and 1 or 0
    -- the first row is only as high as what's in it
    local row1 = rows == 0 and 0 or (first > 0 and tall or BAR_H) + gap
    local bottom = row1
    for i, t in ipairs(HS.items) do
      local tx, ty
      if i <= first then tx, ty = x + (i - 1) * TILE_W, 0
      else
        local k = i - first - 1
        tx, ty = (k % perRow) * TILE_W, row1 + math.floor(k / perRow) * (tall + gap)
        bottom = math.max(bottom, ty + tall + gap)
      end
      local f = tile(i)
      t.f, f.t = f, t
      f:SetSize(tw, tall); f:SetPoint("TOPLEFT", win, "TOPLEFT", pad + tx, -(y0 + ty))
      t.worn = t.total == 0 and worn(t.id)
      f.slotBtn = nil
      if t.r then
        t.r.tile = t
        f.slotBtn = slotIn(f, t.r, BAR_H - 2 * HS.px(), HS.px(), HS.px(), tw, tall)
      elseif t.worn then want[#want + 1] = { card = f, rec = { id = t.id, tile = t } } end
      f.icon:SetShown(not f.slotBtn)
      if not f.slotBtn then
        local ok, icon = pcall(function() return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(t.id) end)
        f.icon:SetTexture(ok and icon or QMARK); f.icon:SetDesaturated(not t.worn); local v = t.worn and 1 or 0.5; f.icon:SetVertexColor(v, v, v)
      end
    end
    HS.height = bottom - gap
    -- the little gear at the end: set the bar up
    if not HS.gear then
      local g = CreateFrame("Button", nil, win); HS.gear = g
      g:SetSize(16, 20)
      g.icon = UI:Icon(g, "settings", 12); g.icon:SetPoint("CENTER")
      UI:Skin(g, function(self, th) self.icon:SetVertexColor(th.muted[1], th.muted[2], th.muted[3], 1) end)
      g:SetScript("OnEnter", function(self)
        local col = TH().gold; self.icon:SetVertexColor(col[1], col[2], col[3], 1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine("Active bar")
        GameTooltip:AddLine("Click to choose what's on it, or drag an item onto the bar: potions, flasks, food, trinkets...", 1, 1, 1, true); GameTooltip:Show()
      end)
      g:SetScript("OnLeave", function(self) local col = TH().muted; self.icon:SetVertexColor(col[1], col[2], col[3], 1); GameTooltip:Hide() end)
      g:SetScript("OnClick", function() HS.setup() end)
      -- while an item is on the cursor the whole bar is a place to drop it
      local d = CreateFrame("Button", nil, win); HS.catch = d
      d.fill = d:CreateTexture(nil, "OVERLAY"); d.fill:SetAllPoints()
      d.text = UI:Text(d, "Drop it here to put it on the bar", "small", "CENTER"); d.text:SetPoint("CENTER")
      d:RegisterForClicks("LeftButtonUp")
      d:SetScript("OnReceiveDrag", function() HS.drop() end)
      d:SetScript("OnClick", function() HS.drop() end)
      d:Hide()
    end
    HS.gear:SetFrameLevel(win:GetFrameLevel() + 6)
    HS.gear:ClearAllPoints(); HS.gear:SetPoint("TOPLEFT", win, "TOPLEFT", pad + w - 15, -(y0 + (BAR_H - 20) / 2)); HS.gear:Show()
    HS.catch:SetFrameLevel(win:GetFrameLevel() + 20)
    HS.catch:ClearAllPoints(); HS.catch:SetPoint("TOPLEFT", win, "TOPLEFT", pad, -y0); HS.catch:SetSize(w, HS.height)
    HS.cursor()
    return HS.height + 8
  end
  function HS.cursor()
    if not HS.catch then return end
    local kind; if GetCursorInfo then kind = GetCursorInfo() end
    local on = kind == "item" and (HS.height or 0) > 0
    if on then local g = TH().gold; HS.catch.fill:SetColorTexture(g[1] * 0.35, g[2] * 0.35, g[3] * 0.35, 0.92) end
    HS.catch:SetShown(on)
  end
  S:On("CURSOR_CHANGED", function() HS.cursor() end)

  -- the set-up window ----------------------------------------------------------
  local function bagMenu(anchor)
    local seen, items = {}, {}
    for _, r in ipairs((scan(true))) do
      local id = not r.empty and tonumber(r.id) or nil
      if id and id ~= HEARTH and not seen[id] and useSpell(id) then seen[id] = true; items[#items + 1] = { id = id, name = r.name or ("Item " .. id), cl = r.classID or 99 } end
    end
    table.sort(items, function(a, z) if (a.cl == 0) ~= (z.cl == 0) then return a.cl == 0 end return a.name < z.name end)
    local menu = { { text = "Usable items in your bags", title = true } }
    for i, it in ipairs(items) do
      if i > 24 then menu[#menu + 1] = { text = "|cff888888... drag the others onto the bar|r", title = true } break end
      local line = { text = it.name, checked = HS.find(it.id) ~= nil, keep = true }
      line.func = function()
        if HS.find(it.id) then HS.remove(it.id) else HS.add(it.id) end
        line.checked = HS.find(it.id) == nil               -- (the menu flips it: right even when the bar was full)
      end
      menu[#menu + 1] = line
    end
    if #items == 0 then menu[#menu + 1] = { text = "|cff888888Nothing you can use right now.|r", title = true } end
    UI:Menu(anchor, menu)
  end
  HS.MAX, HS.bagMenu = MAX, bagMenu
  function HS.drawSetup() if S.BiBOptionsRefresh then S.BiBOptionsRefresh() end end
  -- what's new on the bar everywhere it's drawn
  function HS.redraw() S:RefreshBiB(true); HS.floatDraw(); if S.BiBOptionsRefresh then S.BiBOptionsRefresh() end end
  local ROUND = { [0] = "Square", "Slight", "Soft", "Round", "Rounder", "Circle" }
  local WHEN = { { value = "always", text = "Everywhere" }, { value = "notrest", text = "Not in inns and cities" }, { value = "group", text = "Only in a group" }, { value = "instance", text = "Only in dungeons and raids" } }
  local GLOWS = { { value = "low", text = "When it's missing or running out" }, { value = "missing", text = "Only when it's missing" }, { value = "off", text = "No glow" } }
  local TEXTS = { { value = "all", text = "Times, ON and OFF" }, { value = "times", text = "Times only, no ON or OFF" }, { value = "none", text = "No buff text" } }
  local STYLES = { { value = "outer", text = "Outer - around the icon" }, { value = "inner", text = "Inner - inside its edge" }, { value = "both", text = "Both" }, { value = "full", text = "Over the whole icon" } }
  local SOUNDS = { { value = "none", text = "No sound" }, { value = "MAP_PING", text = "Ping" }, { value = "READY_CHECK", text = "Ready check" }, { value = "RAID_WARNING", text = "Raid warning" }, { value = "ALARM_CLOCK_WARNING_3", text = "Alarm clock" } }
  function HS.sound(k)
    k = k or cfg().barAlertSound
    if k and k ~= "none" and PlaySound and SOUNDKIT and SOUNDKIT[k] then PlaySound(SOUNDKIT[k], "Master") end
  end
  HS.lists = { round = ROUND, when = WHEN, glows = GLOWS, texts = TEXTS, styles = STYLES, sounds = SOUNDS }      -- (for the settings drawer)
  function HS.setup(part) S:ShowBiBOptions("Active bar", part) end
  -- the bar on the screen (rev 35, user 2026-12-24: "show active bar on screen without bag open that you
  -- can move around, make it movable in ellesmere unlock mode aswell") ------------------------------
  -- Real secure buttons that use the item by its ID, so both clicks work in a fight - which also means
  -- the bar can't be built, moved or hidden in one: that waits for its end (floatLate).
  do
    local bar, body, grip, corner, late, clicks, items = nil, nil, nil, nil, false, {}, {}
    local function count(id)
      local f = (C_Item and C_Item.GetItemCount) or GetItemCount
      local ok, n = pcall(function() return f and f(id) end)
      return ok and tonumber(clean(n)) or 0
    end
    function HS.floatOn() return S:BiBIsOn() and cfg().barFloat == true end
    local pinning
    function HS.floatPlace(force)
      if not bar or combat() then return end
      local e = HS.eui and rawget(_G, "EllesmereUI")
      if e then
        -- while Unlock Mode is open the bar stays where its mover has it
        if HS.unlock and not force and (bar:GetNumPoints() or 0) > 0 then return end
        -- linked to another element there: EllesmereUI places it
        if not pinning and e.IsUnlockAnchored and e.ReapplyUnlockAnchor then
          local ok, tied = pcall(e.IsUnlockAnchored, "CCBOAB_ActiveBar")
          if ok and tied then
            pinning = true; pcall(e.ReapplyUnlockAnchor, "CCBOAB_ActiveBar"); pinning = false
            if (bar:GetNumPoints() or 0) > 0 then return end       -- (what it's linked to can be missing)
          end
        end
      end
      local at = cfg().barAt
      bar:ClearAllPoints()
      if type(at) == "table" and tonumber(at[1]) and tonumber(at[2]) then bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1], at[2])
      else bar:SetPoint("CENTER", UIParent, "CENTER", 0, -180) end
    end
    local function keep()
      local l, t = bar:GetLeft(), bar:GetTop()
      if l and t then cfg().barAt = { l, t } end
    end
    -- the corner grip: the bar grows with the mouse; with Shift held its row gets longer or shorter
    local function resize()
      local z = bar.sizing
      if combat() or HS.fighting or not z then return end
      local u = UIParent:GetEffectiveScale() or 1
      local x, y = GetCursorPosition()
      local w, h = z.w + (x / u - z.x), z.h + (z.y - y / u)         -- how big it should be now, in screen units
      local c = cfg()
      z.row = z.row or (IsShiftKeyDown and IsShiftKeyDown()) or false  -- (stays that way until you let go)
      if z.row then
        local per = math.max(1, math.floor((w / (bar.s or 1) + HS.gap()) / (tileSize(math.huge) + HS.gap()) + 0.5))
        if per >= #items then per = MAX + 1 end                     -- (everything in one row, also what you add later)
        if per ~= c.barFloatRow or c.barFloatRows ~= 0 then c.barFloatRow, c.barFloatRows = per, 0; HS.floatDraw() end
      else
        local s = z.s * (w * z.w + h * z.h) / (z.w * z.w + z.h * z.h)   -- along the bar's diagonal
        s = math.max(0.6, math.min(2, math.floor(s * 50 + 0.5) / 50))
        if s ~= c.barFloatSize then c.barFloatSize = s; HS.floatDraw() end
      end
    end
    local function stop()
      if bar and bar.sizing then
        bar.sizing = nil; corner:SetScript("OnUpdate", nil)
        if HS.drawSetup then HS.drawSetup() end
      end
      if not (bar and bar.moving) then return end
      bar.moving = nil
      bar:StopMovingOrSizing(); keep(); HS.floatPlace()
    end
    local function gripMenu(self)
      UI:Menu(self, { { text = "Active bar", title = true },
        { text = "Set up the active bar...", func = function() HS.setup() end },
        { text = "Lock it in place", tip = "Hides the grips. Unlock it again in the settings (Active bar).", func = function() cfg().barFloatLock = true; HS.floatDraw(); if HS.drawSetup then HS.drawSetup() end end },
        { text = "Back to the middle of the screen", func = function() cfg().barAt = nil; HS.floatDraw(true) end },
        { text = "Take it off the screen", func = function() cfg().barFloat = false; HS.floatDraw(); if HS.drawSetup then HS.drawSetup() end end } })
    end
    local function build()
      bar = CreateFrame("Frame", "CCBOAB_ActiveBar", UIParent)
      bar:SetFrameStrata("LOW"); bar:SetMovable(true); bar:SetClampedToScreen(true); bar:SetSize(BAR_H, BAR_H)
      if bar.SetDontSavePosition then bar:SetDontSavePosition(true) end
      -- the bar itself stays in screen units, only what's in it is made bigger or smaller: that way a step in
      -- EllesmereUI's Unlock Mode (arrow keys, X / Y boxes) is exactly one pixel at every size
      body = CreateFrame("Frame", nil, bar); body:SetPoint("TOPLEFT"); body:SetSize(BAR_H, BAR_H)
      local acc = 0
      bar:SetScript("OnUpdate", function(_, el) acc = acc + el; if acc >= 0.5 then acc = 0; HS.floatText() end end)
      grip = CreateFrame("Button", nil, bar)
      grip:SetPoint("TOPRIGHT", bar, "TOPLEFT", -3, 0); grip:SetSize(10, BAR_H)
      grip.bg = grip:CreateTexture(nil, "ARTWORK"); grip.bg:SetPoint("TOPLEFT", 3, 0); grip.bg:SetPoint("BOTTOMRIGHT", -3, 0)
      grip:SetAlpha(0.35)
      grip:RegisterForDrag("LeftButton"); grip:RegisterForClicks("RightButtonUp")
      grip:SetScript("OnDragStart", function() if not combat() and not HS.fighting then bar.moving = true; bar:StartMoving() end end)
      grip:SetScript("OnDragStop", stop)
      grip:SetScript("OnClick", gripMenu)
      grip:SetScript("OnEnter", function(self)
        self:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine("Active bar")
        GameTooltip:AddLine("Drag to move it (not in a fight). Right-click for more.", 1, 1, 1, true); GameTooltip:Show()
      end)
      grip:SetScript("OnLeave", function(self) self:SetAlpha(0.35); GameTooltip:Hide() end)
      corner = CreateFrame("Button", nil, bar)
      corner:SetSize(14, 14); corner:SetPoint("TOPLEFT", bar, "BOTTOMRIGHT", -5, 5)
      corner:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
      corner:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
      corner:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
      corner:RegisterForClicks("RightButtonUp")
      corner:SetScript("OnMouseDown", function(self, btn)
        if btn ~= "LeftButton" or combat() or HS.fighting then return end
        keep(); HS.floatPlace()                                       -- (held by its top left corner from now on)
        local u, s = UIParent:GetEffectiveScale() or 1, bar.s or 1
        local x, y = GetCursorPosition()
        bar.sizing = { x = x / u, y = y / u, s = s, w = bar.w * s, h = bar.h * s }
        self:SetScript("OnUpdate", resize)
      end)
      HS.floatCorner = corner
      corner:SetScript("OnMouseUp", stop)
      corner:SetScript("OnHide", stop)
      corner:SetScript("OnClick", function() cfg().barFloatSize, cfg().barFloatRow, cfg().barFloatRows = 1, 12, 0; HS.floatDraw(); if HS.drawSetup then HS.drawSetup() end end)
      corner:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine("Resize the active bar")
        GameTooltip:AddLine("Drag to make it bigger or smaller. Hold Shift while you drag to choose how many tiles fit in a row. Right-click for the usual size.", 1, 1, 1, true); GameTooltip:Show()
      end)
      corner:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local function click(i)
      local b = clicks[i]
      if b then return b end
      b = CreateFrame("Button", "CCBOAB_Active" .. i, body, "SecureActionButtonTemplate"); clicks[i] = b
      b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      b:SetAttribute("useOnKeyDown", false); b:SetAttribute("type", "item")
      b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.1)
      -- an item on the cursor goes on the bar instead
      b:SetScript("OnReceiveDrag", function() if not combat() then HS.drop() end end)
      b:SetScript("PreClick", function(self)
        if combat() or not (CursorHasItem and CursorHasItem()) then return end
        self:SetAttribute("type", nil); self.held = true
      end)
      b:SetScript("PostClick", function(self)
        if not self.held then return end
        self.held = nil
        if combat() then late = true return end
        self:SetAttribute("type", "item"); HS.drop()
      end)
      b:SetScript("OnEnter", function(self)
        local t = self.t
        if not t then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(t.id) end
        HS.tipLines(t); GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      return b
    end
    function HS.floatText()
      if not (bar and bar:IsShown()) then return end
      colours()
      for _, t in ipairs(items) do
        t.total = count(t.id); t.worn = t.total == 0 and worn(t.id)
        local gone = t.total == 0 and not t.worn
        local v = gone and 0.5 or 1; t.f.icon:SetDesaturated(gone); t.f.icon:SetVertexColor(v, v, v)
        texts(t)
      end
    end
    -- tiles in a row, rows: from the rows you asked for, or from the tiles in a row
    function HS.grid(n)
      local c = cfg()
      n = math.max(1, n or #HS.list() + (HS.mode() == "bar" and count(HEARTH) > 0 and 1 or 0))
      local rows = math.floor(tonumber(c.barFloatRows) or 0)
      if rows > 0 then
        rows = math.min(rows, n)
        return math.ceil(n / rows), rows, n % rows > 0 and n % rows or rows     -- (the first ones are one tile longer)
      end
      local per = math.max(1, math.floor(tonumber(c.barFloatRow) or 12))
      return per, math.ceil(n / per)
    end
    function HS.floatDraw(home)
      if not S.db then return end
      if combat() then late = true return end
      late = false
      if not HS.floatOn() then if bar then stop(); bar:Hide() end return end
      if not bar then build() end
      wipe(items)
      local stone = HS.mode() == "bar" and count(HEARTH) > 0
      bar.stone = stone
      if stone then items[1] = { id = HEARTH, e = { id = HEARTH, warn = false } } end
      for _, e in ipairs(HS.list()) do items[#items + 1] = { id = e.id, e = e } end
      if #items == 0 and HS.unlock then items[1] = { id = HEARTH, e = { id = HEARTH, warn = false } } end      -- something to move
      local tw, tall = tileSize(math.huge)
      local gap = HS.gap()
      local perRow, rows, long = HS.grid(#items)
      local col, row = -1, 0
      for _, f in pairs(floats) do f:Hide() end
      for _, b in ipairs(clicks) do b:Hide() end
      for i, t in ipairs(items) do
        local f = tile(i, body)
        col = col + 1
        if col >= perRow - (long and row >= long and 1 or 0) then col, row = 0, row + 1 end
        t.f, f.t, f.slotBtn = f, t, nil
        f:SetSize(tw, tall); f:SetPoint("TOPLEFT", body, "TOPLEFT", col * (tw + gap), -row * (tall + gap))
        local ok, icon = pcall(function() return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(t.id) end)
        f.icon:SetTexture(ok and icon or QMARK); f.icon:Show()
        local b = click(i)
        b.t = t
        b:SetAttribute("type", "item"); b:SetAttribute("item", "item:" .. t.id)
        b:ClearAllPoints(); b:SetAllPoints(f); b:SetFrameLevel(f:GetFrameLevel() + 10); b:Show()
      end
      local cols = math.min(perRow, math.max(1, #items))
      local w, h = cols * (tw + gap) - gap, rows * (tall + gap) - gap
      local s = math.max(0.4, math.min(3, tonumber(cfg().barFloatSize) or 1))
      local new = bar.w ~= w or bar.h ~= h or bar.s ~= s
      bar.w, bar.h, bar.s = w, h, s
      body:SetScale(s); body:SetSize(w, h); bar:SetSize(w * s, h * s)
      -- the grips stay on the screen too
      if cfg().barFloatLock or HS.unlock then bar:SetClampRectInsets(0, 0, 0, 0) else bar:SetClampRectInsets(-13, 9, 0, -9) end
      if not bar.moving then HS.floatPlace(home) end
      grip:SetHeight(BAR_H * s); grip:SetShown(not cfg().barFloatLock and not HS.unlock)
      corner:SetShown(not cfg().barFloatLock and not HS.unlock); corner:SetFrameLevel(bar:GetFrameLevel() + 30)
      local g = TH().gold; grip.bg:SetColorTexture(g[1], g[2], g[3], 1)
      bar:SetShown(#items > 0)
      HS.floatText()
      local e = new and rawget(_G, "EllesmereUI")
      if e and HS.eui and e.NotifyElementResized then pcall(e.NotifyElementResized, "CCBOAB_ActiveBar") end
    end
    S:On("PLAYER_REGEN_DISABLED", stop)
    S:On("PLAYER_REGEN_ENABLED", function() if late then HS.floatDraw() end end)
    S:On("BAG_UPDATE_DELAYED", function()
      if not (S.db and HS.floatOn()) then return end
      if bar and HS.mode() == "bar" and bar.stone ~= (count(HEARTH) > 0) then HS.floatDraw() else HS.floatText() end
    end)

    -- EllesmereUI's Unlock Mode, through its plugin API only (PLUGINS_API.md, like EverArrow's Ellesmere.lua).
    -- The spot is kept here either way.
    -- B.O.A.B.'s page in EllesmereUI's settings; "Element Options" on the bar's mover opens it
    function HS.euiPage(e)
      if not (e.RegisterPlugin and e.GetPluginModuleKey) then return end
      local function build(_, parent, y0)
        local w, y = e.Widgets, y0 or 0
        local function row(kind, ...)
          if type(w) ~= "table" or type(w[kind]) ~= "function" then return end
          local ok, _, h = pcall(w[kind], w, parent, ...)
          y = y - (ok and tonumber(h) or 0)
        end
        local function get(k, d) return function() local v = cfg()[k]; if v == nil then return d end return v end end
        local function set(k) return function(v) cfg()[k] = v; HS.redraw(); HS.drawSetup() end end
        local function again() if e.RefreshPage then pcall(e.RefreshPage, e) end end        -- (those two change each other)
        local function pick(label, list, k)
          local vals, order = {}, {}
          for i, o in ipairs(list) do vals[o.value] = o.text; order[i] = o.value end
          row("Dropdown", label, y, vals, get(k, order[1]), function(v) set(k)(v); if k == "barAlertSound" then HS.sound(v) end end, order)
        end
        row("SectionHeader", "Active bar on the screen", y)
        row("Toggle", "Show it on the screen", y, get("barFloat", false), set("barFloat"))
        row("Toggle", "Lock it (no grips)", y, get("barFloatLock", false), set("barFloatLock"))
        row("Slider", "Size (%)", y, 40, 300, 1, function() return math.floor((tonumber(cfg().barFloatSize) or 1) * 100 + 0.5) end, function(v) set("barFloatSize")(v / 100) end)
        row("Slider", "Rows", y, 1, MAX + 1, 1, function() local n = tonumber(cfg().barFloatRows) or 0; if n > 0 then return n end local _, m = HS.grid(); return m end, function(v) set("barFloatRows")(v); again() end)
        row("Slider", "Tiles in a row", y, 1, MAX + 1, 1, function() return (HS.grid()) end, function(v) cfg().barFloatRows = 0; set("barFloatRow")(v); again() end)
        row("SectionHeader", "Look", y)
        pick("Timers", { { value = "strip", text = "Buff time under the icon" }, { value = "one", text = "One number at a time" }, { value = "wide", text = "Wide" } }, "barTimers")
        row("Slider", "Roundness", y, 0, 5, 1, get("barRound", 0), set("barRound"))
        row("Slider", "Space between", y, 0, 20, 1, function() return HS.gap() end, set("barGap"))
        row("Slider", "Border", y, 0, 6, 1, function() return HS.px() end, set("barBorder"))
        row("Toggle", "Border shows the buff and cooldown", y, get("barBorderBuff", true), set("barBorderBuff"))
        row("SectionHeader", "Buff alerts", y)
        row("Toggle", "Buff alerts", y, get("barAlert", true), set("barAlert"))
        pick("Where", WHEN, "barAlertWhen")
        pick("Glow", GLOWS, "barAlertGlow")
        pick("Glow style", STYLES, "barGlowStyle")
        row("Slider", "Glow width", y, 2, 14, 1, get("barGlowWidth", 6), set("barGlowWidth"))
        pick("Text on the icon", TEXTS, "barAlertText")
        pick("Sound when it runs out", SOUNDS, "barAlertSound")
        row("Slider", "Running out at (minutes)", y, 0, 30, 1, get("barAlertLow", 5), set("barAlertLow"))
        row("SectionHeader", "More", y)
        local function leave(fn) return function() if e.Toggle then pcall(e.Toggle, e) end; fn() end end
        row("WideButton", "Choose the items on the bar", y, leave(function() HS.setup() end))
        row("WideButton", "Colours and glows", y, leave(function() HS.setup("Colour and strength") end))
        row("WideButton", "All B.O.A.B. settings", y, leave(function() S:ShowBiBOptions() end))
        return math.abs(y)
      end
      local ok, done = pcall(e.RegisterPlugin, "CCBOAB", { label = "B.O.A.B.", modules = { { key = "Bar", title = "Active bar",
        description = "Your potions, flasks, food and trinkets on a bar of their own, with how many you have, their cooldown and their buff.",
        pages = { "Active bar" }, buildPage = build,
        onPageCacheRestore = function() if e.RefreshPage then pcall(e.RefreshPage, e) end end } } })
      if not ok or done == false then return end
      local ok2, k = pcall(e.GetPluginModuleKey, "CCBOAB", "Bar")
      return ok2 and type(k) == "string" and { module = k, page = "Active bar" } or nil
    end
    local function register()
      local e = not rawget(_G, "EUI_CLIENT_BLOCKED") and rawget(_G, "EllesmereUI")
      if HS.eui or type(e) ~= "table" or not (e.MakeUnlockElement and e.RegisterUnlockElements) then return end
      local page = HS.euiPage(e)
      local held
      local function centre(x, y)
        local w, h = bar:GetSize()
        cfg().barAt = { UIParent:GetWidth() / 2 + x - w / 2, UIParent:GetHeight() / 2 + y + h / 2 }
        HS.floatPlace(true)
      end
      local function size(v, now)
        if combat() then return end
        if tonumber(v) then cfg().barFloatSize = math.max(0.4, math.min(3, v / now)) end
        HS.floatDraw()
        if held then centre(held[1], held[2]) end
      end
      local ok, el = pcall(e.MakeUnlockElement, {
        key = "CCBOAB_ActiveBar", label = "B.O.A.B.: Active bar", group = "B.O.A.B.", order = 1, noInitHook = true, noSpecLayout = true,
        getFrame = function() return bar end,
        getSize = function() if bar then return bar:GetSize() end return BAR_H, BAR_H end,
        isHidden = function() return not (bar and HS.floatOn()) end,
        -- (always by its centre in screen units, the way its own elements are kept)
        loadPos = function()
          local at = cfg().barAt
          if type(at) ~= "table" or not bar then return nil end
          local w, h = bar:GetSize()
          return { point = "CENTER", relPoint = "CENTER", x = at[1] + w / 2 - UIParent:GetWidth() / 2, y = at[2] - h / 2 - UIParent:GetHeight() / 2 }
        end,
        savePos = function(_, point, relPoint, x, y)
          if not (bar and point) or combat() then return end
          relPoint, x, y = relPoint or point, x or 0, y or 0
          if point == "CENTER" and relPoint == "CENTER" then
            centre(x, y)
            -- "Exit Without Saving" puts the spot back first and the size after it: setWidth / setHeight need it again
            held = HS.unlock and { x, y } or nil
          else
            bar:ClearAllPoints(); bar:SetPoint(point, UIParent, relPoint, x, y)
            keep()
          end
        end,
        -- the Width / Height boxes: as big as fits that (the tiles keep their shape, so the other one follows)
        setWidth = function(_, w) if bar and bar.w then size(w, bar.w) end end,
        setHeight = function(_, h) if bar and bar.h then size(h, bar.h) end end,
        elementOptions = page,
        clearPos = function() cfg().barAt = nil end,
        applyPos = function() HS.floatPlace(true) end,
      })
      if not ok or type(el) ~= "table" then return end
      HS.eui = pcall(e.RegisterUnlockElements, e, { el }, "CCBOAB")
      if e.RegisterUnlockModeListener then
        pcall(e.RegisterUnlockModeListener, e, "CCBOAB", function(active) held = nil; HS.unlock = active and true or nil; HS.floatDraw() end)
      end
    end
    -- the sound when a watched buff runs out: also with the bags closed and no bar on the screen
    local up, wait, ticking = {}, 0, false
    function HS.watch()
      if not S.db or (cfg().barAlertSound or "none") == "none" or GetTime() < wait then return end
      if UnitIsDeadOrGhost and clean(UnitIsDeadOrGhost("player")) then wipe(up) return end      -- (dying takes them all)
      local on, play = HS.alerts() and S:BiBIsOn(), false
      for _, e in ipairs(HS.list()) do
        local v = buff(e.id)
        if v then up[e.id] = true
        elseif v == false then
          if up[e.id] and on and HS.warns(e) then play = true end
          up[e.id] = nil
        end
      end
      if play then HS.sound() end
    end
    S:On("PLAYER_ENTERING_WORLD", function()
      wait = GetTime() + 5                                   -- (buffs come back a moment after a loading screen)
      if not ticking and C_Timer.NewTicker then ticking = true; C_Timer.NewTicker(1, function() HS.watch() end) end
      C_Timer.After(1, function() HS.floatDraw() end); C_Timer.After(2, register)
    end)
    S:On("ADDON_LOADED", function(_, name) if name == "EllesmereUI" then C_Timer.After(1, register) end end)
  end

  -- the item menu's line (ItemRightClickMenu), like "Track in B.O.A.B.'s bank"
  S.ItemMenuExtras = S.ItemMenuExtras or {}
  table.insert(S.ItemMenuExtras, function(add, id)
    id = tonumber(id)
    if not (id and id ~= HEARTH and S.BiBIsOn and S:BiBIsOn()) then return end
    local on = HS.find(id)
    add({ text = on and "Take off B.O.A.B.'s active bar" or "Put on B.O.A.B.'s active bar", tip = "The bar at the top of your bags: how many you have, the cooldown, and whether its buff is up.",
      func = function() if on then HS.remove(id) else HS.add(id) end end })
  end)

  function HS.title()
    if HS.mode() ~= "title" or not HS.rec then return end
    local f = card("title", win); f.kind = "title"
    f.name:Hide(); f.home:Hide(); f.state:Hide()
    f:SetSize(22, 22)
    f:SetPoint("RIGHT", win.headBtns[#win.headBtns], "LEFT", -4, 0)
    slotIn(f, HS.rec, 18, 2, 2, 22, 22)
    HS.main = f
  end
  -- "foot": a row of its own above the bottom line; returns its height
  function HS.foot()
    if HS.mode() ~= "foot" or not HS.rec then return 0 end
    local f = card("foot", win); f.kind = "foot"
    f.name:Hide()
    f:SetHeight(24); f:SetPoint("BOTTOM", win, "BOTTOM", 0, FOOT + 4)
    f.home:ClearAllPoints(); f.home:SetPoint("LEFT", 27, 0); f.home:SetPoint("RIGHT", f.state, "LEFT", -8, 0)
    f.state:ClearAllPoints(); f.state:SetPoint("RIGHT", -10, 0)
    f.slotBtn = slotIn(f, HS.rec, 18, 3, 3, 24, 24)
    HS.main = f
    return 30
  end
  -- "tile": in the items area, top left; returns width, height
  function HS.tile(size, cell, sp)
    if HS.mode() ~= "tile" or not HS.rec then return 0, 0 end
    local w, h = math.max(2 * cell - sp, 76), size + 38
    local f = card("tile", win.content); f.kind = "tile"
    f.name:Hide()
    f:SetSize(w, h); f:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, 0)
    f.home:ClearAllPoints(); f.home:SetPoint("BOTTOMLEFT", 3, 16); f.home:SetPoint("BOTTOMRIGHT", -3, 16); f.home:SetJustifyH("CENTER")
    f.state:ClearAllPoints(); f.state:SetPoint("BOTTOMLEFT", 3, 4); f.state:SetPoint("BOTTOMRIGHT", -3, 4); f.state:SetJustifyH("CENTER")
    slotIn(f, HS.rec, size, math.floor((w - size) / 2), 5, w, h)
    HS.main = f
    return w, h
  end
  -- the time left counts down while the window is open
  local acc = 0
  function HS.tick(el)
    acc = acc + el
    if acc >= 1 then acc = 0; HS.text() end
  end
  -- (fighting: nothing may put them back between this event and the lockdown itself)
  S:On("PLAYER_REGEN_DISABLED", function() HS.fighting = true; HS.pressed = nil; HS.release() end)
  S:On("PLAYER_REGEN_ENABLED", function() HS.fighting = false; HS.attach() end)
  S:On("HEARTHSTONE_BOUND", function() HS.text() end)
  S.BiBHearth = HS
end

local function layout()
  if not win then return end
  local c = cfg()
  if c.noSort then c = S.BiBPlain(c); if onlyBag == nil then c.kept = CS.keeps(cfg()) end end
  missing = false
  local list, total, free = scan()
  if c.noSort then CS.arrange(S.BiBCharKey and S.BiBCharKey(), list) end
  local size, sp = c.size, c.spacing
  local cell = size + sp
  -- a window you sized yourself (corner grip) keeps its size: the columns follow its width
  local sz = c.bagSize
  local sizing = win.sizing
  local W = sizing and win:GetWidth() or (type(sz) == "table" and tonumber(sz[1])) or nil
  local H = sizing and win:GetHeight() or (type(sz) == "table" and tonumber(sz[2])) or nil
  local cols = math.max(4, math.min(40, c.cols))
  if W then cols = math.max(4, math.min(40, math.floor((W - c.pad * 2 + sp) / cell))) end
  local fullW = cols * cell - sp
  local hdrH = (c.headers and (c.group or c.split or c.kept)) and HDR_H or 0
  for _, b in pairs(btns) do b:Hide() end
  for _, h in ipairs(headers) do h:Hide() end
  HS.noGhosts()
  CS.count(list)
  local secs = sections(HS.pull(list, fullW), c, onlyBag, true)      -- the hearthstone has its own button (rev 32)
  local nh = 0
  win.names, win.nameAlpha = {}, win.nameAlpha or {}
  CS.clear()
  secs = CS.asCards(secs, onlyBag ~= nil)
  local baseH = hdrH
  local function nameH(s)
    if s.bagbox then return CS.opened[s.custom.id] and CS.OPEN_H or c.headers and HDR_H or 0 end
    return s.id ~= "all" and baseH or 0                      -- (the one grid has no name)
  end
  -- one slot of your bags, there
  local function slotAt(r, bx, by)
    local b
    if r.onBar then
      b = HS.twin(r.bag, r.slot)
      if not b then HS.ghost(r, bx, by, size) end
    else b = getButton(r.bag, r.slot) end
    if b then
      b:SetSize(size, size)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", win.content, "TOPLEFT", bx, -by)
      b:Show()
      paint(b, r, c)
      end
  end
  local function place(s, x0, y0, bw)
    local hdrH = nameH(s)
    local wide = math.max(size, bw * cell - sp)
    local tall = hdrH + math.max(1, math.ceil(#s.items / bw)) * cell - sp
    -- a dial you put here (rev 51): the name beside or under it, the slots round it
    local nameX, nameW, pushed, at = x0, wide, 0, nil
    if CS.hit(x0, y0, wide, tall) then
      if hdrH > 0 and s.name ~= "" then nameX, nameW, pushed = CS.nameRoom(x0, y0, wide, hdrH, sp) end
      y0 = y0 + pushed
      at = CS.around(x0, y0 + hdrH, bw, math.max(1, #s.items), cell, size)
      tall = at[#at][2] + size - y0
    end
    if hdrH > 0 and s.name ~= "" then
      nh = nh + 1
      local h = header(nh)
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", win.content, "TOPLEFT", nameX, -y0)
      h:SetWidth(nameW)
      local ef = euiFont()
      if ef then pcall(h.SetFont, h, ef, 11, "") else h:SetFontObject(UI.fSmall) end
      h:SetText(s.name); h:SetTextColor(UI.C(s.color or TH().gold)); h:Show()
      if c.headerFade and not (s.bagbox and CS.opened[s.custom.id]) then
        h:SetAlpha(win.nameAlpha[s.id] or 0)
        win.names[#win.names + 1] = { fs = h, id = s.id, x = x0, y = y0, w = wide, h = tall }
      else h:SetAlpha(1) end
      if s.bagbox then CS.strip(s, h, nameX, y0, nameW, c.headerFade) end
    end
    for i, r in ipairs(s.items) do
      local col, row = (i - 1) % bw, math.floor((i - 1) / bw)
      local bx, by = x0 + col * cell, y0 + hdrH + row * cell
      if at then bx, by = at[i][1], at[i][2] end
      slotAt(r, bx, by)
    end
    if s.custom and not s.bagbox then
      -- free slots that joined it stay reachable: only the name and the items take a dropped item
      local n = #s.items
      for i, x in ipairs(s.items) do if x.empty then n = i - 1 break end end
      if at then CS.zonesAround(s.custom, at, n, size, cell, hdrH > 0 and nameX or nil, y0, nameW, hdrH)
      elseif n == #s.items then CS.zone(s.custom, x0, y0, wide, tall)
      elseif n == 0 then CS.zone(s.custom, x0, y0, wide, math.max(8, hdrH))
      elseif n < bw then CS.zone(s.custom, x0, y0, n * cell - sp, hdrH + size)
      else CS.zone(s.custom, x0, y0, wide, hdrH + math.floor(n / bw) * cell - sp) end
    end
    if #s.items == 0 and not s.bagbox then CS.hole(s.custom, at and at[1][1] or x0, at and at[1][2] or y0 + hdrH, size) end
    return tall + pushed
  end
  -- the reagent bag gets its own bordered box at the bottom
  local reagent
  for i = #secs, 1, -1 do if secs[i].id == "reagent" then reagent = table.remove(secs, i) end end
  local y = 0
  -- the class section, and your own ones with a border: full width, in a box in their colour (rev 29)
  if not win.classBox then
    win.classBox = CreateFrame("Frame", nil, win.content)
    edgeLines(win.classBox)
    win.classBox.fill = win.classBox:CreateTexture(nil, "BACKGROUND", nil, -8); win.classBox.fill:SetAllPoints()
  end
  win.classBox:Hide()
  local function boxed(s, y0)
    if s.card then return CS.card(s, y0, fullW + 10, sp) end
    local inset = 5
    local h = place(s, 0, y0 + inset, cols)
    local box, col = s.custom and CS.frame(edgeLines) or win.classBox, s.color or TH().gold
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", win.content, "TOPLEFT", -inset, -y0)
    box:SetSize(fullW + inset * 2, h + inset * 2)
    setEdge(box, col[1], col[2], col[3], 0.9)
    box.fill:SetColorTexture(col[1], col[2], col[3], 0.06)
    box:Show()
    return h + inset * 2
  end
  -- the big home tile (rev 32): the first section goes beside it when at least 3 slots fit there
  local tileW, tileH = HS.tile(size, cell, sp)
  CS.putDials(cols, cell, sp, tileW, tileH)
  local besideX = tileW > 0 and tileW + math.max(c.gap, sp + 4) or 0
  local beside = tileW > 0 and math.floor((fullW - besideX + sp) / cell) or 0
  if tileW > 0 and (beside < 3 or not secs[1] or secs[1].box) then
    y = tileH + (secs[1] and c.gap or 0); beside = 0
  end
  if c.flow and (c.group or c.split or c.kept) then
    -- small sections sit side by side
    local x, shelfH = 0, 0
    if beside > 0 then x, shelfH = besideX, tileH end
    for si, s in ipairs(secs) do
     if s.box then
      if x > 0 then y = y + shelfH + c.gap; x = 0; shelfH = 0 end
      y = y + boxed(s, y) + c.gap
      shelfH = 0; x = 0
     else
      local bw = math.min(si == 1 and beside > 0 and beside or cols, math.max(#s.items, s.bagbox and 6 or hdrH > 0 and 2 or 1))
      if s.id == "all" then bw = si == 1 and beside > 0 and beside or cols end      -- (the one grid: a row of its own)
      local wpx = bw * cell - sp
      if x > 0 and x + wpx > fullW + 0.5 then y = y + shelfH + c.gap; x = 0; shelfH = 0 end
      -- a dial in the way: past it, on the next row, or (too wide for both) round it
      if CS.obs[1] then
        local top = nameH(s) + math.ceil(math.max(1, #s.items) / bw) * cell - sp
        local to = CS.beside(x, y, wpx, top, fullW, math.max(c.gap, sp + 4))
        if not to and x > 0 then y = y + shelfH + c.gap; shelfH = 0; to = CS.beside(0, y, wpx, top, fullW, math.max(c.gap, sp + 4)); x = 0 end
        if to then x = to else bw = cols; wpx = fullW end
      end
      local h = place(s, x, y, bw)
      shelfH = math.max(shelfH, h)
      x = x + wpx + math.max(c.gap, sp + 4)
     end
    end
    if x == 0 and shelfH == 0 and y > 0 and secs[#secs] and secs[#secs].box then y = y - c.gap end
    y = y + shelfH
  else
    for i, s in ipairs(secs) do
      if s.box then y = y + boxed(s, y)
      elseif i == 1 and beside > 0 then y = y + math.max(tileH, place(s, besideX, y, beside))
      else y = y + place(s, 0, y, cols) end
      if i < #secs then y = y + c.gap end
    end
  end
  if #secs == 0 and not reagent then y = math.max(20, tileH) end
  win.emptyText:SetShown(#secs == 0 and not reagent and tileW == 0 and not CS.obs[1])
  if not win.reagentBox then
    win.reagentBox = CreateFrame("Frame", nil, win.content)
    edgeLines(win.reagentBox)
    win.reagentBox.fill = win.reagentBox:CreateTexture(nil, "BACKGROUND", nil, -8); win.reagentBox.fill:SetAllPoints()
  end
  win.reagentBox:Hide()
  if reagent then
    local inset = 5
    if y > 0 then y = y + c.gap end
    y = y + inset
    local h = place(reagent, 0, y, cols)
    local box = win.reagentBox
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", win.content, "TOPLEFT", -inset, -(y - inset))
    box:SetSize(fullW + inset * 2, h + inset * 2)
    local rc = c.reagentColor
    setEdge(box, rc[1], rc[2], rc[3], 0.9)
    box.fill:SetColorTexture(rc[1], rc[2], rc[3], 0.06)
    box:Show()
    y = y + h + inset
  end
  -- frame around it
  local top = HEAD + 6 + ((c.search or c.sortButton) and SEARCH_H or 0) + (c.bagBar and BAGBAR_H or 0)
  top = top + HS.bar(top, fullW)
  HS.title()
  local foot = FOOT + HS.foot()
  y = CS.settleDials(y, W and (H or 0) - (top + c.pad + foot) or 0, cell, sp)
  -- the slots of a box you put somewhere (rev 53)
  local panel = false
  for _, o in ipairs(CS.obs) do
    if o.s then
      panel = true
      for i, r in ipairs(o.s.items) do slotAt(r, o.x + (i - 1) % o.wc * cell, o.y + o.hdr + math.floor((i - 1) / o.wc) * cell) end
    end
  end
  CS.boxLevel(panel and 0 or 1)
  -- a window you made very short still shows one row of items
  local minH = top + c.pad + foot + hdrH + size
  if W then H = math.max(H or 0, minH) end
  if win.SetResizeBounds and win.grip then win:SetResizeBounds(200, math.min(1300, math.max(150, minH)), 1800, 1300) end
  win.content:SetSize(fullW, math.max(1, y))
  win.inner:SetSize(fullW + 12, math.max(1, y) + 12)
  win.scroll:ClearAllPoints()
  win.scroll:SetPoint("TOPLEFT", c.pad - 6, -(top - 6)); win.scroll:SetPoint("BOTTOMRIGHT", -(c.pad - 6), c.pad + foot - 6)
  local bodyH = y
  if W then
    if not sizing then win:SetSize(W, H) end
    bodyH = math.max(20, H - (top + c.pad + foot))
  else
    win:SetSize(fullW + c.pad * 2, top + y + c.pad + foot)
  end
  win.scrollMax = math.max(0, y - bodyH)
  win.scroll:SetVerticalScroll(math.min(win.scroll:GetVerticalScroll() or 0, win.scrollMax))
  win.search:SetShown(c.search)
  S.BiBSortButton(win, S.BiBSortNow)
  if c.sortButton and fullW + c.pad * 2 < 200 then win.search:Hide() end      -- (no room for both)
  win.freeText:SetText(c.free and (free .. " / " .. total .. " free") or "")
  win.gold:SetText(c.gold and moneyText() or "")
  win:SetScale(c.scale)
  applyBackground(c)
  if refreshBagBar then refreshBagBar() end
  HS.text(); HS.attach()
  CS.cursor()
  dimAll()
  win.slotSig = slotSig()
  win.laidOut = true
  -- remember whether anything is "new", so closing only clears new-item marks when needed
  local anyNew = false
  for _, r in ipairs(list) do if r.new then anyNew = true break end end
  win.anyNew = anyNew
  layoutDirty, paintDirty, win.stale = false, false, nil
  if own.Loot and own.Loot.drawRow then own.Loot.drawRow() end
end

function S:RefreshBiB(full)
  if not win or not win:IsShown() then layoutDirty = true return end
  if HS.busy() then layoutDirty = true return end          -- a click on the hearthstone is under way
  if CS.moving then layoutDirty = true return end          -- a dial is on the mouse
  local c = cfg()
  if not full and (combat() or c.hold) and win.slotSig == slotSig() and repaint() then
    -- up to date; the order is sorted out the next time the window opens (or after the fight)
    layoutDirty, win.stale = false, true
    return
  end
  layout()
end

---------------------------------------------------------------------------
-- Sell junk
---------------------------------------------------------------------------
local atVendor = false
function S:BiBSellJunk(quiet)
  if not atVendor then if not quiet then S:Print("Open a vendor first.") end return end
  local list = scan(true)
  local queue, value = {}, 0
  for _, r in ipairs(list) do
    if not r.empty and r.quality == 0 and not r.noValue and (r.price or 0) > 0 then
      queue[#queue + 1] = r; value = value + r.price * (r.count or 1)
    end
  end
  if #queue == 0 then if not quiet then S:Print("No junk to sell.") end return end
  -- selling by using each item (UseContainerItem) is protected now and gets "blocked";
  -- the game's own "sell all junk" call is allowed
  local sell = C_MerchantFrame and C_MerchantFrame.SellAllJunkItems
  if not sell then
    if not quiet then S:Print("Use the vendor's own \"Sell junk\" button - the game doesn't let addons sell items one by one.") end
    return
  end
  local ok = pcall(sell)
  if not ok then if not quiet then S:Print("The game didn't let B.O.A.B. sell the junk - use the vendor's \"Sell junk\" button.") end return end
  local m = value
  S:Print(string.format("Selling %d junk item%s for %s.", #queue, #queue == 1 and "" or "s",
    S.BiBMoney(m)))
end

---------------------------------------------------------------------------
-- Bag bar: your bags across the top - hover to light up a bag, click to show just it
---------------------------------------------------------------------------
local bagBtns = {}
function refreshBagBar()
  local c = cfg()
  if not win.bagBar then return end
  win.bagBar:SetShown(c.bagBar)
  if not c.bagBar then return end
  win.bagBar:ClearAllPoints()
  win.bagBar:SetPoint("TOPLEFT", c.pad, -(HEAD + 6 + ((c.search or c.sortButton) and SEARCH_H or 0)))
  local th = TH()
  for i, bag in ipairs(bagList()) do
    local b = bagBtns[i]
    if not b then
      b = CreateFrame("Button", nil, win.bagBar)
      b:SetSize(22, 22)
      b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
      edgeLines(b)
      b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      b:RegisterForDrag("LeftButton")
      -- equip a bag: drop it here (or click here while holding it); take one off: drag it out
      local function invSlot(self)
        if self.bag == 0 then return nil end
        local ok, inv = pcall(function()
          return (CC and CC.ContainerIDToInventoryID and CC.ContainerIDToInventoryID(self.bag)) or (ContainerIDToInventoryID and ContainerIDToInventoryID(self.bag))
        end)
        return ok and inv or nil
      end
      local function putBag(self)
        local inv = invSlot(self)
        if not inv or combat() then return false end
        if CursorHasItem and CursorHasItem() and PutItemInBag then pcall(PutItemInBag, inv); C_Timer.After(0.3, function() S:RefreshBiB(true) end) return true end
        return false
      end
      b:SetScript("OnReceiveDrag", function(self) putBag(self) end)
      b:SetScript("OnDragStart", function(self)
        local inv = invSlot(self)
        if not inv or combat() then return end
        if PickupBagFromSlot then pcall(PickupBagFromSlot, inv) elseif PickupInventoryItem then pcall(PickupInventoryItem, inv) end
      end)
      b.invSlot = invSlot
      b:SetScript("OnEnter", function(self)
        hoverBag = self.bag; dimAll()
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        local inv = invSlot(self)
        local hasBag = inv and GetInventoryItemTexture and GetInventoryItemTexture("player", inv)
        if hasBag and GameTooltip.SetInventoryItem then GameTooltip:SetInventoryItem("player", inv); GameTooltip:AddLine(" ") end
        GameTooltip:AddLine(bagName(self.bag), 1, 0.82, 0)
        local n = numSlots(self.bag)
        local free = 0
        for s = 1, n do if not slotInfo(self.bag, s) then free = free + 1 end end
        GameTooltip:AddLine(free .. " of " .. n .. " slots free", 1, 1, 1)
        GameTooltip:AddLine(onlyBag == self.bag and "Click to show all bags again." or "Click to show only this bag.", 0.6, 0.6, 0.6)
        if self.bag ~= 0 then GameTooltip:AddLine("Drop a bag here to equip it. Drag this bag out to take it off.", 0.6, 0.6, 0.6, true) end
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() hoverBag = nil; dimAll(); GameTooltip:Hide() end)
      b:SetScript("OnClick", function(self)
        if putBag(self) then return end           -- holding a bag: equip it here
        onlyBag = (onlyBag ~= self.bag) and self.bag or nil
        layout()
      end)
      bagBtns[i] = b
    end
    b.bag = bag
    b:ClearAllPoints(); b:SetPoint("LEFT", (i - 1) * 26, 0)
    local tex
    if bag == 0 then tex = "Interface\\Buttons\\Button-Backpack-Up"
    else
      local ok, t = pcall(function()
        local inv = (CC and CC.ContainerIDToInventoryID and CC.ContainerIDToInventoryID(bag)) or (ContainerIDToInventoryID and ContainerIDToInventoryID(bag))
        return inv and GetInventoryItemTexture and GetInventoryItemTexture("player", inv)
      end)
      tex = ok and t or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
    end
    b.icon:SetTexture(tex)
    if onlyBag == bag then setEdge(b, th.gold[1], th.gold[2], th.gold[3], 1) else setEdge(b, th.edge[1], th.edge[2], th.edge[3], 1) end
    b:Show()
  end
  for i = #bagList() + 1, #bagBtns do bagBtns[i]:Hide() end
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function savePos()
  if not win then return end
  win.__fromDock = nil
  local l, t = win:GetLeft(), win:GetTop()
  if l and t then cfg().at = { l * win:GetScale(), t * win:GetScale() }; win.ccOwnSpot = true end
end
local function restorePos()
  local at = cfg().at
  win:ClearAllPoints()
  if type(at) == "table" and at[1] then
    local s = win:GetScale()
    win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1] / s, at[2] / s)
  else
    win:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -80, 110)    -- where the game's bags go
  end
end

-- The sort button by the search box (rev 41, user 2026-12-25): one click sorts what you see (rev 48; it used to turn sorting on and off). It only changes what the window shows; nothing is moved in your bags or bank.
function S.BiBSortNow()
  local c = cfg()
  if c.noSort then
    local rb = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    local kept = CS.keeps(c)
    CS.steadySort(S.BiBCharKey and S.BiBCharKey(), kept)
    CS.sortSlots(S.BiBCharKey and S.BiBCharKey(), (scan(true)), c, function(r)
      local x = CS.boxFor(r)
      return x and x.id or kept and CS.keptOf(r, kept) or (c.reagentSplit and rb and r.bag == rb and "reagent") or c.split and "bag" .. r.bag or "main"
    end)
  end
  S:RefreshBiB(true)
end
function S.BiBSortButton(w, flip)
  local on = cfg().sortButton and true or false
  local b = w.quickSort
  if on and not b then
    b = UI:Button(w, "Sort", 96, 20, function() if w.quickFlip then w.quickFlip() end end,
      "Sort what you see here, in the order picked in the settings. Your items aren't moved in your real bags or bank.")
    b:SetPoint("TOPRIGHT", -10, -(HEAD + 6))
    w.quickSort = b
  end
  w.quickFlip = flip
  if b then b:SetShown(on) end
  if w.search and w.quickOn ~= on then
    w.quickOn = on
    w.search:ClearAllPoints()
    w.search:SetPoint("TOPLEFT", 10, -(HEAD + 6)); w.search:SetPoint("RIGHT", on and -112 or -10, 0)
  end
end
function S.BiBSortButtonRow()
  local c = cfg()
  return { text = "Show a sort button", checked = c.sortButton, tip = "A button by the search box, in your bags and your bank, that sorts what you see. It never moves your items.",
    func = function() c.sortButton = not c.sortButton; S.BiBOrderChanged() end }
end

local function sortMenu(self)
  local c = cfg()
  local off = c.noSort and true or false
  local D = S.BiBDrawer
  local items = { { text = "Sorting", checked = not off, tip = D.SORT_TIP, func = function() c.noSort = not off; S.BiBOrderChanged() end },
    S.BiBSortButtonRow(), { text = "Show my items as", title = true } }
  for _, l in ipairs(D.LAYOUTS) do
    items[#items + 1] = { text = l.text, tip = l.tip, checked = D.layout() == l.value, func = function() D.setLayout(l.value) end }
  end
  items[#items + 1] = { text = "Sort by", title = true }
  for _, s in ipairs(SORTS) do
    items[#items + 1] = { text = s.text, tip = s.tip, checked = not off and c.sort == s.value, func = function() c.sort, c.noSort = s.value, false; S.BiBOrderChanged() end }
  end
  items[#items + 1] = { text = "Reverse the order", checked = not off and c.desc, disabled = off, func = function() c.desc = not c.desc; S.BiBOrderChanged() end }
  items[#items + 1] = { text = "All settings...", func = function() S:ShowBiBOptions("Layout") end }
  UI:Menu(self, items)
end

local function build(hidden)
  local c = cfg()
  win = UI:Window("CC_BiB", "B.O.A.B.", 400, 300, { header = HEAD })
  if hidden then win:Hide() end              -- built ahead to make the slots (warmSlots)
  win:SetFrameStrata("MEDIUM")
  win.bibTex = win:CreateTexture(nil, "BACKGROUND", nil, -6)
  win.bibTex:SetPoint("TOPLEFT", 3, -3); win.bibTex:SetPoint("BOTTOMRIGHT", -3, 3)
  UI:Skin(win, function() applyBackground(cfg()) end)
  win.title:SetText("B.O.A.B.")
  win.setBtn = win:HeaderButton("settings", "Settings", "They slide out of the side of your bags. Click again to put them away.", function() S:ToggleBiBOptions(win) end)
  win.sortBtn = win:HeaderButton("sort", "Sort", "How B.O.A.B. sorts and groups your items (nothing is moved in your real bags).", function(self, btn)
    sortMenu(self)
  end)
  win.sortBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  win:HeaderButton("bag", "Your bags", "Show your bags along the top - hover one to light it up, click to see only that bag.", function()
    local cc = cfg(); cc.bagBar = not cc.bagBar
    if not cc.bagBar then onlyBag = nil end
    S:RefreshBiB(true)
    S.BiBOptionsRefresh()
  end)
  win.chestBtn = win:HeaderButton("chest", "Your bank", "See your bank from anywhere - B.O.A.B. remembers it every time you visit a banker. Your other characters' banks too.", function()
    S:ToggleBiBBank()
  end)
  win.search = UI:Edit(win, 200, 20, "Search  (name, type, epic, boe, ilvl>100...)")
  win.search:SetPoint("TOPLEFT", 10, -(HEAD + 6)); win.search:SetPoint("RIGHT", -10, 0)
  win.search:HookScript("OnTextChanged", function() dimAll() end)
  win.bagBar = CreateFrame("Frame", nil, win); win.bagBar:SetSize(200, 22)
  -- the slots sit in a scroll frame, so a window you sized yourself can be smaller than the bags
  win.scroll = CreateFrame("ScrollFrame", nil, win)
  win.inner = CreateFrame("Frame", nil, win.scroll); win.inner:SetSize(1, 1)
  win.scroll:SetScrollChild(win.inner)
  win.scroll:EnableMouseWheel(true)
  win.scroll:SetScript("OnMouseWheel", function(self, d)
    self:SetVerticalScroll(math.max(0, math.min(win.scrollMax or 0, self:GetVerticalScroll() - d * (cfg().size + cfg().spacing) * 2)))
  end)
  win.content = CreateFrame("Frame", nil, win.inner)
  win.content:SetPoint("TOPLEFT", win.inner, "TOPLEFT", 6, -6)
  win.emptyText = UI:Text(win.content, "|cff888888Nothing here.|r", "small"); win.emptyText:SetPoint("TOPLEFT")
  win.freeText = UI:Text(win, "", "small"); win.freeText:SetPoint("BOTTOMLEFT", 12, 8)
  win.gold = UI:Text(win, "", "small", "RIGHT"); win.gold:SetPoint("BOTTOMRIGHT", -12, 8)
  win.junkBtn = UI:Button(win, "Sell junk", 80, 18, function() S:BiBSellJunk() end, "Sell every grey item to this vendor.")
  win.junkBtn:SetPoint("BOTTOM", 0, 4); win.junkBtn:Hide()
  restorePos()
  win:SetScript("OnDragStart", function(self) if not cfg().lock then self:StartMoving() end end)
  win:HookScript("OnDragStop", function() savePos() end)
  -- opening: only rebuild when something changed while it was closed (bags, settings...)
  win:HookScript("OnShow", function()
    if layoutDirty or win.stale or not win.laidOut then layout()
    else win.gold:SetText(cfg().gold and moneyText() or "") end
    win.junkBtn:SetShown(atVendor)
  end)
  win:HookScript("OnHide", function()
    if win.search then if not cfg().searchKeep then win.search:SetText("") end; win.search:ClearFocus() end
    if onlyBag ~= nil then onlyBag = nil; layoutDirty = true end      -- (opened again: all of them)
    if win.sizing then win:StopMovingOrSizing(); win.sizing = false; layoutDirty = true end      -- (closed with the corner still held)
    -- new items stop being new once you've seen them
    if win.anyNew then
      win.anyNew = false
      pcall(function() if C_NewItems and C_NewItems.ClearAll then C_NewItems.ClearAll() end end)
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_CLOSE then PlaySound(SOUNDKIT.IG_BACKPACK_CLOSE) end
  end)
  if S.BiBOnBuild then pcall(S.BiBOnBuild, win) end
  CS.find.attach()
  -- new-item glow pulse, and catch-up refreshes
  local acc, t = 0, 0
  win:HookScript("OnUpdate", function(_, el)
    t = t + el
    HS.tick(el)
    if win.names and win.names[1] then S.BiBFadeNames(win.content, win.scroll, win.names, win.nameAlpha, el) end
    if win.anyNew then
      local a = math.min(1, (0.35 + 0.3 * math.sin(t * 4)) * COL.bright("new"))
      for _, b in pairs(btns) do if b.bibGlow:IsShown() then b.bibGlow:SetAlpha(a) end end
    end
    acc = acc + el
    if acc > 0.1 then
      acc = 0
      if layoutDirty then S:RefreshBiB(false) elseif paintDirty then paintDirty = false; if not repaint() then S:RefreshBiB(true) end end
    end
  end)
end
S.BiBBuild = function() if not win then build() end return win end
-- every slot button the bags can need, made now while out of combat (rev 29, see getButton)
local function warmSlots()
  if not S.db or not S:BiBIsOn() then return end
  if combat() then slotsShort = true return end          -- PLAYER_REGEN_ENABLED tries again
  if not win then build(true) end
  for _, bag in ipairs(bagList()) do
    for slot = 1, numSlots(bag) do getButton(bag, slot) end
  end
  slotsShort = false
end
S.BiBWarmSlots = warmSlots

local function askOn(after)
  UI:Confirm("B.O.A.B. (Bag of All Bags) puts all your bags in one window - sorted, grouped and styled your way.\n\nTurn it on? It takes over the game's bag windows (you can turn it off again in Settings).", function()
    S:SetBiBOn(true); if after then after() end
  end, "Turn it on")
end

function S:ShowBiB()
  if not S.db then return end
  if not S:BiBIsOn() then askOn(function() S:ShowBiB() end) return end
  if not win then build() end
  if win:IsShown() then return end
  if type(cfg().at) == "table" then win.ccOwnSpot = true; win.__fromDock = nil end   -- placed once: always opens there
  if not win.__fromDock then restorePos() end
  win:Show(); win:Raise()
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_OPEN then PlaySound(SOUNDKIT.IG_BACKPACK_OPEN) end
end
function S:HideBiB() if win and win:IsShown() then win:Hide() end end
function S:ToggleBiB() if win and win:IsShown() then S:HideBiB() else S:ShowBiB() end end

---------------------------------------------------------------------------
-- Taking over the game's bags
---------------------------------------------------------------------------
local function blizzFrames()
  local out = {}
  for i = 1, (tonumber(NUM_CONTAINER_FRAMES) or 13) do local f = _G["ContainerFrame" .. i]; if f then out[#out + 1] = f end end
  if _G.ContainerFrameCombinedBags then out[#out + 1] = _G.ContainerFrameCombinedBags end
  return out
end
local function hideBlizz()
  for _, f in ipairs(blizzFrames()) do if f:IsShown() then pcall(f.Hide, f) end end
end

local intent, resolving
local lastEvt                      -- { key, at }: the vendor / mail / bank... that just opened
local PRI = { open = 1, close = 2, toggle = 3 }
local function want(kind)
  if not S:BiBIsOn() then return end
  if not intent or PRI[kind] > PRI[intent] then intent = kind end
  if resolving then return end
  resolving = true
  C_Timer.After(0, function()
    resolving = false
    local k = intent; intent = nil
    hideBlizz()
    if k == "open" and lastEvt and GetTime() - lastEvt.at < 0.5 and not cfg()[lastEvt.key] then return end
    if k == "toggle" then S:ToggleBiB() elseif k == "open" then S:ShowBiB() else S:HideBiB() end
  end)
end

local hooked = false
local function hookBlizz()
  if hooked then return end
  hooked = true
  for _, fn in ipairs({ "ToggleAllBags", "ToggleBackpack", "ToggleBag" }) do
    if type(_G[fn]) == "function" then hooksecurefunc(fn, function() want("toggle") end) end
  end
  for _, fn in ipairs({ "OpenAllBags", "OpenBackpack", "OpenBag" }) do
    if type(_G[fn]) == "function" then hooksecurefunc(fn, function() want("open") end) end
  end
  for _, fn in ipairs({ "CloseAllBags", "CloseBackpack", "CloseBag" }) do
    if type(_G[fn]) == "function" then hooksecurefunc(fn, function() want("close") end) end
  end
  for _, f in ipairs(blizzFrames()) do
    f:HookScript("OnShow", function(self) if S:BiBIsOn() then self:Hide() end end)
  end
end

function S:SetBiBOn(on)
  local c = cfg()
  c.on = on and true or false
  if c.on then
    hookBlizz(); hideBlizz()
    S:Print("B.O.A.B. on - your bags open in B.O.A.B. now (B, Shift-B, the bag buttons, vendors...).")
  else
    S:HideBiB()
    S:Print("B.O.A.B. off - the game's own bags are back.")
  end
  S.BiBHearth.floatDraw()
  if S.BiBApplyBankTakeover then S.BiBApplyBankTakeover() end
  if S.RefreshCurrent then pcall(S.RefreshCurrent, S) end
  if S.QuickBarLayout then pcall(S.QuickBarLayout, S) end
  if c.on and own.Intro then own.Intro.maybe() end
end
-- the first-time setup, again (Intro.lua is a new file: not there before the game was closed once)
function S:ShowBiBSetup()
  if own.Intro then own.Intro.start() else S:Print("Close the game completely and start it again: the setup guide is a new file.") end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function dirty(full) if full then layoutDirty = true else paintDirty = true end end
function S.BiBRepaint() dirty(false); if S.RefreshBiBBank and S.BiBBankShown and S.BiBBankShown() then S:RefreshBiBBank() end end
S:On("BAG_UPDATE_DELAYED", function() dirty(true) end)
S:On("BAG_UPDATE", function() dirty(true) end)
S:On("BAG_CONTAINER_UPDATE", function() dirty(true) end)       -- a bag was equipped / taken off
S:On("PLAYER_EQUIPMENT_CHANGED", function() dirty(true) end)
S:On("ITEM_LOCK_CHANGED", function() dirty(false) end)
S:On("BAG_UPDATE_COOLDOWN", function() dirty(false) end)
S:On("BAG_NEW_ITEMS_UPDATED", function() dirty(true) end)
S:On("QUEST_ACCEPTED", function() dirty(false) end)
-- item info arriving comes in bursts: rebuild at most twice a second for it
local infoAt = 0
S:On("GET_ITEM_INFO_RECEIVED", function()
  if not missing then return end
  if not (win and win:IsShown()) then layoutDirty = true return end
  local now = GetTime()
  if now - infoAt < 0.5 then
    if not win.infoQueued then
      win.infoQueued = true
      C_Timer.After(0.5 - (now - infoAt), function() win.infoQueued = false; infoAt = GetTime(); dirty(true) end)
    end
    return
  end
  infoAt = now
  dirty(true)
end)
S:On("PLAYER_MONEY", function() if win and win:IsShown() then win.gold:SetText(cfg().gold and moneyText() or "") end end)
S:On("PLAYER_REGEN_ENABLED", function()
  local short = slotsShort
  if short then pcall(warmSlots) end
  -- slots skipped in combat: lay out again now, or (window closed) the next time it opens
  if short or (win and win:IsShown()) then S:RefreshBiB(true) end
end)
-- make the slot buttons after logging in / zoning and when a bag is put on (out of combat only)
S:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(1, function() pcall(warmSlots) end) end)
S:On("BAG_CONTAINER_UPDATE", function() C_Timer.After(0.2, function() pcall(warmSlots) end) end)

local autoOpened = false
local function openFor(key)
  lastEvt = { key = key, at = GetTime() }
  if not S:BiBIsOn() or not cfg()[key] then return end
  if not (win and win:IsShown()) then autoOpened = true end
  S:ShowBiB()
end
local function closeFor()
  if autoOpened then autoOpened = false; S:HideBiB() end
end
S:On("MERCHANT_SHOW", function()
  atVendor = true
  if win then win.junkBtn:SetShown(true) end
  openFor("openVendor")
  if S:BiBIsOn() and cfg().autoJunk then C_Timer.After(0.3, function() S:BiBSellJunk(true) end) end
end)
S:On("MERCHANT_CLOSED", function() atVendor = false; if win then win.junkBtn:Hide() end; closeFor() end)
S:On("MAIL_SHOW", function() openFor("openMail") end)
S:On("MAIL_CLOSED", closeFor)
S:On("BANKFRAME_OPENED", function() openFor("openBank") end)
S:On("BANKFRAME_CLOSED", closeFor)
S:On("AUCTION_HOUSE_SHOW", function() openFor("openAH") end)
S:On("AUCTION_HOUSE_CLOSED", closeFor)
S:On("TRADE_SHOW", function() openFor("openTrade") end)
S:On("TRADE_CLOSED", closeFor)

S:Listen("LOGIN", function() if S:BiBIsOn() then hookBlizz() end end)

---------------------------------------------------------------------------
-- Settings: one drawer that slides out of the side of the bag (rev 44, user 2026-12-25: designs E + F,
-- "Put the toolbar in the drawer", "just animate it coming out and going back in and make sure it changes
-- sides depending on the edge of the screen"). Top to bottom: seven buttons (one page each), the sorting
-- switches that stay on every page, the page. It took over the options window's six tabs and the active
-- bar's own window. D.host is the window it hangs on: the bags, or the bank (its own gear); with B.O.A.B.
-- switched off there is none, and it's a window by itself.
---------------------------------------------------------------------------
do
  local W, TOOLS_H, PADX = 480, 50, 16
  local IW = W - PADX * 2 - 14                              -- a row (the scroll bar goes beside it)
  local D = { pages = {}, tabs = {}, p = 0, at = "Layout" }
  S.BiBDrawer = D
  local TABS = { { "Layout", "layout", "Layout and sections" }, { "Look", "look", "Size and colours" }, { "Marks", "marks", "Marks on items" },
    { "Window", "window", "Bags and gold" }, { "Search", "search", "Search in your bags and bank" }, { "Active bar", "actbar", "Active bar" }, { "Ammo bag", "ammo", "Ammo bag and other bags" }, { "Looting", "loot", "Looting" }, { "Bank", "bank", "Bank" }, { "General", "general", "General" } }
  local OLD = { "Look", "Layout", "Layout", "Marks", "General", "Marks" }     -- the options window's tabs, by number

  local function bags() S:RefreshBiB(true) end
  local function bank() if S.RefreshBiBBank then S:RefreshBiBBank() end end
  local function both() bags(); bank() end
  local function pct(v) return string.format("%d%%", v * 100 + 0.5) end
  local function px(v) return math.floor(v + 0.5) .. " px" end
  local function val(k, d) return function() local v = cfg()[k]; if v == nil then return d end return v end end
  local function put(k, after) return function(v) cfg()[k] = v; (after or bags)() end end

  -- rows ---------------------------------------------------------------------------------------------
  -- r.when: shown only while it's true; r.sync: brings it up to date
  local function add(p, f, h, when, sync)
    local r = { f = f, h = h, when = when, sync = sync, sec = p.sec }
    p.rows[#p.rows + 1] = r
    return r
  end
  local told = {}
  local function oops(err)                                  -- (one bad row doesn't take the page with it, but it says so)
    if D.fail then D.fail(err) end
    err = tostring(err)
    if told[err] then return end
    told[err] = true
    if geterrorhandler then geterrorhandler()(err) end
  end
  local function flow(p)
    local y = 0
    for _, r in ipairs(p.rows) do
      local on = not r.when or r.when()
      r.f:SetShown(on and true or false)
      if on then
        if r.sync then
          local ok, err = pcall(r.sync)
          if not ok then oops(err) end
        end
        r.y = y
        r.f:ClearAllPoints(); r.f:SetPoint("TOPLEFT", p.frame, "TOPLEFT", 0, -y)
        y = y + (type(r.h) == "function" and r.h() or r.h)
      end
    end
    p.height = y
    p.frame:SetHeight(math.max(1, y))
  end
  local function textOf(t) if type(t) == "function" then return t() end return t end

  -- a switch: the whole row can be clicked
  local function tick(p, text, get, set, tip, when, off)
    local b = CreateFrame("Button", nil, p.frame)
    b:SetSize(IW, 24)
    b.label = UI:Text(b, textOf(text)); b.label:SetPoint("LEFT", 0, 0); b.label:SetPoint("RIGHT", -44, 0); b.label:SetWordWrap(false)
    local t = CreateFrame("Frame", nil, b); t:SetSize(34, 16); t:SetPoint("RIGHT", 0, 0)
    t.bg = t:CreateTexture(nil, "BACKGROUND"); t.bg:SetAllPoints()
    t.knob = t:CreateTexture(nil, "ARTWORK"); t.knob:SetSize(13, 12)
    edgeLines(t)
    local function paint()
      local th, on = TH(), get() and true or false
      local g, e, f, m = th.gold, th.edge, th.field, th.muted
      b.on = on
      if on then t.bg:SetColorTexture(g[1] * 0.35, g[2] * 0.35, g[3] * 0.35, 1) else t.bg:SetColorTexture(f[1], f[2], f[3], 1) end
      local c = (on or b.hot) and g or e
      setEdge(t, c[1], c[2], c[3], 1)
      c = on and g or m
      t.knob:SetColorTexture(c[1], c[2], c[3], 1)
      t.knob:ClearAllPoints(); t.knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
    end
    UI:Skin(b, paint)
    if tip then UI:Tip(b, function() return textOf(text) end, tip) end
    b:HookScript("OnEnter", function() b.hot = true; paint() end)
    b:HookScript("OnLeave", function() b.hot = false; paint() end)
    b:SetScript("OnClick", function()
      if off and off() then return end
      local on = not get()
      if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF) end
      set(on)
      D.refresh()
    end)
    b.kind, b.click = "tick", function() b:GetScript("OnClick")(b) end
    add(p, b, 26, when, function() b.label:SetText(textOf(text)); b:SetAlpha(off and off() and 0.4 or 1); paint() end).what = text
    p.rows[#p.rows].tip = tip
    return b
  end
  local function select(p, text, opts, get, set, when, off)
    local f = CreateFrame("Frame", nil, p.frame); f:SetSize(IW, 26)
    f.label = UI:Text(f, textOf(text)); f.label:SetPoint("LEFT", 0, 0); f.label:SetWidth(IW - 226); f.label:SetWordWrap(false)
    local d = UI:Dropdown(f, 220, opts, get(), function(v) set(v); D.refresh() end)
    d:SetPoint("RIGHT", 0, 0)
    add(p, f, 30, when, function()
      f.label:SetText(textOf(text)); d:SetValue(get())
      if off then local o = off() and true or false; d:SetEnabled(not o); f:SetAlpha(o and 0.5 or 1) end
    end).what = text
    return d
  end
  local function slide(p, text, lo, hi, step, get, set, fmt, when)
    local s = UI:Slider(p.frame, IW, text, lo, hi, step, get(), set, fmt)
    -- a slider that changes the bag's size would push the drawer, and itself, away from the mouse: it stays put meanwhile
    s.slider:HookScript("OnMouseDown", function(_, b) if b == "LeftButton" then D.hold() end end)
    s.slider:HookScript("OnMouseUp", function() D.release() end)
    add(p, s, 26, when, function() s:SetValue(get()) end).what = text
    return s
  end
  -- a colour, and how strong it is
  local function colour(p, k, text, bare, when)
    local f = CreateFrame("Frame", nil, p.frame); f:SetSize(IW, 24)
    local box
    if not bare then
      box = CreateFrame("Button", nil, f); box:SetSize(28, 18); box:SetPoint("LEFT", 0, 0)
      box.t = box:CreateTexture(nil, "ARTWORK"); box.t:SetAllPoints(); edgeLines(box)
      box:SetScript("OnClick", function()
        local x = COL.base(k)
        local t = { x[1], x[2], x[3] }                       -- (a copy: the usual colours stay as they are)
        COL.pick(t, function() COL.set(k, t); COL.changed(); D.refresh() end)
      end)
      UI:Tip(box, text, "Click to pick another colour. The slider makes it darker or brighter.")
    end
    local s = UI:Slider(f, IW - 38, text, 0.2, 2, 0.05, COL.bright(k), function(v) COL.set(k, nil, v); COL.changed() end, pct)
    s:SetPoint("LEFT", 38, 0)
    add(p, f, 27, when, function()
      s:SetValue(COL.bright(k))
      if box then local c, e = COL.base(k), TH().edge; box.t:SetColorTexture(c[1], c[2], c[3], 1); setEdge(box, e[1], e[2], e[3], 1) end
    end).name = text
  end
  local function swatch(p, text, get, after, when)
    local b = CreateFrame("Button", nil, p.frame); b:SetSize(IW, 24)
    b.label = UI:Text(b, text); b.label:SetPoint("LEFT", 0, 0)
    local x = CreateFrame("Frame", nil, b); x:SetSize(34, 18); x:SetPoint("RIGHT", 0, 0)
    x.t = x:CreateTexture(nil, "ARTWORK"); x.t:SetAllPoints(); edgeLines(x)
    b:SetScript("OnClick", function() COL.pick(get(), function() after(); D.refresh() end) end)
    add(p, b, 26, when, function() local c, e = get(), TH().edge; x.t:SetColorTexture(c[1], c[2], c[3], 1); setEdge(x, e[1], e[2], e[3], 1) end).name = text
  end
  local function head(p, text, when)
    local f = CreateFrame("Frame", nil, p.frame); f:SetSize(IW, 24)
    f.label = UI:Text(f, text); f.label:SetPoint("BOTTOMLEFT", 0, 5)
    UI:Skin(f.label, function(self) local g = TH().gold; self:SetTextColor(g[1], g[2], g[3]) end)
    local l = UI:Line(f, IW); l:SetPoint("BOTTOMLEFT", 0, 0)
    p.marks[text] = add(p, f, 30, when)
    p.sec, p.marks[text].head = text, true
  end
  local function note(p, text, h, when)
    local f = CreateFrame("Frame", nil, p.frame); f:SetSize(IW, h)
    local t = UI:Text(f, "|cff888888" .. text .. "|r", "small"); t:SetPoint("TOPLEFT", 0, -2); t:SetWidth(IW)
    add(p, f, h, when)
  end
  -- list = { { text, width, func(self, btn), tip }, ... }
  local function buttons(p, list, when)
    local f = CreateFrame("Frame", nil, p.frame); f:SetSize(IW, 24)
    local prev
    for _, x in ipairs(list) do
      local b = UI:Button(f, x[1], x[2], 22, x[3], x[4])
      if prev then b:SetPoint("LEFT", prev, "RIGHT", 8, 0) else b:SetPoint("LEFT", 0, 0) end
      prev = b
    end
    add(p, f, 32, when).names = list
  end
  -- one of a few, all in view
  local function choice(p, text, list, get, set, when)
    local f = CreateFrame("Frame", nil, p.frame); f:SetSize(IW, 26); f.btns = {}
    if text then local t = UI:Text(f, text); t:SetPoint("LEFT", 0, 0) end
    local prev
    for i = #list, 1, -1 do
      local o = list[i]
      local b = UI:Button(f, o.text, o.w, 22, function() set(o.value); D.refresh() end, o.tip)
      if prev then b:SetPoint("RIGHT", prev, "LEFT", -6, 0) else b:SetPoint("RIGHT", 0, 0) end
      b.value, prev, f.btns[i] = o.value, b, b
    end
    add(p, f, 32, when, function()
      local v = get()
      for _, b in ipairs(f.btns) do b.primary = b.value == v; b:Paint() end
    end).what = text
    if not text then p.rows[#p.rows].name = p.nameless end
    return f
  end

  -- layout: sections / one box per bag / one grid
  -- (sections need sorting: with it off they are one grid, and picking them turns it on)
  function D.layout() local c = cfg(); return c.split and "bag" or c.group and not c.noSort and "sections" or "none" end
  function D.setLayout(v)
    if v == D.layout() then S.BiBOrderChanged() return end      -- (what's saved for when sorting is on stays)
    local c = cfg()
    if v == "sections" then c.noSort = false end
    c.split, c.group, c.groupWas = v == "bag", v == "sections", nil
    S.BiBOrderChanged()
  end
  D.LAYOUTS = { { value = "sections", text = "Sections", w = 76, tip = "Equipment, consumables, trade goods, junk... each in its own section." },
    { value = "bag", text = "One box per bag", w = 116, tip = "Each of your bags in a box of its own." },
    { value = "none", text = "One grid", w = 72, tip = "Everything together." } }
  D.FREE = { { value = "one", text = "One slot with a count" }, { value = "all", text = "Show every free slot" }, { value = "none", text = "Hide them" } }
  D.SORT_TIP = "On: everything is kept sorted. Off: items stay where you put them. The Sort button by the search box (its switch is below) sorts them when you press it. B.O.A.B. never moves your items either way."

  -- the pages ----------------------------------------------------------------------------------------
  local make = {}
  local function bankGroup() return S.BiBBankHow((S.BiBBankView())).group end
  local function inSections() return D.layout() == "sections" or bankGroup() == "sections" end       -- (the bank uses the same ones)
  local function named() return D.layout() ~= "none" or bankGroup() ~= "none" or CS.keeps() ~= nil end

  -- the sections, top to bottom: tick to use, arrows to move
  local function sectionList(p)
    local f = CreateFrame("Frame", nil, p.frame); f:SetSize(IW, 24)
    local rows, n = {}, 0
    local function line(i)
      local row = CreateFrame("Frame", nil, f)
      row:SetSize(IW, 24); row:SetPoint("TOPLEFT", 0, -(i - 1) * 24)
      row.bg = row:CreateTexture(nil, "BACKGROUND"); row.bg:SetAllPoints(); row.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.03 or 0.06)
      row.n = UI:Text(row, ""); row.n:SetPoint("LEFT", 30, 0); row.n:SetPoint("RIGHT", -114, 0); row.n:SetWordWrap(false)
      row.use = UI:Check(row, "", false, function(v)
        local c = cfg()
        if row.id == "empty" then
          if not v then c.emptyWas = c.empty end
          c.empty = v and (c.emptyWas ~= "none" and c.emptyWas or "one") or "none"
        else c.cats[row.id] = v or false; if v then c.cats[row.id] = nil end end
        S.BiBOrderChanged()
      end)
      row.use:SetPoint("LEFT", 5, 0)
      UI:Tip(row.use, function() return CAT_NAME[row.id] or "" end, function()
        if row.id == "empty" then return "Untick to hide your free slots." end
        local tip = ""
        for _, cat in ipairs(CATS) do if cat.id == row.id then tip = (cat.tip or cat.name) .. " " end end
        return tip .. "Untick to put these with the others."
      end)
      row.more = UI:Button(row, "Edit", 48, 18, function(self)
        if row.id == "empty" then CS.freeMenu(self) else CS.menu(self, CS.byId(row.id)) end
      end)
      row.more:SetPoint("RIGHT", -60, 0)
      row.up = UI:Button(row, "^", 26, 18, function(_, b) S.BiBMoveSection(row.id, b == "RightButton" and "top" or -1) end, "Move up. Right-click: straight to the top.")
      row.up:SetPoint("RIGHT", -31, 0)
      row.down = UI:Button(row, "v", 26, 18, function(_, b) S.BiBMoveSection(row.id, b == "RightButton" and "bottom" or 1) end, "Move down. Right-click: straight to the bottom.")
      row.down:SetPoint("RIGHT", -3, 0)
      return row
    end
    D.secRows = rows
    add(p, f, function() return n * 24 + 8 end, inSections, function()
      local c, ord = cfg(), S.BiBOrder()
      n = #ord
      for i, id in ipairs(ord) do
        local row = rows[i] or line(i)
        rows[i], row.id = row, id
        local x = CS.byId(id)
        local name = x and CS.label(x) or CAT_NAME[id] or id
        if x and x.bag and not CS.stat[x.id] then name = "|cff888888" .. x.name .. " (not worn)|r" end
        if id == "class" then
          local _, cname = myClass()
          local col = classColor()
          if cname and col then name = string.format("|cff%02x%02x%02x%s items|r", math.floor(col[1] * 255), math.floor(col[2] * 255), math.floor(col[3] * 255), cname) end
        end
        local joined = id == "empty" and S.BiBFreeIn() or nil
        if joined then name = name .. " |cff888888in " .. (CAT_NAME[joined] or joined) .. "|r" end
        row.n:SetText(name)
        row.use:SetShown(not x and id ~= "misc")               -- (your own ones and Everything else are always there)
        local on = x ~= nil or id == "misc" or (id == "empty" and c.empty ~= "none") or (id ~= "empty" and c.cats[id] ~= false)
        row.use:SetChecked(on); row.n:SetAlpha(on and 1 or 0.5)
        row.more:SetText(id == "empty" and "Join" or "Edit"); row.more:SetShown(x ~= nil or id == "empty")
        row.up:SetEnabled(i > 1 and not joined); row.down:SetEnabled(i < #ord and not joined)
        row:Show()
      end
      for i = #ord + 1, #rows do rows[i]:Hide() end
      f:SetHeight(math.max(1, n * 24))
    end)
    p.rows[#p.rows].name, p.rows[#p.rows].words = "Which sections, and their order", "category categories move up down free slots join edit"
  end
  -- sorting off, in one grid: the sections that still show, and where the grid goes among them (rev 52)
  local function free() local c = cfg(); return c.noSort and not c.split and true or false end
  local function keepList(p)
    local f = CreateFrame("Frame", nil, p.frame); f:SetSize(IW, 24)
    local rows, n = {}, 0
    local function line(i)
      local row = CreateFrame("Frame", nil, f)
      row:SetSize(IW, 24); row:SetPoint("TOPLEFT", 0, -(i - 1) * 24)
      row.bg = row:CreateTexture(nil, "BACKGROUND"); row.bg:SetAllPoints(); row.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.03 or 0.06)
      row.n = UI:Text(row, ""); row.n:SetPoint("LEFT", 30, 0); row.n:SetPoint("RIGHT", -114, 0); row.n:SetWordWrap(false)
      row.use = UI:Check(row, "", false, function(v) CS.keep(row.id, v); S.BiBOrderChanged(); D.refresh() end)
      row.use:SetPoint("LEFT", 5, 0)
      UI:Tip(row.use, function() return CAT_NAME[row.id] or "" end, "Tick: these items get a section of their own. Untick: they stay in the grid, where you put them.")
      row.more = UI:Button(row, "Edit", 48, 18, function(self) CS.menu(self, CS.byId(row.id)) end); row.more:SetPoint("RIGHT", -60, 0)
      row.up = UI:Button(row, "^", 26, 18, function(_, b) S.BiBMoveSection(row.id, b == "RightButton" and "top" or row.prev) end, "Move up. Right-click: straight to the top.")
      row.up:SetPoint("RIGHT", -31, 0)
      row.down = UI:Button(row, "v", 26, 18, function(_, b) S.BiBMoveSection(row.id, b == "RightButton" and "bottom" or row.next) end, "Move down. Right-click: straight to the bottom.")
      row.down:SetPoint("RIGHT", -3, 0)
      return row
    end
    D.keepRows = rows
    local e = add(p, f, function() return n * 24 + 8 end, free, function()
      local ids, at = {}, {}
      for i, id in ipairs(S.BiBOrder()) do if id ~= "misc" then ids[#ids + 1] = id; at[#at + 1] = i end end
      n = #ids
      local kept = type(cfg().keepSecs) == "table" and cfg().keepSecs or {}
      for i, id in ipairs(ids) do
        local row = rows[i] or line(i)
        rows[i], row.id = row, id
        row.prev, row.next = i > 1 and at[i - 1] - at[i] or 0, i < n and at[i + 1] - at[i] or 0
        local x = CS.byId(id)
        local grid = id == "empty"
        local name = x and CS.label(x) or CAT_NAME[id] or id
        if x and x.bag and not CS.stat[x.id] then name = "|cff888888" .. x.name .. " (not worn)|r" end
        if grid then local g = TH().gold; name = string.format("|cff%02x%02x%02xThe grid: all the rest and your free slots|r", g[1] * 255, g[2] * 255, g[3] * 255) end
        if id == "class" then local _, cname = myClass(); if cname then name = cname .. " items" end end
        row.n:SetText(name)
        row.use:SetShown(not grid and not (x and x.bag))           -- (a bag's box has its own tick on the Ammo bag page)
        local on = grid or x and x.bag or kept[id]
        row.use:SetChecked(on and true or false); row.n:SetAlpha(on and 1 or 0.6)
        row.more:SetShown(x ~= nil)
        row.up:SetEnabled(i > 1); row.down:SetEnabled(i < n)
        row:Show()
      end
      for i = n + 1, #rows do rows[i]:Hide() end
      f:SetHeight(math.max(1, n * 24))
    end)
    e.name, e.words = "Sections while Sorting is off", "keep section one grid category own free"
  end
  function make.Layout(p)
    choice(p, "Layout", D.LAYOUTS, D.layout, D.setLayout)
    note(p, "Sorting is off: drag your items wherever you like, they stay there. Tick the sections you still want in your bags; everything else stays in one grid. Turn Sorting on to get them all back.", 46, free)
    note(p, "Sorting is off: drag your items wherever you like, they stay there.", 32, function() local c = cfg(); return c.noSort and c.split end)
    keepList(p)
    buttons(p, { { "New section...", 120, function() CS.create(nil, true) end, "Make a section of your own and give it a name. Then drag items onto it, or let it fill by itself." },
      { "Default order", 110, function() cfg().order = nil; S.BiBOrderChanged() end } }, free)
    note(p, "Your bank uses these sections:", 18, function() return D.layout() ~= "sections" and bankGroup() == "sections" end)
    sectionList(p)
    buttons(p, { { "New section...", 120, function() CS.create() end, "Make a section of your own and give it a name. Then drag items onto it, or let it fill by itself." },
      { "Default order", 110, function() cfg().order = nil; S.BiBOrderChanged() end } }, inSections)
    select(p, "Section names", { { value = "show", text = "Always show them" }, { value = "hover", text = "Fade in on mouse-over" }, { value = "hide", text = "Hide them" } },
      function() return cfg().headers == false and "hide" or cfg().headerFade and "hover" or "show" end,
      function(v) cfg().headers, cfg().headerFade = v ~= "hide", v == "hover"; both() end, named)
    select(p, "Free slots", D.FREE, function() return cfg().noSort and "all" or cfg().empty end, put("empty"), nil, val("noSort"))
    tick(p, "Small sections side by side", val("flow"), put("flow"), "Packs little sections next to each other instead of one per row.", function() return D.layout() ~= "none" or CS.keeps() ~= nil end)
    tick(p, "Reagent bag in its own box", val("reagentSplit"), put("reagentSplit"), "Keeps the reagent bag's slots apart from your other bags, inside a coloured border.")
    swatch(p, "Colour of the reagent box", val("reagentColor"), bags, val("reagentSplit"))
    head(p, "More sorting")
    tick(p, "Reverse the order", val("desc"), put("desc"))
    tick(p, "Keep items in place while open", val("hold"), put("hold"), "Items keep their spot until you close and open your bags again - nothing jumps around under your mouse.")
  end

  local ROUND = HS.lists.round
  local function own1() return own.ThemeId() == "own" end
  D.ownStyle = own1
  -- the themes as tiles, each in its own colours
  local function themes(p)
    local f = CreateFrame("Frame", nil, p.frame)
    local tiles, n, tw, thigh = {}, 0, math.floor((IW - 12) / 3), 46
    f:SetSize(IW, thigh)
    local function tile(i)
      local b = CreateFrame("Button", nil, f); b:SetSize(tw, thigh); b:SetPoint("TOPLEFT", (i - 1) % 3 * (tw + 6), -math.floor((i - 1) / 3) * (thigh + 6))
      b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
      b.top = b:CreateTexture(nil, "ARTWORK"); b.top:SetPoint("TOPLEFT", 1, -1); b.top:SetPoint("TOPRIGHT", -1, -1); b.top:SetHeight(3)
      b.sq = {}
      for k = 1, 4 do local t = b:CreateTexture(nil, "ARTWORK"); t:SetSize(11, 11); t:SetPoint("BOTTOMLEFT", 8 + (k - 1) * 14, 6); b.sq[k] = t end
      b.t = UI:Text(b, "", "small"); b.t:SetPoint("TOPLEFT", 8, -8); b.t:SetWidth(tw - 12); b.t:SetWordWrap(false); b.t:SetJustifyH("LEFT")
      edgeLines(b)
      b:SetScript("OnClick", function(self) S.BiBSetTheme(self.id); D.refresh() end)
      UI:Tip(b, function() return b.name end, function()
        return b.id == "boab" and "B.O.A.B.'s own look." or b.id == "ellesmere" and "Follows the colours you pick in EllesmereUI." or b.id == "own" and "Pick every colour yourself. The first time it begins with the ones you see now." or nil end)
      tiles[i] = b
      return b
    end
    D.themeTiles = tiles
    local r = add(p, f, function() return math.ceil(n / 3) * (thigh + 6) + 4 end, nil, function()
      n = 0
      for _, x in ipairs(own.THEMES) do
        if x[1] ~= "ellesmere" or eui() or own.ThemeId() == "ellesmere" then
          n = n + 1
          -- (your own ones begin with what you see now)
          local b, th, on = tiles[n] or tile(n), own.Look(x[1] == "own" and not cfg().ownSet and own.ThemeId() or x[1]), own.ThemeId() == x[1]
          b.id, b.name = x[1], x[2]
          b.bg:SetColorTexture(th.bg[1], th.bg[2], th.bg[3], 1); b.top:SetColorTexture(th.gold[1], th.gold[2], th.gold[3], 1)
          for k, t in ipairs(b.sq) do local c = k == 4 and th.gold or th.field; t:SetColorTexture(c[1], c[2], c[3], 1) end
          b.t:SetText(x[2]); b.t:SetTextColor(th.text[1], th.text[2], th.text[3])
          local e = on and TH().gold or th.edge
          setEdge(b, e[1], e[2], e[3], 1); b:SetAlpha(on and 1 or 0.8); b:Show()
        end
      end
      for i = n + 1, #tiles do tiles[i]:Hide() end
      f:SetHeight(math.ceil(n / 3) * (thigh + 6))
    end)
    r.name, r.words = "Theme", "look style skin colours ellesmere horde classic fel own dark"
  end
  local function recolour() own.SyncTheme(); D.refresh() end
  local function ownRows(p)
    swatch(p, "Background colour", val("bgColor"), recolour, own1)
    swatch(p, "Accent colour (titles, buttons, ticks)", val("ownAccent"), recolour, own1)
    swatch(p, "Text colour", val("ownText"), recolour, own1)
    swatch(p, "Border colour", val("edgeColor"), recolour, own1)
    swatch(p, "Colour of slots and boxes", val("slotColor"), recolour, own1)
  end
  -- (a window you sized yourself: its width is what decides, so that changes)
  function D.perRow()
    local c = cfg()
    local w = type(c.bagSize) == "table" and tonumber(c.bagSize[1])
    return w and math.max(4, math.min(30, math.floor((w - c.pad * 2 + c.spacing) / (c.size + c.spacing)))) or c.cols
  end
  function D.setPerRow(v)
    local c = cfg()
    c.cols = v
    if type(c.bagSize) == "table" and tonumber(c.bagSize[1]) then c.bagSize[1] = math.max(200, v * (c.size + c.spacing) - c.spacing + c.pad * 2) end
    both()
  end
  function make.Look(p)
    slide(p, "Slot size", 24, 60, 1, val("size"), put("size", both), px)
    slide(p, "Slots per row", 4, 30, 1, D.perRow, D.setPerRow)
    slide(p, "Window size", 0.6, 1.6, 0.05, val("scale"), put("scale"), pct)
    slide(p, "Slot corners", 0, 5, 1, val("round"), put("round", both), function(v) return ROUND[math.floor(v + 0.5)] or "" end)
    head(p, "Theme")
    note(p, "For every B.O.A.B. window: bags, bank, settings and the loot windows.", 18)
    themes(p); ownRows(p)
    select(p, "Texture behind the bags", { { value = "theme", text = "None" }, { value = "dark", text = "Dark dialog" }, { value = "dialog", text = "Dialog" },
      { value = "tooltip", text = "Tooltip" }, { value = "marble", text = "Marble" }, { value = "rock", text = "Rock" } }, val("bg"), put("bg", function() bags(); D.refresh() end), own1)
    swatch(p, "Texture tint", val("texColor"), both, function() return own1() and cfg().bg ~= "theme" end)
    select(p, "Slots", { { value = "theme", text = "My colour" }, { value = "blizzard", text = "Game style" }, { value = "none", text = "No background" } },
      val("slot"), put("slot", both), own1)
    buttons(p, { { "Start again from...", 150, function(self)
      local l = { { text = "My colours begin with those of", title = true } }
      for _, x in ipairs(own.THEMES) do if x[1] ~= "own" and (x[1] ~= "ellesmere" or eui()) then l[#l + 1] = { text = x[2], func = function()
        local c, th = cfg(), own.Look(x[1])
        c.bgColor, c.edgeColor, c.slotColor, c.ownAccent, c.ownText = copy(th.bg), copy(th.edge), copy(th.field), copy(th.gold), copy(th.text)
        recolour()
      end } end end
      UI:Menu(self, l)
    end, "Puts a theme's colours in, for you to change." } }, own1)
    slide(p, "Background opacity", 0, 1, 0.05, val("bgAlpha"), put("bgAlpha"), pct)
    slide(p, "Slot opacity", 0, 1, 0.05, val("slotAlpha"), put("slotAlpha", both), pct, own1)
    head(p, "Spacing")
    slide(p, "Between slots", 0, 12, 1, val("spacing"), put("spacing", both), px)
    slide(p, "Between sections", 0, 30, 1, val("gap"), put("gap", both), px)
    slide(p, "Around the edge", 4, 24, 1, val("pad"), put("pad", both), px)
  end

  local function usual(keys)
    return function()
      local c = cfg()
      for _, k in ipairs(keys) do if type(c.colors) == "table" then c.colors[k] = nil end; if type(c.bright) == "table" then c.bright[k] = nil end end
      COL.changed(); D.refresh()
    end
  end
  function make.Marks(p)
    tick(p, "Quality border", val("quality"), put("quality", both))
    tick(p, "New items glow", val("newGlow"), put("newGlow"))
    tick(p, "Red on what I can't use", val("markBad"), put("markBad", both), "Food, recipes, gear... your level, class or skill doesn't allow.")
    tick(p, "Red on recipes I know", val("markKnown"), put("markKnown", both))
    tick(p, "Quest items", val("questMark"), put("questMark"), "A mark on quest items (! = it starts a quest).")
    tick(p, "Coin on junk", val("junk"), put("junk", both))
    tick(p, "Item level on gear", val("ilvl"), put("ilvl", both))
    tick(p, "Cooldowns", val("cool"), put("cool"))
    head(p, "Colour and strength")
    colour(p, "quality", "Quality border", true, val("quality"))
    colour(p, "new", "New items", nil, val("newGlow"))
    colour(p, "bad", "Can't use", nil, function() return cfg().markBad or cfg().markKnown end)
    colour(p, "quest", "Quest items", nil, val("questMark"))
    select(p, "New items' glow", HS.lists.styles, val("newGlowStyle", "full"), put("newGlowStyle", COL.changed), val("newGlow"))
    buttons(p, { { "Usual colours", 120, usual({ "quality", "new", "bad", "quest" }) } })
    local need = { ["Quality border"] = "Quality border", ["New items"] = "New items glow", ["Can't use"] = "Red on what I can't use", ["Quest items"] = "Quest items", ["New items' glow"] = "New items glow" }
    for _, x in ipairs(p.rows) do x.need = need[x.name or x.what] end
  end

  function D.setBagBar(v) cfg().bagBar = v; if not v then onlyBag = nil end; bags() end
  function make.Window(p)
    tick(p, "My bags along the top", val("bagBar"), D.setBagBar, "Hover a bag to light up its slots, click it to see only that bag.")
    tick(p, "Free slots count", val("free"), put("free"))
    tick(p, "Gold", val("gold"), put("gold"))
    tick(p, "Lock the windows in place", val("lock"), put("lock"), "Your bags and your bank can't be moved or resized.")
    buttons(p, { { "Currencies to show...", 160, function(self) if S.BiBCurrencyMenu then S.BiBCurrencyMenu(self) end end, "Pick currencies to show along the bottom, next to your gold." },
      { "Fit the window to my bags", 180, function() if not combat() then cfg().bagSize = nil; bags(); D.refresh() end end, "Forget the size you dragged it to." } })
  end

  -- the search in the bags and the bank (rev 53, user 2026-12-26: "we also need to add a search settings tab at the top to
  -- configure the search bar for the bag/bank")
  function make.Search(p)
    local function list() return cfg().search and cfg().findList ~= false end
    local function lines(k) return put(k, function() S.BiBFind.refresh() end) end
    tick(p, "Search box in my bags", val("search"), put("search", function() S.BiBFind.clear(not cfg().search); bags() end))
    tick(p, "Search box in my bank", val("bankSearch"), put("bankSearch", function() S.BiBFind.clear(nil, not cfg().bankSearch); bank() end))
    tick(p, "Search both at once", val("searchBoth"), put("searchBoth"), "What you type in one box goes in the other one too, while both windows are open.", function() return cfg().search and cfg().bankSearch end)
    tick(p, "Keep what I typed", val("searchKeep"), put("searchKeep"), "Your words are still there when you open the window again. Off: it opens with an empty box.", function() return cfg().search or cfg().bankSearch end)
    note(p, "Type a name or a kind (cloth, potion), or: epic, boe, bound, new, quest, junk, ilvl>30.", 32)
    head(p, "What it finds")
    tick(p, "List what the search finds", function() return cfg().findList ~= false end, put("findList", function() S.BiBFind.hide() end),
      "While you type: what's in your bags, your bank and on your other characters, with a way to the bank (EverArrow) and orders to your characters (AltOrders).", val("search"))
    tick(p, "Look in my bank", val("searchBank"), lines("searchBank"), "As it was at your last visit.", list)
    tick(p, "Look on my other characters", val("searchAlts"), lines("searchAlts"), "Their bags and banks, on this realm and ruleset.", list)
    tick(p, "Theirs too when I have it myself", val("searchAll"), lines("searchAll"), "Off: what you have yourself isn't listed for the others, just a line to show it.", function() return list() and cfg().searchAlts end)
    slide(p, "Starts after", 1, 5, 1, val("searchFrom"), put("searchFrom", function() end), function(v) v = math.floor(v + 0.5); return v .. (v == 1 and " letter" or " letters") end, list)
    slide(p, "Lines at once", 4, 20, 1, val("searchRows"), lines("searchRows"), nil, list)
    head(p, "Buttons in the list", list)
    tick(p, "Guide me to the bank", val("searchGuide"), lines("searchGuide"), "EverArrow leads you to the nearest banker. Needs EverArrow.", list, function() return rawget(_G, "EverArrow") == nil end)
    tick(p, "Order from my other characters", val("searchOrder"), lines("searchOrder"), "AltOrders tells that character to mail it to you. Needs AltOrders.", list, function() return rawget(_G, "AltOrders") == nil end)
    head(p, "In the window")
    slide(p, "Darken the rest", 0.2, 0.95, 0.05, val("searchDim"), put("searchDim", both), pct)
    slide(p, "Light up what I pick", 3, 30, 1, val("searchGlow"), put("searchGlow", function() end), function(v) return math.floor(v + 0.5) .. " s" end, list)
  end

  -- the active bar's items
  local function itemList(p)
    local f = CreateFrame("Button", nil, p.frame); f:SetSize(IW, 26)
    f:RegisterForClicks("LeftButtonUp")
    f:SetScript("OnReceiveDrag", function() HS.drop() end); f:SetScript("OnClick", function() HS.drop() end)
    f.none = UI:Text(f, "|cff888888Nothing here yet - the bar just holds your hearthstone.|r", "small"); f.none:SetPoint("LEFT", 0, 0)
    local rows, n = {}, 0
    local function line(i)
      local row = CreateFrame("Button", nil, f)
      row:SetSize(IW, 24); row:SetPoint("TOPLEFT", 0, -(i - 1) * 26)
      row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(20, 20); row.icon:SetPoint("LEFT", 0, 0); row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      row.n = UI:Text(row, "", "small"); row.n:SetPoint("LEFT", 27, 0); row.n:SetPoint("RIGHT", -182, 0); row.n:SetWordWrap(false)
      row.warn = UI:Check(row, "Buff alert", false, function(v)
        local _, e = HS.find(row.id)
        if e then e.warn = v; HS.changed() end
      end, "Show OFF while the buff this item gives is missing. How it looks, where and when: Buff alerts, in the Active bar settings.")
      row.warn:SetPoint("LEFT", IW - 178, 0)
      row.up = UI:Button(row, "^", 24, 18, function() HS.move(row.id, -1) end, "Move left"); row.up:SetPoint("RIGHT", -54, 0)
      row.down = UI:Button(row, "v", 24, 18, function() HS.move(row.id, 1) end, "Move right"); row.down:SetPoint("RIGHT", -28, 0)
      row.x = UI:Button(row, "X", 24, 18, function() HS.remove(row.id) end, "Take it off the bar"); row.x:SetPoint("RIGHT", 0, 0)
      row:SetScript("OnReceiveDrag", function() HS.drop() end); row:SetScript("OnClick", function() HS.drop() end)
      return row
    end
    D.barRows = rows
    add(p, f, function() return math.max(1, n) * 26 + 4 end, nil, function()
      local l = HS.list()
      n = #l
      for i, e in ipairs(l) do
        local row = rows[i] or line(i)
        rows[i], row.id = row, e.id
        local ok, icon = pcall(function() return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id) end)
        row.icon:SetTexture(ok and icon or QMARK)
        row.n:SetText((GII and GII(e.id)) or ("Item " .. e.id))
        row.up:SetEnabled(i > 1); row.down:SetEnabled(i < #l)
        row.warn:SetChecked(HS.warns(e))
        row:Show()
      end
      for i = #l + 1, #rows do rows[i]:Hide() end
      f.none:SetShown(#l == 0)
      f:SetHeight(math.max(1, n) * 26)
    end)
    p.rows[#p.rows].name, p.rows[#p.rows].words = "Items on the active bar", "buff alert flask potion trinket remove order"
  end
  -- your quiver, pouch and other bags (rev 50, user 2026-12-26: "That needs to be clearer and easier to use, make the
  -- Ammo bag its own tab like the active bar"): one row per bag, and under them the settings of the one you clicked
  local function bagKey()
    local l = CS.bagKeys()
    for _, o in ipairs(l) do if o.value == D.bagKey then return D.bagKey end end
    D.bagKey = l[1] and l[1].value
    return D.bagKey
  end
  local function bagBox() return CS.boxOfKey(bagKey()) end
  local function bagRows(p)
    local f = CreateFrame("Frame", nil, p.frame); f:SetSize(IW, 28)
    local rows, n = {}, 0
    local function paint(row)
      local g, on = TH().gold, row.key == D.bagKey
      row.bg:SetColorTexture(g[1], g[2], g[3], on and 0.14 or row.hot and 0.07 or 0)
      row.mark:SetColorTexture(g[1], g[2], g[3], 1); row.mark:SetShown(on)
    end
    local function line(i)
      local row = CreateFrame("Button", nil, f)
      row:SetSize(IW, 26); row:SetPoint("TOPLEFT", 0, -(i - 1) * 28)
      row.bg = row:CreateTexture(nil, "BACKGROUND"); row.bg:SetAllPoints()
      row.mark = row:CreateTexture(nil, "ARTWORK"); row.mark:SetPoint("TOPLEFT"); row.mark:SetPoint("BOTTOMLEFT"); row.mark:SetWidth(2)
      row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(20, 20); row.icon:SetPoint("LEFT", 7, 0); row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      row.n = UI:Text(row, ""); row.n:SetPoint("LEFT", 34, 0); row.n:SetPoint("RIGHT", -176, 0); row.n:SetWordWrap(false)
      row.room = UI:Text(row, "", "small", "RIGHT"); row.room:SetPoint("RIGHT", -94, 0); row.room:SetWidth(80)
      row.own = UI:Check(row, "Own box", false, function(v)
        D.bagKey = row.key
        local x = CS.boxOfKey(row.key)
        if v and not x then CS.addBag(row.key) elseif x and not v then CS.delete(x) end
        S.BiBOrderChanged(); D.refresh()
      end, "Shows this bag in a box of its own in your bag window, in every layout.")
      row.own:SetPoint("LEFT", IW - 86, 0)
      row:SetScript("OnEnter", function() row.hot = true; paint(row) end)
      row:SetScript("OnLeave", function() row.hot = false; paint(row) end)
      row:SetScript("OnClick", function() D.bagKey = row.key; D.refresh() end)
      UI:Skin(row, function() paint(row) end)
      return row
    end
    D.bagRows = rows
    add(p, f, function() return math.max(1, n) * 28 + 4 end, nil, function()
      local l = CS.bagKeys()
      n = #l; bagKey()
      for i, o in ipairs(l) do
        local row = rows[i] or line(i)
        rows[i], row.key = row, o.value
        local icon, used, slots = CS.bagInfo(o.value)
        row.icon:SetTexture(icon); row.n:SetText(o.text)
        row.room:SetText(slots > 0 and ("|cff888888" .. (used >= slots and "full" or used .. " of " .. slots) .. "|r") or "")
        row.own:SetChecked(CS.boxOfKey(o.value) ~= nil)
        paint(row); row:Show()
      end
      for i = #l + 1, #rows do rows[i]:Hide() end
      f:SetHeight(math.max(1, n) * 28)
    end)
    p.rows[#p.rows].name, p.rows[#p.rows].words = "Own box for a bag", "quiver ammo pouch arrows bullets soul shard herb bag backpack"
  end
  make["Ammo bag"] = function(p)
    note(p, "Tick Own box to show a bag in a box of its own in your bag window. Click a bag to change how its box looks.", 32)
    bagRows(p)
    head(p, "Its box")
    local h = p.marks["Its box"]
    h.sync = function()
      local x = bagBox()
      local name = x and x.name
      for _, o in ipairs(CS.bagKeys()) do if not x and o.value == D.bagKey then name = o.text end end
      h.f.label:SetText(name or "")
    end
    note(p, "It has no box of its own yet: its items are with the rest.", 22, function() return not bagBox() end)
    choice(p, "Show it as", CS.LOOKS, function() return bagBox() and CS.look(bagBox()) end, function(v)
      local x = bagBox()
      if x then x.look = v ~= "slots" and v or nil; CS.opened[x.id] = nil; bags() end
    end, bagBox)
    local function stays() return bagBox() and not CS.spotOf(bagBox()) end
    note(p, "In your bag window: drag it anywhere you like (with every slot shown: by its name), and drag its corner to resize it.", 32, stays)
    -- (no names shown: nothing to hold a box with slots by)
    buttons(p, { { "Make it movable", 140, function() if stays() then bagBox().at, bagBox().any = { 0, 0, 1 }, true; S.BiBOrderChanged(); D.refresh() end end, "Puts it at the top left with its name, so you can drag it. Your section names stay hidden." } },
      function() return stays() and CS.look(bagBox()) == "slots" and cfg().headers == false end)
    buttons(p, { { "Usual place and size", 170, function() if bagBox() then bagBox().at, bagBox().big, bagBox().bigs = nil, nil, nil; S.BiBOrderChanged(); D.refresh() end end, "You moved or resized this box. This puts it back among your sections." } }, function() return bagBox() and CS.spotOf(bagBox()) ~= nil end)
    for _, t in ipairs(CS.TICKS) do
      tick(p, t[2], function() return bagBox() and CS.isOn(bagBox(), t) end, function(v) if bagBox() then CS.setOn(bagBox(), t, v) end end, t[3], function() return bagBox() and CS.canTick(bagBox(), t) end)
    end
    tick(p, "Border around it", function() return bagBox() and bagBox().border end, function(v) if bagBox() then bagBox().border = v or nil; S.BiBOrderChanged() end end, nil, bagBox)
    buttons(p, { { "Rename...", 100, function() if bagBox() then CS.rename(bagBox()) end end, "Leave it empty for the bag's own name." },
      { "Colour...", 100, function(self) if bagBox() then CS.colours(self, bagBox()) end end } }, bagBox)
    head(p, "Buying ammo")
    tick(p, "Overfill Protection", val("overfill"), function(v) cfg().overfill = v; if v then CS.guardBuying() end end,
      "Stops you from buying more arrows or bullets than fit in the quiver or ammo pouch you wear. Buy too many at once and you get what fits. It works whether or not the bag has a box of its own; without a quiver or pouch for them nothing is held back. Addons that restock for you are held to it too.")
  end
  make["Active bar"] = function(p)
    local L = HS.lists
    local function bar(k) return put(k, HS.redraw) end
    local function shown() return cfg().barFloat == true end
    note(p, "Drag items onto the bar or in here. In a fight, right-click a tile in your bags to use it (not worn trinkets).", 32)
    itemList(p)
    buttons(p, { { "Add from my bags...", 150, function(self) HS.bagMenu(self) end, "Tick the items you want on the bar." } })
    select(p, "Hearthstone", { { value = "bar", text = "On the active bar" }, { value = "title", text = "Small, in the title bar" }, { value = "foot", text = "Button at the bottom" },
      { value = "tile", text = "Big tile above your items" }, { value = "off", text = "A normal slot" } }, HS.mode, bar("hearth"))
    head(p, "On the screen")
    tick(p, "Show it on the screen too", val("barFloat"), bar("barFloat"), "It stays there with your bags closed, and works in a fight. Move it by the grip at its left end or in EllesmereUI's Unlock Mode, and drag its corner to resize it.")
    tick(p, "Lock it in place", val("barFloatLock"), bar("barFloatLock"), "Hides the grips you move and resize it by.", shown)
    slide(p, "Size", 0.6, 2, 0.05, function() return tonumber(cfg().barFloatSize) or 1 end, bar("barFloatSize"), pct, shown)
    slide(p, "Rows", 1, HS.MAX + 1, 1, function() local n = tonumber(cfg().barFloatRows) or 0; if n > 0 then return n end local _, rows = HS.grid(); return rows end, bar("barFloatRows"), nil, shown)
    buttons(p, { { "Back to the middle of the screen", 220, function() cfg().barAt = nil; HS.floatDraw(true) end } }, shown)
    head(p, "Look")
    select(p, "Timers", { { value = "strip", text = "Buff time under the icon" }, { value = "one", text = "One number at a time" }, { value = "wide", text = "Both beside the icon" } }, HS.timers, bar("barTimers"))
    slide(p, "Corners", 0, 5, 1, function() return tonumber(cfg().barRound) or 0 end, bar("barRound"), function(v) return ROUND[math.floor(v + 0.5)] or "" end)
    slide(p, "Space between", 0, 20, 1, HS.gap, bar("barGap"), px)
    slide(p, "Border", 0, 6, 1, HS.px, bar("barBorder"), function(v) v = math.floor(v + 0.5); return v == 0 and "none" or v .. " px" end)
    tick(p, "Border shows the buff and cooldown", val("barBorderBuff"), bar("barBorderBuff"), "The border takes the colour of the buff (running, running out, missing) or the cooldown. Off: always its own colour.")
    head(p, "Colour and strength")
    for _, x in ipairs({ { "up", "Buff running" }, { "low", "Running out" }, { "off", "Buff missing" }, { "cd", "Cooldown" }, { "border", "Border" }, { "alert", "Alert glow", true } }) do colour(p, x[1], x[2], x[3]) end
    buttons(p, { { "Usual colours", 120, usual({ "up", "low", "off", "cd", "border", "alert" }) } })
    head(p, "Buff alerts")
    local on = val("barAlert")
    tick(p, "Buff alerts", on, bar("barAlert"), "Points out buffs that are missing. Which items: the Buff alert ticks next to them, above. In a fight the game hides your buffs, so the bar goes by the time it last saw.")
    select(p, "Where", L.when, val("barAlertWhen", "always"), bar("barAlertWhen"), on)
    select(p, "Glow", L.glows, val("barAlertGlow", "low"), bar("barAlertGlow"), on)
    select(p, "Glow style", L.styles, val("barGlowStyle", "outer"), bar("barGlowStyle"), on)
    slide(p, "Glow width", 2, 14, 1, function() return tonumber(cfg().barGlowWidth) or 6 end, bar("barGlowWidth"), px, on)
    select(p, "Sound when it ends", L.sounds, val("barAlertSound", "none"), function(v) bar("barAlertSound")(v); HS.sound(v) end, on)
    slide(p, "Running out at", 0, 30, 1, function() return tonumber(cfg().barAlertLow) or 5 end, bar("barAlertLow"), function(v) v = math.floor(v + 0.5); return v == 0 and "never" or v .. " min" end)
    select(p, "Text on the icon", L.texts, val("barAlertText", "all"), bar("barAlertText"))
  end

  -- the bank you're looking at; with the bank window closed, this character's
  local function view() return (S.BiBBankView()) end
  local function guild() return S.BiBBankIsGuildView() end
  local function how(k) return function() return S.BiBBankHow(view())[k] end end
  local function mine(k) return function(v)
    local b = view()
    if k == "group" and v == S.BiBBankHow(b).group then bank() return end
    S.BiBBankOwn(b, k)
    if k == "group" and v == "sections" then b.noSort = false end      -- (they need sorting)
    b[k] = v; bank()
  end end
  function make.Bank(p)
    tick(p, "Layout and sorting like my bags", function() return view().like end, function(v)
      local b = view()
      if v then b.like = true else S.BiBBankOwn(b) end
      bank()
    end, "Your bank follows what you pick for your bags. Turning sorting off stays its own switch.", function() return not guild() end)
    local function its() return not view().like end
    select(p, "Layout", { { value = "sections", text = "Sections" }, { value = "bag", text = "One box per bank bag" }, { value = "none", text = "One grid" } }, how("group"), mine("group"), its)
    tick(p, "Reverse the order", how("desc"), mine("desc"), nil, its)
    select(p, "Free slots", D.FREE, function() return view().noSort and "all" or view().free or "one" end, function(v) view().free = v; bank() end, nil, function() return view().noSort end)
    tick(p, "Bank bags along the top", function() return cfg().bankBagRow ~= false end, put("bankBagRow", bank), "The bags in your bank, at a banker: add, swap or take them out, and buy the next slot.", function() return not guild() end)
    buttons(p, { { "Boxes...", 90, function(self) S.BiBBoxesMenu(self) end, "Your own boxes for sets, mats, collectables..." },
      { "Open my bank", 120, function() S:ShowBiBBank() end, "See your bank here, as it was at your last visit, while you change it." } })
    head(p, "At the banker")
    tick(p, "B.O.A.B.'s window at the banker", val("bankWindow"), put("bankWindow", function() if S.BiBApplyBankTakeover then S.BiBApplyBankTakeover() end end), "The banker opens B.O.A.B.'s bank window instead of the game's. Its \"Game's bank\" button brings the game's back for one visit.")
    tick(p, "See my bank from anywhere", val("bankMemory"), put("bankMemory"), "Each time you open the bank B.O.A.B. keeps a copy, so the bank button shows it wherever you are - your other characters' banks too.")
  end

  -- looting (rev 54): its own files, new ones the game only finds after a full restart
  function make.Looting(p)
    if not (own.Loot and own.Loot.page) then
      note(p, "This part is new: close the game completely and start it again, a /reload isn't enough.", 32)
      return
    end
    own.Loot.page(p, { D = D, IW = IW, add = add, tick = tick, select = select, slide = slide, head = head, note = note, buttons = buttons, choice = choice })
  end

  function make.General(p)
    tick(p, "Use B.O.A.B. for my bags", val("on"), function(v)
      S:SetBiBOn(v)
      if not v then S:ShowBiBOptions("General") end          -- (its bag window just closed: it stays, by itself)
    end, "B.O.A.B. opens instead of the game's bags - B, Shift-B, the bag buttons, vendors, mail, the bank.")
    tick(p, "Sell junk by itself at vendors", val("autoJunk"), put("autoJunk"))
    tick(p, "Same set-up on all my characters", val("shareAll"), function(v)
      if v then
        UI:Confirm("Use this character's set-up on all your characters?\n\nEvery setting becomes the same everywhere, and so do your sections, active bar, bank boxes, tracked items and currencies. What your other characters have now stays saved and comes back when you turn this off.",
          function() S.BiBSetShare(true); D.refresh() end, "Share it")
        return
      end
      local c, P = cfg(), own.Sets
      if c.shareFrom and c.shareFrom ~= P.me() and type(P.all()[P.me() or ""]) == "table" then
        UI:Confirm("Give every character its own set-up again?\n\n" .. S.Short(P.me()) .. " gets back what it had before. The interface reloads for that.", function() if S.BiBSetShare(false) then P.reload() else D.refresh() end end, "Yes, reload")
      else S.BiBSetShare(false); D.refresh() end
    end, "Off: each character has its own settings, sections, active bar, bank boxes, tracked items and currencies. On: they are the same on every character. (Guild banks are always shared.)")
    buttons(p, { { "Copy settings from...", 160, function(self) own.Sets.menu(self)
    end, "Look, sorting, looting and everything else in these settings, as that character has them. You choose whether its sections, active bar, bank boxes and tracked items come along." } }, function() return not cfg().shareAll end)
    buttons(p, { { "Setup guide...", 160, function() S:ShowBiBSetup() end, "The walk through everything B.O.A.B. does that new characters start with. It begins with what you have now." } })
    head(p, "Opens by itself at")
    for _, x in ipairs({ { "openVendor", "Vendors" }, { "openMail", "The mailbox" }, { "openBank", "The bank" }, { "openAH", "The auction house" }, { "openTrade", "Trading with a player" } }) do tick(p, x[2], val(x[1]), put(x[1])) end
    buttons(p, { { "Reset look and sorting...", 180, function()
      UI:Confirm(cfg().shareAll and "Put every B.O.A.B. look and sorting option back to how it started, on all your characters?" or "Put this character's B.O.A.B. look and sorting options back to how they started?", function()
        local c = cfg()
        for k, v in pairs(DEF) do if k ~= "on" and k ~= "bankMemory" and k ~= "bankWindow" and k ~= "overfill" and not k:find("^open") then c[k] = copy(v) end end
        c.ownSet = nil
        for _, k in ipairs({ "place", "gridAt" }) do if c.shareAll then c[k] = nil elseif type(c[k]) == "table" then c[k][S.BiBCharKey() or ""] = nil end end
        rebuildTypeRank(); S.BiBRestyle(); HS.floatDraw(); D.refresh()
      end, "Reset")
    end } })
  end

  -- on every page: the sorting. On the Bank page it's the bank's own
  local function pins(p)
    local function atBank() return D.at == "Bank" end
    local function atBags() return D.at ~= "Bank" end
    tick(p, "Sorting", function() return not cfg().noSort end, function(v) cfg().noSort = not v; S.BiBOrderChanged() end, D.SORT_TIP, atBags)
    select(p, "Sort by", SORTS, val("sort"), function(v) cfg().sort = v; S.BiBOrderChanged() end, atBags)
    tick(p, function() return guild() and "Sorting in the guild bank" or "Sorting in the bank" end, function() return not view().noSort end, function(v) view().noSort = not v; bank() end, D.SORT_TIP, atBank)
    select(p, function() return view().like and "Sort by (like my bags)" or "Sort by" end, SORTS, how("sort"), mine("sort"), atBank)
    tick(p, "Sort button by the search box", val("sortButton"), put("sortButton", S.BiBOrderChanged), "A button in your bags and your bank that sorts what you see. It never moves your items.")
    buttons(p, { { "Never move...", 110, function() CS.keepWindow() end, "The items the Sort button leaves where they are (with Sorting off)." },
      { "Order of item types...", 160, function() S:ShowBiBTypeOrder() end, "Drag the kinds of items into your own order (when sorting by Type), pick kinds to keep at the bottom, and make types of your own." } })
  end

  -- the drawer itself --------------------------------------------------------------------------------
  local function newPage(parent)
    local f = CreateFrame("Frame", nil, parent); f:SetPoint("TOPLEFT", 0, 0); f:SetSize(IW, 10)
    return { frame = f, rows = {}, marks = {}, height = 0 }
  end
  -- the search in the title bar: every setting of every page by its name, its heading, its tab and its explanation.
  -- With nothing typed it suggests a few. A click (or Enter) goes there and lights it up.
  D.TRY = { "Layout", "Sort by", "Sort button by the search box", "Own box for a bag", "Overfill Protection", "Items on the active bar", "See my bank from anywhere" }
  function D.page(at)
    local p = D.pages[at]
    if not p then
      p = newPage(D.child); D.pages[at] = p
      p.frame:SetShown(at == D.at)
      make[at](p)
    end
    return p
  end
  function D.index()
    if D.idx then return D.idx end
    local out = {}
    local function put(p, tab, r, i)
      local function one(name, tip) out[#out + 1] = { name = name, tab = tab, r = r, p = p, i = i, tip = tip, words = r.words } end
      if r.names then for _, x in ipairs(r.names) do one(x[1], x[4]) end
      elseif r.what or r.name then one(r.what or r.name, r.tip) end
    end
    local at = D.at
    for i, r in ipairs(D.pin.rows) do                          -- (over every page; the Bank page has its own)
      D.at = "Bank"; local bankOnly = r.when and r.when()
      D.at = "Layout"; if not r.when or r.when() then bankOnly = false end
      D.at = at
      put(D.pin, bankOnly and "Bank" or false, r, i)
    end
    for _, x in ipairs(TABS) do for i, r in ipairs(D.page(x[1]).rows) do put(D.pages[x[1]], x[1], r, i) end end
    D.idx = out
    return out
  end
  local function plain(t) return (tostring(t or ""):gsub("|T.-|t%s*", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
  -- the best first: the name starts with it, a word of the name does, it's in the name, in the heading or tab, in the explanation
  function D.find(q)
    local words, out = {}, {}
    for w in plain(q):lower():gsub("color", "colour"):gmatch("%S+") do words[#words + 1] = w end
    if #words == 0 then
      for _, n in ipairs(D.TRY) do for _, e in ipairs(D.index()) do if textOf(e.name) == n then out[#out + 1] = e break end end end
      return out
    end
    for n, e in ipairs(D.index()) do
      local name = plain(textOf(e.name)):lower()
      local sec, tab = (e.r.sec or ""):lower(), (e.tab or ""):lower()
      local far = ((type(e.tip) == "string" and e.tip or "") .. " " .. (e.words or "")):lower()
      local score = 0
      for i, w in ipairs(words) do
        local at = name:find(w, 1, true)
        local s = at == 1 and i == 1 and 0 or at and (" " .. name):find("[%s%(%-'\"]" .. w:gsub("%p", "%%%0")) and 1 or at and 2 or sec:find(w, 1, true) and 3 or tab:find(w, 1, true) and 4 or far:find(w, 1, true) and 7
        if not s then score = nil break end
        score = score + s
      end
      if score then e.score, e.n = score, n; out[#out + 1] = e end
    end
    table.sort(out, function(a, b) if a.score ~= b.score then return a.score < b.score end return a.n < b.n end)
    return out
  end
  function D.shownRow(r) return not r.when or r.when() and true or false end
  function D.goTo(e)
    D.findHide(true)
    if e.tab == "Looting" then D.lootPart = e.r.part end
    D.select(e.tab or (e.p == D.pin and D.at == "Bank" and e.r.when and not e.r.when() and "Layout") or D.at)
    -- (not there with the settings as they are: the nearest one above it, which is mostly the switch it needs)
    local i = e.i
    if e.r.need and not D.shownRow(e.r) then for k, o in ipairs(e.p.rows) do if o.what == e.r.need then i = k end end end
    while i > 1 and not (D.shownRow(e.p.rows[i]) and (i == e.i or e.p.rows[i].what or e.p.rows[i].name or e.p.rows[i].head)) do i = i - 1 end
    local r = e.p.rows[i]
    if not (r and D.shownRow(r)) then return end
    if e.p ~= D.pin and r.y then
      local function there() D.scroll:SetVerticalScroll(math.max(0, math.min(r.y - 40, e.p.height - (D.scroll:GetHeight() or 0)))) end
      there()
      C_Timer.After(0, function() if D.open and D.lit == r and D.pages[D.at] == e.p then there() end end)      -- (the page may only now have its height)
    end
    local g = D.glow
    if not g then
      g = CreateFrame("Frame", nil, D.panel); D.glow = g
      g.t = g:CreateTexture(nil, "OVERLAY"); g.t:SetAllPoints()
      g:SetScript("OnUpdate", function(self, el)
        self.left = self.left - el
        if self.left <= 0 then self:Hide() return end
        self:SetAlpha(math.min(1, self.left))
      end)
    end
    local c = TH().gold
    g.t:SetColorTexture(c[1], c[2], c[3], 0.28)
    g:SetParent(r.f); g:ClearAllPoints(); g:SetPoint("TOPLEFT", -4, 0); g:SetPoint("BOTTOMRIGHT", 4, 0)
    g:SetFrameLevel((r.f:GetFrameLevel() or 1) + 8)
    g.left, D.lit = 2.5, r; g:SetAlpha(1); g:Show()
  end
  function D.findHide(clear)
    local s = D.search
    if not s then return end
    if s.list then s.list:Hide() end
    if clear then s:SetText(""); s:ClearFocus(); if s.list then s.list:Hide() end end
  end
  function D.findDraw()
    local s, SHOW, ROW = D.search, 8, 24
    local l = s.list
    if not l then
      l = CreateFrame("Frame", nil, D.panel, BackdropTemplateMixin and "BackdropTemplate" or nil)
      s.list, l.rows = l, {}
      l:SetFrameStrata("DIALOG"); l:EnableMouse(true); l:Hide()
      l:SetPoint("TOPRIGHT", s, "BOTTOMRIGHT", 0, -3); l:SetWidth(IW)
      UI:Skin(l, function(self, th) UI.Flat(self, th.bg, 1, th.edge, 1) end)
      l.head = UI:Text(l, "", "small"); l.head:SetPoint("TOPLEFT", 10, -7); l.head:SetTextColor(0.55, 0.55, 0.55)
      for i = 1, SHOW do
        local b = CreateFrame("Button", nil, l)
        b:SetSize(IW - 8, ROW); b:SetPoint("TOPLEFT", 4, -22 - (i - 1) * ROW)
        b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
        b.at = UI:Text(b, "", "small", "RIGHT"); b.at:SetPoint("RIGHT", -6, 0); b.at:SetTextColor(0.55, 0.55, 0.55)
        b.name = UI:Text(b, ""); b.name:SetPoint("LEFT", 6, 0); b.name:SetPoint("RIGHT", b.at, "LEFT", -8, 0); b.name:SetWordWrap(false)
        b:SetScript("OnEnter", function(self) s.sel = i; D.findPaint() end)
        b:SetScript("OnClick", function(self) if self.e then D.goTo(self.e) end end)
        l.rows[i] = b
      end
      -- a click anywhere else puts it away; what you typed stays
      pcall(l.RegisterEvent, l, "GLOBAL_MOUSE_DOWN")
      l:SetScript("OnEvent", function(self) if self:IsShown() and not self:IsMouseOver() and not s:IsMouseOver() then self:Hide(); s:ClearFocus() end end)
    end
    local q = s:GetText() or ""
    s.found, s.sel = D.find(q), 1
    local n = math.min(SHOW, #s.found)
    l.head:SetText(not q:find("%S") and "Suggestions" or n == 0 and "No setting with that name. Try another word." or #s.found > n and ("The first " .. n .. " of " .. #s.found .. ": type more to narrow it down") or "Click one to go there")
    for i, b in ipairs(l.rows) do
      local e = i <= n and s.found[i] or nil
      b.e = e; b:SetShown(e ~= nil)
      if e then
        b.name:SetText(plain(textOf(e.name))); b.name:SetAlpha((e.p == D.pin or D.shownRow(e.r)) and 1 or 0.5)
        b.at:SetText(e.tab and (e.tab .. (e.r.sec and ", " .. e.r.sec or "")) or "At the top")
      end
    end
    l:SetHeight(26 + n * ROW)
    l:Show(); D.findPaint()
  end
  function D.findPaint()
    local g = TH().gold
    for i, b in ipairs(D.search.list.rows) do b.bg:SetColorTexture(g[1], g[2], g[3], i == D.search.sel and 0.16 or 0) end
  end
  function D.addSearch(f)
    local s = UI:Edit(f, 210, 20, "Search settings...", function() end)
    D.search = s
    s:SetPoint("TOPRIGHT", -36, -5)
    s:HookScript("OnEditFocusGained", function() D.findDraw() end)
    s:HookScript("OnTextChanged", function(self) if self:HasFocus() then D.findDraw() end end)
    s:HookScript("OnMouseDown", function(self) if self:HasFocus() then D.findDraw() end end)
    s:HookScript("OnEscapePressed", function() D.findHide(true) end)
    s:HookScript("OnEnterPressed", function()
      if not (s.list and s.list:IsShown()) then return end
      local e = s.found[s.sel]
      if e then D.goTo(e) else D.findHide() end
    end)
    s:HookScript("OnArrowPressed", function(_, k)
      if not (s.list and s.list:IsShown()) or #s.found == 0 or k ~= "UP" and k ~= "DOWN" then return end
      s.sel = math.max(1, math.min(math.min(8, #s.found), s.sel + (k == "UP" and -1 or 1)))
      D.findPaint()
    end)
    if s.SetAltArrowKeyMode then s:SetAltArrowKeyMode(false) end
    f:HookScript("OnHide", function() D.findHide(true) end)
  end

  function D.build()
    -- the clip is as wide as what's out; the drawer hangs on its outer edge, so it comes from behind the bag
    local clip = CreateFrame("Frame", "CC_BiBDrawer", UIParent)
    clip:SetFrameStrata("HIGH"); clip:SetSize(W, 400); clip:SetMovable(true); clip:Hide()
    if clip.SetDontSavePosition then clip:SetDontSavePosition(true) end
    if clip.SetClipsChildren then clip:SetClipsChildren(true) end
    local f = UI:Window("CC_BiBOptions", "Settings", W, 400, { header = HEAD })
    opts, D.clip, D.panel = f, clip, f
    f:SetParent(clip); f:SetFrameStrata("HIGH"); f:SetToplevel(false); f:SetClampedToScreen(false)
    if f.shadow then f.shadow:Hide() end
    f:SetScript("OnShow", function() if own.SyncTheme then own.SyncTheme() end end)
    f:SetScript("OnDragStart", function() if not D.host then clip:StartMoving() end end)
    f:SetScript("OnDragStop", function() clip:StopMovingOrSizing() end)
    f.close:SetScript("OnClick", function() D.close() end)
    D.addSearch(f)
    -- Escape hides it by name
    f:HookScript("OnHide", function(self) if not self:IsShown() then D.gone() end end)
    f:SetScript("OnReceiveDrag", function() if D.at == "Active bar" then HS.drop() end end)
    f:HookScript("OnMouseUp", function() if D.at == "Active bar" then HS.drop() end end)
    -- the toolbar
    local bar = CreateFrame("Frame", nil, f); bar:SetPoint("TOPLEFT", 2, -(HEAD + 3)); bar:SetSize(W - 4, TOOLS_H)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND"); bar.bg:SetAllPoints()
    bar.line = bar:CreateTexture(nil, "ARTWORK"); bar.line:SetPoint("BOTTOMLEFT"); bar.line:SetPoint("BOTTOMRIGHT"); bar.line:SetHeight(1)
    for i, x in ipairs(TABS) do
      local b = CreateFrame("Button", nil, bar)
      b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 1); b.bg:SetAllPoints()
      b.icon = UI:Icon(b, "set_" .. x[2], 20); b.icon:SetPoint("TOP", 0, -7)
      b.label = UI:Text(b, x[1], "small", "CENTER"); b.label:SetPoint("BOTTOM", 0, 7); b.label:SetWordWrap(false)
      b:SetSize((W - 4) / #TABS, TOOLS_H)
      b.mark = b:CreateTexture(nil, "ARTWORK", nil, 1); b.mark:SetPoint("BOTTOMLEFT"); b.mark:SetPoint("BOTTOMRIGHT"); b.mark:SetHeight(2)
      b:SetScript("OnEnter", function(self) self.hot = true; D.paintTabs() end)
      b:SetScript("OnLeave", function(self) self.hot = false; D.paintTabs() end)
      b:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        D.lootPart = nil                                       -- (the Looting tab starts with its tiles)
        D.select(x[1])
      end)
      b.name = x[1]; D.tabs[i] = b
    end
    D.toolbar = bar
    -- (as wide as their names need, with the same room around each)
    local wide, left = 0, 0
    for _, b in ipairs(D.tabs) do b.w = b.label:GetStringWidth() or 0; wide = wide + b.w end
    for _, b in ipairs(D.tabs) do
      local w = wide < W - 4 and b.w + (W - 4 - wide) / #D.tabs or (W - 4) / #D.tabs
      b:ClearAllPoints(); b:SetPoint("LEFT", left, 0); b:SetSize(w, TOOLS_H); b.label:SetWidth(w)
      left = left + w
    end
    UI:Skin(bar, function() D.paintTabs() end)
    local pf = CreateFrame("Frame", nil, f); pf:SetPoint("TOPLEFT", PADX, -(HEAD + TOOLS_H + 9)); pf:SetSize(IW + 14, 90)
    D.pin = newPage(pf)
    pins(D.pin)
    D.rule = UI:Line(f, W - 4)
    D.title = UI:Text(f, "", "large")
    D.scroll, D.child = UI:Scroll(f, IW + 24, 200)
    D.scroll.scrollBarHideable = true
    clip:SetScript("OnUpdate", function(_, el) D.tick(el) end)
  end
  function D.paintTabs()
    local th = TH()
    local g, m, h, l = th.gold, th.muted, th.head2, th.line
    D.toolbar.bg:SetColorTexture(h[1], h[2], h[3], 1); D.toolbar.line:SetColorTexture(l[1], l[2], l[3], 1)
    for _, b in ipairs(D.tabs) do
      local on = b.name == D.at
      local c = on and g or b.hot and th.text or m
      b.icon:SetVertexColor(c[1], c[2], c[3], 1); b.label:SetTextColor(c[1], c[2], c[3])
      b.bg:SetColorTexture(g[1], g[2], g[3], on and 0.12 or 0); b.mark:SetColorTexture(g[1], g[2], g[3], 1); b.mark:SetShown(on)
    end
  end
  -- the bag's gear is lit while its drawer is out
  local function lit()
    for _, h in ipairs(D.hosts or {}) do
      local b = h.setBtn
      if b then local c = (b.__hot or (D.open and D.host == h)) and TH().gold or TH().muted; b.icon:SetVertexColor(c[1], c[2], c[3], 1) end
    end
  end

  -- the first-time setup (Intro.lua) is made of the same rows
  D.kit = { themes = function(p) local was = D.themeTiles; themes(p); D.themeTiles = was end, ownRows = ownRows, IW = IW, W = W, add = add, tick = tick, select = select, slide = slide, colour = colour, swatch = swatch, head = head, note = note, buttons = buttons, choice = choice, flow = flow,
    page = newPage, val = val, put = put, px = px, pct = pct, both = both, round = ROUND,
    -- (these keep their lines in D for the settings page: as they were, afterwards)
    bagRows = function(p) local was = D.bagRows; bagRows(p); D.bagRows = was end, itemList = function(p) local was = D.barRows; itemList(p); D.barRows = was end }
  function D.refresh()
    if D.guide then D.guide() end
    if not (D.open and D.clip) or D.busy then return end
    D.busy = true
    local ok, err = pcall(function()
      flow(D.pin)
      local p = D.pages[D.at]
      flow(p)
      local title
      for _, x in ipairs(TABS) do if x[1] == D.at then title = x[3] end end
      if D.at == "Bank" then title = S.BiBBankName() or title end
      if D.at == "Looting" and own.Loot and own.Loot.title then title = own.Loot.title(D) end
      D.title:SetText(title)
      -- as tall as the page needs, up to what the screen has
      local top = HEAD + TOOLS_H + 9 + D.pin.height + 6
      local chrome = top + 32 + 12
      local h = math.max(260, math.min(chrome + p.height, 700, (UIParent:GetHeight() or 768) - 16))
      D.rule:ClearAllPoints(); D.rule:SetPoint("TOPLEFT", D.panel, "TOPLEFT", 2, -top)
      D.title:ClearAllPoints(); D.title:SetPoint("TOPLEFT", D.panel, "TOPLEFT", PADX, -(top + 9))
      D.scroll:ClearAllPoints(); D.scroll:SetPoint("TOPLEFT", D.panel, "TOPLEFT", PADX, -(top + 32))
      D.scroll:SetHeight(h - chrome)
      D.child:SetHeight(math.max(1, p.height))
      if D.scroll.UpdateScrollChildRect then D.scroll:UpdateScrollChildRect() end
      local most = math.max(0, p.height - (h - chrome))
      if (D.scroll:GetVerticalScroll() or 0) > most then D.scroll:SetVerticalScroll(most) end
      D.h = h
      D.panel:SetHeight(h); D.clip:SetHeight(h)
      lit()
    end)
    D.busy = nil
    if not ok then oops(err) end
  end
  S.BiBOptionsRefresh = D.refresh

  function D.select(at, part)
    if not make[at] then at = "Layout" end
    local new = at ~= D.at or not D.pages[at]
    D.at = at
    local p = D.page(at)
    for k, o in pairs(D.pages) do o.frame:SetShown(k == at) end
    D.paintTabs()
    if new then D.scroll:SetVerticalScroll(0) end
    D.refresh()
    local m = part and p.marks[part]
    if m and m.y then D.scroll:SetVerticalScroll(math.max(0, math.min(m.y, p.height - (D.scroll:GetHeight() or 0)))) end
  end

  -- where it goes: the side with room for it (it stays on its side while that one has room), how far it has to
  -- lie over the bag when neither has, and how far up so its bottom is on the screen
  function D.where()
    local host = D.host
    local l, r, t = host:GetLeft(), host:GetRight(), host:GetTop()
    if not (l and r and t) then return end
    local k = (host:GetEffectiveScale() or 1) / (D.clip:GetEffectiveScale() or 1)
    l, r, t = l * k, r * k, t * k
    local room = { RIGHT = (UIParent:GetWidth() or 0) - r, LEFT = l }
    local side = D.side
    if side then
      local other = side == "RIGHT" and "LEFT" or "RIGHT"
      if room[side] < W and (room[other] >= W or room[other] > room[side] + 80) then side = other end
    elseif room.RIGHT >= W or room.RIGHT >= room.LEFT then side = "RIGHT"
    else side = "LEFT" end
    local top = math.min(math.max(t, (D.h or 400) + 6), UIParent:GetHeight() or 768)
    return side, math.max(0, W - room[side]), top - t
  end
  local function put1(side, over, dy)
    over, dy = math.floor(over + 0.5), math.floor(dy + 0.5)
    local key = side .. over .. "/" .. dy
    if D.key == key then return end
    D.key = key
    local clip, f = D.clip, D.panel
    clip:ClearAllPoints(); f:ClearAllPoints()
    if side == "RIGHT" then clip:SetPoint("TOPLEFT", D.host, "TOPRIGHT", -over, dy); f:SetPoint("TOPRIGHT", clip, "TOPRIGHT", 0, 0)
    else clip:SetPoint("TOPRIGHT", D.host, "TOPLEFT", over, dy); f:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, 0) end
  end
  -- hold: stay where you are on the screen; release: glide back to the bag's side
  function D.hold()
    local clip = D.clip
    if not clip then return end                              -- (a slider of the setup guide, and the settings were never open)
    local l, rr, t = clip:GetLeft(), clip:GetRight(), clip:GetTop()
    if not D.host or D.held or not D.side or D.p < 1 or not (l and rr and t) then return end
    D.held, D.key, D.glide = true, nil, nil
    clip:ClearAllPoints()
    if D.side == "RIGHT" then clip:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t) else clip:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", rr, t) end
  end
  function D.release()
    if not D.held then return end
    D.held = nil
    if not (D.host and D.open and D.side) then return end
    local side, over, dy = D.where()
    if side ~= D.side then return end                        -- (no room there any more: D.tick takes it to the other side)
    local right = side == "RIGHT"
    local was, wasT = right and D.clip:GetLeft() or D.clip:GetRight(), D.clip:GetTop()
    put1(side, over, dy)
    local now, nowT = right and D.clip:GetLeft() or D.clip:GetRight(), D.clip:GetTop()
    if was and now and wasT and nowT and UI:AnimLevel() ~= "minimal" then
      D.glide = { right and now - was or was - now, wasT - nowT, 0 }
      put1(side, over + D.glide[1], dy + D.glide[2])
    end
  end
  function D.tick(el)
    if not D.host then return end
    if D.held then
      if not IsMouseButtonDown or IsMouseButtonDown("LeftButton") then return end
      D.release()                                            -- (let go somewhere the slider didn't hear of it)
    end
    local side, over, dy = D.where()
    if not side then return end
    local still = UI:AnimLevel() == "minimal"
    -- another side: in here, then out there
    D.flip = D.side ~= nil and side ~= D.side
    if D.flip and (still or D.p <= 0) then D.side, D.flip = side, false end
    D.side = D.side or side
    local want = (D.open and not D.flip) and 1 or 0
    if D.p ~= want then
      local step = still and 1 or math.min(el or 0, 0.05) / (D.flip and 0.14 or 0.22)
      D.p = want > D.p and math.min(1, D.p + step) or math.max(0, D.p - step)
    end
    if D.p <= 0 and not D.open then D.gone() return end
    local g = D.glide
    if g and not D.flip then
      g[3] = math.min(1, g[3] + math.min(el or 0, 0.05) / 0.18)
      local x = (1 - g[3]) ^ 3
      over, dy = over + g[1] * x, dy + g[2] * x
      if g[3] >= 1 then D.glide = nil end
    end
    if not D.flip then put1(side, over, dy) end
    local x = 1 - D.p
    D.clip:SetWidth(math.max(1, W * (1 - x * x * x)))
  end
  -- away, now
  function D.gone()
    if D.leaving or not D.clip then return end
    D.leaving = true
    D.open, D.p, D.side, D.flip, D.key, D.held, D.glide = false, 0, nil, nil, nil, nil, nil
    D.panel:Hide(); D.clip:Hide()
    if D.glow then D.glow:Hide() end
    D.leaving = nil
    lit()
  end
  function D.close()
    if not D.open then return end
    D.open = false
    D.findHide(true)
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE) end
    lit()
    if not D.host then D.gone() end                          -- (hanging on a window it slides back in: D.tick)
  end
  function D.show(host, at, part)
    if not D.clip then D.build() end
    if host ~= D.host then D.gone() end
    local out = D.open
    D.host, D.open = host, true
    D.hosts = D.hosts or {}
    if host and not host.drawerOf then
      host.drawerOf = true; D.hosts[#D.hosts + 1] = host
      host:HookScript("OnHide", function(self) if D.host == self and not self:IsShown() then D.gone() end end)
      if host.setBtn then host.setBtn:HookScript("OnLeave", lit) end
    end
    local clip, f = D.clip, D.panel
    clip:Show(); f:Show()
    clip:SetClampedToScreen(not host)
    if not host then
      D.p, D.key = 1, nil
      f:ClearAllPoints(); f:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, 0); clip:SetWidth(W)
      if not out then clip:ClearAllPoints(); clip:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
    end
    if not at and host == win and D.at == "Bank" and not out then at = "Layout" end        -- (the bank's gear opened it there)
    D.select(at or D.at, part)
    D.tick(0)
    if not out and PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN) end
  end

  -- open it (on the bags, which open with it), at a page: "Layout", "Look"... or an old tab's number
  function S:ShowBiBOptions(tab, part)
    if not S.db then return end
    local host
    if D.open and (not D.host or D.host:IsShown()) then host = D.host                   -- stays where it is
    else
      if not (win and win:IsShown()) and S:BiBIsOn() then S:ShowBiB() end
      host = win and win:IsShown() and win or nil
    end
    D.show(host, OLD[tab] or tab, part)
  end
  function S:ToggleBiBOptions(host, tab)
    if D.open and D.host == host then D.close() else D.show(host, tab) end
  end
  -- names of the bar's items that weren't known yet
  S:On("GET_ITEM_INFO_RECEIVED", function()
    if D.queued or not D.open or D.at ~= "Active bar" then return end
    D.queued = true
    C_Timer.After(0.3, function() D.queued = false; D.refresh() end)
  end)
end

S:AddCommand("bib", "", "B.O.A.B. (Bag of All Bags): all your bags in one window", function() S:ToggleBiB() end)
S:AddCommand("boab", "", "B.O.A.B. (Bag of All Bags): all your bags in one window", function() S:ToggleBiB() end)

-- (the bank part is one function of its own, so its locals stay under Lua's 200-per-function limit)
local function bankSection()
---------------------------------------------------------------------------
-- Bank from anywhere: every time you're at the bank BiB remembers what's in it
-- (each character on this account, plus the warband bank if the game has one),
-- and the Bank window shows it wherever you are - read-only, it's a copy.
---------------------------------------------------------------------------
local bankWin
-- the key ring is never part of the bank (it showed every key twice: key ring + "bank")
local KEYRING_ID = KEYRING_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or -2
local bankOpen = false
local bankView                       -- which character the Bank window shows (nil = you)
local BANK_COLS_MIN = 8

local function charKey()
  local n = clean(UnitName and UnitName("player"))
  if not n then return nil end
  local r = clean(GetRealmName and GetRealmName()) or "?"
  return n .. "-" .. r
end
local function bankStore()
  local g = G()
  g.bibBank = type(g.bibBank) == "table" and g.bibBank or {}
  local st = g.bibBank
  st.chars = type(st.chars) == "table" and st.chars or {}
  st.guilds = type(st.guilds) == "table" and st.guilds or {}
  return st
end
S.BiBBankStore = bankStore
S.BiBCharKey = charKey

-- every bag the bank can have, on old and new clients alike
local function bankBags()
  local out, seen = {}, {}
  local BI = Enum and Enum.BagIndex
  local function add(b, kind, name)
    if type(b) == "number" and b ~= KEYRING_ID and not seen[b] then seen[b] = true; out[#out + 1] = { bag = b, kind = kind, name = name } end
  end
  add(BANK_CONTAINER or (BI and BI.Bank) or -1, "char", BANK or "Bank")
  local first = (tonumber(NUM_BAG_SLOTS) or 4) + 1
  if BI and type(BI.ReagentBag) == "number" and BI.ReagentBag >= first then first = BI.ReagentBag + 1 end
  local nb = tonumber(NUM_BANKBAGSLOTS) or 7
  local rb = BI and BI.ReagentBag
  for b = (tonumber(NUM_BAG_SLOTS) or 4) + 1, first + nb - 1 do if b ~= rb then add(b, "char") end end
  add(REAGENTBANK_CONTAINER or (BI and BI.Reagentbank), "char", REAGENT_BANK or "Reagent bank")
  if BI then
    for i = 1, 8 do add(BI["CharacterBankTab_" .. i], "char", "Bank tab " .. i) end
    for i = 1, 8 do add(BI["AccountBankTab_" .. i], "account", "Warband tab " .. i) end
  end
  return out
end

local function recordBank()
  if not bankOpen or not S.db or cfg().bankMemory == false then return end
  local key = charKey(); if not key then return end
  local st = bankStore()
  local mine, acct = { at = time(), bags = {} }, { at = time(), bags = {} }
  for _, e in ipairs(bankBags()) do
    local n = numSlots(e.bag)
    if n > 0 then
      local rec = { bag = e.bag, n = n, name = e.name or bagName(e.bag), items = {} }
      for slot = 1, n do
        local info = slotInfo(e.bag, slot)
        if info and (info.link or info.id or info.icon) then
          rec.items[slot] = { id = info.id, link = info.link, count = tonumber(info.count) or 1, icon = info.icon,
            q = info.quality, b = info.bound and true or nil }
        end
      end
      local into = e.kind == "account" and acct or mine
      into.bags[#into.bags + 1] = rec
    end
  end
  if #mine.bags > 0 then
    local _, cls = UnitClass("player")
    mine.class = clean(cls)
    local old = st.chars[key]
    if old then mine.inv, mine.money, mine.moneyAt, mine.rules = old.inv, old.money, old.moneyAt, old.rules end
    st.chars[key] = mine
  end
  if #acct.bags > 0 then st.account = acct end
  if CS.find then CS.find.refresh() end
  if bankWin and bankWin:IsShown() then S:RefreshBiBBank() end
end

local recPending = false
local function recordSoon(delay)
  if not bankOpen or recPending then return end
  recPending = true
  C_Timer.After(delay or 0.5, function() recPending = false; recordBank() end)
end
S:On("BANKFRAME_OPENED", function()
  bankOpen = true; recordSoon(0.4); C_Timer.After(2, recordBank)
  if S.BiBBankArrived then S.BiBBankArrived() end
end)
S:On("BANKFRAME_CLOSED", function()               -- nothing is recorded after this (the bank can't be read then)
  bankOpen = false
  if S.BiBBankLeft then S.BiBBankLeft() end
end)
S:On("PLAYERBANKSLOTS_CHANGED", function() recordSoon() end)
S:On("PLAYERREAGENTBANKSLOTS_CHANGED", function() recordSoon() end)
S:On("PLAYERBANKBAGSLOTS_CHANGED", function() recordSoon() end)
S:On("BAG_UPDATE_DELAYED", function() recordSoon() end)

-- Guild bank: remembered the same way each time you're at the guild vault (per guild).
-- Tabs load lazily, so every viewable tab is asked for when the vault opens and the
-- copy is only taken once they've had time to arrive.
local guildOpen, guildLoaded = false, false
local function guildName()
  if not (IsInGuild and IsInGuild()) then return nil end
  local n = clean(GetGuildInfo and GetGuildInfo("player"))
  return n
end
local function guildItemId(link)
  if not link then return nil end
  return tonumber(link:match("item:(%d+)"))
end
local function recordGuild()
  if not guildOpen or not guildLoaded or not S.db or cfg().bankMemory == false then return end
  local gname = guildName()
  if not gname or not GetNumGuildBankTabs then return end
  local okN, ntabs = pcall(GetNumGuildBankTabs)
  ntabs = okN and tonumber(clean(ntabs)) or 0
  local st = bankStore()
  local old = st.guilds[gname]
  local rec = { at = time(), bags = {} }
  -- no tabs (none bought / none you may see): keep what was seen before, but still take the gold
  if ntabs == 0 and old and old.bags then rec.bags = old.bags end
  local per = tonumber(MAX_GUILDBANK_SLOTS_PER_TAB) or 98
  for tab = 1, ntabs do
    local ok, name, _, viewable = pcall(GetGuildBankTabInfo, tab)
    name, viewable = ok and clean(name), ok and clean(viewable)
    local bagRec = { bag = tab, n = per, name = name or ("Tab " .. tab), items = {} }
    if viewable then
      for slot = 1, per do
        local ok2, tex, count, _, _, quality = pcall(GetGuildBankItemInfo, tab, slot)
        local okL, link = pcall(GetGuildBankItemLink, tab, slot)
        tex, link = ok2 and clean(tex), okL and clean(link)
        if tex or link then
          bagRec.items[slot] = { id = guildItemId(link), link = link, count = tonumber(ok2 and clean(count)) or 1, icon = tex, q = ok2 and clean(quality) or nil }
        end
      end
    elseif old and old.bags then
      -- a tab you can't see right now: keep what was seen before
      for _, ob in ipairs(old.bags) do if ob.bag == tab then bagRec = ob end end
    end
    rec.bags[#rec.bags + 1] = bagRec
  end
  if GetGuildBankMoney then local okm, m = pcall(GetGuildBankMoney); rec.money = okm and tonumber(clean(m)) or nil end
  if rec.money == nil and old then rec.money = old.money end
  rec.log = old and old.log
  st.guilds[gname] = rec
  if bankWin and bankWin:IsShown() then S:RefreshBiBBank() end
end
-- the guild bank log (item moves per tab + the gold log), when the game gives it
local MONEY_TAB = (tonumber(MAX_GUILDBANK_TABS) or 8) + 1
local function recordGuildLog()
  if not guildOpen or not S.db or cfg().bankMemory == false then return end
  local gname = guildName()
  if not gname then return end
  local st = bankStore()
  local g = st.guilds[gname]
  if not g then g = { at = time(), bags = {} }; st.guilds[gname] = g end
  if GetGuildBankMoney then local okm, m = pcall(GetGuildBankMoney); m = okm and tonumber(clean(m)); if m then g.money = m end end
  local now = time()
  local function when(y, mo, d, h)
    return now - ((((tonumber(y) or 0) * 12 + (tonumber(mo) or 0)) * 30 + (tonumber(d) or 0)) * 24 + (tonumber(h) or 0)) * 3600
  end
  local oldLog = g.log or {}
  local log = { at = now, tabs = {}, money = oldLog.money or {} }
  local okN, ntabs = pcall(GetNumGuildBankTabs)
  ntabs = okN and tonumber(clean(ntabs)) or 0
  for tab = 1, ntabs do
    local list = {}
    local okc, n = pcall(GetNumGuildBankTransactions, tab)
    n = okc and tonumber(clean(n)) or 0
    for i = 1, n do
      local ok, typ, who, link, count, t1, t2, y, mo, d, h = pcall(GetGuildBankTransaction, tab, i)
      if ok and typ then list[#list + 1] = { t = clean(typ), who = clean(who), link = clean(link), n = tonumber(clean(count)) or 1, from = clean(t1), to = clean(t2), at = when(y, mo, d, h), i = i } end
    end
    log.tabs[tab] = (#list > 0 or not (oldLog.tabs and oldLog.tabs[tab])) and list or oldLog.tabs[tab]
  end
  if GetNumGuildBankMoneyTransactions then
    local okc, n = pcall(GetNumGuildBankMoneyTransactions)
    n = okc and tonumber(clean(n)) or 0
    if n > 0 then
      local list = {}
      for i = 1, n do
        local ok, typ, who, amount, y, mo, d, h = pcall(GetGuildBankMoneyTransaction, i)
        if ok and typ then list[#list + 1] = { t = clean(typ), who = clean(who), money = tonumber(clean(amount)) or 0, at = when(y, mo, d, h), i = i } end
      end
      log.money = list
    end
  end
  g.log = log
  if S.BiBRefreshGuildLog then S.BiBRefreshGuildLog() end
end
local logPending = false
S:On("GUILDBANKLOG_UPDATE", function()
  if not guildOpen or logPending then return end
  logPending = true
  C_Timer.After(0.5, function() logPending = false; pcall(recordGuildLog) end)
end)

local guildPending = false
local function guildSoon()
  if not guildOpen or guildPending then return end
  guildPending = true
  C_Timer.After(0.6, function() guildPending = false; recordGuild() end)
end
local function guildOpened()
  guildOpen, guildLoaded = true, false
  pcall(function()
    local n = GetNumGuildBankTabs and GetNumGuildBankTabs() or 0
    for tab = 1, n do if QueryGuildBankTab then QueryGuildBankTab(tab) end end
  end)
  pcall(function()
    local n = GetNumGuildBankTabs and GetNumGuildBankTabs() or 0
    if QueryGuildBankLog then
      for tab = 1, n do QueryGuildBankLog(tab) end
      QueryGuildBankLog(MONEY_TAB)
    end
  end)
  C_Timer.After(1.5, function() if guildOpen then guildLoaded = true; recordGuild(); pcall(recordGuildLog) end end)
end
S:On("GUILDBANKFRAME_OPENED", guildOpened)
S:On("GUILDBANKFRAME_CLOSED", function() guildOpen = false end)
S:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, kind)   -- (handlers get the event name first)
  local gb = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker
  if gb and kind == gb then guildOpened() end
end)
S:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
  local gb = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker
  if gb and kind == gb then guildOpen = false end
end)
S:On("GUILDBANKBAGSLOTS_CHANGED", guildSoon)
S:On("GUILDBANK_UPDATE_MONEY", guildSoon)

-- the records the Bank window shows for one character (or "account")
local function bankRecords(who)
  local st = bankStore()
  local src
  if who == "account" then src = st.account
  elseif type(who) == "string" and who:find("^guild:") then src = st.guilds[who:sub(7)]
  elseif type(who) == "string" and who:find("^bags:") then src = st.chars[who:sub(6)]; src = src and src.inv
  else src = st.chars[who or charKey() or ""]; if src and not src.bags then src = nil end end
  local list, total, used, empties = {}, 0, 0, {}
  if not src then return list, 0, 0, nil, empties end
  for bi, bag in ipairs(src.bags or {}) do
   if bag.bag ~= KEYRING_ID or type(who) == "string" and who:find("^guild:") then
    total = total + (bag.n or 0)
    for slot = 1, bag.n or 0 do
      local it = bag.items and bag.items[slot]
      if not it then
        empties[#empties + 1] = { bag = bi, rb = bag.bag, slot = slot, bagName = bag.name, empty = true, family = 0, kind = "saved" }
      else
        used = used + 1
        local r = { bag = bi, rb = bag.bag, slot = slot, bagName = bag.name, id = it.id, link = it.link, count = it.count or 1, icon = it.icon,
          quality = it.q, bound = it.b }
        itemData(r)
        if not r.icon and r.id and GetItemIcon then local ok, t = pcall(GetItemIcon, r.id); if ok then r.icon = t end end
        r.quality = r.quality or 1
        r.quest = r.classID == 12
        r.cat = category(r, cfg(), true)
        list[#list + 1] = r
      end
    end
   end
  end
  return list, total, used, src, empties
end
S.BiBBankRecords = bankRecords

local function ago(t)
  if not t then return "never" end
  local d = time() - t
  if d < 90 then return "just now" end
  if d < 3600 then return math.floor(d / 60) .. " min ago" end
  if d < 86400 * 2 then return math.floor(d / 3600) .. " h ago" end
  return math.floor(d / 86400) .. " days ago"
end
S.BiBAgo = ago

local function whoLabel(who)
  if who == "account" then return "Warband bank" end
  if type(who) == "string" and who:find("^guild:") then return "|cff40ff40" .. who:sub(7) .. "|r guild bank" end
  if type(who) == "string" and who:find("^bags:") then who = who:sub(6) end
  local r = bankStore().chars[who]
  local hex = S.ClassHex and S.ClassHex(r and r.class) or "ffffff"
  return "|cff" .. hex .. (S.Short and S.Short(who) or who) .. "|r"
end

---------------------------------------------------------------------------
-- Bank view settings (its own sorting, separate from the bags) and boxes:
-- your own groups (sets, mats, collectables...) shown as a bordered box in the
-- bank or on a tab of their own, so they don't mingle with the rest.
---------------------------------------------------------------------------
local TAB_H = 24
local unpack = unpack or table.unpack
local BANK_DEF = { noSort = false, sort = "type", desc = false, group = "sections", tab = "main", free = "one" }
own.BiBBankDEF = BANK_DEF
-- guild banks have their own sorting, boxes, tabs and tracked items (separate from yours)
local function isGuildView() return type(bankView) == "string" and bankView:find("^guild:") ~= nil end
S.BiBBankIsGuildView = isGuildView
-- Each character (and the warband bank) has its own boxes, tracked items and bank
-- sorting: cfg().charBank[key] = { view, boxes, track }. The boxes / tracked items made
-- before rev 20 (one set for everyone) went to the character you were playing then.
local function ownerKey()
  local who = bankView
  if who == nil then return charKey() or "?" end
  if who:find("^bags:") then return who:sub(6) end
  return who                                   -- another character's key, or "account"
end
S.BiBBankOwner = ownerKey
function S.BiBBankShown() return bankWin ~= nil and bankWin:IsShown() end
local function perChar(key)
  local c = cfg()
  c.charBank = type(c.charBank) == "table" and c.charBank or {}
  local me = charKey()
  if me and not c.charBankMoved then
    c.charBankMoved = true
    if not c.charBank[me] then c.charBank[me] = { view = c.bankView, boxes = c.bankBoxes, track = c.bankTrack } end
  end
  key = S.BiBShareKey(key)
  local r = c.charBank[key]
  if type(r) ~= "table" then r = {}; c.charBank[key] = r end
  if type(r.view) ~= "table" then
    -- a character seen for the first time starts with your sorting (not your boxes)
    r.view = {}
    local base = me and c.charBank[me] and c.charBank[me].view
    if type(base) ~= "table" or base == r.view then r.view.like = true        -- a new character's bank follows the bags (rev 44)
    else for k, v in pairs(base) do if k ~= "tabOrder" and k ~= "tab" then r.view[k] = v end end end
  end
  r.boxes = type(r.boxes) == "table" and r.boxes or {}
  r.track = type(r.track) == "table" and r.track or {}
  return r
end
S.BiBPerChar = perChar
local function bcfg()
  local c = cfg()
  local vk, bk = "view", "boxes"
  if isGuildView() then vk, bk = "gbankView", "gbankBoxes" else c = perChar(ownerKey()) end
  c[vk] = type(c[vk]) == "table" and c[vk] or {}
  for k, v in pairs(BANK_DEF) do if c[vk][k] == nil then c[vk][k] = v end end
  local v = c[vk]
  if not v.r44 then v.r44 = true; if v.noSort and v.group == "sections" then v.group, v.groupWas = "none", true end end      -- (rev 44: like the bags')
  if v.groupWas and not v.noSort then v.groupWas = nil; if not v.like then v.group = "sections" end end
  if v.sort == "bag" then v.sort, v.noSort = "type", true end
  c[bk] = type(c[bk]) == "table" and c[bk] or {}
  for _, bx in ipairs(c[bk]) do
    bx.items = type(bx.items) == "table" and bx.items or {}
    bx.out = type(bx.out) == "table" and bx.out or {}
    bx.color = type(bx.color) == "table" and bx.color or { 0.9, 0.75, 0.3 }
    bx.mode = bx.mode == "tab" and "tab" or "box"
  end
  return c[vk], c[bk]
end
S.BiBBankView = bcfg
-- "like my bags" (rev 44): the layout, the order and its direction are the bags'. Sorting on or off is always the bank's own
function S.BiBBankHow(v, saved)
  if v.noSort and not saved then             -- sorting off: no sections, as in the bags (saved: what comes back when it's on)
    local h = S.BiBBankHow(v, true)
    return h.group == "sections" and setmetatable({ group = "none", sort = h.sort, desc = h.desc }, { __index = v }) or h
  end
  if not v.like then return v end
  local c = cfg()
  return setmetatable({ sort = c.sort, desc = c.desc, group = (c.split and "bag") or (c.group and "sections") or "none" }, { __index = v })
end
function S.BiBBankOwn(v, k)                 -- its own from here on, starting with what it shows now (k: what's being picked)
  if k == "group" then v.groupWas = nil end
  if not v.like then return end
  local h = S.BiBBankHow(v, true)
  v.sort, v.desc, v.group, v.like, v.groupWas = h.sort, h.desc, h.group, nil, nil
end
function S.BiBBankName()                    -- nil: your own
  if bankView and bankView ~= charKey() then return whoLabel(bankView) end
end

local BOX_COLORS = {
  { "Gold", { 0.9, 0.75, 0.3 } }, { "Green", { 0.3, 0.8, 0.4 } }, { "Blue", { 0.3, 0.6, 1 } }, { "Purple", { 0.7, 0.4, 1 } },
  { "Red", { 0.95, 0.35, 0.3 } }, { "Orange", { 1, 0.55, 0.15 } }, { "Teal", { 0.2, 0.8, 0.8 } }, { "Grey", { 0.6, 0.6, 0.6 } },
}
local GROUPS = {
  { value = "sections", text = "Sections", tip = "The same sections as your bags." },
  { value = "bag", text = "One box per bank bag" },
  { value = "none", text = "One grid" },
}

-- items that are in one of your equipment sets
local setItems, setItemsAt = {}, 0
local function inSet(id)
  if not id then return false end
  if GetTime() - setItemsAt > 5 then
    setItemsAt = GetTime(); wipe(setItems)
    pcall(function()
      local ES = C_EquipmentSet
      if not (ES and ES.GetEquipmentSetIDs and ES.GetItemIDs) then return end
      for _, sid in ipairs(ES.GetEquipmentSetIDs() or {}) do
        for _, iid in pairs(ES.GetItemIDs(sid) or {}) do if type(iid) == "number" and iid > 0 then setItems[iid] = true end end
      end
    end)
  end
  return setItems[id] and true or false
end
own.inSet = inSet                          -- (for own.K, at the end of the file: this name ends before that)
local function isToy(id)
  if not (id and C_ToyBox and C_ToyBox.GetToyInfo) then return false end
  local ok, tid = pcall(C_ToyBox.GetToyInfo, id)
  return ok and tid ~= nil
end

local RULES = {
  { value = "", text = "Only the items I put in" },
  { value = "mats", text = "Crafting materials", tip = "Trade goods and reagents.", test = function(r) return r.classID == 7 or r.classID == 5 end },
  { value = "sets", text = "Gear from my equipment sets", tip = "Items saved in any of your equipment sets (character window).", test = function(r) return inSet(r.id) end },
  { value = "collect", text = "Collectables", tip = "Pets, mounts, toys and cosmetic items.",
    test = function(r) return r.classID == 17 or (r.classID == 15 and (r.subID == 2 or r.subID == 5)) or (r.classID == 4 and r.subID == 5) or isToy(r.id) end },
  { value = "gear", text = "All weapons and armour", test = function(r) return r.classID == 2 or r.classID == 4 end },
  { value = "cons", text = "Consumables", test = function(r) return r.classID == 0 end },
  { value = "quest", text = "Quest items", test = function(r) return r.classID == 12 or r.quest end },
  { value = "recipe", text = "Recipes", test = function(r) return r.classID == 9 end },
  { value = "name", text = "Name contains...", tip = "Every item whose name has the words you type.",
    test = function(r, bx) local t = (bx.text or ""):lower(); return t ~= "" and r.name and r.name:lower():find(t, 1, true) ~= nil end },
}
local RULE = {}
for _, x in ipairs(RULES) do RULE[x.value] = x end

local function boxOf(r, boxes)
  if not r.id then return nil end
  for _, bx in ipairs(boxes) do if bx.items[r.id] then return bx end end
  for _, bx in ipairs(boxes) do
    local rule = RULE[bx.rule or ""]
    if rule and rule.test and not bx.out[r.id] then
      local ok, hit = pcall(rule.test, r, bx)
      if ok and hit then return bx end
    end
  end
end
S.BiBBoxOf = boxOf
S.BiBBankBoxOf = function(r) local _, boxes = bcfg(); return boxOf(r, boxes) end

local function newBox(name, firstItem)
  local c = cfg(); local _, boxes = bcfg()
  c.bankBoxNext = (tonumber(c.bankBoxNext) or 0) + 1
  local bx = { id = c.bankBoxNext, name = name, color = { unpack(BOX_COLORS[((c.bankBoxNext - 1) % #BOX_COLORS) + 1][2]) }, mode = "box", rule = "", items = {}, out = {} }
  if firstItem then bx.items[firstItem] = true end
  boxes[#boxes + 1] = bx
  return bx
end
S.BiBBankNewBox = newBox
local function putIn(id, bx)
  local _, boxes = bcfg()
  for _, b in ipairs(boxes) do b.items[id] = nil end
  if bx then bx.items[id] = true; bx.out[id] = nil end
end
S.BiBBankPutIn = putIn
local function takeOut(id, bx)
  bx.items[id] = nil
  local rule = RULE[bx.rule or ""]
  if rule and rule.test then bx.out[id] = true end
end
S.BiBBankTakeOut = takeOut

local function hexOf(col) return string.format("%02x%02x%02x", math.floor(col[1] * 255), math.floor(col[2] * 255), math.floor(col[3] * 255)) end
local function boxLabel(bx) return "|cff" .. hexOf(bx.color) .. (bx.name or "Box") .. "|r" end

-- the sections for a list of items, with the bank view's own sorting
local function groupItems(items, v, c)
  local vc = {}
  for k, x in pairs(c) do vc[k] = x end
  vc.sort, vc.desc = v.sort, v.desc
  vc.split, vc.reagentSplit, vc.empty = false, false, "none"
  vc.plain = v.noSort and true or nil      -- sorting off: slot by slot, in any layout
  if v.group == "sections" then vc.group = true; return sections(items, vc) end
  rebuildTypeRank()                        -- (the bank can be drawn before the bags ever were)
  local out, by = {}, {}
  for _, r in ipairs(items) do
    local k = v.group == "bag" and r.bag or 0
    local s = by[k]
    if not s then s = { id = k, name = v.group == "bag" and (r.bagName or "Bank") or "", rank = v.noSort and k ~= 0 and r.ord or k, items = {} }; by[k] = s; out[#out + 1] = s end
    s.items[#s.items + 1] = r
  end
  table.sort(out, function(a, b) return a.rank < b.rank end)
  for _, s in ipairs(out) do table.sort(s.items, function(a, b) return less(a, b, vc) end) end
  return out
end

local bankBtns, bankHeads, bankBoxFrames, bankTabs = {}, {}, {}, {}
local itemMenu

-- Dragging items onto boxes and tabs. At the banker the game picks the item up
-- (the cursor holds it); away from the bank BiB drags a picture of it. Either way,
-- dropping it on a box or a tab only files it there - nothing moves in the bank
-- (at the banker the item goes straight back to its slot).
local vdrag, floater, lastDragKey
local function dragId()
  if vdrag then return vdrag.id end
  local kind, id; if GetCursorInfo then kind, id = GetCursorInfo() end
  if kind == "item" and id then return id end
end
S.BiBBankDragId = dragId
local function boxOfId(id)
  if not id then return nil end
  local _, boxes = bcfg()
  local r = { id = id }
  itemData(r); r.quest = r.classID == 12
  return boxOf(r, boxes)
end
local function endDrag()
  vdrag = nil
  if floater then floater:Hide() end
end
local function dropInto(bx, out)
  local id = dragId()
  if not id then return false end
  local _, boxes = bcfg()
  if bx then putIn(id, bx) elseif out then for _, b in ipairs(boxes) do takeOut(id, b) end end
  if not vdrag and ClearCursor then ClearCursor() end      -- the item goes back to its own slot
  endDrag()
  lastDragKey = nil
  S:RefreshBiBBank()
  return true
end
S.BiBBankDropInto = dropInto
local function showFloater(icon)
  if not floater then
    floater = CreateFrame("Frame", nil, UIParent)
    floater:SetFrameStrata("TOOLTIP"); floater:SetSize(34, 34)
    floater.icon = floater:CreateTexture(nil, "ARTWORK"); floater.icon:SetAllPoints(); floater.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    floater:SetScript("OnUpdate", function(self)
      local x, y = GetCursorPosition()
      local sc = UIParent:GetEffectiveScale()
      self:ClearAllPoints(); self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / sc + 10, y / sc - 10)
    end)
  end
  floater.icon:SetTexture(icon or QMARK); floater:SetAlpha(0.85); floater:Show()
end
-- light up the places an item can be dropped while one is being dragged
local function updateDrag(force)
  if not bankWin or not bankWin:IsShown() then return end
  local id = dragId()
  local key = tostring(id)
  if key == lastDragKey and not force then return end
  lastDragKey = key
  local th = TH()
  local own1 = boxOfId(id)
  for _, f in ipairs(bankBoxFrames) do
    if f.catch then
      if id and f:IsShown() and f.box and f.box ~= own1 then      -- (its own box stays free, to move it in there)
        local col = f.box.color
        f.catch.fill:SetColorTexture(col[1], col[2], col[3], 0.22)
        f.catch.text:SetText("Drop to put it in " .. boxLabel(f.box))
        f.catch:Show()
      else f.catch:Hide() end
    end
  end
  for _, t in ipairs(bankTabs) do
    if t.glow then
      local col = t.tabBox and t.tabBox.color or th.gold
      t.glow:SetColorTexture(col[1], col[2], col[3], 0.3)
      t.glow:SetShown(id ~= nil and t:IsShown())
    end
  end
  local outOn = id ~= nil and boxOfId(id) ~= nil
  local trackOn = id ~= nil and not S.BiBIsTracked(id, isGuildView())
  if bankWin.outCatch then
    local oc = bankWin.outCatch
    oc:ClearAllPoints(); oc:SetPoint("BOTTOMRIGHT", -6, 4); oc:SetHeight(FOOT)
    if trackOn then oc:SetPoint("LEFT", bankWin, "BOTTOM", 2, 0) else oc:SetPoint("LEFT", bankWin, "BOTTOMLEFT", 6, 0) end
    oc:SetShown(outOn)
  end
  if bankWin.trackCatch then
    local tc = bankWin.trackCatch
    tc:ClearAllPoints(); tc:SetPoint("BOTTOMLEFT", 6, 4); tc:SetHeight(FOOT)
    if outOn then tc:SetPoint("RIGHT", bankWin, "BOTTOM", -2, 0) else tc:SetPoint("RIGHT", bankWin, "BOTTOMRIGHT", -6, 0) end
    tc:SetShown(trackOn)
  end
end
local function bankButton(i)
  local b = bankBtns[i]
  if b then return b end
  b = CreateFrame("Button", nil, bankWin.child)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.edge = {}
  for k, pts in pairs({ t = { "TOPLEFT", "TOPRIGHT" }, bo = { "BOTTOMLEFT", "BOTTOMRIGHT" }, l = { "TOPLEFT", "BOTTOMLEFT" }, r = { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local e = b:CreateTexture(nil, "OVERLAY")
    e:SetPoint(pts[1]); e:SetPoint(pts[2])
    if k == "t" or k == "bo" then e:SetHeight(1) else e:SetWidth(1) end
    b.edge[k] = e
  end
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  b.bad = b:CreateTexture(nil, "ARTWORK", nil, 2); b.bad:SetAllPoints(b.icon); b.bad:Hide()
  b.dim = b:CreateTexture(nil, "OVERLAY", nil, 2); b.dim:SetAllPoints(); b.dim:SetColorTexture(0, 0, 0, 0.7); b.dim:Hide()
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.15)
  b:SetScript("OnEnter", function(self)
    local r = self.rec; if not r then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if r.empty then
      GameTooltip:AddLine((r.freeCount or 0) > 1 and (r.freeCount .. " free slots") or "Free slot")
      if r.bagName and (r.freeCount or 0) <= 1 then GameTooltip:AddLine("|cff888888" .. r.bagName .. "|r") end
      GameTooltip:Show()
      return
    end
    local ok = r.link and pcall(GameTooltip.SetHyperlink, GameTooltip, r.link)
    if not ok and r.id and GameTooltip.SetItemByID then ok = pcall(GameTooltip.SetItemByID, GameTooltip, r.id) end
    if not ok then GameTooltip:AddLine(r.name or "?") end
    GameTooltip:AddLine("|cff888888In the bank" .. (r.bagName and (" - " .. r.bagName) or "") .. (r.count > 1 and (" - " .. r.count) or "") .. "|r")
    if r.box then GameTooltip:AddLine("|cff888888Box: |r" .. boxLabel(r.box)) end
    GameTooltip:AddLine("|cff888888Drag onto a box or tab - or right-click - to file it|r")
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function(self)
    local r = self.rec; if not (r and r.id) then return end
    vdrag = r; showFloater(r.icon); GameTooltip:Hide(); updateDrag(true)
  end)
  b:SetScript("OnDragStop", function()
    if not vdrag then return end
    local target, out
    for _, f in ipairs(bankBoxFrames) do if f:IsShown() and f.box and f:IsMouseOver() then target = f.box end end
    if not target then
      for _, t in ipairs(bankTabs) do if t:IsShown() and t:IsMouseOver() then if t.tabBox then target = t.tabBox else out = true end end end
    end
    if not target and not out and bankWin.outCatch and bankWin.outCatch:IsShown() and bankWin.outCatch:IsMouseOver() then out = true end
    if target or out then dropInto(target, out) else endDrag(); updateDrag(true) end
  end)
  b:SetScript("OnClick", function(self, btn)
    local r = self.rec; if not r or r.empty then return end
    if btn == "RightButton" then itemMenu(self, r) return end
    if not r.link then return end
    if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(r.link)
    elseif IsModifiedClick and IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(r.link) end
  end)
  bankBtns[i] = b
  return b
end
-- at the banker: the game's own bag-slot buttons, so items can be moved, dragged,
-- right-clicked into your bags... exactly like the game's bank
local liveBtns, bankHolders = {}, {}
local function bankHolder(bag)
  local h = bankHolders[bag]
  if not h then
    h = CreateFrame("Frame", "CC_BiBBankBag" .. (bag < 0 and ("M" .. -bag) or bag), bankWin.child)
    h:SetID(bag); h:SetSize(1, 1); h:SetPoint("TOPLEFT")
    bankHolders[bag] = h
  end
  return h
end
local function invSlotFor(bag, slot)
  if bag == (BANK_CONTAINER or -1) and BankButtonIDToInvSlotID then return BankButtonIDToInvSlotID(slot) end
  if REAGENTBANK_CONTAINER and bag == REAGENTBANK_CONTAINER and ReagentBankButtonIDToInvSlotID then return ReagentBankButtonIDToInvSlotID(slot) end
end
local function liveButton(bag, slot)
  local key = bag .. ":" .. slot
  local b = liveBtns[key]
  if b then return b end
  if combat() then bankWin.combatPending = true; return nil end   -- never made in combat (rev 29, see getButton)
  b = makeButton(bag, slot, bankHolder(bag))
  b:HookScript("OnEnter", function(self)
    if not self.bibHas then return end
    local inv = invSlotFor(self.bag, self.slot)
    if inv and GameTooltip.SetInventoryItem and (not GameTooltip:IsShown() or (GameTooltip.NumLines and GameTooltip:NumLines() == 0)) then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", inv)
    end
    if GameTooltip:IsShown() and (not GameTooltip.IsOwned or GameTooltip:IsOwned(self)) then
      local r = self.rec
      if r and r.box then GameTooltip:AddLine("|cff888888Box: |r" .. boxLabel(r.box)) end
      GameTooltip:AddLine("|cff888888Drag onto a box or tab - or Ctrl+right-click - to file it|r")
      GameTooltip:Show()
    end
  end)
  b:HookScript("OnClick", function(self, btn)
    if btn == "RightButton" and IsControlKeyDown and IsControlKeyDown() and self.rec and not self.rec.empty then itemMenu(self, self.rec) end
  end)
  liveBtns[key] = b
  return b
end
S.BiBBankLiveButtons = liveBtns

-- what the bank holds right now (only while you're at the banker)
local function liveRecords()
  local c = cfg()
  local list, empties, total, used = {}, {}, 0, 0
  for bi, e in ipairs(bankBags()) do
    local n = numSlots(e.bag)
    if n > 0 then
      local fam = bagFamily(e.bag)
      local bname = e.name or bagName(e.bag)
      for slot = 1, n do
        total = total + 1
        local r = { bag = e.bag, slot = slot, family = fam, kind = e.kind, bagName = bname, live = true, ord = bi }
        local info = slotInfo(e.bag, slot)
        if info and (info.link or info.id or info.icon) then
          for k, x in pairs(info) do r[k] = x end
          r.count = tonumber(r.count) or 1
          itemData(r)
          r.quality = r.quality or 1
          r.quest, r.questStart = questInfo(e.bag, slot)
          r.cat = category(r, c, true)
          used = used + 1
          list[#list + 1] = r
        else
          r.empty = true; r.cat = "empty"
          empties[#empties + 1] = r
        end
      end
    end
  end
  return list, empties, total, used
end
S.BiBBankLive = liveRecords

local function bankHeader(i)
  local h = bankHeads[i]
  if not h then h = UI:Text(bankWin.child, "", "small"); bankHeads[i] = h end
  return h
end
local function boxFrame(i)
  local f = bankBoxFrames[i]
  if not f then
    f = CreateFrame("Frame", nil, bankWin.child)
    edgeLines(f)
    f.fill = f:CreateTexture(nil, "BACKGROUND", nil, -8); f.fill:SetAllPoints()
    f.title = UI:Text(f, "", "small"); f.title:SetPoint("TOPLEFT", 6, -4)
    f:SetFrameLevel(bankWin.child:GetFrameLevel())
    -- drop an item from the cursor on a box: it goes in that box (nothing moves in the bank)
    f:EnableMouse(true)
    local function drop(self)
      local kind, id; if GetCursorInfo then kind, id = GetCursorInfo() end
      if kind == "item" and id and self.box then putIn(id, self.box); if ClearCursor then ClearCursor() end; S:RefreshBiBBank() end
    end
    f:SetScript("OnReceiveDrag", drop)
    f:SetScript("OnMouseUp", drop)
    -- while an item is dragged the whole box turns into a drop target (above its slots)
    local cb = CreateFrame("Button", nil, bankWin.child)
    cb:SetAllPoints(f); cb:SetFrameLevel(bankWin.child:GetFrameLevel() + 20)
    cb.fill = cb:CreateTexture(nil, "OVERLAY"); cb.fill:SetAllPoints()
    cb.text = UI:Text(cb, "", "normal", "CENTER"); cb.text:SetPoint("CENTER")
    cb:RegisterForClicks("LeftButtonUp")
    cb:SetScript("OnReceiveDrag", function() dropInto(f.box) end)
    cb:SetScript("OnClick", function() dropInto(f.box) end)
    cb:Hide()
    f.catch = cb
    bankBoxFrames[i] = f
  end
  return f
end
-- Tab order: your own (cfg().bankView.tabOrder = list of "main" / box ids), changed by
-- dragging a tab along the row. Separate from box order (which decides priority).
local function sortTabs(tabs, v)
  local rank = {}
  for i, k in ipairs(type(v.tabOrder) == "table" and v.tabOrder or {}) do rank[k] = i end
  for i, t in ipairs(tabs) do t.pos = i end
  table.sort(tabs, function(a, b)
    local ra, rb = rank[a.key] or (1000 + a.pos), rank[b.key] or (1000 + b.pos)
    if ra ~= rb then return ra < rb end
    return a.pos < b.pos
  end)
end
-- move the tab `key` to place `to` (1 = first) among the tabs shown now (`keys`, in order)
local function moveTab(key, to, keys)
  local v = bcfg()
  local list = {}
  for _, k in ipairs(keys) do if k ~= key then list[#list + 1] = k end end
  to = math.max(1, math.min(#list + 1, to))
  table.insert(list, to, key)
  -- keep the places of tabs that aren't shown right now (boxes switched to "box")
  for _, k in ipairs(type(v.tabOrder) == "table" and v.tabOrder or {}) do
    local seen = false
    for _, x in ipairs(list) do if x == k then seen = true break end end
    if not seen then list[#list + 1] = k end
  end
  v.tabOrder = list
end
S.BiBBankMoveTab = moveTab
S.BiBBankSortTabs = sortTabs

local tabDrag, tabMarker
local function shownTabs()
  local out = {}
  for _, t in ipairs(bankTabs) do if t:IsShown() then out[#out + 1] = t end end
  -- reading order: row by row from the top, left to right
  table.sort(out, function(a, b)
    local ta, tb = math.floor((a:GetTop() or 0) + 0.5), math.floor((b:GetTop() or 0) + 0.5)
    if ta ~= tb then return ta > tb end
    return (a:GetLeft() or 0) < (b:GetLeft() or 0)
  end)
  return out
end
-- where the dragged tab would land, from the mouse position
local function tabDropIndex()
  local cx0, cy0 = GetCursorPosition()
  local sc = bankWin:GetEffectiveScale()
  local x, y = cx0 / sc, cy0 / sc
  local idx = 1
  for _, t in ipairs(shownTabs()) do
    if t ~= tabDrag then
      local cx = t:GetCenter()
      local tp, bt = t:GetTop(), t:GetBottom()
      -- the tab comes before the drop spot if it's on a row above the mouse,
      -- or on the mouse's row and left of it
      if tp and bt and cx then
        if y < bt - 2 then idx = idx + 1
        elseif y <= tp + 2 and x > cx then idx = idx + 1 end
      end
    end
  end
  return idx
end
local function placeMarker()
  if not tabDrag then return end
  local idx, list = tabDropIndex(), {}
  for _, t in ipairs(shownTabs()) do if t ~= tabDrag then list[#list + 1] = t end end
  tabMarker:ClearAllPoints()
  if list[idx] then tabMarker:SetPoint("RIGHT", list[idx], "LEFT", -1, 0)
  elseif list[#list] then tabMarker:SetPoint("LEFT", list[#list], "RIGHT", 1, 0)
  else tabMarker:SetPoint("LEFT", tabDrag, "LEFT", 0, 0) end
end
local function startTabDrag(t)
  if dragId() or not t.tabKey then return end
  tabDrag = t
  t:SetAlpha(0.45)
  if not tabMarker then
    tabMarker = CreateFrame("Frame", nil, bankWin)
    tabMarker:SetSize(3, 24); tabMarker:SetFrameLevel(bankWin:GetFrameLevel() + 40)
    tabMarker.tex = tabMarker:CreateTexture(nil, "OVERLAY"); tabMarker.tex:SetAllPoints()
    tabMarker:SetScript("OnUpdate", function() placeMarker() end)
  end
  local g = TH().gold
  tabMarker.tex:SetColorTexture(g[1], g[2], g[3], 1)
  tabMarker:Show(); placeMarker()
end
local function stopTabDrag()
  local t = tabDrag
  if not t then return end
  local idx = tabDropIndex()               -- (while it still counts as the one being dragged: where the marker is)
  tabDrag = nil
  t:SetAlpha(1)
  t.justDragged = GetTime()
  if tabMarker then tabMarker:Hide() end
  local keys = {}
  for _, b in ipairs(shownTabs()) do keys[#keys + 1] = b.tabKey end
  moveTab(t.tabKey, idx, keys)
  S:RefreshBiBBank()
end

---------------------------------------------------------------------------
-- Tracked items: how many you have, along the bottom of the bank window.
-- Added with the bank's own right-click menu (Ctrl+right-click at the banker), Ctrl+right-click
-- in the bags (rev 29), ItemMenu ("Track in B.O.A.B.'s bank", inside Command Center), or by
-- dropping an item on the bottom of the window. With nothing tracked a hint line shows there
-- (rev 29; right-click it -> cfg().trackHint = false).
---------------------------------------------------------------------------
local TRACK_CELL, TRACK_ROW, TRACK_HINT = 72, 26, 20
-- guild = true: the guild bank's own list (the window passes isGuildView(); ItemMenu = yours)
local function trackList(guild)
  local c = cfg()
  if not guild then
    -- the character whose bank / bags the window shows; you, when it's closed (ItemMenu)
    return perChar((bankWin and bankWin:IsShown()) and ownerKey() or (charKey() or "?")).track
  end
  c.gbankTrack = type(c.gbankTrack) == "table" and c.gbankTrack or {}
  return c.gbankTrack
end
function S.BiBIsTracked(id, guild)
  id = tonumber(id)
  for _, x in ipairs(trackList(guild)) do if x == id then return true end end
  return false
end
function S.BiBTrack(id, on, guild)
  id = tonumber(id); if not id then return end
  local l = trackList(guild)
  for i = #l, 1, -1 do if l[i] == id then table.remove(l, i) end end
  if on ~= false then l[#l + 1] = id end
  if bankWin and bankWin:IsShown() then S:RefreshBiBBank() end
end
local function moveTracked(id, d)
  local l = trackList(isGuildView())
  for i, x in ipairs(l) do
    if x == id then
      local j = math.max(1, math.min(#l, i + d))
      table.remove(l, i); table.insert(l, j, id)
      break
    end
  end
  S:RefreshBiBBank()
end
local function bagCount(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not f then return 0 end
  local ok, n = pcall(f, id, false)
  return ok and tonumber(clean(n)) or 0
end
-- every saved bank that holds the item: { {label, count} }
local function savedCounts(id)
  local out, st = {}, bankStore()
  local function add(label, src)
    local n = 0
    for _, bag in ipairs(src.bags or {}) do for _, it in pairs(bag.items or {}) do if it.id == id then n = n + (it.count or 1) end end end
    if n > 0 then out[#out + 1] = { label, n } end
  end
  local keys = {}
  for k in pairs(st.chars) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do add(whoLabel(k), st.chars[k]) end
  if st.account then add("Warband bank", st.account) end
  for gname, g in pairs(st.guilds) do add("|cff40ff40" .. gname .. "|r guild bank", g) end
  return out
end
S.BiBSavedCounts = savedCounts
local function itemIcon(id)
  if GetItemIcon then local ok, t = pcall(GetItemIcon, id); if ok and t then return t end end
  if GIII then local ok, _, _, _, _, t = pcall(GIII, id); if ok and t then return t end end
  return QMARK
end
local function dropTrack()
  local id = dragId()
  if not id then return end
  S.BiBTrack(id, true, isGuildView())
  if not vdrag and ClearCursor then ClearCursor() end
  endDrag(); lastDragKey = nil
  S:RefreshBiBBank()
end

local trackCells = {}
local function trackCell(i)
  local b = trackCells[i]
  if b then return b end
  b = CreateFrame("Button", nil, bankWin.track)
  b:SetSize(TRACK_CELL - 4, 24)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(22, 22); b.icon:SetPoint("LEFT", 1, 0); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.num = UI:Text(b, "", "normal"); b.num:SetPoint("LEFT", b.icon, "RIGHT", 3, 0)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.08)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if not pcall(GameTooltip.SetItemByID, GameTooltip, self.id) then GameTooltip:AddLine("Item " .. self.id) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("In this bank", self.bankN, 1, 0.82, 0, 1, 1, 1)
    if self.bagN then GameTooltip:AddDoubleLine("In your bags", self.bagN, 1, 0.82, 0, 1, 1, 1) end
    for _, x in ipairs(savedCounts(self.id)) do GameTooltip:AddDoubleLine("|cff888888Bank:|r " .. x[1], x[2], 1, 1, 1, 0.8, 0.8, 0.8) end
    GameTooltip:AddLine("|cff888888Right-click: stop tracking / move|r")
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnReceiveDrag", function() dropTrack() end)
  b:SetScript("OnClick", function(self, btn)
    if dragId() then dropTrack() return end
    local id = self.id
    if btn == "RightButton" then
      local nm = GII and select(1, GII(id)) or ("Item " .. id)
      UI:Menu(self, {
        { text = nm or ("Item " .. id), title = true },
        { text = "Move left", func = function() moveTracked(id, -1) end },
        { text = "Move right", func = function() moveTracked(id, 1) end },
        { text = "Stop tracking", func = function() S.BiBTrack(id, false, isGuildView()) end },
      })
    elseif IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink and GII then
      local _, link = GII(id); if link then ChatEdit_InsertLink(link) end
    end
  end)
  trackCells[i] = b
  return b
end
-- lays out the strip; returns its height (0 when nothing is tracked)
local function layoutTrack(bankCounts, isMe, w)
  local l = trackList(isGuildView())
  local strip = bankWin.track
  for i = #l + 1, #trackCells do trackCells[i]:Hide() end
  if #l == 0 then
    -- nothing tracked: one quiet line saying how to add some (right-click it to hide it, rev 29)
    if cfg().trackHint == false then strip:Hide() return 0 end
    strip.hint:SetText(isGuildView() and "Track how many the guild has: Ctrl+right-click an item above, or drag one onto this line"
      or "Track how many you have: Ctrl+right-click an item (here or in your bags), or drag one onto this line")
    strip.hint:Show(); strip.hintBtn:Show()
    strip:SetHeight(TRACK_HINT); strip:Show()
    return TRACK_HINT
  end
  strip.hint:Hide(); strip.hintBtn:Hide()
  -- each cell is only as wide as its icon + number (so the hover box hugs it)
  local x, row = 0, 0
  for i, id in ipairs(l) do
    local b = trackCell(i)
    b.id, b.bankN = id, bankCounts[id] or 0
    b.bagN = isMe and bagCount(id) or nil
    b.icon:SetTexture(itemIcon(id))
    local total = b.bankN + (b.bagN or 0)
    b.num:SetText(total > 0 and tostring(total) or "|cff7777770|r")
    b.icon:SetDesaturated(total == 0)
    local cw = 22 + 3 + math.ceil(tonumber(b.num:GetStringWidth()) or 12) + 4
    b:SetSize(cw, 24)
    if x > 0 and x + cw > w then x = 0; row = row + 1 end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", strip, "TOPLEFT", x, -(4 + row * TRACK_ROW))
    x = x + cw + 6
    b:Show()
  end
  local h = (row + 1) * TRACK_ROW + 6
  strip:SetHeight(h); strip:Show()
  return h
end

-- ItemMenu: "Track in BiB's bank" - only offered while BiB is on (ItemMenu calls every
-- function in S.ItemMenuExtras with its add() and the item when it builds its menu)
S.ItemMenuExtras = S.ItemMenuExtras or {}
table.insert(S.ItemMenuExtras, function(add, id)
  id = tonumber(id)
  if not (id and S.BiBIsOn and S:BiBIsOn()) then return end
  local on = S.BiBIsTracked(id)
  add({ text = on and "Stop tracking in B.O.A.B.'s bank" or "Track in B.O.A.B.'s bank", tip = "Shows how many you have (bank + bags) along the bottom of B.O.A.B.'s bank window.",
    func = function() S.BiBTrack(id, not on); S:Print(on and "No longer tracked in B.O.A.B.'s bank." or "Tracked - see the bottom of B.O.A.B.'s bank window (" .. (S.standalone and "/boab bank" or "/ccenter bank") .. ").") end })
end)

local function bankTab(i)
  local t = bankTabs[i]
  if not t then
    t = UI:Button(bankWin, "", 80, 20, function(self)
      if self.justDragged and GetTime() - self.justDragged < 0.3 then return end   -- the end of a tab drag isn't a click
      -- an item on the cursor dropped on a tab goes in that box (or, on "Bank", out of its box)
      if dragId() then dropInto(self.tabBox, not self.tabBox) return end
      local v = bcfg(); v.tab = self.tabKey; S:RefreshBiBBank()
    end)
    t:SetScript("OnReceiveDrag", function(self) self:Click() end)
    -- drag a tab along the row to change the order
    t:RegisterForDrag("LeftButton")
    t:SetScript("OnDragStart", function(self) startTabDrag(self) end)
    t:SetScript("OnDragStop", function() stopTabDrag() end)
    t:HookScript("OnEnter", function(self)
      if dragId() then return end
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:AddLine("Drag the tab left or right to change the order", 1, 1, 1)
      GameTooltip:Show()
    end)
    t:HookScript("OnLeave", function() GameTooltip:Hide() end)
    t.line = t:CreateTexture(nil, "OVERLAY"); t.line:SetPoint("BOTTOMLEFT", 2, -1); t.line:SetPoint("BOTTOMRIGHT", -2, -1); t.line:SetHeight(2)
    t.glow = t:CreateTexture(nil, "OVERLAY", nil, 7); t.glow:SetAllPoints(); t.glow:SetBlendMode("ADD"); t.glow:Hide()
    bankTabs[i] = t
  end
  return t
end

local function bankMatch(r)
  local q = bankWin and bankWin.search and bankWin.search:GetText() or ""
  q = q:lower():gsub("^%s+", ""):gsub("%s+$", "")
  return q == "" or matches(r, q)
end

-- the row with the search box and the Sort button: gone when neither shows
function CS.bankRow() return (cfg().bankSearch ~= false or cfg().sortButton) and SEARCH_H or 0 end
-- The bank's own bag slots (rev 39, user 2026-12-25: "Can see bags in bank to equip bags to bank"), at the banker.
-- On this client a bank bag slot is a bank tab you put a bag in: the bags sit in the "character bank tab" container,
-- one per tab, and tab 1 is the bank itself. Buying one is protected: the game's own purchase button, laid over the
-- next slot, takes the click and asks before it spends anything.
do
  local slots, buy = {}, nil
  local GAP, SZ = 4, 26
  local BI, BT = Enum and Enum.BagIndex, Enum and Enum.BankType
  local BOX = BI and BI.Characterbanktab
  local function ask(name, ...)
    local fn = C_Bank and C_Bank[name]
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if ok then return clean(v) end
    return nil
  end
  local function price()
    if not ask("CanPurchaseBankTab", BT.Character) then return nil end
    local d = ask("FetchNextPurchasableBankTabData", BT.Character)
    if type(d) ~= "table" then return nil end
    return tonumber(clean(d.tabCost)) or 0, clean(d.canAfford) ~= false
  end
  -- light up what's in one bag
  local over
  local function only(bag)
    over = bag
    for _, b in pairs(liveBtns) do
      if b.rec and b:IsShown() then
        CS.shade(b.bibDim, bag and b.rec.bag ~= bag or not bag and not b.rec.empty and not bankMatch(b.rec) or false)
      end
    end
  end
  local function put(self)                   -- the bag you hold goes in (or changes places with the one that's there)
    if self.bought and self.tab > 1 and CursorHasItem and CursorHasItem() then pcall(pickup, BOX, self.tab) end
  end
  local function take(self)
    if self.has and not (CursorHasItem and CursorHasItem()) then pcall(pickup, BOX, self.tab) end
  end
  local function tipBuy(self, slot)
    local cost, can = price()
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    if slot.tab == 1 then
      GameTooltip:AddLine("Open your bank", 1, 0.82, 0); GameTooltip:AddLine("Your first bank slots are free. Click to open them.", 1, 1, 1, true)
    else
      GameTooltip:AddLine("Buy a bank bag slot", 1, 0.82, 0)
      if cost then GameTooltip:AddLine("Costs " .. S.BiBMoney(cost) .. (can and "" or "  |cffff4040(you don't have enough)|r"), 1, 1, 1) end
      GameTooltip:AddLine("Click to buy it - the game asks first.", 0.6, 0.6, 0.6, true)
    end
    GameTooltip:Show()
  end
  local function make(i)
    local b = CreateFrame("Button", nil, bankWin)
    b:SetSize(SZ, SZ)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.plus = UI:Text(b, "+", "normal", "CENTER"); b.plus:SetPoint("CENTER")
    b.num = UI:Text(b, "", "small", "RIGHT"); b.num:SetPoint("BOTTOMRIGHT", -2, 2)
    edgeLines(b)
    b:RegisterForClicks("LeftButtonUp"); b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", put); b:SetScript("OnReceiveDrag", put); b:SetScript("OnDragStart", take)
    b:SetScript("OnEnter", function(self)
      if not self.bought then tipBuy(self, self) return end
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      if self.has then
        if GameTooltip.SetBagItem then pcall(GameTooltip.SetBagItem, GameTooltip, BOX, self.tab) end
        GameTooltip:AddLine(self.free .. " of " .. self.size .. " slots free", 1, 1, 1)
        GameTooltip:AddLine("Drop another bag here to swap it. Drag this one out to take it off (it has to be empty).", 0.6, 0.6, 0.6, true)
        only(self.bag)
      else
        GameTooltip:AddLine("Bank bag slot", 1, 0.82, 0); GameTooltip:AddLine("Drag a bag from your bags here to use it in the bank.", 1, 1, 1, true)
      end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide(); only(nil) end)
    slots[i] = b
    return b
  end
  -- fighting: a protected button may not hang on the window (it couldn't be moved or closed any more)
  local function release()
    if buy then buy.slot = nil; buy:Hide(); buy:ClearAllPoints(); buy:SetParent(UIParent) end
  end
  S:On("PLAYER_REGEN_DISABLED", function() release(); if bankWin then bankWin.combatPending = true end end)     -- (redrawn after the fight)
  local function placeBuy(slot)
    if combat() then return end
    if not slot then release() return end
    if not buy then
      local ok, f = pcall(CreateFrame, "Button", nil, bankWin, "BankPanelPurchaseButtonScriptTemplate")
      if not ok or not f then return end
      buy = f
      buy:SetAttribute("overrideBankType", BT.Character)
      buy:SetScript("OnEnter", function(self) if self.slot then tipBuy(self, self.slot) end end)
      buy:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    buy.slot = slot
    buy:SetParent(bankWin); buy:ClearAllPoints(); buy:SetAllPoints(slot); buy:SetFrameLevel(slot:GetFrameLevel() + 5); buy:Show()
  end
  -- draws the row under the search box; returns its height (0 = not at your own bank, or switched off)
  function S.BiBBankLit() if over then only(over) end end
  function S.BiBBankBagRow(live, w)
    local max = live and BOX and BT and tonumber(ask("FetchMaxNumBankTabs", BT.Character)) or 0
    local got = max > 0 and ask("FetchPurchasedBankTabData", BT.Character) or nil
    bankWin.unopened = type(got) == "table" and #got == 0 and price() ~= nil
    if type(got) ~= "table" or cfg().bankBagRow == false and not bankWin.unopened then     -- (the free first slots always show)
      for _, b in ipairs(slots) do b:Hide() end
      placeBuy(nil)
      return 0
    end
    local th, n, nextOne = TH(), 0, nil
    local per = math.max(1, math.floor((w - 20 + GAP) / (SZ + GAP)))
    for tab = #got == 0 and 1 or 2, max do
      n = n + 1
      local b = slots[n] or make(n)
      b.tab, b.bought, b.bag = tab, got[tab] ~= nil, (BI.CharacterBankTab_1 or 6) + tab - 1
      local info = b.bought and slotInfo(BOX, tab) or nil
      b.has = info and (info.link or info.id or info.icon) and true or false
      b.size, b.free = b.has and numSlots(b.bag) or 0, 0
      for s = 1, b.size do if not slotInfo(b.bag, s) then b.free = b.free + 1 end end
      if not b.bought and not nextOne and tab == #got + 1 then nextOne = b end
      b.icon:SetTexture(b.has and info.icon or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
      b.icon:SetDesaturated(not b.bought or b.has and info.locked and true or false); b.icon:SetAlpha(b.bought and 1 or 0.35)
      b.num:SetText(b.has and tostring(b.free) or "")
      b.plus:SetShown(b == nextOne and price() ~= nil)
      local r, g, bl
      if b.has and (info.quality or 1) >= 2 then r, g, bl = qColor(info.quality) end
      if not r then r, g, bl = th.edge[1], th.edge[2], th.edge[3] end
      setEdge(b, r, g, bl, 1)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", bankWin, "TOPLEFT", 10 + ((n - 1) % per) * (SZ + GAP), -(HEAD + CS.bankRow() + 8 + math.floor((n - 1) / per) * (SZ + GAP)))
      b:Show()
    end
    for i = n + 1, #slots do slots[i]:Hide() end
    placeBuy(nextOne and price() and nextOne or nil)
    return math.ceil(n / per) * (SZ + GAP) + (n > 0 and 2 or 0)
  end
end

function S:RefreshBiBBank()
  if not bankWin then return end
  if not bankWin:IsShown() then return end      -- (drawn when it opens)
  local c = cfg()
  local v, boxes = bcfg()
  local how = S.BiBBankHow(v)
  local th = TH()
  local who = bankView or charKey()
  -- at the banker, your own bank is live (real slots you can use); anywhere else it's the saved copy
  local live = bankOpen and who == charKey()
  if live and combat() then bankWin.combatPending = true; return end
  local list, total, used, src, empties
  local bagsWait = missing                 -- (the bags may be waiting for item names too: theirs isn't forgotten)
  missing = false
  if live then list, empties, total, used = liveRecords(); src = { at = time() }
  else list, total, used, src, empties = bankRecords(who) end
  if v.noSort then                       -- (the order the slots are drawn in, and the Sort button)
    local all, key = {}, "bank:" .. tostring(who)
    for _, l in ipairs({ list, empties or {} }) do for _, r in ipairs(l) do all[#all + 1] = r end end
    if bankWin.sortNow then CS.sortSlots(key, all, setmetatable({ sort = how.sort, desc = how.desc }, { __index = c }), function(r)
      local bx = not r.empty and boxOf(r, boxes)
      return (bx and "box" .. tostring(bx.id) or "main") .. (how.group == "bag" and "/bag" .. r.bag or "")      -- (boxes are drawn bag by bag then too)
    end) end
    CS.arrange(key, all)
  end
  bankWin.sortNow = nil
  local pc = {}                          -- the look BiB's own slots are painted with
  for k, x in pairs(c) do pc[k] = x end
  pc.empty = v.free == "all" and "all" or "one"
  local liveUsed = {}
  -- which box each item belongs to
  local inBox, rest = {}, {}
  for _, bx in ipairs(boxes) do inBox[bx] = {} end
  for _, r in ipairs(list) do
    local bx = boxOf(r, boxes)
    r.box = bx
    if bx then table.insert(inBox[bx], r) else rest[#rest + 1] = r end
  end
  -- tabs: Bank + every box shown on its own tab
  local isBags = type(who) == "string" and who:find("^bags:") ~= nil
  local tabs = { { key = "main", text = isBags and "Bags" or "Bank", n = #rest } }
  for _, bx in ipairs(boxes) do
    if bx.mode == "tab" then tabs[#tabs + 1] = { key = bx.id, text = boxLabel(bx), n = #inBox[bx], box = bx } end
  end
  sortTabs(tabs, v)
  local active = tabs[1]
  for _, t in ipairs(tabs) do if t.key == "main" then active = t end end
  for _, t in ipairs(tabs) do if t.key == v.tab then active = t end end
  v.tab = active.key
  local showTabs = #tabs > 1
  local tabBtns = {}                       -- placed further down, once the window width is known
  for i, t in ipairs(tabs) do
    local b = bankTab(i)
    if showTabs then
      b.tabKey = t.key; b.tabBox = t.box
      local label = t.text .. " |cff888888" .. t.n .. "|r"
      if b.SetText then b:SetText(label) end
      local fs = b.GetFontString and b:GetFontString()
      local w = math.max(50, ((fs and fs:GetStringWidth()) or 60) + 18)
      b:SetSize(w, 20); b.tabW = w
      tabBtns[#tabBtns + 1] = b
      local col = t.box and t.box.color or th.gold
      b.line:SetColorTexture(col[1], col[2], col[3], 1)
      b.line:SetShown(t == active)
      b:Show()
    else b:Hide() end
  end
  for i = #tabs + 1, #bankTabs do bankTabs[i]:Hide() end

  local size, sp = c.size, c.spacing
  -- a window you sized yourself keeps its size: the columns follow its width
  local sz = c.bankSize
  local sizing = bankWin.sizing
  local W = sizing and bankWin:GetWidth() or (type(sz) == "table" and tonumber(sz[1])) or nil
  local H = sizing and bankWin:GetHeight() or (type(sz) == "table" and tonumber(sz[2])) or nil
  local cols
  if W then cols = math.max(4, math.floor((W - c.pad * 2 - 6 + sp) / (size + sp)))
  else cols = math.max(BANK_COLS_MIN, c.cols) end
  local fullW = cols * (size + sp) - sp
  local winW = W or (fullW + c.pad * 2 + 6)
  -- tabs wrap onto more rows when they don't fit across the window
  local bagRow = S.BiBBankBagRow(live, winW)
  bankWin.search:SetShown(cfg().bankSearch ~= false)
  S.BiBSortButton(bankWin, function()
    if live and combat() then S:Print("The bank can be sorted after the fight.") return end
    bankWin.sortNow = true; S:RefreshBiBBank()
  end)
  if bankWin.bagsBtn then bankWin.bagsBtn:SetAlpha(live and 1 or 0.4) end      -- (only at a banker, in your own bank)
  local tabRows, tx = 0, 10
  for _, b in ipairs(tabBtns) do
    local w = b.tabW or 60
    if tabRows == 0 or (tx > 10 and tx + w > winW - 10) then tabRows = tabRows + 1; tx = 10 end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", bankWin, "TOPLEFT", tx, -(HEAD + CS.bankRow() + 8 + bagRow + (tabRows - 1) * TAB_H))
    tx = tx + w + 4
  end
  local top = HEAD + CS.bankRow() + 10 + bagRow + tabRows * TAB_H
  bankWin.scroll:ClearAllPoints()
  bankWin.scroll:SetPoint("TOPLEFT", c.pad + 3, -top); bankWin.scroll:SetPoint("BOTTOMRIGHT", -(c.pad + 3), FOOT + 4)
  local y, n, hn, bn = 0, 0, 0, 0
  local drawn = 0                        -- every slot drawn (saved copy AND live slots at the banker)
  local names, grids = {}, 0
  bankWin.names, bankWin.nameAlpha = names, bankWin.nameAlpha or {}
  local function drawGrid(secs, x0, showHeads)
    grids = grids + 1
    for _, s in ipairs(secs) do
      if showHeads and c.headers ~= false and s.name and s.name ~= "" and #secs > 1 then
        hn = hn + 1
        local h = bankHeader(hn)
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", x0, -y); h:SetText("|cff" .. hexOf(s.color or th.gold) .. s.name .. "|r"); h:Show()
        if c.headerFade then
          local id = grids .. ":" .. tostring(s.id)
          h:SetAlpha(bankWin.nameAlpha[id] or 0)
          names[#names + 1] = { fs = h, id = id, x = x0, y = y, w = fullW, h = HDR_H + math.ceil(#s.items / cols) * (size + sp) }
        else h:SetAlpha(1) end
        y = y + HDR_H
      end
      for i, r in ipairs(s.items) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        drawn = drawn + 1
        if r.live then
          local b = liveButton(r.bag, r.slot)
          if b then
            liveUsed[b] = true
            b:SetSize(size, size)
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", bankWin.child, "TOPLEFT", x0 + col * (size + sp), -(y + row * (size + sp)))
            b:SetFrameLevel(bankWin.child:GetFrameLevel() + 3)
            paint(b, r, pc)
            CS.shade(b.bibDim, (not r.empty) and not bankMatch(r))
            b:Show()
          end
        else
        n = n + 1
        local b = bankButton(n)
        b.rec = r
        b:SetSize(size, size)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", x0 + col * (size + sp), -(y + row * (size + sp)))
        b.bg:SetColorTexture(th.field[1], th.field[2], th.field[3], 0.85)
        local ef = euiFont() or ""
        if b.fontK ~= ef then
          b.fontK = ef
          if ef ~= "" then pcall(b.count.SetFont, b.count, ef, 11, "OUTLINE") elseif NumberFontNormal then b.count:SetFontObject(NumberFontNormal) end
        end
        if r.empty then
          -- a free slot (from the saved copy): empty, with a count when they're folded into one
          b.icon:SetTexture(nil)
          b.count:SetText(v.free == "one" and (r.freeCount or 0) > 1 and ("|cff888888" .. r.freeCount .. "|r") or "")
          for _, e in pairs(b.edge) do e:SetColorTexture(th.edge[1], th.edge[2], th.edge[3], 0.5) end
          b.dim:Hide(); b.bad:Hide()
        else
        b.icon:SetTexture(r.icon or QMARK)
        b.count:SetText(r.count > 1 and (r.count > 9999 and (math.floor(r.count / 1000) .. "k") or r.count) or "")
        local qr, qg, qb = th.edge[1], th.edge[2], th.edge[3]
        -- (not in another character's bank: whether you can use it says nothing about them)
        local bad = c.markBad ~= false and (who == charKey() or who == "account" or isGuildView()) and COL.cant(r)
        if bad then                          -- (a red layer inside the border, like the bags)
          local br, bg, bb = COL.get("bad")
          b.bad:SetColorTexture(br, bg, bb, math.min(0.8, 0.38 * COL.bright("bad")))
        end
        if r.quest and c.questMark then qr, qg, qb = COL.get("quest")
        elseif c.quality and (r.quality or 1) >= 2 then
          qr, qg, qb = qColor(r.quality)
          if qr then qr, qg, qb = COL.mix(qr, qg, qb, COL.bright("quality")) end
        end
        b.bad:SetShown(bad and true or false)
        for _, e in pairs(b.edge) do e:SetColorTexture(qr or 0.3, qg or 0.3, qb or 0.3, 1) end
        CS.shade(b.dim, not bankMatch(r))
        end
        b:Show()
        end
      end
      y = y + math.ceil(#s.items / cols) * (size + sp) + c.gap
    end
  end
  if active.box then
    drawGrid(groupItems(inBox[active.box], how, c), 0, true)
  else
    -- sorting off, without sections: free slots stay between the items, where they are
    local spots = rest
    local spot = v.noSort
    if spot and empties then
      spots = {}
      for _, r in ipairs(rest) do spots[#spots + 1] = r end
      for _, e in ipairs(empties) do e.freeCount = nil; spots[#spots + 1] = e end
    end
    local main, tail = groupItems(spots, how, c), nil
    -- free slots after the rest (or in the section they join): every one (like the game's bank), one per kind of bag
    -- with a count, or none (at the banker they're real slots you can drop things into)
    if not spot and v.free ~= "none" and empties and #empties > 0 then
      local free = {}
      if v.free == "all" then
        for _, e in ipairs(empties) do e.freeCount = nil; free[#free + 1] = e end
      else
        local byFam = {}
        for _, e in ipairs(empties) do
          local k = (e.kind or "") .. ":" .. (e.family or 0)
          local f = byFam[k]
          if not f then f = e; f.freeCount = 0; byFam[k] = f; free[#free + 1] = f end
          f.freeCount = f.freeCount + 1
        end
      end
      local to, joined = how.group == "sections" and S.BiBFreeIn() or nil, nil
      if to then for _, s in ipairs(main) do if s.id == to then joined = s end end end
      if joined then for _, e in ipairs(free) do joined.items[#joined.items + 1] = e end
      else tail = free end
    end
    drawGrid(main, 0, true)
    if tail then drawGrid({ { name = "", items = tail } }, 0, false) end
    -- boxes shown inside the bank: one bordered box each, after the rest
    local inset = 6
    for _, bx in ipairs(boxes) do
      local items = inBox[bx]
      if bx.mode == "box" and #items > 0 then
        bn = bn + 1
        local f = boxFrame(bn)
        local startY = y
        y = y + HDR_H + 2
        drawGrid(groupItems(items, how, c), 0, how.group ~= "sections")
        y = y - c.gap + inset
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", bankWin.child, "TOPLEFT", -inset + 1, -(startY - 2))
        f:SetSize(fullW + inset * 2 - 2, y - startY + 2)
        setEdge(f, bx.color[1], bx.color[2], bx.color[3], 0.9)
        f.fill:SetColorTexture(bx.color[1], bx.color[2], bx.color[3], 0.07)
        f.title:SetText(boxLabel(bx) .. " |cff888888" .. #items .. "|r")
        f.box = bx
        f:Show()
        y = y + c.gap
      end
    end
  end
  for i = n + 1, #bankBtns do bankBtns[i]:Hide(); bankBtns[i].rec = nil end
  for _, b in pairs(liveBtns) do if not liveUsed[b] then b:Hide() end end
  for i = hn + 1, #bankHeads do bankHeads[i]:Hide() end
  for i = bn + 1, #bankBoxFrames do bankBoxFrames[i]:Hide() end
  bankWin.child:SetSize(fullW, math.max(1, y))
  -- tracked items along the bottom
  local bc = {}
  for _, r in ipairs(list) do if r.id then bc[r.id] = (bc[r.id] or 0) + (r.count or 1) end end
  local trackH = layoutTrack(bc, who == charKey(), winW - 20)
  bankWin.scroll:SetPoint("BOTTOMRIGHT", -(c.pad + 3), FOOT + 4 + trackH)
  local minH = math.min(1300, math.max(200, top + FOOT + 10 + trackH + size))
  if H then H = math.max(H, minH) end
  if bankWin.SetResizeBounds then bankWin:SetResizeBounds(250, minH, 1800, 1300) end
  local bodyH
  if W then
    if not sizing then bankWin:SetWidth(W); bankWin:SetHeight(H) end
    bodyH = math.max(20, H - (top + FOOT + 10 + trackH))
  else
    bankWin:SetWidth(winW)
    local maxH = math.floor((UIParent:GetHeight() or 800) * 0.7)
    bodyH = math.min(math.max(y, 40), maxH - (top + FOOT + 10 + trackH))
    bankWin:SetHeight(top + bodyH + FOOT + 10 + trackH)
  end
  bankWin.scroll:SetVerticalScroll(math.min(bankWin.scroll:GetVerticalScroll(), math.max(0, y - bodyH)))
  bankWin.scrollMax = math.max(0, y - bodyH)
  local isGuild = type(who) == "string" and who:find("^guild:") ~= nil
  local titles = S.BiBTitles()
  local custom = (isGuild and titles.guild[who:sub(7)]) or (who == charKey() and titles.bank) or nil
  bankWin.title:SetText(custom or (who == "account" and "Warband bank") or (isGuild and (who:sub(7) .. " - guild bank"))
    or (isBags and (whoLabel(who) .. "'s bags"))
    or ((who == charKey()) and (live and "Bank" or "Your bank") or (whoLabel(who) .. "'s bank")))
  -- the pencil only where the name is yours to change: your own bank and guild banks
  if bankWin.titleEdit then bankWin.titleEdit:SetShown((isGuild and who ~= "guild:") or who == charKey()) end
  if not src then
    bankWin.empty:SetText((who == "guild:" and "|cff888888You're not in a guild.|r")
      or (isBags and "|cff888888B.O.A.B. hasn't seen this character's bags yet.\nLog in on them once (with B.O.A.B. on) and they're remembered.|r")
      or (isGuild and "|cff888888B.O.A.B. hasn't seen this guild bank yet.\nOpen the guild vault once and it's remembered from then on.|r")
      or (who == charKey() and "|cff888888B.O.A.B. hasn't seen this character's bank yet.\nVisit a banker once and it's remembered from then on.|r")
      or "|cff888888Nothing remembered for this bank.|r")
    bankWin.empty:Show()
  elseif drawn == 0 and isGuild and total == 0 then
    bankWin.empty:SetText("|cff888888This guild bank has no tabs to show\n(none bought yet, or none you're allowed to see).|r")
    bankWin.empty:Show()
  elseif drawn == 0 and live and bankWin.unopened then
    bankWin.empty:SetText("|cff888888Your bank isn't open yet.\nClick the + at the top left to open it.|r")
    bankWin.empty:Show()
  elseif drawn == 0 then
    bankWin.empty:SetText(active.box and "|cff888888Nothing in this box yet.\nRight-click an item in the bank to put it in.|r" or "|cff888888Everything here is in your boxes.|r")
    bankWin.empty:Show()
  else bankWin.empty:Hide() end
  local foot
  if live then foot = string.format("%d / %d slots used", used, total)
  else foot = src and string.format("%d / %d slots used - seen %s%s", used, total, ago(src.at), bankOpen and " (you're at the bank)" or "") or "" end
  -- how much gold is in the (guild) bank: bottom-right corner
  if bankWin.gold then
    local money = src and tonumber(src.money)
    -- at your guild's vault right now: the gold as it is this moment
    if isGuild and guildOpen and who:sub(7) == guildName() and GetGuildBankMoney then
      local okm, m = pcall(GetGuildBankMoney); m = okm and tonumber(clean(m)); if m then money = m end
    end
    bankWin.gold:SetText(money and S.BiBMoney(money) or "")
    bankWin.gold:SetShown(money and not live and true or false)
  end
  if bankWin.logBtn then bankWin.logBtn:SetShown(isGuild) end
  bankWin.foot:SetText("|cff888888" .. foot .. "|r")
  if bankWin.gameBtn then bankWin.gameBtn:SetShown(live and true or false) end
  updateDrag(true)
  S.BiBBankLit()
  if missing and not bankWin.askAgain then
    bankWin.askAgain = true                -- (one at a time)
    C_Timer.After(0.6, function() bankWin.askAgain = nil; if bankWin:IsShown() then S:RefreshBiBBank() end end)
  end
  missing = missing or bagsWait
end

local function later(fn) C_Timer.After(0, fn) end

-- right-click an item: which box it goes in
itemMenu = function(btn, r)
  local _, boxes = bcfg()
  local items = { { text = r.name or "Item", title = true } }
  if not r.id then UI:Menu(btn, items) return end
  for _, bx in ipairs(boxes) do
    items[#items + 1] = { text = "Put in " .. boxLabel(bx) .. (bx.mode == "tab" and " |cff888888(tab)|r" or ""), checked = r.box == bx,
      func = function() putIn(r.id, bx); S:RefreshBiBBank() end }
  end
  items[#items + 1] = { text = "New box with this item...", func = function()
    later(function() UI:Prompt("Name the new box (sets, mats, collectables...):", "", function(name)
      name = name and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
      if name == "" then return end
      local bx = newBox(name); putIn(r.id, bx); S:RefreshBiBBank()
    end) end)
  end }
  if r.box then
    items[#items + 1] = { text = "Take out of " .. boxLabel(r.box), func = function() takeOut(r.id, r.box); S:RefreshBiBBank() end }
  end
  local gv = isGuildView()
  local tr = S.BiBIsTracked(r.id, gv)
  items[#items + 1] = { text = tr and "Stop tracking" or (gv and "Track how many the guild has (bottom of the window)" or "Track how many I have (bottom of the window)"),
    func = function() S.BiBTrack(r.id, not tr, gv) end }
  UI:Menu(btn, items)
end

local boxMenu
local function boxesMenu(anchor)
  local _, boxes = bcfg()
  local items = { { text = "Boxes", title = true } }
  items[#items + 1] = { text = "New box...", tip = "A box keeps chosen items together - in a bordered box in the bank, or on a tab of their own.", func = function()
    later(function() UI:Prompt("Name the new box (sets, mats, collectables...):", "", function(name)
      name = name and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
      if name == "" then return end
      local bx = newBox(name); S:RefreshBiBBank()
      later(function() boxMenu(anchor, bx) end)
    end) end)
  end }
  for _, bx in ipairs(boxes) do
    local rule = RULE[bx.rule or ""]
    local n = 0; for _ in pairs(bx.items) do n = n + 1 end
    items[#items + 1] = { text = boxLabel(bx) .. "  |cff888888" .. (bx.mode == "tab" and "own tab" or "box") .. ((rule and rule.test) and (", " .. rule.text:lower()) or "") .. "|r",
      func = function() later(function() boxMenu(anchor, bx) end) end }
  end
  if #boxes == 0 then items[#items + 1] = { text = "|cff888888Or right-click any item in the bank.|r", disabled = true } end
  UI:Menu(anchor, items)
end

local function colorMenu(anchor, bx)
  local items = { { text = "Colour of " .. boxLabel(bx), title = true } }
  for _, pc in ipairs(BOX_COLORS) do
    items[#items + 1] = { text = "|cff" .. hexOf(pc[2]) .. pc[1] .. "|r", func = function() bx.color = { unpack(pc[2]) }; S:RefreshBiBBank() end }
  end
  items[#items + 1] = { text = "Pick any colour...", func = function() later(function() COL.pick(bx.color, function() S:RefreshBiBBank() end) end) end }
  UI:Menu(anchor, items)
end

boxMenu = function(anchor, bx)
  local v, boxes = bcfg()
  local at; for i, b in ipairs(boxes) do if b == bx then at = i end end
  if not at then return end
  local n = 0; for _ in pairs(bx.items) do n = n + 1 end
  local items = { { text = boxLabel(bx), title = true } }
  items[#items + 1] = { text = "Show as a box in the bank", checked = bx.mode == "box", tip = "A bordered box under your other bank items.",
    func = function() bx.mode = "box"; if v.tab == bx.id then v.tab = "main" end; S:RefreshBiBBank() end }
  items[#items + 1] = { text = "Show on its own tab", checked = bx.mode == "tab", tip = "Its items leave the main bank page and get a tab at the top.",
    func = function() bx.mode = "tab"; S:RefreshBiBBank() end }
  items[#items + 1] = { text = "Fill it by itself with", title = true }
  for _, rule in ipairs(RULES) do
    items[#items + 1] = { text = rule.text .. ((rule.value == "name" and bx.rule == "name" and bx.text) and (" |cff888888\"" .. bx.text .. "\"|r") or ""),
      checked = (bx.rule or "") == rule.value, tip = rule.tip, func = function()
        if rule.value == "name" then
          later(function() UI:Prompt("Put items whose name contains:", bx.text or "", function(t)
            t = t and t:gsub("^%s+", ""):gsub("%s+$", "") or ""
            if t == "" then return end
            bx.rule, bx.text = "name", t; S:RefreshBiBBank()
          end) end)
        else bx.rule = rule.value; S:RefreshBiBBank() end
      end }
  end
  items[#items + 1] = { text = "Box", title = true }
  items[#items + 1] = { text = "Rename...", func = function()
    later(function() UI:Prompt("New name for the box:", bx.name or "", function(t)
      t = t and t:gsub("^%s+", ""):gsub("%s+$", "") or ""
      if t ~= "" then bx.name = t; S:RefreshBiBBank() end
    end) end)
  end }
  items[#items + 1] = { text = "Colour...", func = function() later(function() colorMenu(anchor, bx) end) end }
  if at > 1 then items[#items + 1] = { text = "Move up", tip = "Boxes higher up come first - and win when an item fits two boxes.",
    func = function() table.remove(boxes, at); table.insert(boxes, at - 1, bx); S:RefreshBiBBank() end } end
  if at < #boxes then items[#items + 1] = { text = "Move down", func = function() table.remove(boxes, at); table.insert(boxes, at + 1, bx); S:RefreshBiBBank() end } end
  items[#items + 1] = { text = "Empty it (" .. n .. " item" .. (n == 1 and "" or "s") .. " you put in)", disabled = n == 0,
    func = function() wipe(bx.items); wipe(bx.out); S:RefreshBiBBank() end }
  items[#items + 1] = { text = "Delete this box...", func = function()
    later(function() UI:Confirm("Delete the box " .. boxLabel(bx) .. "?\nIts items go back to the bank page.", function()
      for i, b in ipairs(boxes) do if b == bx then table.remove(boxes, i) break end end
      if v.tab == bx.id then v.tab = "main" end
      S:RefreshBiBBank()
    end, "Delete") end)
  end }
  UI:Menu(anchor, items)
end
S.BiBBankBoxMenu = boxMenu

S.BiBBoxesMenu = boxesMenu
local function bankSortMenu(anchor)
  local v = bcfg()
  local h = S.BiBBankHow(v)
  local off = v.noSort and true or false
  local function redo() S:RefreshBiBBank(); S.BiBOptionsRefresh() end
  local function own1(k, x) return function() if k == "group" and x == h.group then redo() return end; S.BiBBankOwn(v, k); if x == "sections" then v.noSort = false end; v[k] = x; redo() end end
  local items = { { text = "Sorting", checked = not off, tip = "On: everything is kept sorted. Off: items stay where you put them. The Sort button by the search box sorts them when you press it. Your boxes and tabs stay either way, and your bags have their own switch.",
    func = function() v.noSort = not off; redo() end }, S.BiBSortButtonRow() }
  if not isGuildView() then
    items[#items + 1] = { text = "Layout and sorting like my bags", checked = v.like, tip = "The bank follows what you pick for your bags.", func = function()
      if v.like then S.BiBBankOwn(v) else v.like = true end
      redo()
    end }
  end
  items[#items + 1] = { text = "Show my items as", title = true }
  for _, g in ipairs(GROUPS) do items[#items + 1] = { text = g.text, tip = g.tip, checked = h.group == g.value, func = own1("group", g.value) } end
  items[#items + 1] = { text = "Sort by", title = true }
  for _, s in ipairs(SORTS) do
    items[#items + 1] = { text = s.text, tip = s.tip, checked = not off and h.sort == s.value, func = function() v.noSort = false; own1("sort", s.value)() end }
  end
  items[#items + 1] = { text = "Reverse the order", checked = not off and h.desc, disabled = off, func = own1("desc", not h.desc) }
  items[#items + 1] = { text = "Free slots", title = true }
  for _, f in ipairs({ { "all", "Show every free slot", "Like the game's bank: each empty slot on its own." },
                       { "one", "One per kind of bag, with a count", "Saves room: one empty slot shows how many are free." },
                       { "none", "Hide them", "At the banker you can still drop items on your bags or tabs." } }) do
    items[#items + 1] = { text = f[2], tip = f[3], checked = (off and "all" or v.free or "one") == f[1], disabled = off, func = function() v.free = f[1]; redo() end }
  end
  items[#items + 1] = { text = "Boxes...", tip = "Your own boxes for sets, mats, collectables...", func = function() later(function() boxesMenu(anchor) end) end }
  if cfg().bankSize then
    items[#items + 1] = { text = "Fit the window to the bank again", tip = "Forget the size you dragged it to.", func = function() cfg().bankSize = nil; S:RefreshBiBBank() end }
  end
  items[#items + 1] = { text = "All settings...", func = function() S:ShowBiBOptions("Bank") end }
  UI:Menu(anchor, items)
end

---------------------------------------------------------------------------
-- Your own sections in the bags (rev 35, user 2026-12-24 "Allow Custom section creation")
---------------------------------------------------------------------------
do
  local MAX = 20
  local function trim(t) return (tostring(t or ""):gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 40)) end
  function CS.label(x) return "|cff" .. hexOf(x.color) .. x.name .. "|r" end
  local function changed() S.BiBOrderChanged() end

  function CS.new(name, keep)               -- keep: leave the bags' layout alone
    local c, key = cfg(), S.BiBShareKey(S.BiBCharKey and S.BiBCharKey())
    name = trim(name)
    if name == "" or not key then return end
    c.bagSections = type(c.bagSections) == "table" and c.bagSections or {}
    local l = type(c.bagSections[key]) == "table" and c.bagSections[key] or {}
    c.bagSections[key] = l
    if #l >= MAX then S:Print("That's " .. MAX .. " sections already - delete one first.") return end
    c.bagSectionNext = (tonumber(c.bagSectionNext) or 0) + 1
    local n = c.bagSectionNext
    local x = { id = "s" .. n, name = name, color = { unpack(BOX_COLORS[(n - 1) % #BOX_COLORS + 1][2]) }, rule = "", items = {}, out = {} }
    l[#l + 1] = x
    CAT_NAME[x.id] = name
    if not keep and not c.noSort and (not c.group or c.split) then c.group, c.split, c.groupWas = true, false, nil end       -- (they only show in sections)
    return x
  end
  -- which of your sections an item goes in by hand (nil: none)
  function CS.put(id, x)
    id = tonumber(id)
    if not id then return end
    for _, s in ipairs(CS.list()) do s.items[id] = nil end
    if x then x.items[id] = true; x.out[id] = nil end
    changed()
  end
  local function record(id) for _, r in ipairs((S.BiBScan(true))) do if r.id == id then return r end end end
  function CS.takeOut(id)
    local r = record(id) or { id = id }
    for _ = 1, #CS.list() do                 -- (more than one can fill itself with it)
      local x = CS.of(r)
      if not x then break end
      x.items[id] = nil; x.out[id] = true
    end
    changed()
  end
  function CS.delete(x)
    local other                              -- (another character's own copy of it keeps its tick)
    for _, l in pairs(type(cfg().bagSections) == "table" and cfg().bagSections or {}) do
      if type(l) == "table" and l ~= CS.list() then for _, s in ipairs(l) do if type(s) == "table" and s.id == x.id then other = true end end end
    end
    if not other then CS.keep(x.id, nil) end
    for i, s in ipairs(CS.list()) do if s == x then table.remove(CS.list(), i) break end end
    CAT_NAME[x.id] = nil
    if cfg().emptyWith == x.id then cfg().emptyWith = "empty" end
    changed()
  end
  -- ask for a name; id = an item to start it with
  function CS.create(id, bags)               -- bags: from the list for your bags (sorting off): it's ticked there
    later(function() UI:Prompt("Name your new section:", "", function(t)
      local x = CS.new(t, not id and S.BiBBankHow((S.BiBBankView())).group == "sections")      -- (made from the list for the bank)
      if not x then return end
      local tick = cfg().noSort and (id or bags)
      if tick then CS.keep(x.id, true) end
      if id then CS.put(id, x) else changed() end
      if cfg().noSort and cfg().split then S:Print("Your sections show in the layouts Sections and One grid.")
      elseif cfg().noSort and not tick then S:Print("To see it in your bags too, tick it in the settings under Layout.") end
    end) end)
  end

  -- an item: which section it goes in
  function CS.itemMenu(anchor, id)
    local r = record(id) or { id = id }
    local at = CS.of(r)
    local items = { { text = r.name or "Item", title = true } }
    for _, x in ipairs(CS.list()) do
      if not x.bag then items[#items + 1] = { text = CS.label(x), checked = x == at, func = function() if cfg().noSort then CS.keep(x.id, true) end; CS.put(id, x) end } end
    end
    items[#items + 1] = { text = "New section with this item...", func = function() CS.create(id) end }
    if at then items[#items + 1] = { text = "Take it out of " .. CS.label(at), func = function() CS.takeOut(id) end } end
    UI:Menu(anchor, items)
  end
  function CS.colours(anchor, x)
    local items = { { text = "Colour of " .. CS.label(x), title = true } }
    for _, pc in ipairs(BOX_COLORS) do
      items[#items + 1] = { text = "|cff" .. hexOf(pc[2]) .. pc[1] .. "|r", func = function() x.color = { unpack(pc[2]) }; changed() end }
    end
    items[#items + 1] = { text = "Pick any colour...", func = function() later(function() COL.pick(x.color, changed) end) end }
    UI:Menu(anchor, items)
  end
  function CS.menu(anchor, x)
    if not x then return end
    local n = 0; for _ in pairs(x.items) do n = n + 1 end
    local items = { { text = CS.label(x), title = true }, { text = "Fill it by itself with", title = true } }
    for _, rule in ipairs(RULES) do
      items[#items + 1] = { text = rule.text .. ((rule.value == "name" and x.rule == "name" and x.text) and (" |cff888888\"" .. x.text .. "\"|r") or ""),
        checked = (x.rule or "") == rule.value, tip = rule.tip, func = function()
          if rule.value == "name" then
            later(function() UI:Prompt("Put items whose name contains:", x.text or "", function(t)
              t = trim(t)
              if t ~= "" then x.rule, x.text = "name", t; changed() end
            end) end)
          else x.rule = rule.value; changed() end
        end }
    end
    items[#items + 1] = { text = "Section", title = true }
    items[#items + 1] = { text = "Rename...", func = function()
      later(function() UI:Prompt("New name for the section:", x.name, function(t)
        t = trim(t)
        if t ~= "" then x.name = t; CAT_NAME[x.id] = t; changed() end
      end) end)
    end }
    items[#items + 1] = { text = "Colour...", func = function() later(function() CS.colours(anchor, x) end) end }
    items[#items + 1] = { text = "Border around it", checked = x.border, keep = true, tip = "A box in its colour across the whole window, like your class items.",
      func = function() x.border = not x.border or nil; changed() end }
    items[#items + 1] = { text = "Empty it (" .. n .. " item" .. (n == 1 and "" or "s") .. " you put in)", disabled = n == 0,
      func = function() wipe(x.items); wipe(x.out); changed() end }
    items[#items + 1] = { text = "Delete this section...", func = function()
      later(function() UI:Confirm("Delete the section " .. CS.label(x) .. "?\nIts items go back to their usual sections.", function() CS.delete(x) end, "Delete") end)
    end }
    UI:Menu(anchor, items)
  end
  function CS.freeMenu(anchor)
    local at = S.BiBFreeIn()
    local function pick(id) return function() cfg().emptyWith = id; changed() end end
    local items = { { text = "Free slots go in", title = true }, { text = "A section of their own", checked = at == nil, func = pick("empty") } }
    for _, id in ipairs(S.BiBOrder()) do
      if id ~= "empty" then
        local x = CS.byId(id)
        if not (x and x.bag) then items[#items + 1] = { text = x and CS.label(x) or CAT_NAME[id], checked = at == id, func = pick(id) } end
      end
    end
    UI:Menu(anchor, items)
  end

  -- in the bag window: borders, the tile of an empty section, and places to drop an item -----
  local frames, holes, zones, spots, nf, nh = {}, {}, {}, {}, 0, 0
  -- (the frames round sections lie under a box you put somewhere)
  function CS.boxLevel(n)
    local w = S.BiBBuild()
    local at = w.content:GetFrameLevel() + n
    for _, f in ipairs(frames) do f:SetFrameLevel(at) end
    if w.classBox then w.classBox:SetFrameLevel(at) end
    if w.reagentBox then w.reagentBox:SetFrameLevel(at) end
  end
  CS.zoneFrames = zones
  local function content() return S.BiBBuild().content end
  function CS.clear()
    for _, l in ipairs({ frames, holes, zones }) do for _, f in ipairs(l) do f:Hide() end end
    wipe(spots); nf, nh = 0, 0
  end
  function CS.frame(edges)
    nf = nf + 1
    local f = frames[nf]
    if not f then
      f = CreateFrame("Frame", nil, content()); frames[nf] = f
      edges(f)
      f.fill = f:CreateTexture(nil, "BACKGROUND", nil, -8); f.fill:SetAllPoints()
    end
    return f
  end
  -- the item on the cursor, when it comes from your bags (one from the bank has to land in a real slot)
  local function held()
    if not GetCursorInfo then return end
    local kind, id = GetCursorInfo()
    if kind ~= "item" or not id then return end
    for _, bag in ipairs(S.BiBBags()) do for slot = 1, numSlots(bag) do      -- (looks at the slots only: this runs at every pick-up)
      local s = slotInfo(bag, slot)
      if s and s.id == id and s.locked then s.bag, s.slot = bag, slot; itemData(s); s.quest, s.questStart = questInfo(bag, slot); return s end
    end end
  end
  local function drop(x)
    local r = held()
    if not r then return end
    if ClearCursor then ClearCursor() end
    CS.put(r.id, x)
  end
  function CS.hole(x, x0, y0, size)
    if not x then return end
    nh = nh + 1
    local b = holes[nh]
    if not b then
      b = CreateFrame("Button", nil, content()); holes[nh] = b
      b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
      b.plus = UI:Text(b, "+", "large", "CENTER"); b.plus:SetPoint("CENTER")
      b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(CS.label(self.sec))
        GameTooltip:AddLine("Nothing in it yet. Drag an item from your bags here, or click to choose what goes in it.", 1, 1, 1, true)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      b:SetScript("OnClick", function(self) CS.menu(self, self.sec) end)
    end
    b.sec = x
    b:SetSize(size, size); b:ClearAllPoints(); b:SetPoint("TOPLEFT", content(), "TOPLEFT", x0, -y0)
    b.bg:SetColorTexture(x.color[1], x.color[2], x.color[3], 0.15); b.plus:SetTextColor(x.color[1], x.color[2], x.color[3])
    b:Show()
  end
  function CS.zone(x, x0, y0, w, h) spots[#spots + 1] = { x, x0, y0, w, h } end
  function CS.cursor()
    for _, f in ipairs(zones) do f:Hide() end
    if #spots == 0 or not (win and win:IsShown()) then return end
    local r = held()
    if not r then return end
    local at = CS.of(r)
    for i, s in ipairs(spots) do
      local x = s[1]
      if x ~= at then                        -- (its own section stays free, to stack or swap items in it)
        local f = zones[i]
        if not f then
          f = CreateFrame("Button", nil, content()); zones[i] = f
          f.fill = f:CreateTexture(nil, "BACKGROUND"); f.fill:SetAllPoints()
          f.text = UI:Text(f, "", "small", "CENTER"); f.text:SetPoint("LEFT", 2, 0); f.text:SetPoint("RIGHT", -2, 0); f.text:SetWordWrap(false)
          f:RegisterForClicks("LeftButtonUp")
          f.drop = function(self) drop(self.sec) end
          f:SetScript("OnReceiveDrag", f.drop); f:SetScript("OnClick", f.drop)
        end
        f.sec = x
        f:SetFrameLevel(content():GetFrameLevel() + 30)
        f:ClearAllPoints(); f:SetPoint("TOPLEFT", content(), "TOPLEFT", s[2], -s[3]); f:SetSize(s[4], s[5])
        f.fill:SetColorTexture(x.color[1] * 0.4, x.color[2] * 0.4, x.color[3] * 0.4, 0.9)
        f.text:SetText(x.name)
        f:Show()
      end
    end
  end
  S:On("CURSOR_CHANGED", function() CS.cursor() end)
  S:On("ITEM_LOCK_CHANGED", function() CS.cursor() end)      -- (the slot can be marked as held a moment later)

  -- the item menu's line (ItemRightClickMenu)
  S.ItemMenuExtras = S.ItemMenuExtras or {}
  table.insert(S.ItemMenuExtras, function(add, id)
    id = tonumber(id)
    if not (id and S.BiBIsOn and S:BiBIsOn()) then return end
    add({ text = "Put in a B.O.A.B. section...", tip = "Your own sections in the bag window.", func = function() later(function() CS.itemMenu(nil, id) end) end })
  end)

  -- a bank window shows the sections of the character it belongs to
  local refresh = S.RefreshBiBBank
  function S:RefreshBiBBank(...)
    CS.view = S.BiBBankOwner()
    local ok, err = pcall(refresh, self, ...)
    CS.view = nil
    if not ok then error(err, 0) end
    local D = S.BiBDrawer                      -- (another bank is shown: its settings)
    if D.open and D.at == "Bank" and D.bankOf ~= bankView then D.bankOf = bankView; D.refresh() end
  end
end

---------------------------------------------------------------------------
-- Boxes for one of your bags (rev 45, user 2026-12-25: "allow users to create boxes for specific bags, and
-- for ammos/soulshards an option to limit to those bags so it will show a quiver full"; then "Add all ammo
-- looks as options k as standard"). A box is a section of your own (CS.list) with x.bag: "f<family>" = every
-- bag of that kind you wear (1 quiver, 2 ammo pouch, 4 soul bag, 32 herb bag...), "b<n>" = the normal bag in
-- that place. It shows in every layout. x.look: nil = every slot, "line" = one line with a gauge, "dial" = a
-- ring, "drawn" = a picture per slot; those three are cards: a click shows the real slots until you click its
-- name or close the bags. Never protected, so they can be drawn in a fight.
---------------------------------------------------------------------------
do
  local KIND = { [1] = { "Quiver", "arrow", 3 }, [2] = { "Ammo pouch", "bullet", 6 }, [4] = { "Soul bag", "shard", 4 }, [32] = { "Herb bag", "leaf", 2, "herb" },
    [8] = { "Leatherworking bag" }, [16] = { "Inscription bag" }, [64] = { "Enchanting bag" }, [128] = { "Engineering bag" }, [512] = { "Gem bag" }, [1024] = { "Mining bag" } }
  local AMMO = { [1] = true, [2] = true, [4] = true }
  local BAGFAM = { [1] = { 0, 4, 32, 64, 128, 512, 1024, 8, 16 }, [11] = { [3] = 1, [4] = 2 } }       -- (item class, subclass + 1)
  local ART = own.MEDIA .. "UI\\bb_"
  local GREEN, RED, GREY = { 0.5, 0.88, 0.35 }, { 1, 0.36, 0.3 }, { 0.6, 0.6, 0.6 }
  CS.LOOKS = { { value = "slots", text = "Every slot", w = 74, tip = "The bag's slots, free ones too." },
    { value = "line", text = "One line", w = 66, tip = "How many you have, and a gauge with a piece for each slot." },
    { value = "dial", text = "Dial", w = 46, tip = "A ring that fills up. Several of them sit side by side until you move them." },
    { value = "drawn", text = "Drawn", w = 56, tip = "An arrow, bullet or shard for every slot you have filled." } }
  CS.stat, CS.opened, CS.carded, CS.panels, CS.nOf = {}, {}, {}, {}, {}
  CS.OPEN_H = 22                                             -- (the name of a box you opened, with the way back in it)
  local function back(x) CS.opened[x.id] = nil; GameTooltip:Hide(); S:RefreshBiB(true) end
  -- the way back: a gold button that says where to. room: what the name's line has
  local function wayBack(f, room)
    local x = f.x
    if not f.home then
      f.home = UI:Button(f, "Back", 60, 18, function() back(f.x) end, "Show this bag the way you chose again.")
      f.home.primary = true
    end
    local long = room >= 210
    f.home:SetText(long and "Back to " .. (({ line = "One line", dial = "Dial", drawn = "Drawn" })[CS.look(x)] or "it") or "Back")
    f.home:SetSize(long and 116 or 46, 18); f.home:ClearAllPoints(); f.home:Paint(); f.home:Show()
    return f.home, long and 116 or 46
  end
  local famOf = {}
  local function num(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end
  local function colour(c) return "|cff" .. hexOf(c) end
  local function inv(bag)
    if bag == 0 then return end
    local ok, i = pcall(function() return (CC and CC.ContainerIDToInventoryID and CC.ContainerIDToInventoryID(bag)) or (ContainerIDToInventoryID and ContainerIDToInventoryID(bag)) end)
    return ok and tonumber(i) or nil
  end
  -- what kind of bag it is: the bag itself says so, before the game's number for it
  function CS.family(bag)
    local i = inv(bag)
    local ok, id = pcall(function() return i and GetInventoryItemID and GetInventoryItemID("player", i) end)
    id = ok and tonumber(id) or nil
    if id and GIII then
      local ok2, _, _, _, _, _, class, sub = pcall(GIII, id)
      local f = ok2 and BAGFAM[class or -1] and BAGFAM[class][(sub or 0) + 1]
      if f then return f end
    end
    return bagFamily(bag)
  end
  -- arrows, shards...: the kind of bag an item belongs in (a bag's own number is what goes IN it: not that)
  local function belongs(r, fam)
    if fam == 0 or not r.id or r.classID == 1 or r.classID == 11 then return false end
    if fam == 1 or fam == 2 then if r.classID == 6 then return r.subID == fam + 1 end      -- (arrows 6/2, bullets 6/3)
    elseif fam == 4 and r.id == 6265 then return true end                                   -- (soul shards)
    local f = famOf[r.id]
    if not f then
      local get = C_Item and C_Item.GetItemFamily or GetItemFamily
      local ok, v = pcall(function() return get and get(r.id) end)
      v = ok and tonumber(v) or nil
      f = v or 0
      if v then famOf[r.id] = v end
    end
    return math.floor(f / fam) % 2 == 1
  end
  local function key(bag, fam) return fam > 0 and "f" .. fam or "b" .. bag end
  local function famKey(k) return tonumber(tostring(k):match("^f(%d+)$")) or 0 end
  function CS.look(x) for _, l in ipairs(CS.LOOKS) do if l.value == x.look then return x.look end end return "slots" end
  function CS.boxOfKey(k) for _, x in ipairs(CS.list()) do if x.bag == k then return x end end end
  -- the box a slot of your bags is in; true: it's there from another bag ("Only what is in this bag" is off)
  function CS.boxFor(r)
    local fam, l = r.family or 0, CS.list()
    local k = key(r.bag, fam)
    for _, x in ipairs(l) do if x.bag == k then return x end end
    if not r.empty and not cfg().noSort then                    -- (sorting off: everything stays in its own slot)
      for _, x in ipairs(l) do
        if x.bag and x.all and CS.stat[x.id] and belongs(r, famKey(x.bag)) then return x, true end
      end
    end
  end
  function CS.boxHas(r) local x, extra = CS.boxFor(r); return x and not extra or false end
  -- the bags you can make one for: { value, text }
  function CS.bagKeys()
    local out, seen, rb = {}, {}, Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    local function put(k, text, first)
      if seen[k] then return end
      seen[k] = true
      table.insert(out, first and first or #out + 1, { value = k, text = text })
    end
    local n = 1
    for _, bag in ipairs(bagList()) do
      if bag ~= rb and numSlots(bag) > 0 then
        local fam = CS.family(bag)
        if fam > 0 and not seen["f" .. fam] then put("f" .. fam, bagName(bag), n); n = n + 1 else put(key(bag, fam), bagName(bag)) end
      end
    end
    for _, x in ipairs(CS.list()) do if x.bag then put(x.bag, x.name .. " (not worn)") end end
    return out
  end
  function CS.addBag(k)
    if CS.boxOfKey(k) then return CS.boxOfKey(k) end
    local fam, name = famKey(k), nil
    for _, o in ipairs(CS.bagKeys()) do if o.value == k then name = o.text end end
    local x = CS.new(name or "Bag", true)
    if not x then return end
    x.bag, x.auto, x.border = k, true, true
    if KIND[fam] and KIND[fam][3] then x.color = { unpack(BOX_COLORS[KIND[fam][3]][2]) } end
    return x
  end

  -- count what is in them. list: every slot of your bags. Before the sections are made: it names the boxes too
  function CS.count(list)
    local st = {}
    for _, x in ipairs(CS.list()) do
      if x.bag then st[x.id] = { x = x, fam = famKey(x.bag), slots = 0, used = 0, total = 0, fill = 0, other = 0, all = 0, recs = {}, per = {} } end
    end
    CS.stat = {}
    if next(st) == nil then return end
    for _, r in ipairs(list) do                               -- (first: which of them you wear)
      local x, extra = CS.boxFor(r)
      local t = x and not extra and st[x.id]
      if t then
        CS.stat[x.id] = t
        t.bag = t.bag or r.bag
        t.slots = t.slots + 1; t.recs[#t.recs + 1] = r
        if not r.empty then
          local n = r.count or 1
          t.used, t.total, t.fill = t.used + 1, t.total + n, t.fill + math.min(1, n / math.max(1, tonumber(r.maxStack) or 1))
          if r.id then t.per[r.id] = (t.per[r.id] or 0) + n; if not t.top or t.per[r.id] > t.per[t.top] then t.top, t.icon = r.id, r.icon end end
        end
      end
    end
    for _, r in ipairs(list) do
      if not r.empty then
        local own1, extra = CS.boxFor(r)
        for _, t in pairs(CS.stat) do
          if t.fam > 0 and "f" .. t.fam ~= key(r.bag, r.family or 0) and belongs(r, t.fam) then
            if extra and own1 == t.x then t.all = t.all + (r.count or 1); t.recs[#t.recs + 1] = r
            else t.other = t.other + (r.count or 1) end
          end
        end
      end
    end
    for _, t in pairs(CS.stat) do
      local x = t.x
      if x.auto then
        local n = bagName(t.bag)
        if n and not n:find("^Bag %d+$") and n ~= x.name then x.name = n; CAT_NAME[x.id] = n end
      end
      t.icon = t.icon or (function() local i = inv(t.bag); local ok, v = pcall(function() return i and GetInventoryItemTexture and GetInventoryItemTexture("player", i) end); return ok and v or nil end)()
        or "Interface\\Buttons\\Button-Backpack-Up"
      t.part = t.slots > 0 and t.fill / t.slots or 0
      t.full = t.used >= t.slots
      t.low = AMMO[t.fam] and x.red ~= false and not t.full and t.part <= 0.2 or false
    end
  end
  -- "2,000 arrows", "12 items"
  local function amount(t)
    local k = KIND[t.fam]
    local word = AMMO[t.fam] and k[2] or k and k[4]
    local n = (t.fam > 0 and t.total or t.used) + t.all
    return num(n), (word or "item") .. (n == 1 and "" or "s")
  end
  local function state(t)
    if t.used == 0 then return "Empty", t.x.red ~= false and AMMO[t.fam] and RED or GREY end
    if t.full and t.x.full ~= false then return "Full", GREEN end
    local s = t.used .. " of " .. t.slots .. " slots"
    if t.low then return "Low, " .. s, RED end
    return s, GREY
  end
  local function others(t) return t.other > 0 and t.fam > 0 and t.x.others ~= false and ("+" .. num(t.other) .. " in other bags") or nil end
  local function fillColour(t) return t.low and RED or t.full and t.x.full ~= false and GREEN or t.x.color end
  local function words(t, bare)
    local s, c = state(t)
    local o = not bare and others(t)
    return (o and "|cff999999" .. o .. "|r   " or "") .. colour(c) .. s .. "|r"
  end
  -- the longest way to say it that fits
  local function fit(fs, t, room)
    fs:SetText(words(t))
    if (fs:GetStringWidth() or 0) <= room then return end
    fs:SetText(words(t, true))
    if (fs:GetStringWidth() or 0) <= room then return end
    local s, c = state(t)
    fs:SetText(colour(c) .. (s:match("^%a+$") or t.used .. "/" .. t.slots) .. "|r")
  end

  -- drawing ------------------------------------------------------------------------------------------
  local pool, strips, rights, said, np, ns, nr = {}, {}, {}, {}, 0, 0, 0
  local function content() return S.BiBBuild().content end
  local wiped = CS.clear
  function CS.clear()
    wiped()
    for _, l in ipairs({ pool, strips, rights }) do for _, f in ipairs(l) do f:Hide() end end
    wipe(CS.panels)
    for _, f in ipairs(pool) do f.grip:Hide() end                -- (a card can be another bag's next time)
    wipe(CS.carded); wipe(said); np, ns, nr = 0, 0, 0
  end
  -- an item dropped on a card goes in that bag: on a stack with room, or in a free slot
  local function dropIn(x)
    if not (CursorHasItem and CursorHasItem()) then return false end
    local t = CS.stat[x.id]
    local kind, id
    if GetCursorInfo then kind, id = GetCursorInfo() end
    if not t or kind ~= "item" then return true end
    local free, stack
    for _, r in ipairs(S.BiBScan(true)) do
      local b, extra = CS.boxFor(r)
      if b == x and not extra then
        if r.locked and r.id == id then if ClearCursor then ClearCursor() end return true end      -- (it came out of this bag)
        if r.empty then free = free or r
        elseif r.id == id and not r.locked and (r.count or 1) < (tonumber(r.maxStack) or 1) then stack = stack or r end
      end
    end
    local to = stack or free
    if to then pickup(to.bag, to.slot) else S:Print(x.name .. " is full.") end
    return true
  end
  local function tip(f)
    local x = f.x
    local t = CS.stat[x.id]
    if not t then return end
    GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
    GameTooltip:AddLine(CS.label(x))
    local n, w = amount(t)
    GameTooltip:AddLine(n .. " " .. w .. ", " .. t.used .. " of " .. t.slots .. " slots used", 1, 1, 1)
    local seen, lines = {}, 0
    for _, r in ipairs(t.recs) do
      if r.id and not r.empty and not seen[r.id] and lines < 12 then
        seen[r.id] = true; lines = lines + 1
        GameTooltip:AddDoubleLine(r.name or "Item", num(t.per[r.id] or r.count or 1), 0.8, 0.8, 0.8, 1, 1, 1)
      end
    end
    if t.other > 0 and t.fam > 0 then GameTooltip:AddLine(num(t.other) .. " more in your other bags", 0.6, 0.6, 0.6) end
    local card = f.card and f.look ~= "slots"
    if card then GameTooltip:AddLine("Click: show its slots. Drop an item here to put it in this bag.", 0.5, 0.9, 0.5, true)
    elseif CS.opened[x.id] then GameTooltip:AddLine("Click: back to how it was.", 0.5, 0.9, 0.5, true) end
    if onlyBag == nil then GameTooltip:AddLine(card and "Drag: put it anywhere in your bag. Drag its corner to resize it." or "Drag this line: put the box anywhere in your bag.", 0.5, 0.9, 0.5, true) end
    GameTooltip:AddLine("Right-click: settings", 0.5, 0.9, 0.5)
    GameTooltip:Show()
  end
  local hooked
  function CS.open(x)
    if not hooked then
      hooked = true
      S.BiBBuild():HookScript("OnHide", function(self) if not self:IsShown() and next(CS.opened) then wipe(CS.opened); layoutDirty = true end end)
    end
    CS.opened[x.id] = true
  end
  local function click(f, btn)
    local x = f.x
    if CS.moving or CS.dropped and GetTime() - CS.dropped < 0.2 then return end      -- (the end of a drag isn't a click)
    if btn == "RightButton" then CS.menu(f, x) return end
    if f.card and dropIn(x) then return end
    if f.card and f.look ~= "slots" then
      CS.open(x)
    elseif CS.opened[x.id] then CS.opened[x.id] = nil
    else return end
    GameTooltip:Hide()
    S:RefreshBiB(true)
  end
  local function button(card)
    local f = CreateFrame("Button", nil, content())
    f.card = card
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:SetScript("OnClick", click)
    f:SetScript("OnEnter", tip); f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if card then f:SetScript("OnReceiveDrag", function(self) dropIn(self.x) end)
    else
      -- the line with its name: drag the box by it (rev 53, user 2026-12-26: "I also need to able to move the ammo bag box
      -- in my bag no matter what style")
      f:RegisterForDrag("LeftButton")
      f:SetScript("OnDragStart", function(self) CS.takeLine(self) end)
      f:SetScript("OnDragStop", function() if CS.moving then CS.letGo(CS.moving) end end)
    end
    return f
  end
  -- every slot: how full it is beside its name, and the name can be clicked
  function CS.strip(s, h, x0, y0, wide, faded)
    local x, t = s.custom, CS.stat[s.custom.id]
    if not t then return end
    ns = ns + 1
    local f = strips[ns] or button()
    strips[ns], f.x = f, x
    local open = CS.opened[x.id]
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", content(), "TOPLEFT", x0, -y0); f:SetSize(wide, open and CS.OPEN_H - 2 or HDR_H); f:Show()
    if not f.bar then f.bar = f:CreateTexture(nil, "BACKGROUND"); f.bar:SetAllPoints() end
    f.bar:SetShown(open and true or false)
    if f.home then f.home:Hide() end
    if open then
      -- (opened by a click: a bar with the way back, rev 53: "it should be more clear how to get back to the chosen style")
      local g = TH().gold
      f.bar:SetColorTexture(g[1], g[2], g[3], 0.16)
      local b, bw = wayBack(f, wide)
      b:SetPoint("RIGHT", -1, 0)
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", content(), "TOPLEFT", x0 + 4, -(y0 + 4)); h:SetWidth(math.max(20, wide - bw - 12))
      h:SetText(s.name .. "   " .. words(t, true))
      said[#said + 1] = { h, x.id, s.name, bare = true }
    elseif s.box and not faded then
      nr = nr + 1
      local fs = rights[nr] or UI:Text(content(), "", "small", "RIGHT")
      rights[nr] = fs
      fs:ClearAllPoints(); fs:SetPoint("TOPRIGHT", content(), "TOPLEFT", x0 + wide, -y0); fit(fs, t, wide - 70); fs:Show()
      h:SetWidth(math.max(40, wide - (fs:GetStringWidth() or 0) - 8))
      said[#said + 1] = { fs, x.id, room = wide - 70 }
    else
      h:SetText(s.name .. "   " .. words(t))
      said[#said + 1] = { h, x.id, s.name }
    end
  end

  local function fresh()
    local f = button(true)
    edgeLines(f)
    f.fill = f:CreateTexture(nil, "BACKGROUND", nil, -8); f.fill:SetAllPoints()
    f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.ring0 = f:CreateTexture(nil, "BORDER"); f.ring = f:CreateTexture(nil, "ARTWORK")
    f.ring0:SetTexture(ART .. "ring"); f.ring:SetTexture(ART .. "ring")
    f.ring0:SetTexCoord(7 / 8, 1, 3 / 4, 1); f.ring0:SetVertexColor(1, 1, 1, 0.13)
    f.band = f:CreateTexture(nil, "ARTWORK"); f.lip = f:CreateTexture(nil, "ARTWORK", nil, 1)
    f.big = UI:Text(f, "", "large"); f.name = UI:Text(f, "", "small"); f.state = UI:Text(f, "", "small", "RIGHT"); f.more = UI:Text(f, "", "small", "CENTER")
    for _, t in ipairs({ f.big, f.name, f.state, f.more }) do t:SetWordWrap(false) end
    f.bits = {}
    f.back = f:CreateTexture(nil, "BACKGROUND", nil, -8); f.back:SetAllPoints()
    f.fill:SetDrawLayer("BACKGROUND", -7)
    f:SetScript("OnDragStart", function(self) CS.take(self) end)
    f:SetScript("OnDragStop", function(self) CS.letGo(self) end)
    f:HookScript("OnHide", function(self) CS.letGo(self) end)
    -- its corner: drag it to make it bigger or smaller
    local g = CreateFrame("Button", nil, f); f.grip = g
    g:SetSize(14, 14); g:SetPoint("BOTTOMRIGHT", -1, 1)
    g:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    g:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    g:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    g:RegisterForDrag("LeftButton"); g:RegisterForClicks("LeftButtonUp", "RightButtonUp"); g:Hide()
    g:SetScript("OnClick", function(_, b) click(f, b) end)            -- (not dragged: it's a piece of the card like any other)
    g:SetScript("OnReceiveDrag", function() dropIn(f.x) end)
    local function off() if CS.moving ~= f and f.look ~= "slots" and not f:IsMouseOver() then g:Hide() end end
    f:HookScript("OnEnter", function() g:Show() end); f:HookScript("OnLeave", off)
    g:SetScript("OnEnter", function() if CS.moving then return end; GameTooltip:SetOwner(g, "ANCHOR_RIGHT"); GameTooltip:AddLine(f.look == "slots" and "Drag to make it wider or narrower" or "Drag to resize", 0.5, 0.9, 0.5); GameTooltip:Show() end)
    g:SetScript("OnLeave", function() GameTooltip:Hide(); off() end)
    g:SetScript("OnDragStart", function() CS.take(f, true) end)
    g:SetScript("OnDragStop", function() CS.letGo(f) end)
    return f
  end
  local function bit(f, i)
    local b = f.bits[i]
    if not b then b = f:CreateTexture(nil, "BORDER"); f.bits[i] = b end
    b:Show()
    return b
  end
  local draw = {}
  -- one line: icon, how many, a gauge with a piece for each slot
  function draw.line(f, t)
    local n, w = amount(t)
    -- (where you put it, it's as high and as wide as you made it)
    local ic, x0, ty, by, bh = 30, 45, 6, 8, 8
    if f.spot then
      ic = math.min(64, math.max(12, f.h - 8)); x0 = ic + 13
      local free = math.max(0, f.h - 34)
      ty = 3 + free * 0.3; by = 4 + free * 0.25; bh = math.min(20, 7 + free * 0.25)
    end
    f.icon:SetPoint("LEFT", 7, 0); f.icon:SetSize(ic, ic); f.icon:SetTexture(t.icon); f.icon:Show()
    f.big:SetPoint("TOPLEFT", x0, -ty); f.big:SetText(n .. " " .. w); f.big:Show()
    local room = f.w - x0 - 8 - 10
    if (f.big:GetStringWidth() or 0) + 24 > room then f.big:SetText(n) end      -- (a narrow window: the number is what counts)
    if not f.spot or room - (f.big:GetStringWidth() or 0) > 30 then
      f.state:SetPoint("TOPRIGHT", -8, -(ty + 2)); fit(f.state, t, room - (f.big:GetStringWidth() or 0)); f.state:Show()
      f.big:SetPoint("RIGHT", f.state, "LEFT", -6, 0)
    else f.big:SetPoint("RIGHT", -4, 0) end
    local W, col = f.w - x0 - 8, fillColour(t)
    local gap = t.slots > 20 and 1 or 2
    local bw = math.max(1, (W - gap * (t.slots - 1)) / math.max(1, t.slots))
    for i = 1, t.slots do
      local b = bit(f, i)
      b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", x0 + (i - 1) * (bw + gap), by); b:SetSize(bw, bh)
      b:SetVertexColor(1, 1, 1, 1)                          -- (it may have been an arrow before)
      if i <= t.used then b:SetColorTexture(col[1], col[2], col[3], 0.95) else b:SetColorTexture(1, 1, 1, 0.1) end
    end
  end
  -- a dial: a ring that fills up around the item
  function draw.dial(f, t)
    local n = amount(t)
    local s, c = state(t)
    local text, o = colour(c) .. s .. "|r", f.h > 110 and others(t)
    local x, y, d, side, small = 0, 6, 62, false, false                 -- (the ring: from the middle, from the top, how big)
    if f.spot then
      -- the size you gave it (rev 51): the lines under the ring, beside it, or (very small) just the number on it
      local short = colour(c) .. s:gsub(" of ", "/"):gsub(" slots", "") .. "|r"
      d = math.min(f.w - 14, f.h - 52)
      if f.w - f.h >= 50 and d < f.h - 10 then side, d = true, f.h - 10
      elseif d < 30 then small, d = true, math.min(f.w, f.h) - 4 end
      y = side and 5 or small and (f.h - d) / 2 or 6 + (f.h - 52 - d) / 2
      x = side and 5 or 0
      local room = side and f.w - d - 18 or f.w - 6
      f.name:SetText(text)
      if (f.name:GetStringWidth() or 0) > room then text = short end
      o = not small and f.h >= (side and 50 or 100) and others(t) or nil
      if o then f.more:SetText(o); if (f.more:GetStringWidth() or 0) > room then o = "+" .. num(t.other) end end
    end
    for _, r in ipairs({ f.ring0, f.ring }) do if side then r:SetPoint("TOPLEFT", x, -y) else r:SetPoint("TOP", x, -y) end; r:SetSize(d, d); r:Show() end
    local i = t.full and 31 or t.used > 0 and math.max(1, math.min(30, math.floor(t.part * 31 + 0.5))) or 0
    f.ring:SetTexCoord((i % 8) / 8, (i % 8 + 1) / 8, math.floor(i / 8) / 4, (math.floor(i / 8) + 1) / 4)
    local col = fillColour(t)
    f.ring:SetVertexColor(col[1], col[2], col[3], 1)
    f.icon:SetPoint("CENTER", f.ring, "CENTER", 0, 0); f.icon:SetSize(d * 24 / 62, d * 24 / 62); f.icon:SetTexture(t.icon); f.icon:Show()
    if small then
      f.more:SetJustifyH("CENTER"); f.more:SetPoint("BOTTOM", f.ring, "BOTTOM", 0, -1); f.more:SetText(n); f.more:SetTextColor(1, 1, 1); f.more:Show()
      return
    end
    f.more:SetText(o and "|cff999999" .. o .. "|r" or ""); f.big:SetText(n); f.name:SetText(text)
    if side then
      local up = (o and 22 or 15)
      for k, p in ipairs({ f.big, f.name, f.more }) do
        p:SetJustifyH("LEFT"); p:SetPoint("TOPLEFT", f, "LEFT", d + 12, up - (k > 1 and 17 or 0) - (k > 2 and 14 or 0)); p:SetPoint("RIGHT", -3, 0); p:Show()
      end
      return
    end
    f.big:SetJustifyH("CENTER"); f.big:SetPoint("TOP", 0, -(y + d + 3)); f.big:Show()
    f.name:SetJustifyH("CENTER"); f.name:SetPoint("TOPLEFT", 3, -(y + d + 20)); f.name:SetPoint("RIGHT", -3, 0); f.name:Show()
    f.more:SetJustifyH("CENTER"); f.more:SetPoint("TOPLEFT", 3, -(y + d + 34)); f.more:SetPoint("RIGHT", -3, 0); f.more:Show()
  end
  -- drawn: they stand in the bag, one for every slot; the ones you're missing are outlines
  local function drawnSize(slots, W, H)
    local most = H and math.max(5, math.min(40, (H - 50) / 2)) or 18
    local step = math.min(most + 8, (W - 24) / math.max(1, slots))
    local w = math.max(H and 3 or 5, math.min(most, step - 2))
    return step, w, w * 2
  end
  function draw.drawn(f, t)
    local n, w = amount(t)
    local art = ART .. (KIND[t.fam] and KIND[t.fam][2] or "thing")
    f.state:SetPoint("TOPRIGHT", -8, -6); fit(f.state, t, f.w - 80); f.state:Show()
    f.name:SetJustifyH("LEFT"); f.name:SetPoint("TOPLEFT", 8, -6); f.name:SetPoint("RIGHT", f.state, "LEFT", -6, 0); f.name:SetText(CS.label(t.x)); f.name:Show()
    local step, gw, gh = drawnSize(t.slots, f.w, f.spot and f.h)
    local x0, col = (f.w - step * t.slots) / 2 + (step - gw) / 2, fillColour(t)
    if not t.low then col = t.x.color end
    for i = 1, t.slots do
      local b = bit(f, i)
      b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", x0 + (i - 1) * step, 26); b:SetSize(gw, gh)
      b:SetTexture(art .. (i <= t.used and "" or "_o"))
      if i <= t.used then b:SetVertexColor(math.min(1, col[1] * 1.1), math.min(1, col[2] * 1.1), math.min(1, col[3] * 1.1), 1) else b:SetVertexColor(1, 1, 1, 0.3) end
    end
    f.band:SetPoint("BOTTOMLEFT", 8, 7); f.band:SetPoint("BOTTOMRIGHT", -8, 7); f.band:SetHeight(24); f.band:SetColorTexture(0.35, 0.23, 0.12, 1); f.band:Show()
    f.lip:SetPoint("BOTTOMLEFT", 8, 29); f.lip:SetPoint("BOTTOMRIGHT", -8, 29); f.lip:SetHeight(2); f.lip:SetColorTexture(0.55, 0.38, 0.2, 1); f.lip:Show()
    f.big:SetJustifyH("CENTER"); f.big:SetPoint("CENTER", f, "BOTTOM", 0, 19); f.big:SetText(n .. " " .. w); f.big:Show()
  end
  -- every slot, in a box you put somewhere: its name along the top (the slots themselves are laid over it), or while it's on
  -- the mouse what's in it
  function draw.slots(f, t)
    f.name:SetText(CS.label(t.x)); f.name:Show()
    if CS.moving == f then
      f.name:SetJustifyH("CENTER"); f.name:SetPoint("TOPLEFT", 4, -5); f.name:SetPoint("RIGHT", -4, 0)
      f.big:SetJustifyH("CENTER"); f.big:SetPoint("CENTER", 0, -4); f.big:SetText((amount(t))); f.big:Show()
      return
    end
    local open = CS.opened[t.x.id]
    local down, room = open and 5 or 2, f.w - 16
    f.name:SetJustifyH("LEFT"); f.name:SetPoint("TOPLEFT", 4, -down)
    if open then
      local b, bw = wayBack(f, room)
      b:SetPoint("TOPRIGHT", -18, -2)
      f.name:SetPoint("RIGHT", b, "LEFT", -6, 0)
      f.name:SetText(CS.label(t.x) .. "   " .. words(t, true))
      if (f.name:GetStringWidth() or 0) > room - bw - 10 then f.name:SetText(CS.label(t.x)) end
    else
      f.state:SetPoint("TOPRIGHT", -18, -down); fit(f.state, t, math.max(20, room - (f.name:GetStringWidth() or 0) - 12)); f.state:Show()
      f.name:SetPoint("RIGHT", f.state, "LEFT", -6, 0)
    end
  end
  local function fill(f)
    local x = f.x
    local t = CS.stat[x.id]
    if not t then return end
    if f.home and (not CS.opened[x.id] or CS.moving == f) then f.home:Hide() end
    for _, p in ipairs({ f.icon, f.ring0, f.ring, f.band, f.lip, f.big, f.name, f.state, f.more }) do p:ClearAllPoints(); p:Hide() end
    for _, b in ipairs(f.bits) do b:Hide() end
    f.big:SetJustifyH("LEFT"); f.big:SetTextColor(1, 1, 1)
    local c = x.color
    if x.border then setEdge(f, c[1], c[2], c[3], 0.9) else setEdge(f) end
    f.fill:SetColorTexture(c[1], c[2], c[3], x.border and 0.08 or 0.04)
    local bg = TH().bg
    f.more:SetTextColor(1, 1, 1)
    f:RegisterForDrag("LeftButton")
    f.grip:ClearAllPoints()
    if f.look == "slots" then f.grip:SetPoint("TOPRIGHT", -2, CS.opened[x.id] and -4 or -1); f.grip:SetShown(CS.moving ~= f) else f.grip:SetPoint("BOTTOMRIGHT", -1, 1) end
    f.back:SetColorTexture(bg[1], bg[2], bg[3], 1); f.back:SetShown(f.spot ~= nil)      -- (nothing shows through one you put somewhere)
    f:SetFrameLevel(content():GetFrameLevel() + (f.spot and f.look ~= "slots" and 12 or 1))      -- (its slots lie over it)
    draw[f.look](f, t)
  end

  -- A box where you want it, in any look (a dial since rev 51, all of them since rev 53: user 2026-12-26: "On dial mode for ammobox allow user to move box to where ever they
  -- want in the bag on a grid"). x.at = { column, row, n }: squares of the slot grid from the top left, n = the higher, the
  -- later you moved it (that one keeps its place when two want the same). The slots, names and boxes go round it: only the
  -- picture of the bag changes, no item is moved. CS.obs = the boxes in the way, in the content's own measure.
  -- One you opened by a click shows its slots in the same place.
  local grid
  CS.obs = {}
  function CS.spotOf(x)
    local a = x.at
    if type(a) == "table" and tonumber(a[1]) and tonumber(a[2]) then return math.max(0, math.floor(a[1])), math.max(0, math.floor(a[2])), tonumber(a[3]) or 0 end
  end
  -- how many squares it takes, and its size: what you gave it (x.big for a dial, x.bigs[look] for the others: { across,
  -- down }), else enough for what it shows. give: a size to try
  local TALL = 12
  local function shown(x) return CS.opened[x.id] and "slots" or CS.look(x) end
  local function squares(x, cell, sp, cols, give)
    local look, t = shown(x), CS.stat[x.id]
    local n = math.max(1, look == "slots" and CS.nOf[x.id] or t and t.slots or 1)
    local function need(px) return math.max(1, math.ceil((px + sp) / cell - 0.01)) end
    local b = give
    if not b then
      if look == "dial" then b = x.big else b = type(x.bigs) == "table" and x.bigs[look] end
      b = type(b) == "table" and tonumber(b[1]) and tonumber(b[2]) and b or nil
    end
    local wc, hc, least, low = nil, nil, 1, 1
    if look == "slots" then
      least = need(CS.opened[x.id] and 150 or 76)
      wc = math.max(math.min(n, math.max(4, math.ceil(n / 4))), CS.opened[x.id] and need(230) or 1); hc = 1
    elseif look == "line" then least, wc, hc = need(76), need(220), need(34); low = hc
    elseif look == "drawn" then
      least, low = need(110), need(64)
      local w = math.min(300, n * 24 + 24)
      wc = math.max(least, need(w)); hc = math.max(low, need(52 + 36))
    else wc, hc = need(76), need(114) end
    if b then wc, hc = math.floor(b[1]), math.floor(b[2]) end
    wc = math.min(cols, math.max(least, wc)); hc = math.min(TALL, math.max(low, hc))
    if look == "slots" then
      local hdr = CS.opened[x.id] and CS.OPEN_H or HDR_H
      local h = hdr + math.ceil(n / wc) * cell - sp
      return wc, need(h), wc * cell - sp, h, hdr
    end
    return wc, hc, wc * cell - sp, hc * cell - sp, 0
  end
  -- its frame there (one with slots in it goes a little round them)
  local function seat(f, x, y, w, h)
    local e = f.look == "slots" and math.min(3, math.floor((CS.sp or 0) / 2)) or 0
    f.w, f.h, f.edgeBy = w, h, e
    f:SetSize(w + e * 2, h + e); f:ClearAllPoints(); f:SetPoint("TOPLEFT", content(), "TOPLEFT", x - e, -y)
  end
  -- (e: a box with slots in it goes a little round them)
  local function over(x, y, w, h, o)
    local e = o.e or 0
    return x < o.x + o.w + e - 0.5 and x + w > o.x - e + 0.5 and y < o.y + o.h + e - 0.5 and y + h > o.y + 0.5
  end
  function CS.hit(x, y, w, h, list)
    for _, o in ipairs(list or CS.obs) do if over(x, y, w, h, o) then return o end end
  end
  function CS.putDials(cols, cell, sp, tileW, tileH)
    wipe(CS.obs)
    CS.cell, CS.sp, CS.cols = cell, sp, cols
    local l = CS.loose or {}
    if not l[1] then return end
    local full = tileW > 0 and { { x = 0, y = 0, w = tileW + sp, h = tileH + sp } } or {}
    -- (one you opened keeps its place before the others)
    table.sort(l, function(a, b)
      a, b = a.custom, b.custom
      local p, q = CS.opened[a.id] or false, CS.opened[b.id] or false
      if p ~= q then return p end
      local _, _, i = CS.spotOf(a); local _, _, j = CS.spotOf(b)
      if i ~= j then return i > j end
      return a.id < b.id
    end)
    for _, s in ipairs(l) do
      local x = s.custom
      local c0, r0 = CS.spotOf(x)
      local wc, hc, w, h, hdr = squares(x, cell, sp, cols)
      c0, r0 = math.min(c0, cols - wc), math.min(r0, 400)
      -- taken (or your window got narrower): the nearest free place
      local bc, br, best
      if not CS.hit(c0 * cell, r0 * cell, w, h, full) then bc, br = c0, r0
      else
        local last = r0                       -- (down to under the lowest one there is: that's always free)
        for _, o in ipairs(full) do last = math.max(last, math.ceil((o.y + o.h + sp) / cell) + 1) end
        for rr = math.max(0, r0 - 12), last do for cc = 0, cols - wc do
          local d = (cc - c0) ^ 2 + (rr - r0) ^ 2
          if (not best or d < best) and not CS.hit(cc * cell, rr * cell, w, h, full) then best, bc, br = d, cc, rr end
        end end
      end
      local look = shown(x)
      local o = { x = bc * cell, y = br * cell, w = w, h = h, s = look == "slots" and s or nil, wc = wc, hdr = hdr, e = look == "slots" and math.min(3, math.floor(sp / 2)) or nil }
      full[#full + 1] = o; CS.obs[#CS.obs + 1] = o
      np = np + 1
      local f = pool[np] or fresh()
      pool[np], f.x, f.look, f.spot, o.f = f, x, look, o, f
      seat(f, o.x, o.y, w, h)
      if look == "slots" then CS.panels[x.id] = f else CS.carded[x.id] = f end
      fill(f); f:Show()
    end
  end
  -- all the rest is laid out: one far below it comes up to the end (unless your window is that tall)
  function CS.settleDials(y, body, cell, sp)
    if not CS.obs[1] then return y end
    local low, first = 0, nil
    for _, o in ipairs(CS.obs) do
      low = math.max(low, o.y + o.h)
      if o.y >= y then first = math.min(first or o.y, o.y) end
    end
    if first and low > math.max(y, body) then
      local up = math.min(first - math.ceil((y > 0 and y + sp or 0) / cell - 0.01) * cell, math.ceil((low - math.max(y, body)) / cell - 0.01) * cell)
      -- (not onto one that stays)
      local function free() for _, o in ipairs(CS.obs) do if o.y >= y then for _, p in ipairs(CS.obs) do if p.y < y and over(o.x, o.y - up, o.w, o.h, p) then return false end end end end return true end
      while up > 0 and not free() do up = up - cell end
      if up > 0 then
        low = 0
        for _, o in ipairs(CS.obs) do
          if o.y >= y then o.y = o.y - up; seat(o.f, o.x, o.y, o.w, o.h) end
          low = math.max(low, o.y + o.h)
        end
      end
    end
    return math.max(y, low)
  end
  -- n places for slots from x0, y0 down, bw to a row, that no dial covers
  function CS.around(x0, y0, bw, n, cell, size)
    local out = {}
    for row = 0, 2000 do
      for col = 0, bw - 1 do
        local x, y = x0 + col * cell, y0 + row * cell
        if not CS.hit(x, y, size, size) then
          out[#out + 1] = { x, y }
          if #out >= n then return out end
        end
      end
    end
    for i = #out + 1, n do out[i] = { x0, y0 } end
    return out
  end
  -- room for a section's name: x, width, how far down it has to go
  -- (enough: the first place this wide will do; least: narrower than this is no place)
  function CS.nameRoom(x0, y0, wide, h, sp, enough, least)
    enough, least = enough or 90, least or 60
    local down = 0
    for _ = 1, 50 do
      local x, last = x0, nil
      local best, bw = nil, 0
      while x < x0 + wide do
        local o = CS.hit(x, y0 + down, 1, h)
        local to, on = x0 + wide, x0 + wide
        if o then x = o.x + o.w + sp
        else
          for _, b in ipairs(CS.obs) do if b.x > x and b.x < to and over(b.x, y0 + down, 1, h, b) then to, on = b.x - sp, b.x + 1 end end
          if to - x > bw and (not best or bw < enough) then best, bw = x, to - x end
          x = on
        end
      end
      if best and bw >= math.min(least, wide) then return best, bw, down end
      last = CS.hit(x0, y0 + down, wide, h)
      if not last then return x0, wide, down end
      down = last.y + last.h + sp - y0
    end
    return x0, wide, 0
  end
  -- side by side: where a section this big fits on the row; nil: nowhere
  function CS.beside(x, y, w, h, fullW, gap)
    for _ = 1, 50 do
      local o = CS.hit(x, y, w, h)
      if not o then return x + w <= fullW + 0.5 and x or nil end
      x = o.x + o.w + gap
    end
  end
  -- places to drop an item on a section that goes round a dial: its name, and its items row by row
  function CS.zonesAround(x, at, n, size, cell, nameX, nameY, nameW, nameH)
    if nameX then CS.zone(x, nameX, nameY, nameW, nameH) elseif n == 0 then CS.zone(x, at[1][1], at[1][2], size, 8) end
    local i = 1
    while i <= n do
      local j = i
      while j < n and at[j + 1][2] == at[i][2] and at[j + 1][1] - at[j][1] < cell + 0.5 do j = j + 1 end
      CS.zone(x, at[i][1], at[i][2], at[j][1] + size - at[i][1], size)
      i = j + 1
    end
  end

  -- dragging it: the squares show, and the one it lands on is lit
  local function mouse()
    local h, k = content(), content():GetEffectiveScale() or 1
    local mx, my = GetCursorPosition()
    return mx / k - (h:GetLeft() or 0), (h:GetTop() or 0) - my / k
  end
  local function body() local w = S.BiBBuild(); return math.max(content():GetHeight() or 0, (w.scroll:GetHeight() or 12) - 12), (w.scroll:GetHeight() or 12) - 12 end
  local function squaresShown(f, least)
    local cell, sp, cols = CS.cell, CS.sp, CS.cols
    if not grid then
      grid = CreateFrame("Frame", nil, content()); grid.l = {}
      grid:SetPoint("TOPLEFT")
      grid.to = CreateFrame("Frame", nil, grid); edgeLines(grid.to)
      grid.to.fill = grid.to:CreateTexture(nil, "ARTWORK"); grid.to.fill:SetAllPoints()
    end
    local h = body()
    local rows = math.max(least or 0, math.ceil((h + sp) / cell))
    local g, n = TH().gold, 0
    grid:SetFrameLevel(content():GetFrameLevel() + 40); grid.to:SetFrameLevel(content():GetFrameLevel() + 41)
    grid:SetSize(cols * cell, rows * cell)
    local function line(x, y, w, hh)
      n = n + 1
      local t = grid.l[n] or grid:CreateTexture(nil, "ARTWORK")
      grid.l[n] = t
      t:SetColorTexture(g[1], g[2], g[3], 0.35); t:ClearAllPoints(); t:SetPoint("TOPLEFT", x, -y); t:SetSize(w, hh); t:Show()
    end
    for i = 0, cols do line(i * cell - sp / 2, 0, 1, rows * cell - sp) end
    for i = 0, rows do line(0, i * cell - sp / 2, cols * cell - sp, 1) end
    for i = n + 1, #grid.l do grid.l[i]:Hide() end
    grid.to:SetSize(f.w, f.h); setEdge(grid.to, g[1], g[2], g[3], 1); grid.to.fill:SetColorTexture(g[1], g[2], g[3], 0.25)
    grid:Show()
  end
  local function follow(f, el)
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then CS.letGo(f) return end
    -- near the top or bottom edge of a bag that scrolls
    local w, _, cy = S.BiBBuild(), GetCursorPosition()
    local k, top, bottom = w.scroll:GetEffectiveScale() or 1, w.scroll:GetTop(), w.scroll:GetBottom()
    if (w.scrollMax or 0) > 0 and top and bottom then
      local at = w.scroll:GetVerticalScroll() or 0
      local by = (cy / k > top - 24 and -1 or cy / k < bottom + 24 and 1 or 0) * 400 * math.min(0.05, el or 0)
      if by ~= 0 then w.scroll:SetVerticalScroll(math.max(0, math.min(w.scrollMax, at + by))) end
    end
    local mx, my = mouse()
    local x, y = mx - f.ox, my - f.oy
    if math.max(math.abs(mx - f.fromX), math.abs(my - f.fromY)) > CS.cell * 0.4 then f.far = true end
    if f.sizing then
      local c0, r0 = f.toC, f.toR
      local wc = math.max(1, math.min(CS.cols - c0, math.floor((mx + f.ox - c0 * CS.cell + CS.sp) / CS.cell + 0.5)))
      local hc = math.max(1, math.min(TALL, math.floor((my + f.oy - r0 * CS.cell + CS.sp) / CS.cell + 0.5)))
      local w1, h1
      wc, hc, w1, h1 = squares(f.x, CS.cell, CS.sp, CS.cols, { wc, hc })
      if f.sizing[1] ~= wc or f.sizing[2] ~= hc then
        f.sizing[1], f.sizing[2] = wc, hc
        seat(f, c0 * CS.cell, r0 * CS.cell, w1, h1); fill(f); f:SetFrameLevel(content():GetFrameLevel() + 45)
        squaresShown(f, r0 + hc)
      end
      return
    end
    local wc, hc = squares(f.x, CS.cell, CS.sp, CS.cols)
    local h, seen = body()
    f.toC = math.max(0, math.min(CS.cols - wc, math.floor(x / CS.cell + 0.5)))
    f.toR = math.max(0, math.min(math.max(math.ceil((h + CS.sp) / CS.cell), math.floor((seen + CS.sp) / CS.cell) - hc), math.floor(y / CS.cell + 0.5)))
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", content(), "TOPLEFT", x, -y)
    grid.to:ClearAllPoints(); grid.to:SetPoint("TOPLEFT", grid, "TOPLEFT", f.toC * CS.cell, -f.toR * CS.cell)
  end
  function CS.take(f, sizing)
    if CS.moving or CursorHasItem and CursorHasItem() then return end
    CS.moving = f
    GameTooltip:Hide()
    local wc, hc, w, h = squares(f.x, CS.cell, CS.sp, CS.cols)
    local mx, my = mouse()
    f.ox, f.oy = mx - ((f:GetLeft() or 0) - (content():GetLeft() or 0)), my - ((content():GetTop() or 0) - (f:GetTop() or 0))
    f.fromX, f.fromY, f.far, f.sizing = mx, my, false, nil
    if sizing then
      -- (from the corner it's dragged by; one that stood in line gets the square it's nearest to)
      f.toC = math.max(0, math.min(CS.cols - wc, math.floor((mx - f.ox) / CS.cell + 0.5)))
      f.toR = math.max(0, math.floor((my - f.oy) / CS.cell + 0.5))
      f.sizing, f.was = { wc, hc }, { wc, hc }
      f.ox, f.oy = f.w - f.ox, f.h - f.oy
    else f.ox, f.oy = f.ox / math.max(1, f.w) * w, f.oy / math.max(1, f.h) * h end
    f.spot = f.spot or {}
    if sizing then seat(f, f.toC * CS.cell, f.toR * CS.cell, w, h) else seat(f, mx - f.ox, my - f.oy, w, h) end
    fill(f)
    f:SetFrameLevel(content():GetFrameLevel() + 45); f:SetAlpha(0.85)
    squaresShown(f)
    if sizing then grid.to:Hide() else grid.to:Show() end
    f:SetScript("OnUpdate", follow); follow(f)
    if f.sizing then f.was = { f.sizing[1], f.sizing[2] } end
  end
  -- a box that shows its slots among your sections: a picture of it goes with the mouse, the slots stay until it's dropped
  local double
  function CS.takeLine(line)
    if CS.moving or not CS.cell or onlyBag ~= nil or CursorHasItem and CursorHasItem() then return end      -- (one bag shown: no boxes)
    local x = line.x
    if not CS.stat[x.id] then return end
    double = double or fresh()
    local f = double
    f.x, f.look, f.spot = x, "slots", {}
    local _, _, w, h = squares(x, CS.cell, CS.sp, CS.cols)
    seat(f, (line:GetLeft() or 0) - (content():GetLeft() or 0), (content():GetTop() or 0) - (line:GetTop() or 0), w, h)
    f:Show()
    CS.take(f)
  end
  function CS.letGo(f)
    if CS.moving ~= f then return end
    CS.moving = nil
    CS.dropped = GetTime()
    f:SetScript("OnUpdate", nil); f:SetAlpha(1)
    grid:Hide()
    local moved = f.far
    if f.sizing then moved = f.sizing[1] ~= f.was[1] or f.sizing[2] ~= f.was[2] end
    if f.toC and f:IsVisible() and not moved then
      if f.sizing then
      elseif f.look ~= "slots" then CS.open(f.x)                -- (the mouse only slipped a little: a click)
      else CS.opened[f.x.id] = nil end
    elseif f.toC and f:IsVisible() then
      local n = 0
      for _, x in ipairs(CS.list()) do local _, _, i = CS.spotOf(x); n = math.max(n, i or 0) end
      f.x.at, f.x.any = { f.toC, f.toR, n + 1 }, true
      if f.sizing and f.look == "dial" then f.x.big = { f.sizing[1], f.sizing[2] }
      elseif f.sizing then f.x.bigs = type(f.x.bigs) == "table" and f.x.bigs or {}; f.x.bigs[f.look] = { f.sizing[1], f.sizing[2] } end
    end
    f.toC, f.toR, f.sizing = nil, nil, nil
    if f == double then f:Hide() end
    S:RefreshBiB(true)
    if S.BiBDrawer.open then S.BiBDrawer.refresh() end
  end
  -- the ones drawn as a card, out of the sections to lay out (dials next to each other share a row)
  function CS.asCards(secs, one)
    local out = {}
    CS.loose = {}
    for _, s in ipairs(secs) do
      local look = s.bagbox and not one and not CS.opened[s.custom.id] and CS.look(s.custom) or "slots"
      if s.bagbox then CS.nOf[s.custom.id] = #s.items end
      if look == "slots" and s.bagbox and not one and CS.spotOf(s.custom) then CS.loose[#CS.loose + 1] = s
      elseif look ~= "slots" then
        s.card, s.box = look, true
        if not combat() then for _, r in ipairs(s.items) do if not r.onBar then getButton(r.bag, r.slot) end end end      -- (there for a click in a fight)
        local last = out[#out]
        if CS.spotOf(s.custom) then CS.loose[#CS.loose + 1] = s                -- (one you put somewhere yourself)
        elseif look == "dial" and last and last.card == "dial" then last.cards[#last.cards + 1] = s.custom
        else s.cards = { s.custom }; out[#out + 1] = s end
      else out[#out + 1] = s end
    end
    return out
  end
  function CS.card(s, y0, W, sp)
    local per, gap, w, h, tall = 1, 6, W, 46, nil
    local function measure()
      per, w, h = 1, W, 46
      if s.card == "dial" then
        per = math.max(1, math.min(3, math.floor((W + gap) / 104)))
        w, h = (W - gap * (per - 1)) / per, 106
        for _, x in ipairs(s.cards) do if CS.stat[x.id] and others(CS.stat[x.id]) then h = 120 end end
      elseif s.card == "drawn" then
        local _, _, gh = drawnSize(CS.stat[s.custom.id] and CS.stat[s.custom.id].slots or 1, W)
        h = 26 + gh + 26
      end
      tall = math.ceil(#s.cards / per) * (h + gap) - gap
    end
    measure()
    -- a dial you put somewhere is in the way: in the widest room beside it, or under it
    local left, down = -5, 0
    if CS.hit(left, y0, W, tall) then
      local all = W
      for _ = 1, 4 do
        local x1, w1, d1 = CS.nameRoom(-5, y0, all, tall, sp, all, s.card == "dial" and 98 or 180)
        left, down = x1, d1
        if w1 == W then break end
        W = w1; measure()
      end
      if CS.hit(left, y0 + down, W, tall) then
        left, down, W = -5, 0, all; measure()
        for _ = 1, 50 do
          local o = CS.hit(left, y0 + down, W, tall)
          if not o then break end
          down = o.y + o.h + sp - y0
        end
      end
    end
    y0 = y0 + down
    for i, x in ipairs(s.cards) do
      np = np + 1
      local f = pool[np] or fresh()
      pool[np], f.x, f.look, f.w, f.h, f.spot = f, x, s.card, w, h, nil
      f:SetSize(w, h); f:ClearAllPoints()
      f:SetPoint("TOPLEFT", content(), "TOPLEFT", left + ((i - 1) % per) * (w + gap), -(y0 + math.floor((i - 1) / per) * (h + gap)))
      CS.carded[x.id] = f
      fill(f); f:Show()
    end
    return tall + down
  end
  -- a slot that has no button on the window because its box is a card
  function CS.hidden(r)
    if next(CS.carded) == nil then return false end
    local x = CS.boxFor(r)
    return x and CS.carded[x.id] ~= nil or false
  end
  -- new numbers, same places
  function CS.redraw()
    for _, l in ipairs({ CS.carded, CS.panels }) do for _, f in pairs(l) do if f ~= CS.moving then fill(f) end end end
    for _, w in ipairs(said) do
      local t = CS.stat[w[2]]
      if t and w.room then fit(w[1], t, w.room) elseif t then w[1]:SetText(w[3] .. "   " .. words(t, w.bare)) end
    end
  end
  -- searching, or the mouse on a bag of the bag bar
  function CS.dim(q, bag)
    for id, f in pairs(CS.carded) do
      local t, lit = CS.stat[id], q == ""
      for _, r in ipairs(t and t.recs or {}) do if not lit and S.BiBMatches(r, q) then lit = true end end
      if bag ~= nil and lit then
        lit = false
        for _, r in ipairs(t and t.recs or {}) do if r.bag == bag then lit = true break end end
      end
      if f ~= CS.moving then f:SetAlpha(lit and 1 or 0.3) end
    end
  end

  -- its settings: a menu (right-click on it, Edit in the list) and the drawer's Ammo bag page -------------
  local function changed() S.BiBOrderChanged() end
  local TICKS = {
    { "all", "Only what is in this bag", "Off: the same kind of item in your other bags shows in this box too.", true, function(fam) return fam > 0 end },
    { "full", "Say Full when it is full", nil },
    { "red", "Turn red when it runs low", "When a fifth of it or less is left.", nil, function(fam) return AMMO[fam] end },
    { "others", "Say how many are in other bags", nil, nil, function(fam, x) return fam > 0 and not x.all end },
  }
  CS.TICKS = TICKS
  function CS.isOn(x, t) if t[4] then return not x[t[1]] end return x[t[1]] ~= false end
  function CS.setOn(x, t, v) if t[4] then x[t[1]] = not v or nil elseif v then x[t[1]] = nil else x[t[1]] = false end; changed() end
  function CS.canTick(x, t) return not t[5] or (t[5](famKey(x.bag), x) and true or false) end
  function CS.rename(x)
    C_Timer.After(0, function() UI:Prompt("Name for this box:", x.name, function(v)
      v = tostring(v or ""):gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 40)
      if v == "" then x.auto = true else x.name, x.auto = v, nil; CAT_NAME[x.id] = v end
      changed()
    end) end)
  end
  local usual = CS.menu
  function CS.menu(anchor, x)
    if not (x and x.bag) then return usual(anchor, x) end
    local items = { { text = CS.label(x), title = true }, { text = "Show it as", title = true } }
    for _, l in ipairs(CS.LOOKS) do
      items[#items + 1] = { text = l.text, tip = l.tip, checked = CS.look(x) == l.value, func = function() x.look = l.value ~= "slots" and l.value or nil; CS.opened[x.id] = nil; changed() end }
    end
    items[#items + 1] = { text = "Box", title = true }
    for _, t in ipairs(TICKS) do
      if CS.canTick(x, t) then items[#items + 1] = { text = t[2], tip = t[3], checked = CS.isOn(x, t), func = function() CS.setOn(x, t, not CS.isOn(x, t)) end } end
    end
    items[#items + 1] = { text = "Border around it", checked = x.border, func = function() x.border = not x.border or nil; changed() end }
    if CS.opened[x.id] then items[#items + 1] = { text = "Back to how it was", tip = "You opened it by a click.", func = function() back(x) end } end
    if CS.spotOf(x) then items[#items + 1] = { text = "Usual place and size", tip = "You moved or resized this box. This puts it back among your sections.", func = function() x.at, x.big, x.bigs = nil, nil, nil; changed() end } end
    items[#items + 1] = { text = "Rename...", tip = "Leave it empty for the bag's own name.", func = function() CS.rename(x) end }
    items[#items + 1] = { text = "Colour...", func = function() C_Timer.After(0, function() CS.colours(anchor, x) end) end }
    items[#items + 1] = { text = "All settings...", func = function() S.BiBDrawer.bagKey = x.bag; S:ShowBiBOptions("Ammo bag") end }
    items[#items + 1] = { text = "Remove this box", tip = "Its items go back to their usual sections.", func = function() CS.delete(x) end }
    UI:Menu(anchor, items)
  end

  -- a bag of CS.bagKeys: its icon, slots in use, slots
  local function slotOf(bag, s)
    local ok, i = pcall(function() return CC and CC.GetContainerItemInfo and CC.GetContainerItemInfo(bag, s) end)
    if ok and type(i) == "table" then return tonumber(clean(i.itemID)), tonumber(clean(i.stackCount)) or 1 end
  end
  function CS.bagInfo(k)
    local icon, used, slots = nil, 0, 0
    for _, bag in ipairs(bagList()) do
      local n = numSlots(bag)
      if n > 0 and key(bag, CS.family(bag)) == k then
        slots = slots + n
        for s = 1, n do if slotOf(bag, s) then used = used + 1 end end
        local ok, v = pcall(function() local i = inv(bag); return i and GetInventoryItemTexture and GetInventoryItemTexture("player", i) end)
        icon = icon or ok and v or nil
      end
    end
    return icon or "Interface\\Buttons\\Button-Backpack-Up", used, slots
  end

  -- Overfill Protection (rev 50, user 2026-12-26: "stops you from buying more ammo then can fit in the designated bag").
  -- Every way to buy at a vendor ends in BuyMerchantItem, or in dropping the item from the mouse: the first is wrapped
  -- (only once you've switched this on, and it lets everything else straight through), the second taken off the mouse.
  -- coming[item] = { n = bought and not seen in the bags yet, base = how many you had, t }
  local coming, guarded, saidAt = {}, false, 0
  local function ammoKind(id)
    local ok, _, _, _, _, _, class, sub = pcall(GIII, id)
    local r = { id = id, classID = ok and class or nil, subID = ok and sub or nil }
    return belongs(r, 1) and 1 or belongs(r, 2) and 2 or nil
  end
  local function stackOf(id, index)
    local ok, _, _, _, _, _, _, _, n = pcall(GII, id)
    n = ok and tonumber(n) or nil
    if not n and GetMerchantItemMaxStack then n = tonumber(GetMerchantItemMaxStack(index)) end
    return n and n > 1 and n or nil
  end
  -- how many more fit in the bags for them; nil: you wear none
  local function roomFor(id, fam, size)
    local free, part, have, name = 0, {}, {}, nil
    for _, bag in ipairs(bagList()) do
      local mine = bag ~= 0 and numSlots(bag) > 0 and CS.family(bag) == fam
      if mine then name = name or bagName(bag) end
      for s = 1, numSlots(bag) do
        local item, n = slotOf(bag, s)
        if item then have[item] = (have[item] or 0) + n end
        if mine and not item then free = free + 1
        elseif mine and (item == id or coming[item]) then
          part[item] = (part[item] or 0) + math.max(0, (item == id and size or coming[item].size) - n)
        end
      end
    end
    if not name then return end
    -- what was bought a moment ago is still on its way
    local own1 = 0
    for item, c in pairs(coming) do
      local left = c.n - math.max(0, (have[item] or 0) - c.base)
      if left <= 0 or GetTime() - c.t > 5 then coming[item] = nil
      elseif item == id then own1 = left
      elseif c.fam == fam then free = free - math.ceil(math.max(0, left - (part[item] or 0)) / c.size) end
    end
    return math.max(0, math.max(0, free) * size + (part[id] or 0) - own1), name, own1, have[id] or 0
  end
  local function tell(text)
    if GetTime() - saidAt < 1 then return end
    saidAt = GetTime()
    text = "Overfill Protection: " .. text
    if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(text, 1, 0.3, 0.2) else S:Print(text) end
  end
  -- buying n of a vendor's item: how many of them you may (nil: as many as you like)
  local function allowed(index, n, silent)
    if not (cfg().overfill and S:BiBIsOn()) then return end
    local id = GetMerchantItemID and tonumber(clean(GetMerchantItemID(index)))
    local fam = id and ammoKind(id)
    local size = fam and stackOf(id, index)
    if not size then return end
    local lot
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then local i = C_MerchantFrame.GetItemInfo(index); lot = i and i.stackCount
    elseif GetMerchantItemInfo then lot = select(4, GetMerchantItemInfo(index)) end
    lot = math.max(1, tonumber(clean(lot)) or 1)
    n = math.max(1, math.ceil((tonumber(n) or lot) / lot)) * lot
    local room, name, before, have = roomFor(id, fam, size)
    if not room then return end
    local ok = math.min(n, math.floor(room / lot) * lot)
    if ok == 0 then
      tell(room == 0 and ("your " .. name .. " is full.") or ("your " .. name .. " has room for " .. num(room) .. " more, and these come " .. num(lot) .. " at a time."))
    elseif ok < n then tell("your " .. name .. " has room for " .. num(ok) .. " more, so you bought " .. num(ok) .. " instead of " .. num(n) .. ".") end
    if ok > 0 and not silent then coming[id] = { n = before + ok, base = have, t = GetTime(), size = size, fam = fam } end
    return ok, n
  end
  function CS.guardBuying()
    if guarded or type(BuyMerchantItem) ~= "function" then return end
    guarded = true
    local buy = BuyMerchantItem
    BuyMerchantItem = function(index, n, ...)
      local good, ok, want = pcall(allowed, index, n)
      if not good or not ok or ok >= want then return buy(index, n, ...) end
      if ok > 0 then return buy(index, ok, ...) end
    end
    if PickupMerchantItem and hooksecurefunc then
      hooksecurefunc("PickupMerchantItem", function(index)
        if not GetCursorInfo or GetCursorInfo() ~= "merchant" then return end      -- (also how you sell: then it's your own item)
        local good, ok = pcall(allowed, index, nil, true)
        if good and ok == 0 then ClearCursor() end
      end)
    end
  end
  S:On("MERCHANT_SHOW", function() if cfg().overfill and S:BiBIsOn() then CS.guardBuying() end end)
  S:On("MERCHANT_CLOSED", function() wipe(coming) end)
  -- refused by the game (no money, no room, sold out): nothing is on its way
  S:On("UI_ERROR_MESSAGE", function(_, a, b)
    if next(coming) == nil then return end
    a, b = clean(a), clean(b)
    for _, e in ipairs({ "ERR_NOT_ENOUGH_MONEY", "ERR_INV_FULL", "ERR_VENDOR_SOLD_OUT", "ERR_ITEM_MAX_COUNT" }) do
      local t = _G[e]
      if t and (a == t or b == t) then wipe(coming) return end
    end
  end)
  -- the slots in use on the Ammo bag page follow your bags
  local queued
  S:On("BAG_UPDATE_DELAYED", function()
    local D = S.BiBDrawer
    if queued or not D.open or D.at ~= "Ammo bag" then return end
    queued = true
    C_Timer.After(0.3, function() queued = false; if D.open and D.at == "Ammo bag" then D.refresh() end end)
  end)
end

---------------------------------------------------------------------------
-- The search's drop-down (rev 46, user 2026-12-25: "When you search at top of bag populate a drop down and if it
-- finds it click it and it will highlight it in your bag, if it is in your bank, show it in the list and offer
-- button to guide you to the bank (if everarrow is installed) and if not in that characters bank or bag it should
-- also populate results from other characters and their banks on the same realm/ruleset, if on another character
-- and AltOrders is installed populate a button to create order").
-- What you own is read from the bags and from what B.O.A.B. remembers (S.BiBBankStore). Plain frames only; nothing is
-- moved, and the slot buttons aren't touched: the glow is a frame of its own hung over them.
---------------------------------------------------------------------------
do
  local F = {}
  CS.find = F
  S.BiBFind = F
  local ROW, SOURCE = 26, "B.O.A.B."
  local box, rows, lines, offset = nil, {}, {}, 0
  local index, stale, known, ordered, asked = nil, true, {}, {}, {}
  local function query() return (win and win.search and win.search:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "") end
  local function num(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end
  local function realmOf(k) return k and k:match("^[^%-]+%-(.*)$") or "?" end

  -- one entry per item and place: { key, name, r = a record of it, n, free = how many of them can be mailed, who, where }
  local function put(by, list, r, where, who)
    local name = r.name
    if not name and r.link then name = r.link:match("|h%[(.-)%]|h"); r.name = name end
    if not name or name == "" then return end
    local key = (r.id or "?") .. ":" .. name
    local k = where .. "/" .. (who or "") .. "/" .. key
    local e = by[k]
    if not e then e = { key = key, name = name, low = name:lower(), r = r, n = 0, free = 0, where = where, who = who }; by[k] = e; list[#list + 1] = e end
    local n = r.count or 1
    e.n = e.n + n
    if not r.bound then e.free = e.free + n end
  end
  -- (what the game says about an item is asked for once)
  local FIELDS = { "name", "ilvl", "typ", "sub", "maxStack", "equipLoc", "price", "classID", "subID" }
  local function saved(it)
    local r = { id = it.id, link = it.link, count = it.count or 1, icon = it.icon, quality = it.q, bound = it.b }
    local k = it.link or it.id
    if not k then return r end
    local d = known[k]
    if not d then
      -- (not loaded yet: asked for three times at most, and the bags don't have to be laid out again for it)
      local was = missing
      if (asked[k] or 0) < 3 then
        asked[k] = (asked[k] or 0) + 1
        itemData(r)
        if not r.name then F.pending = true end
      end
      missing = was
      if r.name then known[k] = r end
    else for _, f in ipairs(FIELDS) do r[f] = d[f] end end
    r.quality = r.quality or 1
    r.quest = r.classID == 12
    return r
  end
  local function records(by, list, src, where, who)
    for _, bag in ipairs(type(src) == "table" and type(src.bags) == "table" and src.bags or {}) do
      if bag.bag ~= KEYRING_ID then for _, it in pairs(bag.items or {}) do if type(it) == "table" then put(by, list, saved(it), where, who) end end end
    end
  end
  local function build()
    local by, list = {}, {}
    local st, me = bankStore(), charKey()
    local mine = st.chars[me or ""]
    F.pending = nil
    F.left, F.noBank = 0, not (mine and mine.bags)
    for _, r in ipairs((S.BiBScan(true))) do if not r.empty then put(by, list, r, "bags", me) end end
    if mine then records(by, list, mine, "bank", me) end
    records(by, list, st.account, "bank", "account")
    -- your other characters: the same realm and the same ruleset
    local rules = S.BiBRulesOf(me, mine)
    for k, r in pairs(st.chars) do
      if k ~= me and type(r) == "table" and realmOf(k) == realmOf(me) and (r.inv or r.bags) then
        local theirs = S.BiBRulesOf(k, r)
        if theirs == rules then
          records(by, list, r.inv, "bags", k)
          records(by, list, r, "bank", k)
        elseif theirs == nil or rules == nil then F.left = F.left + 1 end
      end
    end
    index, stale = list, false
  end

  local function order(q)
    return function(a, b)
      local x, y = a.low:sub(1, #q) == q, b.low:sub(1, #q) == q
      if x ~= y then return x end
      if (a.r.quality or 1) ~= (b.r.quality or 1) then return (a.r.quality or 1) > (b.r.quality or 1) end
      if a.name ~= b.name then return a.name < b.name end
      if a.n ~= b.n then return a.n > b.n end
      if a.who ~= b.who then return (a.who or "") < (b.who or "") end
      return a.where < b.where
    end
  end
  local function ago1(e) local r = bankStore().chars[e.who]; r = r and (e.where == "bags" and r.inv or r); return r and r.at and S.BiBAgo(r.at) end
  -- the lines to show for what's typed
  local function collect(q)
    if stale or not index then build() end
    local bags, bank, others, rest, have = {}, {}, {}, {}, {}
    for _, e in ipairs(index) do
      local own1 = e.who == charKey() or e.who == "account"
      if (own1 and (e.where == "bags" or cfg().searchBank) or not own1 and cfg().searchAlts) and S.BiBMatches(e.r, q) then
        if e.who == charKey() or e.who == "account" then
          have[e.key] = true
          local t = e.where == "bags" and bags or bank
          t[#t + 1] = e
        else rest[#rest + 1] = e end
      end
    end
    local more = 0
    for _, e in ipairs(rest) do if F.all or cfg().searchAll or not have[e.key] then others[#others + 1] = e else more = more + 1 end end
    lines = {}
    local function part(title, l)
      if #l == 0 then return end
      table.sort(l, order(q))
      lines[#lines + 1] = { head = title }
      for _, e in ipairs(l) do lines[#lines + 1] = { e = e } end
    end
    part("In your bags", bags)
    part("In your bank", bank)
    part("On your other characters", others)
    if #lines == 0 then lines[1] = { note = cfg().searchAlts and "Nothing found on any of your characters." or "Nothing found." } end
    if more > 0 then lines[#lines + 1] = { more = "Show " .. more .. " more on your other characters" } end
    if F.noBank and cfg().searchBank then lines[#lines + 1] = { note = "Your bank isn't known yet: visit a banker once." } end
    if F.left > 0 and cfg().searchAlts then lines[#lines + 1] = { note = F.left .. (F.left == 1 and " character is" or " characters are") .. " left out until you log in on " .. (F.left == 1 and "it" or "them") .. " once." } end
    return bags, bank, others
  end

  -- the way to the nearest banker (EverArrow) ---------------------------------------------------------
  local function arrow() local e = rawget(_G, "EverArrow"); return type(e) == "table" and type(e.SetTarget) == "function" and type(e.Data) == "table" and e or nil end
  function F.guiding()
    local e = arrow()
    local t = e and e.Targets and e:Targets()
    t = type(t) == "table" and t[SOURCE]
    return t and not t.done and true or false
  end
  local function banker(e)
    local D = e.Data
    if not D:Load() then return nil, "EverArrow needs ForeverDB to find a bank." end
    local here = D:PlayerPos()
    if not here then return nil, "The game doesn't say where you are in here. Try again outside." end
    -- EyeKneed knows the bankers best (which of them you can use, how long the way is)
    local eye = rawget(_G, "EyeKneed")
    if type(eye) == "table" and eye.ready and type(eye.Catalog) == "table" and eye.Catalog.Get then
      local ok, l = pcall(function() if eye.Data and eye.Data.Load then eye.Data:Load() end return eye.Catalog:Get("bank").find(here) end)
      local c = ok and type(l) == "table" and l[1]
      if type(c) == "table" and type(c.pt) == "table" and c.id then return { id = c.id, name = c.name, pt = c.pt } end
    end
    local db, side = D.db, clean(UnitFactionGroup and (UnitFactionGroup("player")))
    side = side == "Alliance" and "A" or side == "Horde" and "H" or nil
    local best, bd, far = nil, nil, {}
    for id, s in pairs(type(db.nsvc) == "table" and db.nsvc or {}) do
      if type(s) == "string" and s:find("b", 1, true) and not (db.nevent and db.nevent[id]) then
        local f = D:Faction(id)
        if type(f) ~= "string" or not side or f:find(side, 1, true) then
          local n = D:NPC(id)
          for _, p in ipairs(D:Points("c" .. id)) do
            local c = { id = id, name = n and n[1] or "Banker", pt = p }
            if p.i == here.i then
              local d = D.Dist(here, p) + (D.CanWalk and not D.CanWalk(here, p) and 1e6 or 0) + (type(f) ~= "string" and 300 or 0)
              if not bd or d < bd then best, bd = c, d end
            else
              local near = false
              for _, o in ipairs(far) do if D.Dist(o.pt, p) < 300 then near = true break end end
              if not near then far[#far + 1] = c end
            end
          end
        end
      end
    end
    if not best then
      for _, c in ipairs(far) do                             -- (another continent: how long the trip takes)
        local ok, t = pcall(function() return e.Travel:Estimate(here, c.pt) end)
        t = ok and tonumber(t) or 1e9
        if not bd or t < bd then best, bd = c, t end
      end
    end
    return best, "No bank is known for you."
  end
  function F.stop() local e = arrow(); if e and e.ClearTarget and F.guiding() then pcall(e.ClearTarget, e, SOURCE) end end
  local told
  local function guide()
    local e = arrow()
    if not e then return end
    if F.guiding() then F.stop() return end
    local ok, b, why = pcall(banker, e)
    if not ok then b, why = nil, "EverArrow couldn't find a bank." end
    if not b then S:Print(why) return end
    -- (stopped or reached before: without this the same place again would stay finished)
    if e.ClearTarget then pcall(e.ClearTarget, e, SOURCE) end
    local pt = {}
    for k, v in pairs(b.pt) do pt[k] = v end
    local ok2, done, why2 = pcall(e.SetTarget, e, { source = SOURCE, pt = pt, title = "Bank: " .. b.name, key = "c" .. b.id, npcName = b.name,
      icon = "Interface\\Icons\\INV_Misc_Bag_07", priority = 80 })
    if ok2 and done then
      local ok3, now = pcall(function() return e:GetTarget() end)
      local other = ok3 and type(now) == "table" and now.source ~= SOURCE
      S:Print(other and "EverArrow leads you to the bank (" .. b.name .. ") after what it's leading you to now." or "EverArrow leads you to " .. b.name .. ".")
      if not told and e.RegisterCallback then                -- (stopped there, or you've arrived)
        told = true
        for _, w in ipairs({ "STOPPED", "ARRIVED", "TARGET_CHANGED" }) do pcall(e.RegisterCallback, e, w, function() F.refresh() end) end
      end
    else S:Print("EverArrow can't lead there" .. (type(why2) == "string" and ": " .. why2 or "") .. ".") end
  end
  function F.guide() guide(); F.refresh() end
  S:On("BANKFRAME_OPENED", function() F.stop(); F.refresh() end)
  S:On("BANKFRAME_CLOSED", function() F.refresh() end)

  -- an order for something another character has (AltOrders) ---------------------------------------------
  -- AltOrders.Fetch{ item, n, name, class } -> true / false, why: that character mails it to the one you're on
  local function alt() local a = rawget(_G, "AltOrders"); return type(a) == "table" and a or nil end
  -- how many of them aren't ordered yet
  local function open(e)
    local o = ordered[e.where .. "/" .. e.who .. "/" .. e.key]
    return math.max(0, e.free - (o and o.n == e.n and o.got or 0)), o and o.n == e.n and o.got or 0      -- (another number there by now: it counts anew)
  end
  function F.order(e, n)
    local a = alt()
    if not a or type(a.Fetch) ~= "function" then return end
    local left, got = open(e)
    if left < 1 then return end
    n = math.max(1, math.min(left, math.floor(tonumber(n) or left)))
    local r = bankStore().chars[e.who]
    local who = (S.Short and S.Short(e.who)) or e.who
    local ok, done, why = pcall(a.Fetch, { item = tonumber(e.r.id), n = n, name = who, class = r and r.class })
    if ok and done then
      ordered[e.where .. "/" .. e.who .. "/" .. e.key] = { n = e.n, got = got + n }
      S:Print("Ordered: " .. n .. " x " .. e.name .. " from " .. who .. ".")
    else S:Print("AltOrders didn't take the order" .. (ok and type(why) == "string" and ": " .. why or "") .. ".") end
    F.refresh()
  end

  -- showing where it is --------------------------------------------------------------------------------
  local glows, ng = {}, 0
  local fx
  local function litSlots()
    local out = {}
    for _, b in pairs(btns) do
      local r = b.rec
      if r and not r.empty and b:IsShown() and r.name and (r.id or "?") .. ":" .. r.name == F.lit then out[#out + 1] = b end
    end
    return out
  end
  -- called at the end of every layout / repaint (dimAll)
  function F.draw()
    for i = 1, ng do glows[i]:Hide() end
    ng = 0
    if not F.lit then return end
    for _, b in ipairs(litSlots()) do
      ng = ng + 1
      local g = glows[ng]
      if not g then
        g = CreateFrame("Frame", nil, win.content); glows[ng] = g
        g:EnableMouse(false)
        g.set = COL.glowSet(g)
      end
      g:SetParent(b:GetParent())                             -- (the active bar's tiles aren't in the scrolling part)
      g:SetFrameLevel(b:GetFrameLevel() + 6)
      g:ClearAllPoints(); g:SetAllPoints(b)
      g.set:Look("both", 8, b.bibRound or cfg().round, b:GetWidth() or cfg().size)
      local c = TH().gold
      g.set:Color(c[1], c[2], c[3], 1); g.set:SetShown(true)
      g:Show()
    end
  end
  function F.unlight() if F.lit then F.lit = nil; dimAll() end end
  function F.light(e)
    F.lit, F.litFor = e.key, 0
    if onlyBag ~= nil then onlyBag = nil end
    -- in a bag shown as a card: its slots
    for _, r in ipairs((S.BiBScan(true))) do
      if not r.empty and r.name and (r.id or "?") .. ":" .. r.name == e.key then
        local x = CS.boxFor(r)
        if x and CS.carded[x.id] then CS.open(x) end
      end
    end
    S:RefreshBiB(true)
    dimAll()
    -- down (or up) to the first one
    local top = win.content:GetTop()
    local y
    for _, b in ipairs(litSlots()) do
      local t = b:GetTop()
      if t and top and top - t > -1 and (not y or top - t < y) then y = top - t end
    end
    if y then
      local at, h, size = win.scroll:GetVerticalScroll() or 0, win.scroll:GetHeight() or 0, cfg().size
      if (y < at or y + size > at + h) then win.scroll:SetVerticalScroll(math.max(0, math.min(win.scrollMax or 0, y - h / 3))) end
    end
    if not fx then
      fx = CreateFrame("Frame", nil, win)
      fx:SetScript("OnUpdate", function(_, el)
        if not F.lit then return end
        F.litFor = F.litFor + el
        if F.litFor > (tonumber(cfg().searchGlow) or 10) then F.unlight() return end
        local a = 0.6 + 0.4 * math.sin(F.litFor * 6)
        for i = 1, ng do glows[i]:SetAlpha(a) end
      end)
    end
  end
  -- the bank window on that character's bank or bags, with everything else dimmed
  local function showBank(e)
    S:ShowBiBBank(e.where == "bags" and "bags:" .. e.who or e.who)
    local v = S.BiBBankView()
    local bx = S.BiBBankBoxOf(e.r)
    local tab = bx and bx.mode == "tab" and bx.id or "main"
    if v.tab ~= tab then v.tab = tab; S:RefreshBiBBank() end
    if bankWin and bankWin.search then
      bankWin.search:SetText(e.name)
      -- (the bank's search box is switched off: nothing there to empty, so it goes by itself)
      if cfg().bankSearch == false then
        F.shown = (F.shown or 0) + 1
        local n = F.shown
        C_Timer.After(tonumber(cfg().searchGlow) or 10, function() if n == F.shown and cfg().bankSearch == false then bankWin.search:SetText(""); if bankWin:IsShown() then S:RefreshBiBBank() end end end)
        S:RefreshBiBBank()
      end
    end
  end
  function F.pick(e)
    F.hide()
    if win and win.search then win.search:ClearFocus() end
    if e.where == "bags" and e.who == charKey() then F.light(e) else showBank(e) end
  end

  -- the list -------------------------------------------------------------------------------------------
  local function place(e)
    if e.who == "account" then return "Warband bank" end
    local own1 = e.who == charKey()
    if own1 then return e.where == "bank" and "|cff888888" .. (bankOpen and "bank" or "bank, " .. (ago1(e) or "")) .. "|r" or "" end
    local r = bankStore().chars[e.who]
    return "|cff" .. (S.ClassHex and S.ClassHex(r and r.class) or "ffffff") .. ((S.Short and S.Short(e.who)) or e.who) .. "|r |cff888888" .. (e.where == "bank" and "bank" or "bags") .. "|r"
  end
  -- what the button on its right does: text, function(shift), tip, off
  local function action(e)
    if e.who == charKey() or e.who == "account" then
      if e.where == "bank" and not bankOpen and cfg().searchGuide and arrow() then
        if F.guiding() then return "Stop", F.guide, "EverArrow stops leading you to the bank." end
        return "Guide me", F.guide, "EverArrow leads you to the nearest bank."
      end
      return
    end
    local a = cfg().searchOrder and alt()
    if not a then return end
    if e.free == 0 then return "Order", nil, "It's soulbound, so it can't be mailed to you.", true end
    if type(a.Fetch) ~= "function" then return "Order", nil, "Your AltOrders can't take this kind of order yet. It needs its next update.", true end
    local left, got = open(e)
    local single = tonumber(e.r.maxStack) == 1               -- (what doesn't stack isn't asked about)
    if left < 1 then return "Ordered", nil, "The order is in AltOrders: /ao", true end
    return "Order", function(shift)
      if shift or single or left == 1 then F.order(e) return end
      C_Timer.After(0, function() UI:Prompt("How many " .. e.name .. "? (up to " .. left .. ")", tostring(left), function(t) if tonumber(t) and tonumber(t) >= 1 then F.order(e, t) end end) end)
    end, (left == 1 and "AltOrders tells this character to mail it to you." or single and "AltOrders tells this character to mail you all " .. num(left) .. "." or "AltOrders tells this character to mail them to you. It asks how many. Shift-click: all " .. num(left) .. " at once.")
      .. (got > 0 and " " .. num(got) .. " ordered already." or "")
  end
  local function newRow(i)
    local b = CreateFrame("Button", nil, box)
    b:SetHeight(ROW); b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * ROW); b:SetPoint("RIGHT", -6, 0)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(20, 20); b.icon:SetPoint("LEFT", 3, 0); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.act = UI:Button(b, "", 70, 20, function() if b.go then b.go(IsShiftKeyDown and IsShiftKeyDown()) end end)
    b.act:SetPoint("RIGHT", -2, 0)
    b.act:HookScript("OnEnter", function(self)
      if not b.tip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(b.tip, 1, 1, 1, true); GameTooltip:Show()
    end)
    b.act:HookScript("OnLeave", function() GameTooltip:Hide() end)
    b.at = UI:Text(b, "", "small", "RIGHT"); b.at:SetWordWrap(false)
    b.name = UI:Text(b, "", "normal"); b.name:SetWordWrap(false)
    b.title = UI:Text(b, "", "small"); b.title:SetPoint("LEFT", 4, -3); b.title:SetPoint("RIGHT", -4, -3); b.title:SetWordWrap(false)
    b:SetScript("OnClick", function(self)
      local l = self.line
      if l and l.e then F.pick(l.e) elseif l and l.more then F.all = true; F.update() end
    end)
    b:SetScript("OnEnter", function(self)
      local e = self.line and self.line.e
      if not e or not e.r.link then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      pcall(GameTooltip.SetHyperlink, GameTooltip, e.r.link)
      GameTooltip:AddLine(e.where == "bags" and e.who == charKey() and "Click: light it up in your bags" or "Click: show where it is", 0.5, 0.9, 0.5)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = b
    return b
  end
  local function paintRows()
    local SHOW = math.max(3, math.min(20, math.floor(tonumber(cfg().searchRows) or 10)))
    offset = math.max(0, math.min(offset, #lines - SHOW))
    local th = TH()
    for i = 1, math.max(SHOW, #rows) do
      local l = i <= SHOW and lines[i + offset] or nil
      local b = l and (rows[i] or newRow(i)) or rows[i]
      if b then
        b.line, b.go, b.tip = l, nil, nil
        b:SetShown(l ~= nil)
        if l then
          local e = l.e
          b.icon:SetShown(e ~= nil); b.name:SetShown(e ~= nil); b.at:SetShown(e ~= nil); b.title:SetShown(e == nil); b.act:Hide()
          b:EnableMouse(e ~= nil or l.more ~= nil)
          b.hl:SetColorTexture(th.gold[1], th.gold[2], th.gold[3], 0.14)
          if e then
            b.icon:SetTexture(e.r.icon or QMARK)
            local text, go, tip, off = action(e)
            if text then
              b.go, b.tip = go, tip
              b.act:SetText(text); b.act:SetEnabled(not off); b.act:SetAlpha(off and 0.5 or 1); b.act:Show()
            end
            b.at:ClearAllPoints()
            if text then b.at:SetPoint("RIGHT", b.act, "LEFT", -6, 0) else b.at:SetPoint("RIGHT", -6, 0) end
            b.at:SetText(place(e))
            b.name:ClearAllPoints(); b.name:SetPoint("LEFT", 28, 0); b.name:SetPoint("RIGHT", b.at, "LEFT", -6, 0)
            local r, g, bl = qColor(e.r.quality or 1)
            b.name:SetTextColor(own.Ink(r or 1, g or 1, bl or 1))
            b.name:SetText(own.InkText(e.n > 1 and "|cffffffff" .. num(e.n) .. "|r  " or "") .. e.name)
          else
            b.title:SetText(l.head or l.more or l.note)
            if l.note then b.title:SetTextColor(0.55, 0.55, 0.55) else b.title:SetTextColor(th.gold[1], th.gold[2], th.gold[3]) end
          end
        end
      end
    end
    local n = math.min(SHOW, #lines)
    box.more:SetShown(#lines > SHOW)
    if #lines > SHOW then box.more:SetText((offset + 1) .. " to " .. (offset + n) .. " of " .. #lines .. ", scroll for more") end
    box:SetHeight(n * ROW + 12 + (#lines > SHOW and 16 or 0))
  end
  local function make()
    box = CreateFrame("Frame", nil, win, BackdropTemplateMixin and "BackdropTemplate" or nil)
    box:SetFrameStrata("DIALOG"); box:SetClampedToScreen(true); box:EnableMouse(true); box:EnableMouseWheel(true); box:Hide()
    UI:Skin(box, function(self, th) UI.Flat(self, th.bg, 0.98, th.edge, 1) end)
    box.more = UI:Text(box, "", "small", "CENTER"); box.more:SetPoint("BOTTOM", 0, 6); box.more:SetTextColor(0.55, 0.55, 0.55)
    box:SetScript("OnMouseWheel", function(_, d) offset = offset - d * 3; paintRows() end)
    -- a click anywhere else puts it away; what you typed stays
    pcall(box.RegisterEvent, box, "GLOBAL_MOUSE_DOWN")
    box:SetScript("OnEvent", function(self) if self:IsShown() and not self:IsMouseOver() and not win.search:IsMouseOver() then F.hide() end end)
    F.box, F.rows = box, rows
  end
  function F.hide() if box then box:Hide() end end
  -- a box that's switched off: what was typed in it goes
  function F.clear(bags, theBank)
    if bags and win and win.search then win.search:SetText(""); F.hide() end
    if theBank and bankWin and bankWin.search then bankWin.search:SetText("") end
  end
  function F.update()
    local q = query()
    if #q < (tonumber(cfg().searchFrom) or 2) or not cfg().search or cfg().findList == false or not win:IsShown() then F.hide() return end
    if not box then make() end
    if not box:IsShown() then stale = true end               -- (opened again: with what's there now)
    collect(q)
    box:ClearAllPoints(); box:SetPoint("TOPLEFT", win.search, "BOTTOMLEFT", 0, -3)
    box:SetWidth(math.max(360, win.search:GetWidth() or 0))
    box:Show()
    paintRows()
  end
  -- something changed while it's open
  local waiting
  function F.refresh()
    if waiting or not (box and box:IsShown()) then return end
    waiting = true
    C_Timer.After(0.3, function() waiting = nil; if box:IsShown() then stale = true; F.update() end end)
  end
  for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED" }) do S:On(ev, function() F.refresh() end) end
  S:On("GET_ITEM_INFO_RECEIVED", function() if F.pending then F.refresh() end end)

  -- the search box
  function F.attach()
    local typed
    win.search:HookScript("OnTextChanged", function(self, byHand)
      if byHand and cfg().searchBoth and cfg().bankSearch and bankWin and bankWin:IsShown() and bankWin.search:GetText() ~= self:GetText() then bankWin.search:SetText(self:GetText()) end
      F.unlight(); F.all, offset = nil, 0
      if query() == "" then F.hide() return end
      if typed then return end                               -- (a fast typist: once for a few letters)
      typed = true
      C_Timer.After(0.12, function() typed = nil; if win.search:HasFocus() or F.box and F.box:IsShown() then F.update() end end)
    end)
    win:HookScript("OnHide", function() F.hide(); F.unlight() end)
    win.search:HookScript("OnEditFocusGained", function() F.unlight(); F.update() end)
    win.search:HookScript("OnMouseDown", function() if win.search:HasFocus() then F.update() end end)
    win.search:HookScript("OnEscapePressed", function() F.hide() end)
    win.search:HookScript("OnEnterPressed", function()
      if query() == "" or cfg().findList == false then return end
      F.update()
      if not (box and box:IsShown()) then return end
      for _, l in ipairs(lines) do if l.e then F.pick(l.e) return end end
    end)
  end
end

-- guild view: only guild banks (the one you're looking at, your own guild, every guild
-- bank remembered from a vault visit)
local function guildMenu(self)
  local st = bankStore()
  local cur = bankView and bankView:sub(7) or ""
  local mine = guildName()
  local names, seen = {}, {}
  for g in pairs(st.guilds) do names[#names + 1] = g; seen[g] = true end
  if mine and not seen[mine] then names[#names + 1] = mine end
  table.sort(names)
  local items = { { text = "Whose guild bank?", title = true } }
  for _, g in ipairs(names) do
    local rec = st.guilds[g]
    local key = "guild:" .. g
    items[#items + 1] = { text = "|cff40ff40" .. g .. "|r" .. (g == mine and "  (your guild)" or "") .. "  |cff888888" .. (rec and ago(rec.at) or "not seen yet") .. "|r",
      checked = cur == g, func = function() bankView = key; S:RefreshBiBBank() end }
  end
  if #names == 0 then items[#items + 1] = { text = "|cff888888No guild bank seen yet - open a guild vault.|r", title = true } end
  if st.guilds[cur] then
    items[#items + 1] = { text = "Forget this guild bank...", func = function()
      C_Timer.After(0, function()
        UI:Confirm("Forget what B.O.A.B. remembered of " .. cur .. "'s guild bank?\n(It's remembered again next time the guild vault is opened.)", function()
          st.guilds[cur] = nil; S:RefreshBiBBank()
        end, "Forget")
      end)
    end }
  end
  items[#items + 1] = { text = "Your own bank", func = function() bankView = nil; S:RefreshBiBBank() end }
  UI:Menu(self, items)
end

local function charMenu(self)
  if type(bankView) == "string" and bankView:find("^guild:") then guildMenu(self) return end
  local st = bankStore()
  local keys = {}
  local me = charKey()
  for k, r in pairs(st.chars) do if r.bags or k == me then keys[#keys + 1] = k end end
  table.sort(keys, function(a, b) return a < b end)
  local items = { { text = "Whose bank?", title = true } }
  for _, k in ipairs(keys) do
    local r = st.chars[k]
    items[#items + 1] = { text = whoLabel(k) .. (k == me and "  (you)" or "") .. "  |cff888888" .. (r.bags and ago(r.at) or "not seen yet") .. "|r", checked = (bankView or me) == k,
      func = function() bankView = (k ~= me) and k or nil; S:RefreshBiBBank() end }
  end
  if st.account then
    items[#items + 1] = { text = "Warband bank  |cff888888" .. ago(st.account.at) .. "|r", checked = bankView == "account",
      func = function() bankView = "account"; S:RefreshBiBBank() end }
  end
  if #keys == 0 and not st.account then items[#items + 1] = { text = "|cff888888No bank seen yet - visit a banker.|r", title = true } end
  local who = bankView or me
  local isGuild = type(who) == "string" and who:find("^guild:") ~= nil
  if who and ((who == "account" and st.account) or (isGuild and st.guilds[who:sub(7)]) or (st.chars[who] and st.chars[who].bags)) then
    items[#items + 1] = { text = "Forget this bank...", func = function()
      C_Timer.After(0, function()
        UI:Confirm("Forget what B.O.A.B. remembered of " .. (who == "account" and "the warband bank" or isGuild and (who:sub(7) .. "'s guild bank") or (S.Short(who) .. "'s bank")) .. "?\n(It's remembered again next time that bank is opened.)", function()
          if who == "account" then st.account = nil elseif isGuild then st.guilds[who:sub(7)] = nil else st.chars[who].bags = nil; st.chars[who].at = nil end
          bankView = nil; S:RefreshBiBBank()
        end, "Forget")
      end)
    end }
  end
  UI:Menu(self, items)
end

-- Window titles you can rename: a pencil right of the title opens a box; empty = default.
-- cfg().titles = { bags = "...", bank = "...", guild = { [guild name] = "..." } }
function S.BiBTitles()
  local c = cfg()
  c.titles = type(c.titles) == "table" and c.titles or {}
  c.titles.guild = type(c.titles.guild) == "table" and c.titles.guild or {}
  return c.titles
end
function S.BiBAddTitleEdit(f, onClick)
  local b = CreateFrame("Button", nil, f)
  b:SetSize(16, 16)
  b:SetPoint("LEFT", f.title, "RIGHT", 6, 0)
  b:SetFrameLevel(f:GetFrameLevel() + 5)
  b.icon = UI:Icon(b, "edit", 12); b.icon:SetPoint("CENTER")
  UI:Skin(b, function(self, th) self.icon:SetVertexColor(th.muted[1], th.muted[2], th.muted[3], 1) end)
  b:SetScript("OnEnter", function(self)
    local g = TH().gold; self.icon:SetVertexColor(g[1], g[2], g[3], 1)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine("Rename this window"); GameTooltip:AddLine("|cff888888Leave it empty to go back to the usual name.|r"); GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) local m = TH().muted; self.icon:SetVertexColor(m[1], m[2], m[3], 1); GameTooltip:Hide() end)
  b:SetScript("OnClick", function() if onClick then onClick() end end)
  f.titleEdit = b
  return b
end
function S.BiBAskTitle(current, onSet)
  UI:Prompt("Name this window (leave it empty for the usual name):", current or "", function(t)
    t = (t or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #t > 40 then t = t:sub(1, 40) end
    onSet(t ~= "" and t or nil)
  end)
end

local function buildBank()
  bankWin = UI:Window("CC_BiBBank", "Your bank", 420, 300, { header = HEAD })
  bankWin:SetFrameStrata("MEDIUM")
  bankWin.setBtn = bankWin:HeaderButton("settings", "Settings", "They slide out of the side of your bank. Click again to put them away.", function() S:ToggleBiBOptions(bankWin, "Bank") end)
  bankWin:HeaderButton("roster", "Whose bank?", "Pick another character (or the warband bank). Every character's bank is remembered after you open it once.", function(self) charMenu(self) end)
  -- on / off, like "Your bags" in the bag window (rev 40; it used to open your bags)
  bankWin.bagsBtn = bankWin:HeaderButton("bag", "Bank bags", "Show the bags in your bank along the top, at a banker: add, swap or take out bags, buy the next slot - hover one to light up what's in it.", function()
    local c = cfg()
    local here = bankOpen and (bankView or charKey()) == charKey()
    if here and bankWin.unopened then S:Print("Open your bank first: click the + at the top left.") return end
    c.bankBagRow = c.bankBagRow == false
    if not here or combat() then
      S:Print("Your bank's bags " .. (c.bankBagRow and "will show" or "will be hidden") .. (here and " after the fight." or " at a banker."))
    end
    S:RefreshBiBBank()
  end)
  bankWin:HeaderButton("box", "Boxes", "Make your own boxes (sets, mats, collectables...) - shown as a bordered box in the bank or on a tab of their own. Right-click an item to put it in one.", function(self) boxesMenu(self) end)
  bankWin:HeaderButton("sort", "Sort the bank", "How the bank view is sorted and grouped (separate from your bags; the guild bank has its own).", function(self) bankSortMenu(self) end)
  bankWin.logBtn = bankWin:HeaderButton("book", "Guild bank log", "Who put in and took out what (and the gold log), from your last visit to the guild vault.", function()
    if S.ToggleBiBGuildLog then S:ToggleBiBGuildLog() end
  end)
  bankWin.logBtn:Hide()
  S.BiBAddTitleEdit(bankWin, function()
    local who = bankView or charKey()
    local titles = S.BiBTitles()
    if type(who) == "string" and who:find("^guild:") then
      local g = who:sub(7)
      S.BiBAskTitle(titles.guild[g] or bankWin.title:GetText(), function(t) titles.guild[g] = t; S:RefreshBiBBank() end)
    else
      S.BiBAskTitle(titles.bank or bankWin.title:GetText(), function(t) titles.bank = t; S:RefreshBiBBank() end)
    end
  end)
  bankWin.search = UI:Edit(bankWin, 200, 20, "Search the bank  (name, type, epic, ilvl>100...)")
  bankWin.search:SetPoint("TOPLEFT", 10, -(HEAD + 6)); bankWin.search:SetPoint("RIGHT", -10, 0)
  bankWin.search:HookScript("OnTextChanged", function()
    for _, b in ipairs(bankBtns) do if b.rec then CS.shade(b.dim, not bankMatch(b.rec)) end end
    for _, b in pairs(liveBtns) do if b.rec and b:IsShown() then CS.shade(b.bibDim, (not b.rec.empty) and not bankMatch(b.rec)) end end
  end)
  bankWin.search:HookScript("OnTextChanged", function(self, typed)
    if typed and cfg().searchBoth and cfg().search and win and win:IsShown() and win.search:GetText() ~= self:GetText() then win.search:SetText(self:GetText()) end
  end)
  -- at the banker: bring the game's own bank window back for this visit (buying slots, bank bags...)
  bankWin.gameBtn = UI:Button(bankWin, "Game's bank", 90, 18, function() if S.BiBUseGameBank then S.BiBUseGameBank() end end,
    "Show the game's own bank window for this visit - if you ever need something B.O.A.B.'s doesn't have. B.O.A.B.'s window comes back next time.")
  bankWin.gameBtn:SetPoint("BOTTOMRIGHT", -24, 4); bankWin.gameBtn:Hide()
  -- tracked items strip (above the footer)
  local tk = CreateFrame("Frame", nil, bankWin)
  tk:SetPoint("BOTTOMLEFT", 10, FOOT + 2); tk:SetPoint("BOTTOMRIGHT", -10, FOOT + 2); tk:SetHeight(1)
  tk.line = tk:CreateTexture(nil, "ARTWORK"); tk.line:SetPoint("TOPLEFT"); tk.line:SetPoint("TOPRIGHT"); tk.line:SetHeight(1)
  UI:Skin(tk.line, function(self, th) self:SetColorTexture(th.edge[1], th.edge[2], th.edge[3], 1) end)
  tk:EnableMouse(true)
  tk:SetScript("OnReceiveDrag", function() dropTrack() end)
  tk:SetScript("OnMouseUp", function() if dragId() then dropTrack() end end)
  tk.hint = UI:Text(tk, "", "small", "LEFT"); tk.hint:SetPoint("LEFT", 2, -1); tk.hint:SetPoint("RIGHT", -2, -1)
  if tk.hint.SetWordWrap then tk.hint:SetWordWrap(false) end
  tk.hint:SetTextColor(0.55, 0.55, 0.55); tk.hint:Hide()
  local hb = CreateFrame("Button", nil, tk)
  hb:SetAllPoints(); hb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  hb:SetScript("OnReceiveDrag", function() dropTrack() end)
  hb:SetScript("OnClick", function(self, btn)
    if dragId() then dropTrack() return end
    if btn ~= "RightButton" then return end
    UI:Menu(self, { { text = "Tracked items", title = true },
      { text = "Hide this hint", tip = "Tracked items still show here once you track one.", func = function() cfg().trackHint = false; S:RefreshBiBBank() end } })
  end)
  hb:Hide(); tk.hintBtn = hb
  tk:Hide()
  bankWin.track = tk
  -- drop strip: track a dragged item
  local tc = CreateFrame("Button", nil, bankWin)
  tc:SetFrameLevel(bankWin:GetFrameLevel() + 30)
  tc.fill = tc:CreateTexture(nil, "OVERLAY"); tc.fill:SetAllPoints(); tc.fill:SetColorTexture(0.3, 0.6, 1, 0.25)
  tc.text = UI:Text(tc, "Drop here to track how many you have", "small", "CENTER"); tc.text:SetPoint("CENTER")
  tc:RegisterForClicks("LeftButtonUp")
  tc:SetScript("OnReceiveDrag", function() dropTrack() end)
  tc:SetScript("OnClick", function() dropTrack() end)
  tc:Hide()
  bankWin.trackCatch = tc
  -- resize from the bottom-right corner (the columns follow the width)
  bankWin:SetResizable(true)
  if bankWin.SetResizeBounds then bankWin:SetResizeBounds(250, 200, 1800, 1300) elseif bankWin.SetMinResize then bankWin:SetMinResize(250, 200) end
  local grip = CreateFrame("Button", nil, bankWin)
  grip:SetSize(16, 16); grip:SetPoint("BOTTOMRIGHT", -3, 3)
  grip:SetFrameLevel(bankWin:GetFrameLevel() + 35)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:RegisterForClicks("RightButtonUp")
  grip:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine("Drag to resize")
    GameTooltip:AddLine("|cff888888Right-click: fit the window to the bank again|r"); GameTooltip:Show()
  end)
  grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
  grip:SetScript("OnMouseDown", function(_, btn)
    if btn ~= "LeftButton" or (cfg().lock) then return end
    bankWin.sizing = true
    bankWin:StartSizing("BOTTOMRIGHT")
  end)
  grip:SetScript("OnMouseUp", function()
    if not bankWin.sizing then return end
    bankWin:StopMovingOrSizing()
    bankWin.sizing = false
    cfg().bankSize = { math.floor(bankWin:GetWidth() + 0.5), math.floor(bankWin:GetHeight() + 0.5) }
    local l, t = bankWin:GetLeft(), bankWin:GetTop()
    if l and t then cfg().bankAt = { l, t }; bankWin:ClearAllPoints(); bankWin:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t) end
    S:RefreshBiBBank()
  end)
  grip:SetScript("OnClick", function() cfg().bankSize = nil; S:RefreshBiBBank() end)
  bankWin.grip = grip
  bankWin:HookScript("OnSizeChanged", function()
    if bankWin.sizing and not bankWin.sizePending then
      bankWin.sizePending = true
      C_Timer.After(0.05, function() bankWin.sizePending = false; if bankWin:IsShown() then S:RefreshBiBBank() end end)
    end
  end)
  -- drop strip along the bottom: take a dragged item out of its box
  local oc = CreateFrame("Button", nil, bankWin)
  oc:SetPoint("BOTTOMLEFT", 6, 4); oc:SetPoint("BOTTOMRIGHT", -6, 4); oc:SetHeight(FOOT)
  oc:SetFrameLevel(bankWin:GetFrameLevel() + 30)
  oc.fill = oc:CreateTexture(nil, "OVERLAY"); oc.fill:SetAllPoints(); oc.fill:SetColorTexture(0.9, 0.3, 0.25, 0.25)
  oc.text = UI:Text(oc, "Drop here to take it out of its box", "small", "CENTER"); oc.text:SetPoint("CENTER")
  oc:RegisterForClicks("LeftButtonUp")
  oc:SetScript("OnReceiveDrag", function() dropInto(nil, true) end)
  oc:SetScript("OnClick", function() dropInto(nil, true) end)
  oc:Hide()
  bankWin.outCatch = oc
  -- watch the cursor: an item picked up lights up the boxes and tabs
  local acc = 0
  bankWin:HookScript("OnUpdate", function(_, el)
    if bankWin.names and bankWin.names[1] then S.BiBFadeNames(bankWin.child, bankWin.scroll, bankWin.names, bankWin.nameAlpha, el) end
    acc = acc + el
    if acc < 0.08 then return end
    acc = 0
    updateDrag()
  end)
  bankWin.scroll = CreateFrame("ScrollFrame", nil, bankWin)
  bankWin.scroll:SetPoint("TOPLEFT", cfg().pad + 3, -(HEAD + CS.bankRow() + 10)); bankWin.scroll:SetPoint("BOTTOMRIGHT", -(cfg().pad + 3), FOOT + 4)
  bankWin.child = CreateFrame("Frame", nil, bankWin.scroll); bankWin.child:SetSize(1, 1)
  bankWin.scroll:SetScrollChild(bankWin.child)
  bankWin.scroll:EnableMouseWheel(true)
  bankWin.scroll:SetScript("OnMouseWheel", function(self, d)
    local val = math.max(0, math.min(bankWin.scrollMax or 0, self:GetVerticalScroll() - d * (cfg().size + cfg().spacing) * 2))
    self:SetVerticalScroll(val)
  end)
  bankWin.empty = UI:Text(bankWin, "", "small", "CENTER"); bankWin.empty:SetPoint("CENTER", 0, -10); bankWin.empty:SetWidth(360)
  bankWin.foot = UI:Text(bankWin, "", "small"); bankWin.foot:SetPoint("BOTTOMLEFT", 12, 8)
  bankWin.gold = UI:Text(bankWin, "", "small", "RIGHT"); bankWin.gold:SetPoint("BOTTOMRIGHT", -24, 8)
  local at = cfg().bankAt
  bankWin:ClearAllPoints()
  if type(at) == "table" and at[1] then bankWin:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1], at[2])
  else bankWin:SetPoint("CENTER", -200, 60) end
  bankWin:SetScript("OnDragStart", function(self) if not cfg().lock then self:StartMoving() end end)
  bankWin:HookScript("OnDragStop", function(self)
    local l, t = self:GetLeft(), self:GetTop(); if l and t then cfg().bankAt = { l, t } end
  end)
  bankWin:HookScript("OnShow", function() S:RefreshBiBBank() end)
  bankWin:HookScript("OnHide", function()
    if not cfg().searchKeep or cfg().bankSearch == false then bankWin.search:SetText("") end
    bankWin.search:ClearFocus(); bankView = nil
    if bankWin.sizing then bankWin:StopMovingOrSizing(); bankWin.sizing = false end
    endDrag()
    if tabDrag then tabDrag:SetAlpha(1); tabDrag = nil; if tabMarker then tabMarker:Hide() end end
    -- closing BiB's bank at the banker ends the visit, like closing the game's bank
    if bankOpen and S.BiBBankTakingOver and S.BiBBankTakingOver() and S.BiBEndBankVisit then S.BiBEndBankVisit() end
  end)
end

---------------------------------------------------------------------------
-- At the banker: BiB's bank window instead of the game's. The game's BankFrame is
-- parked under a hidden frame BEFORE the bank opens (hiding it while it's showing
-- would end the visit), so it "opens" without ever being seen.
---------------------------------------------------------------------------
local bankPark = CreateFrame("Frame"); bankPark:Hide()
local gameBankThisVisit = false
local bankAutoOpened = false
local function takingOver() return S.db ~= nil and S:BiBIsOn() and cfg().bankWindow ~= false and not gameBankThisVisit end
-- End the visit to the banker (BiB's bank window was closed). The old CloseBankFrame() is
-- gone on this client, so rev 4-25 did nothing here and the bank stayed connected - items
-- you right-clicked still went into the bank - until you walked away. Close it every way
-- the client offers: hide the game's (parked, never seen) bank frame, whose own OnHide
-- ends the interaction, then tell the bank and the interaction manager directly.
local endingVisit = false
local function endBankVisit()
  if endingVisit then return end
  endingVisit = true
  local f = _G.BankFrame
  if f and f.IsShown and f:IsShown() then
    if HideUIPanel and not combat() then pcall(HideUIPanel, f) end      -- (in a fight it only makes the game complain)
    if f:IsShown() then pcall(f.Hide, f) end
  end
  if C_Bank and C_Bank.CloseBankFrame then pcall(C_Bank.CloseBankFrame) end
  if CloseBankFrame then pcall(CloseBankFrame) end
  local PIT = Enum and Enum.PlayerInteractionType
  local PIM = C_PlayerInteractionManager
  if PIM and PIM.ClearInteraction and PIT then
    if PIT.Banker then pcall(PIM.ClearInteraction, PIT.Banker) end
    if PIT.AccountBanker then pcall(PIM.ClearInteraction, PIT.AccountBanker) end
  end
  endingVisit = false
end
S.BiBEndBankVisit = endBankVisit
S.BiBBankTakingOver = takingOver
local function applyTakeover()
  local f = _G.BankFrame
  if not f or not f.SetParent or combat() then return end
  if takingOver() then
    if f:GetParent() ~= bankPark and not f:IsVisible() then f:SetParent(bankPark) end
  elseif f:GetParent() == bankPark then
    f:SetParent(UIParent)
  end
end
S.BiBApplyBankTakeover = applyTakeover
S.BiBUseGameBank = function()
  gameBankThisVisit = true
  applyTakeover()
  local f = _G.BankFrame
  if f and bankOpen and not f:IsShown() and ShowUIPanel then pcall(ShowUIPanel, f) end
  if bankWin then bankAutoOpened = false; bankWin:Hide() end   -- (taking over is off now, so this doesn't end the visit)
end
S.BiBBankArrived = function()
  applyTakeover()
  if takingOver() then
    bankView = nil
    if not (bankWin and bankWin:IsShown()) then bankAutoOpened = true end
    S:ShowBiBBank()
  elseif bankWin and bankWin:IsShown() then S:RefreshBiBBank() end
end
S.BiBBankLeft = function()
  gameBankThisVisit = false
  if bankWin and bankWin:IsShown() then
    if bankAutoOpened then bankWin:Hide() else S:RefreshBiBBank() end
  end
  bankAutoOpened = false
  C_Timer.After(0, applyTakeover)
end
S:Listen("LOGIN", function() applyTakeover() end)
S:On("PLAYER_REGEN_ENABLED", function()
  applyTakeover()
  if bankWin and bankWin.combatPending then bankWin.combatPending = false; if bankWin:IsShown() then S:RefreshBiBBank() end end
end)
-- live bank: redraw quickly when things move, lock (picked up) or cool down
local livePending = false
local function liveSoon()
  if not (bankOpen and bankWin and bankWin:IsShown()) or livePending then return end
  livePending = true
  C_Timer.After(0.05, function() livePending = false; if bankWin:IsShown() then S:RefreshBiBBank() end end)
end
for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED", "PLAYERREAGENTBANKSLOTS_CHANGED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYERBANKBAGSLOTS_CHANGED", "PLAYER_MONEY" }) do
  S:On(ev, liveSoon)
end
-- a bag put in or taken out, or a slot bought: its slots can come a moment later
for _, ev in ipairs({ "BAG_CONTAINER_UPDATE", "BANK_TABS_CHANGED" }) do
  S:On(ev, function()
    if not bankOpen then return end
    liveSoon(); C_Timer.After(0.6, function() liveSoon(); recordSoon() end); C_Timer.After(2, liveSoon); C_Timer.After(5, liveSoon)
  end)
end

-- Guild bank log window: item moves (per tab or all tabs) and the gold log
local logWin
local LOG_ROWS_MAX = 300
local function coins(m) return S.BiBMoney(m or 0) end
local function logLine(e, tabNames)
  local who = e.who or "Someone"
  local t = e.t or ""
  if e.money then
    if t == "deposit" then return who .. " deposited " .. coins(e.money) end
    if t == "withdraw" then return who .. " withdrew " .. coins(e.money) end
    if t == "repair" then return who .. " withdrew " .. coins(e.money) .. " for repairs" end
    if t == "withdrawForTab" then return who .. " withdrew " .. coins(e.money) .. " to buy a tab" end
    if t == "buyTab" then return who .. " bought a bank tab for " .. coins(e.money) end
    if t == "depositSummary" then return "Gold from guild members' sales: " .. coins(e.money) end
    return who .. " " .. t .. " " .. coins(e.money)
  end
  local item = (e.link or "an item") .. ((e.n or 1) > 1 and (" x" .. e.n) or "")
  if t == "deposit" then return who .. " deposited " .. item end
  if t == "withdraw" then return who .. " withdrew " .. item end
  if t == "move" then
    return who .. " moved " .. item .. " from " .. (tabNames[e.from] or ("tab " .. tostring(e.from))) .. " to " .. (tabNames[e.to] or ("tab " .. tostring(e.to)))
  end
  return who .. " " .. t .. " " .. item
end
local function logEntries(g, which)
  local out, tabNames = {}, {}
  for _, b in ipairs(g.bags or {}) do tabNames[b.bag] = b.name end
  local log = g.log or {}
  if which == "money" then
    for _, e in ipairs(log.money or {}) do out[#out + 1] = e end
  else
    for tab, list in pairs(log.tabs or {}) do
      if which == "all" or which == tab then
        for _, e in ipairs(list) do out[#out + 1] = setmetatable({ tab = tab }, { __index = e }) end      -- (the saved ones stay as they are)
      end
    end
  end
  -- newest first (the game numbers each tab's log oldest -> newest)
  table.sort(out, function(a, b)
    if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) > (b.at or 0) end
    if (a.tab or 0) ~= (b.tab or 0) then return (a.tab or 0) < (b.tab or 0) end
    return (a.i or 0) > (b.i or 0)
  end)
  return out, tabNames, log.at
end
S.BiBGuildLogEntries = logEntries
local function refreshLog()
  if not (logWin and logWin:IsShown()) then return end
  local key = (type(bankView) == "string" and bankView:find("^guild:")) and bankView:sub(7) or guildName()
  local g = key and bankStore().guilds[key]
  local which = logWin.which or "all"
  logWin.title:SetText((key or "Guild") .. " - bank log")
  if not g or not g.log then
    for _, r in ipairs(logWin.rows) do r:Hide() end
    logWin.empty:SetText(g and "|cff888888No log yet - open the guild vault (the game sends the log while you're there).|r"
      or "|cff888888B.O.A.B. hasn't seen this guild bank yet.|r")
    logWin.empty:Show(); logWin.foot:SetText(""); logWin.child:SetHeight(1)
    logWin.whichBtn:SetText("Show: All tabs")
    return
  end
  local list, tabNames, at = logEntries(g, which)
  logWin.whichBtn:SetText("Show: " .. ((which == "all" and "All tabs") or (which == "money" and "Gold") or (tabNames[which] or ("Tab " .. tostring(which)))))
  local y = 0
  local w = logWin.scroll:GetWidth() or 420
  for i = 1, math.min(#list, LOG_ROWS_MAX) do
    local e = list[i]
    local r = logWin.rows[i]
    if not r then
      r = CreateFrame("Button", nil, logWin.child)
      r.text = UI:Text(r, "", "small"); r.text:SetPoint("TOPLEFT", 4, -3); r.text:SetJustifyH("LEFT")
      r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06)
      r:SetScript("OnEnter", function(self)
        if self.link then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetHyperlink, GameTooltip, self.link); GameTooltip:Show() end
      end)
      r:SetScript("OnLeave", function() GameTooltip:Hide() end)
      r:SetScript("OnClick", function(self)
        if self.link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) end
      end)
      logWin.rows[i] = r
    end
    local tabTag = (which == "all" and e.tab) and ("|cff666666[" .. (tabNames[e.tab] or ("Tab " .. e.tab)) .. "]|r ") or ""
    r.text:SetWidth(w - 8)
    r.text:SetText("|cff888888" .. ago(e.at) .. "|r  " .. tabTag .. logLine(e, tabNames))
    local h = math.max(18, (r.text:GetStringHeight() or 12) + 6)
    r:SetHeight(h); r:SetWidth(w)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", logWin.child, "TOPLEFT", 0, -y)
    r.link = e.link
    r:Show()
    y = y + h
  end
  for i = math.min(#list, LOG_ROWS_MAX) + 1, #logWin.rows do logWin.rows[i]:Hide() end
  logWin.child:SetSize(w, math.max(1, y))
  logWin.scrollMax = math.max(0, y - (logWin.scroll:GetHeight() or 300))
  logWin.scroll:SetVerticalScroll(math.min(logWin.scroll:GetVerticalScroll(), logWin.scrollMax))
  logWin.empty:SetShown(#list == 0)
  logWin.empty:SetText("|cff888888Nothing in this log.|r")
  logWin.foot:SetText("|cff888888" .. #list .. " entr" .. (#list == 1 and "y" or "ies") .. " - log from " .. ago(at) .. " (times are rounded to the hour)|r")
end
S.BiBRefreshGuildLog = refreshLog
local function logMenu(anchor)
  local key = (type(bankView) == "string" and bankView:find("^guild:")) and bankView:sub(7) or guildName()
  local g = key and bankStore().guilds[key]
  local items = { { text = "Show", title = true },
    { text = "All tabs", checked = (logWin.which or "all") == "all", func = function() logWin.which = "all"; refreshLog() end } }
  for _, b in ipairs(g and g.bags or {}) do
    items[#items + 1] = { text = b.name or ("Tab " .. b.bag), checked = logWin.which == b.bag, func = function() logWin.which = b.bag; refreshLog() end }
  end
  items[#items + 1] = { text = "Gold", checked = logWin.which == "money", func = function() logWin.which = "money"; refreshLog() end }
  UI:Menu(anchor, items)
end
function S:ToggleBiBGuildLog()
  if logWin and logWin:IsShown() then logWin:Hide() return end
  if not logWin then
    logWin = UI:Window("CC_BiBGuildLog", "Guild bank log", 460, 420)
    logWin:SetFrameStrata("HIGH")
    logWin.rows = {}
    logWin.whichBtn = UI:Button(logWin, "Show: All tabs", 160, 20, function(self) logMenu(self) end, "Pick a tab, all tabs, or the gold log.")
    logWin.whichBtn:SetPoint("TOPLEFT", 12, -36)
    logWin.scroll = CreateFrame("ScrollFrame", nil, logWin)
    logWin.scroll:SetPoint("TOPLEFT", 12, -62); logWin.scroll:SetPoint("BOTTOMRIGHT", -12, 30)
    logWin.child = CreateFrame("Frame", nil, logWin.scroll); logWin.child:SetSize(1, 1)
    logWin.scroll:SetScrollChild(logWin.child)
    logWin.scroll:EnableMouseWheel(true)
    logWin.scroll:SetScript("OnMouseWheel", function(self, d)
      self:SetVerticalScroll(math.max(0, math.min(logWin.scrollMax or 0, self:GetVerticalScroll() - d * 40)))
    end)
    logWin.empty = UI:Text(logWin, "", "small", "CENTER"); logWin.empty:SetPoint("CENTER", 0, 0); logWin.empty:SetWidth(400)
    logWin.foot = UI:Text(logWin, "", "small"); logWin.foot:SetPoint("BOTTOMLEFT", 12, 10)
    logWin:ClearAllPoints()
    if bankWin and bankWin:IsShown() then logWin:SetPoint("TOPLEFT", bankWin, "TOPRIGHT", 8, 0) else logWin:SetPoint("CENTER") end
  end
  logWin:Show(); logWin:Raise()
  refreshLog()
end
S:AddCommand("glog", "", "B.O.A.B.: the guild bank log (from your last visit to the guild vault)", function() S:ToggleBiBGuildLog() end)

function S:ShowBiBBank(who)
  if not S.db then return end
  if not bankWin then buildBank() end
  if who then bankView = who end
  if bankWin:IsShown() then S:RefreshBiBBank() else bankWin:Show(); bankWin:Raise() end
end
function S:ToggleBiBBank() if bankWin and bankWin:IsShown() then bankWin:Hide() else S:ShowBiBBank() end end
-- your guild's bank (the copy from the last visit to the guild vault), in the same window
function S:ShowBiBGuildBank()
  local key = "guild:" .. (guildName() or "")
  if bankWin and bankWin:IsShown() and bankView == key then bankWin:Hide() return end
  S:ShowBiBBank(key)
end
S:AddCommand("gbank", "", "B.O.A.B.: see your guild bank from anywhere", function() S:ShowBiBGuildBank() end)
S:AddCommand("bank", "", "B.O.A.B.: see your bank (and your other characters' banks) from anywhere", function() S:ToggleBiBBank() end)
end
bankSection()

---------------------------------------------------------------------------
-- Extras on BiB's bags window (its own function, like the bank part):
--  * key ring button on the bottom edge: every key you own, and where it is
--  * currencies you pick, shown along the bottom next to your gold
--  * a guild bank button in the header, next to "Your bank"
---------------------------------------------------------------------------
local function extrasSection()
  local KEYRING = KEYRING_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or -2
  local KEY_ICON = "Interface\\Icons\\INV_Misc_Key_04"

  -- every key you own: the key ring, keys in your bags (item class 13), keys in your bank
  local function ownedKeys()
    local out, byId = {}, {}
    local function add(r, where, count)
      local k = r.id or r.link
      if not k then return end
      local e = byId[k]
      if not e then
        e = { id = r.id, link = r.link, icon = r.icon, quality = r.quality, name = r.name, bags = 0, ring = 0, bank = 0 }
        byId[k] = e; out[#out + 1] = e
      end
      e[where] = e[where] + (tonumber(count) or 1)
      e.name = e.name or r.name
    end
    for slot = 1, numSlots(KEYRING) do
      local i = slotInfo(KEYRING, slot)
      if i and (i.id or i.link) then local r = { id = i.id, link = i.link, icon = i.icon, quality = i.quality }; itemData(r); add(r, "ring", i.count) end
    end
    for _, bag in ipairs(bagList()) do
      if bag ~= KEYRING then
        for slot = 1, numSlots(bag) do
          local i = slotInfo(bag, slot)
          if i and (i.id or i.link) then
            local r = { id = i.id, link = i.link, icon = i.icon, quality = i.quality }
            itemData(r)
            if r.classID == 13 then add(r, "bags", i.count) end
          end
        end
      end
    end
    if S.BiBBankRecords then
      local ok, list = pcall(S.BiBBankRecords)
      for _, r in ipairs(ok and list or {}) do if r.classID == 13 then add(r, "bank", r.count) end end
    end
    table.sort(out, function(a, b) return (a.name or "") < (b.name or "") end)
    return out
  end
  S.BiBOwnedKeys = ownedKeys

  local kwin
  local function keyRow(i)
    local r = kwin.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, kwin)
    r:SetHeight(24); r:SetPoint("LEFT", 12, 0); r:SetPoint("RIGHT", -12, 0)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT"); r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.name = UI:Text(r, "", "normal"); r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.where = UI:Text(r, "", "small", "RIGHT"); r.where:SetPoint("RIGHT", -2, 0)
    r.name:SetPoint("RIGHT", r.where, "LEFT", -6, 0); r.name:SetJustifyH("LEFT")
    r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.07)
    r:SetScript("OnEnter", function(self)
      local e = self.e; if not e then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      local ok = e.link and pcall(GameTooltip.SetHyperlink, GameTooltip, e.link)
      if not ok and e.id then pcall(GameTooltip.SetItemByID, GameTooltip, e.id) end
      GameTooltip:AddLine(" ")
      if e.ring > 0 then GameTooltip:AddDoubleLine("On your key ring", e.ring, 1, 0.82, 0, 1, 1, 1) end
      if e.bags > 0 then GameTooltip:AddDoubleLine("In your bags", e.bags, 1, 0.82, 0, 1, 1, 1) end
      if e.bank > 0 then GameTooltip:AddDoubleLine("In your bank", e.bank, 0.3, 0.8, 1, 1, 1, 1) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
      local e = self.e
      if e and e.link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(e.link) end
    end)
    kwin.rows[i] = r
    return r
  end
  local function refreshKeys()
    if not (kwin and kwin:IsShown()) then return end
    local keys = ownedKeys()
    local y = -40
    for i, e in ipairs(keys) do
      local r = keyRow(i)
      r.e = e
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 12, y); r:SetPoint("RIGHT", -12, 0)
      r.icon:SetTexture(e.icon or QMARK)
      local qc = ITEM_QUALITY_COLORS and e.quality and ITEM_QUALITY_COLORS[e.quality]
      r.name:SetText(own.InkText(qc and qc.hex or "|cffffffff") .. (e.name or ("Item " .. tostring(e.id))) .. "|r")
      local parts = {}
      if e.ring > 0 then parts[#parts + 1] = "Key ring" end
      if e.bags > 0 then parts[#parts + 1] = "Bags" end
      if e.bank > 0 then parts[#parts + 1] = "|cff4dccffBank|r" end
      local total = e.ring + e.bags + e.bank
      r.where:SetText(table.concat(parts, ", ") .. (total > 1 and ("  |cff888888x" .. total .. "|r") or ""))
      r:Show()
      y = y - 26
    end
    for i = #keys + 1, #kwin.rows do kwin.rows[i]:Hide() end
    kwin.empty:SetShown(#keys == 0)
    kwin.foot:SetText("|cff888888" .. #keys .. " key" .. (#keys == 1 and "" or "s") .. " - bank keys are from your last bank visit|r")
    kwin:SetHeight(math.max(130, -y + 34))
  end
  function S:ToggleBiBKeys()
    if kwin and kwin:IsShown() then kwin:Hide() return end
    if not kwin then
      kwin = UI:Window("CC_BiBKeys", "Keys", 320, 160)
      kwin:SetFrameStrata("HIGH")
      kwin.rows = {}
      kwin.empty = UI:Text(kwin, "|cff888888You don't have any keys.|r", "small", "CENTER"); kwin.empty:SetPoint("TOP", 0, -56)
      kwin.foot = UI:Text(kwin, "", "small"); kwin.foot:SetPoint("BOTTOMLEFT", 12, 10)
    end
    kwin:ClearAllPoints()
    if win and win:IsShown() and win.keyBtn then kwin:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 0, 34) else kwin:SetPoint("CENTER") end
    kwin:Show(); kwin:Raise()
    refreshKeys()
  end
  S:On("BAG_UPDATE_DELAYED", function() refreshKeys() end)

  -- currencies: pick which ones show along the bottom of BiB
  local function currencyList()
    local out = {}
    pcall(function()
      local CI = C_CurrencyInfo
      local n = (CI and CI.GetCurrencyListSize and CI.GetCurrencyListSize()) or (GetCurrencyListSize and GetCurrencyListSize()) or 0
      for i = 1, (tonumber(n) or 0) do
        local name, isHeader, qty, icon, id
        if CI and CI.GetCurrencyListInfo then
          local info = CI.GetCurrencyListInfo(i)
          if info then name, isHeader, qty, icon, id = info.name, info.isHeader, info.quantity, info.iconFileID, info.currencyID end
          if not id and not isHeader and CI.GetCurrencyListLink and CI.GetCurrencyIDFromLink then
            local l = CI.GetCurrencyListLink(i); if l then id = CI.GetCurrencyIDFromLink(l) end
          end
        elseif GetCurrencyListInfo then
          local a, b, _, _, _, c, d = GetCurrencyListInfo(i)
          name, isHeader, qty, icon = a, b, c, d
        end
        if name and not isHeader then out[#out + 1] = { key = id or name, id = id, name = name, qty = tonumber(qty) or 0, icon = icon } end
      end
    end)
    return out
  end
  S.BiBCurrencyList = currencyList
  -- each character picks its own (cfg().charBank[key].currencies); the list picked before
  -- rev 22 (one for everyone) went to the character logged in when rev 22 first ran
  local function tracked()
    local c = cfg()
    local key = S.BiBCharKey and S.BiBCharKey()
    if not key or not S.BiBPerChar then
      c.currencies = type(c.currencies) == "table" and c.currencies or {}
      return c.currencies
    end
    local r = S.BiBPerChar(key)
    if type(r.currencies) ~= "table" then
      if not c.currMoved and type(c.currencies) == "table" then r.currencies = c.currencies else r.currencies = {} end
      c.currMoved = true
    end
    return r.currencies
  end
  local function isTracked(key) for _, k in ipairs(tracked()) do if k == key then return true end end return false end
  function S.BiBTrackCurrency(key, on)
    local l = tracked()
    for i = #l, 1, -1 do if l[i] == key then table.remove(l, i) end end
    if on ~= false then l[#l + 1] = key end
    if S.BiBUpdateCurrencies then S.BiBUpdateCurrencies() end
  end
  local function currencyNow(key, list)
    if type(key) == "number" and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
      local ok, i = pcall(C_CurrencyInfo.GetCurrencyInfo, key)
      if ok and type(i) == "table" and i.name then return tonumber(i.quantity) or 0, i.iconFileID, i.name end
    end
    for _, c in ipairs(list) do if c.key == key then return c.qty, c.icon, c.name end end
  end
  local function updateCurrencies()
    if not (win and win.currBtn) then return end
    local list = currencyList()
    local parts = {}
    for _, key in ipairs(tracked()) do
      local qty, icon, name = currencyNow(key, list)
      if name then parts[#parts + 1] = (icon and ("|T" .. icon .. ":14:14:0:0|t ") or "") .. (BreakUpLargeNumbers and BreakUpLargeNumbers(qty) or qty) end
    end
    local b = win.currBtn
    if #parts > 0 then b.text:SetText(table.concat(parts, "   "))
    elseif #list > 0 then b.text:SetText("|cff666666Currencies|r")
    else b.text:SetText("") end
    b:SetWidth(math.max(10, (b.text:GetStringWidth() or 0) + 4))
    b:SetShown(#parts > 0 or #list > 0)
  end
  S.BiBUpdateCurrencies = updateCurrencies
  local function currencyMenu(anchor)
    local list = currencyList()
    local items = { { text = "Show along the bottom of B.O.A.B.", title = true } }
    for _, c in ipairs(list) do
      local key = c.key
      items[#items + 1] = { text = (c.icon and ("|T" .. c.icon .. ":14:14:0:0|t ") or "") .. c.name .. "  |cff888888" .. c.qty .. "|r",
        checked = isTracked(key), keep = true, func = function() S.BiBTrackCurrency(key, not isTracked(key)) end }
    end
    if #list == 0 then items[#items + 1] = { text = "|cff888888This character has no currencies yet.|r", disabled = true } end
    UI:Menu(anchor, items)
  end
  S.BiBCurrencyMenu = currencyMenu
  S:On("CURRENCY_DISPLAY_UPDATE", function() if win and win:IsShown() then updateCurrencies() end end)

  -----------------------------------------------------------------------
  -- Your other characters: their gold (per ruleset) and a copy of their bags
  -- from the last time you played them. Kept in G().bibBank.chars[key]:
  --   money, moneyAt, class, rules, inv = { at, money, bags }
  -----------------------------------------------------------------------
  -- a character's ruleset: saved by meRec() each time it logs in (read from the game)
  local function rulesOf(key, rec) return rec and rec.rules or nil end
  -- the logged-in character's ruleset, straight from the game: game rules PvPRuleset /
  -- RPRuleset are 0 or 1 (Normal 0/0, PvP 1/0, Roleplay 0/1, RP-PvP 1/1), Hardcore has its
  -- own check; backup: the Battle.net status text ("Forever - Roleplay PvP - ...")
  local function myRules()
    local ok, hc = pcall(function() return C_GameRules and C_GameRules.IsHardcoreActive and C_GameRules.IsHardcoreActive() end)
    if ok and clean(hc) == true then return "Hardcore" end
    local GR = Enum and Enum.GameRule
    if C_GameRules and C_GameRules.GetGameRuleAsFloat and GR and GR.PvPRuleset and GR.RPRuleset then
      local ok1, pvp = pcall(C_GameRules.GetGameRuleAsFloat, GR.PvPRuleset)
      local ok2, rp = pcall(C_GameRules.GetGameRuleAsFloat, GR.RPRuleset)
      pvp, rp = ok1 and tonumber(clean(pvp)), ok2 and tonumber(clean(rp))
      if pvp and rp then
        if pvp > 0 and rp > 0 then return "RP-PvP" end
        if pvp > 0 then return "PvP" end
        if rp > 0 then return "Roleplay" end
        return "Normal"
      end
    end
    local okb, pres = pcall(function()
      local info = C_BattleNet and C_BattleNet.GetAccountInfoByGUID and UnitGUID and C_BattleNet.GetAccountInfoByGUID(UnitGUID("player"))
      return info and info.gameAccountInfo and info.gameAccountInfo.richPresence
    end)
    pres = okb and clean(pres)
    if type(pres) == "string" then
      local l = pres:lower()
      if l:find("hardcore") then return "Hardcore" end
      if l:find("roleplay pvp") or l:find("rp%-pvp") or l:find("rppvp") then return "RP-PvP" end
      if l:find("roleplay") then return "Roleplay" end
      if l:find("pvp") then return "PvP" end
      if l:find("normal") then return "Normal" end
    end
    return nil
  end
  S.BiBRulesOf = function(key, rec) return rulesOf(key, rec) end
  local function meRec()
    local key = S.BiBCharKey and S.BiBCharKey()
    if not key or not S.db then return nil end
    local st = S.BiBBankStore()
    local rec = st.chars[key] or {}
    st.chars[key] = rec
    local _, cls = UnitClass("player")
    rec.class = clean(cls) or rec.class
    rec.rules = myRules() or rec.rules
    return rec, key, st
  end
  local function recordMoney()
    if not S.db or not S:BiBIsOn() or (S.BiBLeaving and S.BiBLeaving()) then return end
    local rec = meRec(); if not rec then return end
    local m = tonumber(clean(GetMoney and GetMoney()))
    if m then rec.money, rec.moneyAt = m, time(); if rec.inv then rec.inv.money = m end end
  end
  local function recordInv()
    if not S.db or not S:BiBIsOn() or cfg().bankMemory == false or (S.BiBLeaving and S.BiBLeaving()) then return end
    local rec = meRec(); if not rec then return end
    local inv = { at = time(), money = tonumber(clean(GetMoney and GetMoney())), bags = {} }
    for _, bag in ipairs(bagList()) do
      local n = numSlots(bag)
      if n > 0 then
        local b = { bag = bag, n = n, name = bagName(bag), items = {} }
        for slot = 1, n do
          local info = slotInfo(bag, slot)
          if info and (info.link or info.id or info.icon) then
            b.items[slot] = { id = info.id, link = info.link, count = tonumber(info.count) or 1, icon = info.icon, q = info.quality, b = info.bound and true or nil }
          end
        end
        inv.bags[#inv.bags + 1] = b
      end
    end
    if #inv.bags == 0 then return end            -- bags not loaded (yet / any more): keep the last good copy
    rec.inv = inv
    if inv.money then rec.money, rec.moneyAt = inv.money, time() end
  end
  local invPending = false
  local function invSoon()
    if invPending then return end
    invPending = true
    C_Timer.After(2, function() invPending = false; pcall(recordInv) end)
  end
  S:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(3, function() pcall(recordInv) end) end)
  S:On("BAG_UPDATE_DELAYED", invSoon)
  S:On("PLAYER_MONEY", function() pcall(recordMoney) end)
  -- (nothing is taken at PLAYER_LOGOUT: by then the game reports 0 gold and empty bags)
  local leaving = false
  S:On("PLAYER_LOGOUT", function() leaving = true end)
  S:On("PLAYER_LEAVING_WORLD", function() leaving = true end)
  S:On("PLAYER_ENTERING_WORLD", function() leaving = false end)
  S.BiBLeaving = function() return leaving end

  -- every other character BiB knows (gold and / or bags), sorted by name
  local function otherChars()
    local st = S.BiBBankStore()
    local me = S.BiBCharKey and S.BiBCharKey()
    local out = {}
    for k, r in pairs(st.chars) do if k ~= me and (r.money or r.inv) then out[#out + 1] = k end end
    table.sort(out)
    return out, st, me
  end
  local function nameOf(k, r)
    local hex = S.ClassHex and S.ClassHex(r and r.class) or "ffffff"
    return "|cff" .. hex .. ((S.Short and S.Short(k)) or k) .. "|r"
  end
  -- hover your gold: your characters' gold on the same ruleset
  local function goldTip(owner)
    local keys, st, me = otherChars()
    local mine = st.chars[me or ""]
    local myR = rulesOf(me, mine)
    local myMoney = tonumber(clean(GetMoney and GetMoney())) or 0
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:AddLine("Gold" .. (myR and (" - " .. myR) or ""))
    GameTooltip:AddDoubleLine(nameOf(me or "You", mine) .. "  |cff888888(you)|r", S.BiBMoney(myMoney), 1, 1, 1, 1, 1, 1)
    local total, unknown, other = myMoney, {}, 0
    for _, k in ipairs(keys) do
      local r = st.chars[k]
      local rr = rulesOf(k, r)
      if r.money then
        if myR and rr and rr ~= myR then other = other + 1
        elseif myR and not rr then unknown[#unknown + 1] = k
        else
          total = total + r.money
          GameTooltip:AddDoubleLine(nameOf(k, r) .. "  |cff888888" .. S.BiBAgo(r.moneyAt) .. "|r", S.BiBMoney(r.money), 1, 1, 1, 1, 1, 1)
        end
      end
    end
    GameTooltip:AddDoubleLine("Total", S.BiBMoney(total), 1, 0.82, 0, 1, 1, 1)
    if #unknown > 0 then
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine("Ruleset not known yet - log in on them once (not in the total)", 0.6, 0.6, 0.6)
      for _, k in ipairs(unknown) do local r = st.chars[k]; GameTooltip:AddDoubleLine(nameOf(k, r), S.BiBMoney(r.money), 1, 1, 1, 1, 1, 1) end
    end
    if other > 0 then GameTooltip:AddLine("|cff888888" .. other .. " character" .. (other == 1 and "" or "s") .. " on other rulesets not counted|r") end
    if #keys == 0 then GameTooltip:AddLine("|cff888888Log in on your other characters once and their gold shows here.|r", nil, nil, nil, true) end
    GameTooltip:Show()
  end
  -- the characters button: open another character's bags (as last seen)
  local function charsMenu(anchor)
    local keys, st, me = otherChars()
    local myR = rulesOf(me, st.chars[me or ""])
    local items = { { text = "Whose bags?", title = true } }
    local any = false
    for _, k in ipairs(keys) do
      local r = st.chars[k]
      local rr = rulesOf(k, r)
      if r.inv then
        any = true
        items[#items + 1] = { text = nameOf(k, r) .. "  |cff888888" .. S.BiBAgo(r.inv.at) .. ((rr and rr ~= myR) and ("  (" .. rr .. ")") or "") .. "|r",
          tip = r.money and ("Gold: " .. S.BiBMoney(r.money)) or nil,
          func = function() S:ShowBiBBank("bags:" .. k) end }
      end
    end
    if not any then items[#items + 1] = { text = "|cff888888No other characters seen yet - log in on them once with B.O.A.B. on.|r", title = true } end
    UI:Menu(anchor, items)
  end
  S.BiBCharsMenu = charsMenu
  S.BiBGoldTip = goldTip

  -- tidy up what earlier revisions left behind: the ruleset probe answers (rev 21-24) and
  -- the shared box / tracked / currency lists already moved to each character (rev 20, 22)
  local function tidy()
    local g, c = G(), cfg()
    g.bibRuleProbe = nil
    if c.charBankMoved then c.bankView, c.bankBoxes, c.bankTrack = nil, nil, nil end
    if c.currMoved then c.currencies = nil end
  end
  -- the ruleset is read once the game has settled after logging in
  S:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(4, function() if S.db then pcall(tidy); if S:BiBIsOn() then pcall(meRec) end end end) end)

  -- added to BiB's window when it's built
  S.BiBOnBuild = function(w)
    -- your own name for the bags window
    local function applyTitle() w.title:SetText(S.BiBTitles().bags or "B.O.A.B.") end
    applyTitle()
    S.BiBAddTitleEdit(w, function()
      S.BiBAskTitle(S.BiBTitles().bags or w.title:GetText(), function(t) S.BiBTitles().bags = t; applyTitle() end)
    end)
    -- guild bank: next to "Your bank" in the header
    w:HeaderButton("vault", "Guild bank", "See your guild bank from anywhere - B.O.A.B. remembers it every time you open the guild vault.", function()
      if S.ShowBiBGuildBank then S:ShowBiBGuildBank() end
    end)
    -- key ring button on the bottom edge
    local kb = CreateFrame("Button", nil, w)
    kb:SetSize(18, 18); kb:SetPoint("BOTTOMLEFT", 9, 5)
    kb.icon = kb:CreateTexture(nil, "ARTWORK"); kb.icon:SetAllPoints(); kb.icon:SetTexture(KEY_ICON); kb.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    kb.hl = kb:CreateTexture(nil, "HIGHLIGHT"); kb.hl:SetAllPoints(); kb.hl:SetColorTexture(1, 1, 1, 0.2)
    kb:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      local keys = ownedKeys()
      local inBank = 0
      for _, e in ipairs(keys) do if e.bank > 0 then inBank = inBank + 1 end end
      GameTooltip:AddLine("Keys")
      GameTooltip:AddLine(#keys .. " key" .. (#keys == 1 and "" or "s") .. (inBank > 0 and (" (" .. inBank .. " in the bank)") or ""), 1, 1, 1)
      GameTooltip:AddLine("|cff888888Click to see them all|r")
      GameTooltip:Show()
    end)
    kb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    kb:SetScript("OnClick", function() S:ToggleBiBKeys() end)
    w.keyBtn = kb
    w.freeText:ClearAllPoints(); w.freeText:SetPoint("BOTTOMLEFT", 32, 8)
    -- currencies next to the gold
    local cb = CreateFrame("Button", nil, w)
    cb:SetHeight(18); cb:SetPoint("BOTTOMRIGHT", w.gold, "BOTTOMLEFT", -12, -3)
    cb.text = UI:Text(cb, "", "small", "RIGHT"); cb.text:SetPoint("RIGHT")
    cb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cb:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine("Currencies")
      local list = currencyList()
      for _, key in ipairs(tracked()) do
        local qty, icon, name = currencyNow(key, list)
        if name then GameTooltip:AddDoubleLine((icon and ("|T" .. icon .. ":14:14:0:0|t ") or "") .. name, BreakUpLargeNumbers and BreakUpLargeNumbers(qty) or qty, 1, 1, 1, 1, 1, 1) end
      end
      GameTooltip:AddLine("|cff888888Click: choose which currencies show here|r")
      GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cb:SetScript("OnClick", function(self) currencyMenu(self) end)
    w.currBtn = cb
    w:HookScript("OnShow", function() updateCurrencies() end)
    updateCurrencies()
    -- characters button in the bottom-right corner (other characters' bags), gold just left of it
    local ch = CreateFrame("Button", nil, w)
    ch:SetSize(18, 18); ch:SetPoint("BOTTOMRIGHT", -22, 5)
    ch:SetFrameLevel(w:GetFrameLevel() + 6)
    ch.icon = UI:Icon(ch, "roster", 14); ch.icon:SetPoint("CENTER")
    UI:Skin(ch, function(self, th) self.icon:SetVertexColor(th.muted[1], th.muted[2], th.muted[3], 1) end)
    ch:SetScript("OnEnter", function(self)
      local g = TH().gold; self.icon:SetVertexColor(g[1], g[2], g[3], 1)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine("Your other characters")
      GameTooltip:AddLine("|cff888888Click to open one's bags as they were the last time you played them.|r", nil, nil, nil, true); GameTooltip:Show()
    end)
    ch:SetScript("OnLeave", function(self) local m = TH().muted; self.icon:SetVertexColor(m[1], m[2], m[3], 1); GameTooltip:Hide() end)
    ch:SetScript("OnClick", function(self) charsMenu(self) end)
    w.charsBtn = ch
    w.gold:ClearAllPoints(); w.gold:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -46, 8)
    -- hover the gold: every character's gold on this ruleset
    local gh = CreateFrame("Frame", nil, w)
    gh:SetPoint("TOPLEFT", w.gold, "TOPLEFT", -3, 4); gh:SetPoint("BOTTOMRIGHT", w.gold, "BOTTOMRIGHT", 3, -4)
    gh:SetFrameLevel(w:GetFrameLevel() + 5)
    gh:EnableMouse(true)
    gh:SetScript("OnEnter", function(self) goldTip(self) end)
    gh:SetScript("OnLeave", function() GameTooltip:Hide() end)
    w.goldHit = gh
    -- resize from the bottom-right corner, like the bank (the columns follow the width)
    w:SetResizable(true)
    if w.SetResizeBounds then w:SetResizeBounds(200, 150, 1800, 1300) elseif w.SetMinResize then w:SetMinResize(200, 150) end
    local grip = CreateFrame("Button", nil, w)
    grip:SetSize(16, 16); grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(w:GetFrameLevel() + 35)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:RegisterForClicks("RightButtonUp")
    grip:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine("Drag to resize")
      GameTooltip:AddLine("|cff888888Right-click: fit the window to your bags again|r"); GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    grip:SetScript("OnMouseDown", function(_, btn)
      if btn ~= "LeftButton" or cfg().lock or combat() then return end   -- slots can't be moved in combat
      w.sizing = true
      w:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", function()
      if not w.sizing then return end
      w:StopMovingOrSizing()
      w.sizing = false
      cfg().bagSize = { math.floor(w:GetWidth() + 0.5), math.floor(w:GetHeight() + 0.5) }
      S:RefreshBiB(true); S.BiBOptionsRefresh()
    end)
    grip:SetScript("OnClick", function() if combat() then return end cfg().bagSize = nil; S:RefreshBiB(true); S.BiBOptionsRefresh() end)
    w.grip = grip
    w:HookScript("OnSizeChanged", function()
      if w.sizing and not w.sizePending then
        w.sizePending = true
        C_Timer.After(0.05, function() w.sizePending = false; if w:IsShown() and not combat() then S:RefreshBiB(true) end end)
      end
    end)
  end
end
extrasSection()


---------------------------------------------------------------------------
-- A small window with a list of items: drag them in from your bags, x takes one off (rev 49). For your own item types
-- and for the items the Sort button never moves.
-- o = { title = fn, note = fn, items = fn -> { [id] = name }, add = fn(id, name), del = fn(id), buttons = { { text, w, fn }, ... } }
---------------------------------------------------------------------------
do
  local w, o, offset, lines = nil, nil, 0, {}
  local ROW, SHOW = 26, 10
  local draw
  local function held()
    if not GetCursorInfo then return end
    local kind, id, link = GetCursorInfo()
    if kind ~= "item" or not tonumber(id) then return end
    local name = type(link) == "string" and link:match("|h%[(.-)%]|h") or nil
    if not name and GII then local ok, n = pcall(GII, id); name = ok and type(n) == "string" and n or nil end
    return tonumber(id), name or ("Item " .. id)
  end
  CS.heldItem = held
  local function drop()
    local id, name = held()
    if not id or not o then return end
    if ClearCursor then ClearCursor() end                    -- (it goes back to its slot: it's only put on the list)
    o.add(id, name); draw()
  end
  local function newRow(i)
    local r = CreateFrame("Button", nil, w.box)
    r:SetSize(290, ROW - 2); r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * ROW)
    r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0.07)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 3, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.n = UI:Text(r, "", "normal"); r.n:SetPoint("LEFT", 30, 0); r.n:SetPoint("RIGHT", -30, 0); r.n:SetWordWrap(false)
    r.x = UI:Button(r, "x", 22, 18, function() if r.id then o.del(r.id); draw() end end, "Take it off the list"); r.x:SetPoint("RIGHT", -3, 0)
    r:SetScript("OnReceiveDrag", drop); r:SetScript("OnClick", drop)
    r:SetScript("OnEnter", function(self)
      if not self.id then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.id); GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    w.rows[i] = r
    return r
  end
  function draw()
    if not w or not o or not w:IsShown() then return end
    w.title:SetText(o.title()); w.note:SetText(o.note())
    lines = {}
    for id, name in pairs(o.items()) do lines[#lines + 1] = { id = id, name = type(name) == "string" and name or "Item " .. id } end
    table.sort(lines, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
    offset = math.max(0, math.min(offset, #lines - SHOW))
    for i = 1, SHOW do
      local l = lines[i + offset]
      local r = l and (w.rows[i] or newRow(i)) or w.rows[i]
      if r then
        r.id = l and l.id; r:SetShown(l ~= nil)
        if l then
          local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(l.id) or GetItemIcon and GetItemIcon(l.id)
          r.icon:SetTexture(icon or QMARK); r.n:SetText(l.name)
        end
      end
    end
    w.empty:SetShown(#lines == 0)
    w.count:SetText(#lines > SHOW and (offset + 1) .. " to " .. math.min(#lines, offset + SHOW) .. " of " .. #lines .. ", scroll for more" or "")
    for i, b in ipairs(w.btns) do
      local x = o.buttons and o.buttons[i]
      b:SetShown(x ~= nil)
      if x then b:SetText(x[1]) end
    end
  end
  function CS.itemWindow(opts)
    o, offset = opts, 0
    if not w then
      w = UI:Window("CC_BiBItemList", "", 330, 400)
      w.rows, w.btns = {}, {}
      w.title:SetWidth(270); w.title:SetWordWrap(false)
      w.note = UI:Text(w, "", "small"); w.note:SetPoint("TOPLEFT", 16, -38); w.note:SetWidth(298)
      w.box = CreateFrame("Button", nil, w); w.box:SetPoint("TOPLEFT", 16, -70); w.box:SetSize(298, SHOW * ROW + 8)
      w.box.bg = w.box:CreateTexture(nil, "BACKGROUND", nil, -1); w.box.bg:SetAllPoints()
      UI:Skin(w.box.bg, function(self, th) self:SetColorTexture(th.field[1], th.field[2], th.field[3], 0.6) end)
      w.box:RegisterForClicks("LeftButtonUp")
      w.box:SetScript("OnReceiveDrag", drop); w.box:SetScript("OnClick", drop)
      w.box:EnableMouseWheel(true); w.box:SetScript("OnMouseWheel", function(_, d) offset = offset - d * 3; draw() end)
      w.empty = UI:Text(w.box, "Drag items here from your bags", "normal", "CENTER"); w.empty:SetPoint("CENTER"); w.empty:SetTextColor(0.6, 0.6, 0.6)
      w.count = UI:Text(w, "", "small"); w.count:SetPoint("TOPLEFT", w.box, "BOTTOMLEFT", 2, -4); w.count:SetTextColor(0.55, 0.55, 0.55)
      for i = 1, 2 do
        local b = UI:Button(w, "", 84, 22, function() local x = o.buttons and o.buttons[i]; if x then x[2]() end end)
        b:SetPoint("BOTTOMLEFT", 16 + (i - 1) * 90, 14); w.btns[i] = b
      end
      local done = UI:Button(w, "Done", 60, 22, function() w:Hide() end); done:SetPoint("BOTTOMRIGHT", -16, 14)
      w:HookScript("OnShow", function() draw() end)
    end
    if opts.beside and opts.beside:IsShown() then w:ClearAllPoints(); w:SetPoint("TOPLEFT", opts.beside, "TOPRIGHT", 8, 0) end
    w:Show(); w:Raise(); draw()
  end
  function CS.itemWindowShut() if w then w:Hide() end end
  CS.itemWindowDraw = function() draw() end

  -- the items the Sort button leaves where they are (user 2026-12-26: "sort button white list so you can add items to be
  -- never moved"): cfg().sortKeep = { [id] = name }
  function CS.keepWindow()
    CS.itemWindow({ title = function() return "Sort never moves these" end,
      note = function() return "|cff888888Drag items here from your bags. When you press Sort they stay on their square and the rest is sorted around them (with Sorting off).|r" end,
      items = function() return type(cfg().sortKeep) == "table" and cfg().sortKeep or {} end,
      add = function(id, name) cfg().sortKeep = type(cfg().sortKeep) == "table" and cfg().sortKeep or {}; cfg().sortKeep[id] = name end,
      del = function(id) if type(cfg().sortKeep) == "table" then cfg().sortKeep[id] = nil end end })
  end
end

---------------------------------------------------------------------------
-- Type order window: drag the types (or use the arrows), tick "Bottom" to keep a type at the bottom of the bag,
-- make types of your own and fill them with the items you want (rev 49)
---------------------------------------------------------------------------
do
  local twin
  local ROWH, SHOW, MAX = 24, 18, 20
  local drawTypes
  local function changed() rebuildTypeRank(); S.BiBOrderChanged(); drawTypes() end
  local function trim(t) return (tostring(t or ""):gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 30)) end
  local function edit(t)
    CS.itemWindow({ beside = twin, title = function() return t.name end,
      note = function() return "|cff888888Drag items here from your bags. They leave their usual type and are sorted as \"" .. t.name .. "\".|r" end,
      items = function() return t.items end,
      add = function(id, name)
        for _, x in ipairs(CS.types()) do x.items[id] = nil end           -- (an item is in one type at most)
        t.items[id] = name; changed()
      end,
      del = function(id) t.items[id] = nil; changed() end,
      buttons = { { "Rename...", function() C_Timer.After(0, function() UI:Prompt("Name for this type:", t.name, function(v)
          v = trim(v); if v ~= "" then t.name = v; changed(); CS.itemWindowDraw() end
        end) end) end },
        { "Delete...", function() C_Timer.After(0, function() UI:Confirm("Delete the type " .. t.name .. "?\nIts items go back to their usual types.", function()
          for i, x in ipairs(CS.types()) do if x == t then table.remove(CS.types(), i) break end end
          if type(cfg().typeBottom) == "table" then cfg().typeBottom[t.id] = nil end
          CS.itemWindowShut(); changed()
        end, "Delete") end) end } } })
  end
  local function create()
    if #CS.types() >= MAX then S:Print("That's " .. MAX .. " types of your own already. Delete one first.") return end
    UI:Prompt("Name your new type:", "", function(v)
      v = trim(v)
      if v == "" then return end
      local c = cfg()
      c.ownTypes = type(c.ownTypes) == "table" and c.ownTypes or {}
      c.ownTypeNext = (tonumber(c.ownTypeNext) or 0) + 1
      local t = { id = "t" .. c.ownTypeNext, name = v, items = {} }
      c.ownTypes[#c.ownTypes + 1] = t
      changed(); edit(t)
    end)
  end
  local function rowFor(i)
    local row = twin.rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, twin.list)
    row:SetSize(352, ROWH - 2); row:SetPoint("TOPLEFT", 0, -(i - 1) * ROWH)
    local bg = row:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0.07)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.grip = UI:Text(row, "|cff777777::|r", "normal"); row.grip:SetPoint("LEFT", 6, 0)
    row.n = UI:Text(row, "", "normal"); row.n:SetPoint("LEFT", 22, 0); row.n:SetWidth(150); row.n:SetWordWrap(false)
    row.up = UI:Button(row, "^", 24, 18, function() S.BiBMoveType(row.id, -1); drawTypes() end, "Move up"); row.up:SetPoint("LEFT", 178, 0)
    row.down = UI:Button(row, "v", 24, 18, function() S.BiBMoveType(row.id, 1); drawTypes() end, "Move down"); row.down:SetPoint("LEFT", row.up, "RIGHT", 2, 0)
    row.bot = UI:Check(row, "Bottom", false, function(v) S.BiBSetTypeBottom(row.id, v); drawTypes() end,
      "These go last in their section. When every type of a section is ticked, the section moves under the free slots (see Section order).")
    row.bot:SetPoint("LEFT", row.down, "RIGHT", 4, 0)
    row.edit = UI:Button(row, "Items", 40, 18, function() if row.own1 then edit(row.own1) end end, "Add items to this type, rename or delete it"); row.edit:SetPoint("RIGHT", -2, 0); row.edit:SetFrameLevel(row.bot:GetFrameLevel() + 2)
    -- an item dropped on a type of your own goes in it
    local function drop()
      if not row.own1 then return end
      local id, name = CS.heldItem()
      if not id then return end
      if ClearCursor then ClearCursor() end
      for _, x in ipairs(CS.types()) do x.items[id] = nil end
      row.own1.items[id] = name; changed(); CS.itemWindowDraw()
    end
    row:RegisterForClicks("LeftButtonUp")
    row:SetScript("OnReceiveDrag", drop); row:SetScript("OnClick", drop)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", function(self)
      twin.dragging = self; self:SetAlpha(0.5)
      twin.list:SetScript("OnUpdate", function()
        local at = twin.slotAtCursor()
        twin.mark:ClearAllPoints(); twin.mark:SetPoint("TOPLEFT", 0, -(at - 1) * ROWH + 1); twin.mark:SetPoint("TOPRIGHT", 0, -(at - 1) * ROWH + 1); twin.mark:Show()
      end)
    end)
    row:SetScript("OnDragStop", function(self)
      self:SetAlpha(1); twin.list:SetScript("OnUpdate", nil); twin.mark:Hide()
      if twin.dragging ~= self then return end
      twin.dragging = nil
      local at = twin.slotAtCursor()
      if at > i then at = at - 1 end
      if at ~= i then S.BiBMoveType(self.id, { at }) end
      drawTypes()
    end)
    twin.rows[i] = row
    return row
  end
  function drawTypes()
    if not twin then return end
    local ord = S.BiBTypeOrder()
    twin.n = #ord
    local g = TH().gold; twin.mark:SetColorTexture(g[1], g[2], g[3], 1)
    local bot = type(cfg().typeBottom) == "table" and cfg().typeBottom or {}
    for i, id in ipairs(ord) do
      local row = rowFor(i)
      row.id, row.own1 = id, CS.typeById(id)
      row.n:SetText("|cff888888" .. i .. ".|r  " .. CS.typeName(id))
      row.up:SetEnabled(i > 1); row.down:SetEnabled(i < #ord)
      row.bot:SetChecked(bot[id] and true or false)
      row.n:SetAlpha(bot[id] and 0.6 or 1)
      row.edit:SetShown(row.own1 ~= nil)
      row:Show()
    end
    for i = #ord + 1, #twin.rows do twin.rows[i]:Hide() end
    local vis = math.min(SHOW, #ord)
    twin.list:SetHeight(#ord * ROWH); twin.scroll:SetHeight(vis * ROWH); twin:SetHeight(vis * ROWH + 176)
    twin.max = (#ord - vis) * ROWH
    twin.scroll:SetVerticalScroll(math.max(0, math.min(twin.max, twin.scroll:GetVerticalScroll() or 0)))
    twin.note:SetText(cfg().noSort and cfg().sort == "type" and "|cff888888Used when you press Sort.|r" or cfg().sort == "type" and "|cff888888Sorting by type now.|r"
      or "|cffffd100The order only applies when B.O.A.B. sorts by Type.|r  |cff888888\"Bottom\" always applies.|r")
  end
  function S:ShowBiBTypeOrder()
    if not twin then
      twin = UI:Window("CC_BiBTypes", "Type order", 380, 600)
      twin.note = UI:Text(twin, "", "small"); twin.note:SetPoint("TOPLEFT", 18, -40); twin.note:SetWidth(344)
      local hint = UI:Text(twin, "|cff888888Drag a row to move it.  Bottom = last in its section (hover a tick box for more).|r", "small")
      hint:SetPoint("TOPLEFT", 18, -56); hint:SetWidth(344)
      twin.scroll = CreateFrame("ScrollFrame", nil, twin); twin.scroll:SetPoint("TOPLEFT", 14, -86); twin.scroll:SetSize(352, SHOW * ROWH)
      twin.list = CreateFrame("Frame", nil, twin.scroll); twin.list:SetSize(352, SHOW * ROWH); twin.scroll:SetScrollChild(twin.list)
      twin.scroll:EnableMouseWheel(true)
      twin.scroll:SetScript("OnMouseWheel", function(self, d) self:SetVerticalScroll(math.max(0, math.min(twin.max or 0, (self:GetVerticalScroll() or 0) - d * ROWH * 2))) end)
      twin.mark = twin.list:CreateTexture(nil, "OVERLAY"); twin.mark:SetHeight(2); twin.mark:SetColorTexture(1, 0.82, 0, 1); twin.mark:Hide()
      twin.rows = {}
      function twin.slotAtCursor()
        local _, cy = GetCursorPosition()
        cy = cy / (twin.list:GetEffectiveScale() or 1)
        local top = twin.list:GetTop() or 0
        return math.max(1, math.min(twin.n + 1, math.floor((top - cy) / ROWH + 0.5) + 1))
      end
      local new = UI:Button(twin, "New type...", 100, 22, create, "Make a type of your own, give it a name and add the items you want in it.")
      new:SetPoint("BOTTOMLEFT", 16, 44)
      local byType = UI:Button(twin, "Sort by type", 100, 22, function() cfg().sort, cfg().noSort = "type", false; S.BiBOrderChanged(); drawTypes() end, "Switch B.O.A.B. to sorting by type.")
      byType:SetPoint("BOTTOMLEFT", 16, 16)
      local reset = UI:Button(twin, "Default order", 106, 22, function() cfg().typeOrder = nil; S.BiBBottomChange(function() cfg().typeBottom = nil end); changed() end,
        "Back to the normal order, nothing kept at the bottom. Your own types stay.")
      reset:SetPoint("LEFT", byType, "RIGHT", 6, 0)
      local done = UI:Button(twin, "Done", 60, 22, function() twin:Hide() end); done:SetPoint("BOTTOMRIGHT", -16, 16)
      twin:HookScript("OnShow", function() drawTypes() end)
    end
    twin:Show(); twin:Raise(); drawTypes()
  end
end

---------------------------------------------------------------------------
-- What the Looting files use (rev 54: Looting.lua, LootWindows.lua, LootPage.lua, loaded after this one)
---------------------------------------------------------------------------
own.K = { cfg = cfg, G = G, copy = copy, clean = clean, combat = combat, TH = TH, itemData = itemData, slotInfo = slotInfo, questInfo = questInfo, pickup = pickup, numSlots = numSlots,
  family = function(b) return CS.family(b) end, scan = scan, isTool = function(r) return TOOLS[tonumber(r.id)] or r.classID == 2 and r.subID == 20 or false end, inSet = own.inSet, typeOf = CS.typeOf, typeName = CS.typeName, itemWindow = function(o) CS.itemWindow(o) end, cant = COL.cant, classItem = classItem, charKey = function() return S.BiBCharKey() end, qColor = qColor,
  edgeLines = edgeLines, setEdge = setEdge, btns = btns, dimAll = dimAll, win = function() return win end,
  loaded = function(name) return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) and true or false end }
