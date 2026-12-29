-- B.O.A.B. - Looting (rev 54, user 2026-12-26: "Were gonna create a Looting Tab now ..."; layout C and all the looks picked
-- the same night: "These all look good blend them all in together, go ahead and build it"). Notes: claude/boab-notes-r54.md.
-- This file: what the parts decide with. LootWindows.lua: what they show. LootPage.lua: the Looting tab.
--
-- Eight parts, each with a switch of its own, all off until you switch them on:
--   lw loot window   lf loot filters   rw roll windows   wf bags almost full
--   fb full bag helper   ds delete suggestions   ip item purpose   li loot information (needs ForeverDB)
--
-- What the game allows (WoW Forever 1.60.1): LootSlot, RollOnLoot and CloseLoot any time. DeleteCursorItem only straight
-- from a real click of yours, once per click - never from a timer or an event. So everything that deletes here hangs on a
-- click (L.delete's callers), and L.log() keeps count of what the game let through.
local A, own = ...
local S, K = own.S, own.K
if not S or not K then return end
local UI, L = own.UI or S.UI, {}
own.Loot = L
S.BiBLoot = L

local clean, combat = K.clean, K.combat
local GII = (C_Item and C_Item.GetItemInfo) or GetItemInfo

---------------------------------------------------------------------------
-- Settings: cfg().loot, each character its own (rev 59)
---------------------------------------------------------------------------
local DEF = {
  lw = false, lwLook = "list", lwAt = "mouse", lwWhy = true, lwPrice = true, lwAll = true, lwShut = true, lwSize = 1,
  lf = false, lfDo = "leave", lfQ = { [0] = "leave", [1] = "take", [2] = "take", [3] = "take" }, lfMin = 0, lfStack = 0, lfPurpose = true, lfSkin = true,
  lfTell = true, lfWhen = "always", lfOwn = true, lfAsk = true, rules = {}, keep = {}, never = {},
  rw = false, rwLook = "bars", rwGrow = "down", rwWide = 300, rwBar = true, rwWho = true, rwHint = true, rwEdge = true, rwPass = false, rwWarn = true, rwSound = true,
  wf = false, wfAt = 5, wfBadge = true, wfBanner = true, wfGlow = true, wfSound = true, wfLast = true, wfCity = true,
  fb = false, fbLook = "window", fbOpen = true, fbTake = true, fbN = 3, fbMarks = true, fbStack = true,
  ds = false, dsPrice = "higher", dsAsk = true, dsProf = true, dsClass = true, dsAlt = true,
  ip = false, ipquest = true, iplater = true, iprep = true, ipprof = true, ipalt = true, iporder = true, ipcls = true, ipgear = true,
  ipah = true, ipMin = 5, ipdis = false, ipkey = true, ipopen = true, ipevent = false, ipTip = true, ipMark = true, ipRow = true, ipCard = true,
  li = false, liRate = true, liFrom = true, liZone = true, liVend = true, liAh = true, liUse = true, liMob = true, liWhen = "shift",
  -- how big the windows are (the layout: LootLayout.lua), and its grid
  rwSize = 1, rnSize = 1, wfSize = 1, wnSize = 1, fbSize = 1, lfSize = 1, clSize = 1, cdSize = 1, edGrid = true, edSnap = false, edStep = 32,
}
L.DEF = DEF
local ONLY = { lwLook = "list cards tiles", lwAt = "mouse own", lfDo = "leave delete", lfWhen = "always low", rwLook = "bars cards small", rwGrow = "down up side", fbLook = "window strip bag",
  dsPrice = "vendor auction higher", liWhen = "shift alt always" }
local filled
function L.c()
  local b = K.cfg()
  if type(b.loot) ~= "table" then b.loot = {} end
  local c = b.loot
  if filled ~= c then
    for k, v in pairs(DEF) do if type(c[k]) ~= type(v) then c[k] = K.copy(v) end end
    for k, l in pairs(ONLY) do if not (" " .. l .. " "):find(" " .. c[k] .. " ", 1, true) then c[k] = DEF[k] end end
    for q, v in pairs(DEF.lfQ) do local x = c.lfQ[q]; if x ~= "take" and x ~= "use" and x ~= "leave" then c.lfQ[q] = v end end
    for i = #c.rules, 1, -1 do local r = c.rules[i]; if type(r) ~= "table" or not L.FIELD[r.by] or r.v == nil or r.only ~= nil and (r.by ~= "kind" or type(r.only) ~= "table" or not next(r.only) or not L.GEAR[r.v]) then table.remove(c.rules, i) end end
    -- (user 2026-12-26: "only be visible in tooltip when holding shift": once for a set-up from before)
    if not c.liShift then c.liShift, c.liWhen = true, "shift" end
    filled = c
  end
  return c
end
L.PARTS = {
  { "lw", "Loot window", "loot_window", "B.O.A.B. shows its own window when you loot a body: what each thing is for, what it's worth, and one click to take it." },
  { "lf", "Loot filters", "loot_filter", "What you don't want stays on the body, or goes in your bag and gets deleted: your choice. Quest items are always taken." },
  { "rw", "Roll windows", "loot_roll", "Need, Greed or Pass in windows of your own: look, size, place, and what the item is for." },
  { "wf", "Bags almost full", "loot_warn", "A warning before it's too late, as quiet or as loud as you like." },
  { "fb", "Full bag helper", "loot_full", "Something won't fit? It asks which one you want, suggests what to delete for it, and does both with one button." },
  { "ds", "Delete suggestions", "loot_delete", "The cheapest things first. Never what a quest, your professions or your class can use." },
  { "ip", "Item Purpose", "loot_purpose", "Looks up what an item is good for. All the other parts use it, and you choose what it checks." },
  { "li", "Loot Information", "loot_info", "Tells you in the tooltip how often something drops, where it comes from and what it sells for." },
}
function L.on(part) return L.c()[part] == true and (part ~= "li" or L.hasDB()) end

local told = {}
function L.say(t, once)
  if once then if told[t] then return end told[t] = true end
  S:Print(t)
end

---------------------------------------------------------------------------
-- ForeverDB (load on demand) and the lists made from it
---------------------------------------------------------------------------
local function addonState(name)
  local A = C_AddOns or {}
  if A.IsAddOnLoaded and A.IsAddOnLoaded(name) then return true end
  if not (A.DoesAddOnExist and A.DoesAddOnExist(name)) then return false end
  if A.GetAddOnEnableState then
    local ok, v = pcall(A.GetAddOnEnableState, name, UnitName and clean(UnitName("player")) or nil)
    if ok and tonumber(v) then return v > 0 end
  end
  return true
end
function L.hasDB() return type(rawget(_G, "ForeverDB")) == "table" or addonState("ForeverDB") end
local ix, tried
-- the database, loaded the first time something needs it (never in a fight: it takes a moment)
function L.db(now)
  local D = rawget(_G, "ForeverDB")
  if type(D) ~= "table" then
    if not now or tried or combat() or not L.hasDB() then return nil end
    tried = true
    pcall((C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn, "ForeverDB")
    D = rawget(_G, "ForeverDB")
    if type(D) ~= "table" then return nil end
    L.stale()
  end
  -- (in three parts, each kept when it's whole: if the game stops one halfway because it takes too long, that one is done again)
  if not ix then
    local new = { use = {}, quest = {}, rep = {}, event = {}, box = {} }
    for _, r in pairs(type(D.recipe) == "table" and D.recipe or {}) do
      if type(r) == "table" and r.s then for item in pairs(type(r.re) == "table" and r.re or {}) do
        local u = new.use[item]; if not u then u = {}; new.use[item] = u end
        u[r.s] = (u[r.s] or 0) + 1
      end end
    end
    ix = new
  end
  if not ix.quests then
    ix.quest, ix.rep, ix.event = {}, {}, {}
    for q, x in pairs(type(D.qx) == "table" and D.qx or {}) do
      local f = D.qflag and D.qflag[q] or ""
      if type(x) == "table" and not f:find("u") and not (D.qgone and D.qgone[q]) then
        local t = f:find("e") and ix.event or f:find("p") and D.qrep and D.qrep[q] and ix.rep or ix.quest
        for _, k in ipairs({ 10, 21 }) do for _, item in ipairs(type(x[k]) == "table" and x[k] or {}) do
          if type(item) == "number" then local l = t[item]; if not l then l = {}; t[item] = l end; l[#l + 1] = q end
        end end
      end
    end
    ix.quests = true
  end
  if not ix.boxes then
    for _, r in pairs(type(D.idrop) == "table" and D.idrop or {}) do for i = 1, #r - 1, 2 do ix.box[r[i]] = true end end
    ix.boxes = true
  end
  return D, ix
end
-- some part that looks things up is on
function L.needsDB()
  local c = L.c()
  return (c.ip or c.li or c.lf or c.lw or c.rw or c.fb or c.ds) and L.hasDB() or false
end

---------------------------------------------------------------------------
-- An item as the rest here wants it: from a link, an id or a bag slot
---------------------------------------------------------------------------
function L.item(link, count, bound)
  local id = type(link) == "number" and link or tonumber(tostring(link):match("item:(%d+)"))
  if not id then return nil end
  local r = { id = id, link = type(link) == "string" and link or nil, count = count or 1, bound = bound }
  K.itemData(r)
  local ok, _, _, q = pcall(GII, r.link or id)
  r.quality = ok and tonumber(q) or nil
  if ok and r.quality then local ok2, _, _, _, _, _, _, _, _, _, icon = pcall(GII, r.link or id); r.icon = ok2 and icon or nil end
  if not r.icon and C_Item and C_Item.GetItemIconByID then local ok3, i = pcall(C_Item.GetItemIconByID, id); r.icon = ok3 and i or nil end
  return r
end

---------------------------------------------------------------------------
-- What it's worth
---------------------------------------------------------------------------
local mine                                             -- your own newest auction scan (ForeverDB's collector), read once
function L.auction(r)
  if r.bound or not r.id then return nil end
  local A = rawget(_G, "Auctionator")
  local api = type(A) == "table" and type(A.API) == "table" and A.API.v1
  if api and api.GetAuctionPriceByItemID then
    local ok, v
    if r.link and api.GetAuctionPriceByItemLink then ok, v = pcall(api.GetAuctionPriceByItemLink, "B.O.A.B.", r.link) end
    if not (ok and tonumber(v)) then ok, v = pcall(api.GetAuctionPriceByItemID, "B.O.A.B.", r.id) end
    if ok and tonumber(v) and v > 0 then return v end
  end
  local C = rawget(_G, "DBCollector")
  if mine == nil and type(C) == "table" and C.LatestAuction and not combat() then
    local ok, v = pcall(C.LatestAuction, C)
    mine = ok and type(v) == "table" and type(v.items) == "table" and v.items or false
  end
  local v = mine and mine[r.id]
  return type(v) == "table" and tonumber(v.median) and v.median > 0 and v.median or nil
end
-- the stack's worth in copper
function L.worth(r, mode)
  local n = r.count or 1
  local v = r.noValue and 0 or (r.price or 0) * n
  mode = mode or L.c().dsPrice
  if mode == "vendor" then return v end
  local a = (L.auction(r) or 0) * n
  if mode == "auction" then return a > 0 and a or v end
  return math.max(v, a)
end
-- what a full stack of it is worth, vendor or auction, whichever is higher (user 2026-12-27: "so stackable items can be valued
-- properly"). 0 = it doesn't stack; nil = not known yet
function L.stackWorth(r)
  local most = tonumber(r.maxStack)
  if not most or r.price == nil then return nil end
  return most > 1 and L.worth(setmetatable({ count = most }, { __index = r }), "higher") or 0
end
function L.money(v) return v and v > 0 and S.BiBMoney(v) or "|cff999999no price|r" end

---------------------------------------------------------------------------
-- What it's for
---------------------------------------------------------------------------
L.TYPES = {
  { "quest", "Quests I have", "", { 1, 0.82, 0.29 } }, { "later", "Quests I can still get", "", { 0.85, 0.71, 0.35 } },
  { "rep", "Reputation", "", { 0.5, 0.72, 0.88 } }, { "prof", "My professions", "", { 0.56, 0.81, 0.48 } },
  { "alt", "My other characters' professions", "", { 0.44, 0.79, 0.69 } }, { "order", "Orders in AltOrders", "", { 0.88, 0.66, 0.5 } },
  { "cls", "My class", "", { 0.78, 0.61, 0.94 } }, { "gear", "Better gear", "", { 0.43, 0.86, 0.43 } },
  { "ah", "Worth a lot at auction", "", { 0.94, 0.84, 0.54 } }, { "dis", "Disenchanting", "", { 0.72, 0.63, 1 } },
  { "key", "Keys", "", { 1, 0.69, 0.35 } }, { "open", "Things to open", "", { 0.62, 0.85, 0.91 } }, { "event", "Holidays and events", "", { 1, 0.6, 0.75 } },
}
L.TYPE = {}
-- (the picture: a dot with a little sign in it, 32 x 32 because it's shown at 14 to 18. A big one squeezed down gets ragged edges)
for i, t in ipairs(L.TYPES) do t[3] = own.MEDIA .. "UI\\use_" .. t[1]; L.TYPE[t[1]] = { id = t[1], name = t[2], pic = t[3], col = t[4], n = i } end
local PROF = { [129] = "First Aid", [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy", [182] = "Herbalism", [185] = "Cooking",
  [186] = "Mining", [197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting", [356] = "Fishing", [393] = "Skinning" }
local TEACH = { [1] = 165, [2] = 197, [3] = 202, [4] = 164, [5] = 185, [6] = 171, [7] = 129, [8] = 333, [9] = 356 }      -- a recipe's kind -> its profession

local cache = {}
local function forget() wipe(cache); L.qmap = nil end
function L.stale()
  forget()
  if not S.db then return end
  for _, e in pairs(L.loot or {}) do if e.kind == "item" and e.r and not e.gone and not e.bin and L.c().lf then e.want, e.why = L.wanted(e.r) end end
  if L.findBad then L.findBad() end
  if L.redraw then L.redraw() end
end
local soon
local function staleSoon()
  if not S.db then return end
  local c, on = L.c(), false
  for _, x in ipairs(L.PARTS) do if c[x[1]] then on = true end end
  if not on then return end
  forget()                                                -- (what's looked up from now on is right at once; only the drawing waits)
  if soon then return end
  soon = true
  C_Timer.After(1.5, function() soon = nil; L.stale() end)
end

-- your professions, and every character's as it was when it last logged in
local function readProfs()
  local key = K.charKey()
  if not key or not GetProfessions then return end
  local l, any = {}, false
  local a = { GetProfessions() }
  for i = 1, 6 do
    if a[i] then
      local ok, _, _, rank, _, _, _, line = pcall(GetProfessionInfo, a[i])
      line = ok and clean(line)
      if type(line) == "number" then l[line] = tonumber(clean(rank)) or 1; any = true end
    end
  end
  local g = K.G()
  g.lootProfs = type(g.lootProfs) == "table" and g.lootProfs or {}
  if any or not g.lootProfs[key] then g.lootProfs[key] = l end
end
function L.profs()
  local g, key = K.G(), K.charKey()
  return key and type(g.lootProfs) == "table" and type(g.lootProfs[key]) == "table" and g.lootProfs[key] or {}
end
-- { [line] = "Pulsina" }: another character of yours with it, on this realm and ruleset
local function altProfs()
  local out, g, key = {}, K.G(), K.charKey()
  local realm = key and key:match("%-(.*)$")
  local chars = S.BiBBankStore and S.BiBBankStore().chars or {}
  local rules = S.BiBRulesOf and key and S.BiBRulesOf(key, chars[key])
  for k, l in pairs(type(g.lootProfs) == "table" and g.lootProfs or {}) do
    if k ~= key and type(l) == "table" and k:match("%-(.*)$") == realm then
      local theirs = S.BiBRulesOf and S.BiBRulesOf(k, chars[k])
      if theirs == nil or rules == nil or theirs == rules then for line in pairs(l) do out[line] = out[line] or k:match("^[^%-%s]+") end end
    end
  end
  return out
end

-- what your quests still want: { [item id or lower-case name] = { title, have, need } }
local function questWants()
  if L.qmap then return L.qmap end
  local out = {}
  L.qmap = out
  local Q = C_QuestLog
  if not (Q and Q.GetNumQuestLogEntries and Q.GetInfo) then return out end
  local D = L.db()
  for i = 1, tonumber(clean((Q.GetNumQuestLogEntries()))) or 0 do
    local ok, info = pcall(Q.GetInfo, i)
    if ok and type(info) == "table" and not info.isHeader and clean(info.questID) then
      local id, title = info.questID, clean(info.title) or "a quest"
      local ok2, obj = pcall(Q.GetQuestObjectives, id)
      for _, o in ipairs(ok2 and type(obj) == "table" and obj or {}) do
        local t = clean(o.text)
        if clean(o.type) == "item" and type(t) == "string" then
          local name = t:gsub("%d+%s*/%s*%d+", ""):gsub("^[%s:]+", ""):gsub("[%s:]+$", ""):lower()
          if name ~= "" then out[name] = { title, clean(o.numFulfilled), clean(o.numRequired) } end
        end
      end
      local x = D and D.qx and D.qx[id]
      if type(x) == "table" then
        for _, k in ipairs({ 10, 21 }) do for _, item in ipairs(type(x[k]) == "table" and x[k] or {}) do if type(item) == "number" then out[item] = out[item] or { title } end end end
        if type(x[18]) == "number" and x[18] > 0 then out[x[18]] = out[x[18]] or { title } end
      end
    end
  end
  return out
end

local band = bit and bit.band
-- a quest this character can still get (as far as the database knows)
function L.canGet(D, q)
  local Q = C_QuestLog
  if Q and Q.IsQuestFlaggedCompleted then local ok, v = pcall(Q.IsQuestFlaggedCompleted, q); if ok and clean(v) then return false end end
  local f, x = D.qflag and D.qflag[q] or "", D.qx and D.qx[q] or {}
  local side = UnitFactionGroup and clean(UnitFactionGroup("player"))
  if f:find("A") and side == "Horde" or f:find("H") and side == "Alliance" then return false end
  local _, _, race = UnitRace("player")
  local _, _, cls = UnitClass("player")
  race, cls = clean(race), clean(cls)
  if band then
    if tonumber(x[1]) and x[1] > 0 and tonumber(race) and race <= 31 and band(x[1], 2 ^ (race - 1)) == 0 then return false end
    if tonumber(x[2]) and x[2] > 0 and tonumber(cls) and band(x[2], 2 ^ (cls - 1)) == 0 then return false end
  end
  return true
end
local function questName(D, q) local r = D.quest and D.quest[q]; return type(r) == "table" and type(r[1]) == "string" and r[1] or "quest " .. q end

local INV = { INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
  INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 } }
local BEST = { WARRIOR = 4, PALADIN = 4, HUNTER = 3, SHAMAN = 3, ROGUE = 2, DRUID = 2, PRIEST = 1, MAGE = 1, WARLOCK = 1 }
-- a higher item level than what you wear there (nil: no, or not for you)
local function better(r)
  local slots = r.equipLoc and INV[r.equipLoc]
  if not slots or not (r.classID == 2 or r.classID == 4) or not tonumber(r.ilvl) or K.cant(r) then return nil end
  if r.classID == 4 and (r.subID or 0) >= 1 and (r.subID or 0) <= 4 and r.equipLoc ~= "INVTYPE_CLOAK" then
    local _, token = UnitClass("player")
    local best = BEST[clean(token)] or 1
    if best >= 3 and (tonumber(clean(UnitLevel("player"))) or 1) < 40 then best = best - 1 end
    if r.subID ~= best then return nil end
  end
  local worn
  for _, s in ipairs(slots) do
    local link = clean(GetInventoryItemLink("player", s))
    local l = 0
    if link then
      local ok, v = pcall((C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo, link)
      l = ok and tonumber(v) or nil
      if l and link == r.link then return nil end
    end
    if not l then return nil end                       -- (what you wear isn't loaded yet)
    worn = worn and math.min(worn, l) or l
  end
  if r.ilvl > worn then return worn end
end

local function lineName(line) return PROF[line] or "a profession" end
-- everything an item is for: { { type, text }, ... }, best first; nil while the game hasn't loaded it
local function allUses(r)
  local id = tonumber(r.id)
  if not id then return {} end
  local key = (r.link or id) .. (r.bound and "b" or "") .. (r.quest and "q" or "") .. (r.questStart and "s" or "") .. (r.lootable and "l" or "")
  local u = cache[key]
  if u then return u end
  u = {}
  local function put(t, s) u[#u + 1] = { t, s } end
  local D, I = L.db()
  local want = questWants()
  local w = want[id] or r.name and want[r.name:lower()]
  if w then put("quest", "Quest: " .. w[1] .. (tonumber(w[2]) and tonumber(w[3]) and ", " .. w[2] .. " of " .. w[3] or ""))
  elseif r.questStart then put("quest", "Starts a quest")
  elseif r.quest then put("quest", "Quest item") end
  local mineP, theirs = L.profs(), altProfs()
  if D then
    local st = D.start and D.start[id]
    if st and not r.questStart and L.canGet(D, st) then put("later", "Starts the quest " .. questName(D, st)) end
    if not w then
      local n, first = 0, nil
      for _, q in ipairs(I.quest[id] or {}) do if L.canGet(D, q) then n = n + 1; first = first or q end end
      if n > 0 then
        local lv = D.quest and D.quest[first] and tonumber(D.quest[first][3])
        put("later", "Quest you can still get: " .. questName(D, first) .. (n > 1 and " and " .. (n - 1) .. " more" or lv and lv > 1 and " (level " .. lv .. ")" or ""))
      end
    end
    for _, q in ipairs(I.rep[id] or {}) do
      local fac = next(type(D.qrep[q]) == "table" and D.qrep[q] or {})
      put("rep", "Reputation: " .. (fac and D.rfac and type(D.rfac[fac]) == "string" and D.rfac[fac] or questName(D, q))) break
    end
    for _, t in ipairs({ { mineP, "prof" }, { theirs, "alt" } }) do
      local names = {}
      for line, n in pairs(I.use[id] or {}) do if t[1][line] and not (t[2] == "alt" and mineP[line]) then names[#names + 1] = { lineName(line), n, t[1][line] } end end
      table.sort(names, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
      if names[1] then put(t[2], (t[2] == "alt" and names[1][3] .. "'s " or "") .. names[1][1] .. ": " .. names[1][2] .. (names[1][2] == 1 and " recipe" or " recipes") .. (names[2] and ", also " .. names[2][1] or "")) end
    end
    local e = I.event[id]
    if e then put("event", "Holiday: " .. questName(D, e[1])) end
  end
  local teach = r.classID == 9 and TEACH[r.subID or 0]
  if teach then
    if mineP[teach] and not K.cant(r) then put("prof", "You can learn it (" .. lineName(teach) .. ")")
    elseif theirs[teach] and not mineP[teach] then put("alt", theirs[teach] .. " may learn it (" .. lineName(teach) .. ")") end
  end
  if K.isTool(r) then put("prof", "A profession's tool") end
  -- AltOrders: what this character has to make or send, and what it needs for that
  local A = rawget(_G, "AltOrders")
  local db = type(A) == "table" and type(A.db) == "table" and A.db
  if db and type(db.orders) == "table" then
    local me = UnitGUID and clean(UnitGUID("player"))
    for _, o in pairs(db.orders) do
      if type(o) == "table" and o.who == me and (tonumber(o.sent) or 0) < (tonumber(o.n) or 0) then
        local to = type(db.chars) == "table" and type(db.chars[o.to]) == "table" and db.chars[o.to].short or "another character"
        local q = type(db.reqs) == "table" and type(db.reqs[o.req]) == "table" and db.reqs[o.req]
        local rec = D and q and q.spell and D.recipe and D.recipe[q.spell]
        if o.item == id then put("order", to .. " ordered " .. o.n) break
        elseif type(rec) == "table" and type(rec.re) == "table" and rec.re[id] then put("order", "For what " .. to .. " ordered") break end
      end
    end
  end
  if K.classItem(r) then put("cls", "For your class")
  elseif r.classID == 0 and (r.quality or 1) > 0 and not K.cant(r) then put("cls", "You can use it") end
  local worn = better(r)
  if worn then put("gear", worn > 0 and "Higher item level (" .. r.ilvl .. ", yours " .. worn .. ")" or "You wear nothing there") end
  local a = L.auction(r)
  if a and a >= L.c().ipMin * 10000 then put("ah", "Sells for about " .. S.BiBMoney(a)) end
  if (r.classID == 2 or r.classID == 4) and (r.quality or 0) >= 2 and (r.quality or 0) <= 4 and (mineP[333] or theirs[333]) then
    put("dis", (mineP[333] and "You" or theirs[333]) .. " can disenchant it")
  end
  if r.classID == 13 then put("key", "A key") end
  if r.lootable or I and I.box[id] then put("open", "Right-click to open it") end
  table.sort(u, function(x, y) return L.TYPE[x[1]].n < L.TYPE[y[1]].n end)
  if r.name then cache[key] = u end
  return u
end
-- the ones you check for (Item Purpose's ticks). A quest you have always counts
function L.uses(r)
  local c, out = L.c(), {}
  for _, u in ipairs(allUses(r)) do if u[1] == "quest" or c["ip" .. u[1]] then out[#out + 1] = u end end
  return out
end
function L.why(r) local u = L.uses(r)[1]; if u then return u[2], L.TYPE[u[1]].col end return "No use found", { 0.62, 0.58, 0.55 } end

---------------------------------------------------------------------------
-- The loot filter: wanted or not
---------------------------------------------------------------------------
-- The types of weapons (class 2) and armour (class 4), in groups (user 2026-12-27: "Should allow choosing of 2h weapons and which armor
-- type, cloth leather mail plate"). The number is the game's own subclass; "cloak" stands apart, because the game calls every cloak
-- cloth, whoever wears it.
L.GEAR = {
  [2] = { { "Two-handed", { { 8, "Swords" }, { 1, "Axes" }, { 5, "Maces" }, { 6, "Polearms" }, { 10, "Staves" } } },
    { "One-handed", { { 7, "Swords" }, { 0, "Axes" }, { 4, "Maces" }, { 15, "Daggers" }, { 13, "Fist weapons" } } },
    { "Ranged", { { 2, "Bows" }, { 18, "Crossbows" }, { 3, "Guns" }, { 16, "Thrown" }, { 19, "Wands" } } },
    { "Other", { { 20, "Fishing poles" }, { 14, "Miscellaneous" } } } },
  [4] = { { "Armour type", { { 1, "Cloth" }, { 2, "Leather" }, { 3, "Mail" }, { 4, "Plate" } } },
    { "The rest", { { "cloak", "Cloaks" }, { 6, "Shields" }, { 0, "Jewellery, trinkets, off-hands" }, { "relic", "Librams, idols, totems" }, { "other", "Shirts, tabards, anything else" } } } },
}
local RELIC = { [7] = true, [8] = true, [9] = true, [10] = true, [11] = true }
-- (class 4, subclass 0 holds everything without a material: the jewellery, but shirts, tabards and dresses too)
local JEWEL = { INVTYPE_NECK = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true, INVTYPE_HOLDABLE = true }
local KNOWN = {}
for v, l in pairs(L.GEAR) do KNOWN[v] = {}; for _, g in ipairs(l) do for _, x in ipairs(g[2]) do KNOWN[v][x[1]] = true end end end
-- the one tick an item belongs to (what has none of its own: "Miscellaneous" / "Shirts, tabards, anything else"). nil: not known, no tick
function L.gearType(r)
  local sub, at = r.subID, r.equipLoc
  if not sub then return nil end
  if r.classID ~= 4 then return KNOWN[2][sub] and sub or 14 end
  if at == nil then return nil end
  if at == "INVTYPE_CLOAK" then return "cloak" end
  if at == "INVTYPE_BODY" or at == "INVTYPE_TABARD" then return "other" end
  if RELIC[sub] then return "relic" end
  if sub == 0 then return JEWEL[at] and 0 or "other" end
  return KNOWN[4][sub] and sub or "other"
end
-- "Two-handed, Daggers": a whole group by its name
function L.gearText(v, only)
  local t = {}
  for _, g in ipairs(L.GEAR[v]) do
    local n = {}
    for _, x in ipairs(g[2]) do if only[x[1]] then n[#n + 1] = x[2] end end
    if #n == #g[2] and v == 2 and g[1] ~= "Other" then t[#t + 1] = g[1]
    else for _, x in ipairs(n) do t[#t + 1] = (v == 2 and #n > 0 and (x == "Swords" or x == "Axes" or x == "Maces")) and (g[1] .. " " .. x:lower()) or x end end
  end
  return table.concat(t, ", ")
end
-- your own rules: { by, v, keep = true / false }: the first one that fits decides. only = { [type] = true }: just these types of
-- weapons or armour (nil: all of them)
L.FIELD = {
  kind = { "Kind is", function(r, v, x) return r.classID == v and (not x.only or x.only[L.gearType(r) or ""] == true) end },
  under = { "Worth less than", function(r, v) local w = L.worth(r, "higher"); return w > 0 and w < v * 100 end },      -- (no price: not known)
  over = { "Worth more than", function(r, v) return L.worth(r, "higher") > v * 100 end },
  -- (only what stacks, and only with a price)
  sunder = { "Full stack worth less than", function(r, v) local w = L.stackWorth(r) or 0; return w > 0 and w < v * 100 end },
  sover = { "Full stack worth more than", function(r, v, x)
    local w = L.stackWorth(r)
    if w == nil then return x.keep == true end              -- (not known yet: one you want stays wanted)
    return w > v * 100
  end },
  name = { "Name has", function(r, v) return r.name ~= nil and r.name:lower():find(tostring(v):lower(), 1, true) ~= nil end },
  ilvl = { "Gear under item level", function(r, v) return (r.classID == 2 or r.classID == 4) and (r.ilvl or 999) < v end },
  colour = { "Colour is", function(r, v) return r.quality == v end },
  cant = { "I can't use it", function(r) return K.cant(r) and true or false end },
}
-- true = wanted; false, why = not
function L.wanted(r)
  local c = L.c()
  local id = tonumber(r.id)
  if not id then return true, "" end
  local uses = L.uses(r)
  if uses[1] and uses[1][1] == "quest" or r.quest or r.questStart then return true, "For a quest" end
  if c.keep[id] then return true, "On your Always list" end
  if c.never[id] then return false, "On your Never list" end
  -- (these only the Never list turns away)
  local q = tonumber(r.quality)
  if not r.name or not q then return true, "Not known yet" end
  if q > 3 or r.classID == 1 or r.classID == 11 or r.classID == 13 then return true, "" end
  for _, x in ipairs(c.rules) do
    if not x.off and L.FIELD[x.by] then
      local ok, hit = pcall(L.FIELD[x.by][2], r, x.v, x)
      if ok and hit then return x.keep == true, "Your rule: " .. L.ruleText(x) end
    end
  end
  local how = c.lfQ[q] or "take"
  if how == "take" then return true, "" end
  if uses[1] and (how == "use" or c.lfPurpose) then return true, uses[1][2] end
  if (how == "use" or c.lfPurpose and q > 0) and not L.db() then return true, "Can't look it up without ForeverDB" end
  if c.lfMin > 0 and (r.price == nil or L.worth(r, "higher") >= c.lfMin * 100) then return true, "Worth enough" end
  if c.lfStack > 0 then
    local w = L.stackWorth(r)
    if w == nil or w >= c.lfStack * 100 then return true, "A full stack is worth enough" end
  end
  return false, how == "use" and "No use found" or "You don't want this colour"
end
L.QNAME = { [0] = "Grey", [1] = "White", [2] = "Green", [3] = "Blue", [4] = "Purple" }
function L.ruleText(x)
  local f = L.FIELD[x.by]
  local v = x.v
  if x.by == "kind" and x.only and L.GEAR[v] then return K.typeName(v) .. ": " .. L.gearText(v, x.only) end
  if x.by == "kind" then v = K.typeName(v) elseif x.by == "colour" then v = L.QNAME[v] or v
  elseif x.by == "under" or x.by == "over" or x.by == "sunder" or x.by == "sover" then v = S.BiBMoney(v * 100) elseif x.by == "cant" then v = "" end
  return f[1] .. (v ~= "" and " " .. tostring(v) or "")
end

---------------------------------------------------------------------------
-- What could go, and what is safe
---------------------------------------------------------------------------
-- why it must stay (nil: it could go)
function L.safe(r)
  local c, id = L.c(), tonumber(r.id)
  if not id then return "Not known yet" end
  if id == 6948 then return "Your hearthstone" end
  local uses = L.uses(r)
  if r.quest or r.questStart or uses[1] and uses[1][1] == "quest" then return uses[1] and uses[1][2] or "Quest item" end
  if c.keep[id] then return "On your Always list" end
  if S.BiBHearth and S.BiBHearth.find and S.BiBHearth.find(id) then return "On your active bar" end
  if not r.name then return "Not known yet" end
  if c.never[id] then return nil end
  if (r.quality or 1) >= 4 then return "Too good to delete" end
  if r.classID == 1 or r.classID == 11 then return "A bag" end
  if r.classID == 13 then return "A key" end
  if r.classID == 6 then return "Ammo" end
  if K.inSet(id) then return "In one of your equipment sets" end
  if K.isTool(r) then return "A profession's tool" end
  if S.BiBIsTracked and S.BiBIsTracked(id) then return "You keep count of it" end
  for _, u in ipairs(uses) do
    if not (u[1] == "prof" and not c.dsProf or u[1] == "alt" and not c.dsAlt or u[1] == "cls" and not c.dsClass) then return u[2] end
  end
  if (r.quality or 1) > 0 then
    if not L.db() then return "Can't look it up without ForeverDB" end
    if (r.price or 0) == 0 then return "Can't be sold: it may be needed somewhere" end
  end
end
-- your bags: what could go (cheapest first), and what can't with the reason
function L.candidates()
  local go, stay = {}, {}
  for _, r in ipairs((K.scan(true))) do
    if not r.empty then
      local why = L.safe(r)
      r.worth = L.worth(r)
      if why then r.safe = why; stay[#stay + 1] = r elseif not r.locked then go[#go + 1] = r end
    end
  end
  local function less(a, b)
    if a.worth ~= b.worth then return a.worth < b.worth end
    if (a.quality or 0) ~= (b.quality or 0) then return (a.quality or 0) < (b.quality or 0) end
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
  end
  table.sort(go, less); table.sort(stay, less)
  return go, stay
end
-- free slots any item can go in
function L.free()
  local n = 0
  for _, bag in ipairs(S.BiBBags()) do
    if K.family(bag) == 0 then for slot = 1, K.numSlots(bag) do if not K.slotInfo(bag, slot) then n = n + 1 end end end
  end
  return n
end
-- two part stacks of the same thing: { { name, stacks }, ... } (it only says so: B.O.A.B. never moves your items)
function L.halves()
  local by, out = {}, {}
  for _, r in ipairs((K.scan(true))) do
    if not r.empty and (r.maxStack or 1) > 1 and (r.count or 1) < r.maxStack and r.name then
      local e = by[r.id]; if not e then e = { name = r.name, n = 0, sum = 0, max = r.maxStack }; by[r.id] = e; out[#out + 1] = e end
      e.n, e.sum = e.n + 1, e.sum + (r.count or 1)
    end
  end
  for i = #out, 1, -1 do local e = out[i]; if e.n - math.ceil(e.sum / e.max) < 1 then table.remove(out, i) end end
  return out
end

---------------------------------------------------------------------------
-- Deleting. Only ever called straight from a click of yours (see the top): how = "button" (a Delete button), "loot" (your
-- click in B.O.A.B.'s loot window), "world" (your click on a body)
---------------------------------------------------------------------------
function L.log(how)
  local g = K.G()
  g.lootDel = type(g.lootDel) == "table" and g.lootDel or {}
  local t = g.lootDel[how]
  if type(t) ~= "table" then t = { ok = 0, no = 0 }; g.lootDel[how] = t end
  t.ok, t.no = tonumber(t.ok) or 0, tonumber(t.no) or 0
  return t
end
local WAY = { loot = "a click in the loot window", world = "a click on a body" }
local blocked, last
local function onBlock(_, _, fn) if type(clean(fn)) == "string" and fn:find("DeleteCursorItem") then blocked = true end end
S:On("ADDON_ACTION_BLOCKED", onBlock); S:On("ADDON_ACTION_FORBIDDEN", onBlock)
-- returns true, or false and why (no why: nothing worth saying)
function L.delete(r, how)
  if combat() then return false, "Not in a fight" end
  if last and GetTime() - last < 0.5 then return false end                   -- (a double click is one click)
  if GetCursorInfo and GetCursorInfo() then return false, "Something is on your mouse" end
  if SpellIsTargeting and SpellIsTargeting() or InRepairMode and InRepairMode() then return false, "Your mouse is waiting to pick an item for something else" end
  -- looked at once more, right now: still the same thing, and still nothing against it
  local now = K.slotInfo(r.bag, r.slot)
  if not now or now.id ~= r.id or now.link ~= r.link or (now.count or 1) ~= (r.count or 1) or now.locked then return false, "It isn't there any more" end
  forget()
  now.bag, now.slot, now.count = r.bag, r.slot, now.count or 1
  K.itemData(now); now.quest, now.questStart = K.questInfo(r.bag, r.slot)
  if r.unwanted then
    L.findBad()
    local still
    for _, x in ipairs(L.bad) do if x.bag == r.bag and x.slot == r.slot and x.id == r.id then still = true end end
    if not still then return false, "It's wanted now" end
  elseif L.safe(now) then return false, "Keep it: " .. L.safe(now) end
  blocked = nil
  local p = r.unwanted and L.pend[r.id]
  local n = p and p.n
  K.pickup(r.bag, r.slot)
  local kind, id = GetCursorInfo()
  if kind ~= "item" or id ~= r.id then ClearCursor() return false, "The game didn't hand it over" end
  local unmute = S.MuteBlockedReports and S.MuteBlockedReports()
  pcall(DeleteCursorItem)
  -- (the game may answer with a window that offers to switch the addon off: we know, and it's counted below)
  if blocked and StaticPopup_Hide then StaticPopup_Hide("ADDON_ACTION_FORBIDDEN", A) end
  last = GetTime()
  if type(unmute) == "function" then C_Timer.After(1.5, unmute) end
  local gone = not GetCursorInfo()
  local log = L.log(how)
  if not gone then
    log.no, log.why = log.no + 1, blocked and "blocked" or "still on the mouse"
    if how == "button" then                            -- (good things: the game asks itself. It stays on the mouse for that)
      if UIErrorsFrame then UIErrorsFrame:AddMessage("Click the ground to delete it: the game wants to ask you itself.", 1, 0.82, 0) end
      return false, "Click the ground: the game asks you itself"
    end
    ClearCursor()
    if log.ok == 0 and log.no >= 2 and not log.off then
      log.off = true
      L.say("The game doesn't let " .. WAY[how] .. " delete things. That's off now; the Delete button does it.")
    end
    if L.redraw then L.redraw() end
    return false, "The game didn't allow it"
  end
  log.ok = log.ok + 1
  for i = #L.bad, 1, -1 do local x = L.bad[i]; if x.bag == r.bag and x.slot == r.slot then table.remove(L.bad, i) end end
  if p and r.guid then p.ids[r.guid] = nil; p.own[r.guid] = true end      -- (it can still be seen until the server answers: not counted any more)
  if p then p.n = n - (r.count or 1); if p.n <= 0 then L.pend[r.id] = nil end end
  -- (a second later it must really be gone)
  C_Timer.After(1.2, function()
    local s = K.slotInfo(r.bag, r.slot)
    if s and s.id == r.id and (s.count or 1) == (r.count or 1) then log.ok = math.max(0, log.ok - 1); log.no, log.why = log.no + 1, "came back" end
    if L.redraw then L.redraw() end
  end)
  if L.c().lfTell or how == "button" then L.say("Deleted " .. (r.link or r.name or "an item") .. (r.count and r.count > 1 and " x" .. r.count or "") .. ".") end
  return true
end

-- "Delete unwanted": what the filter took off bodies and doesn't want. Every stack in the game has a name of its own (its
-- GUID), so what you had can't be mixed up with what came. L.pend[item] = { own = { [guid] = true }: the ones you had, in your
-- bags or worn; ids = { [guid] = how many }: the ones that came off a body; n = how many came in all; at = when the last one
-- did }. Only those in `ids` go. Something added to one, bought, mailed or got from a quest: that stack stays. This session's only
L.pend, L.bad = {}, {}
local function guid(bag, slot)
  local ok, g = pcall(function()
    local at = slot and ItemLocation:CreateFromBagAndSlot(bag, slot) or ItemLocation:CreateFromEquipmentSlot(bag)
    return C_Item.DoesItemExist(at) and C_Item.GetItemGUID(at) or nil
  end)
  g = ok and clean(g) or nil
  return type(g) == "string" and g or nil
end
local function stacks(id)
  local l = {}
  for _, bag in ipairs(S.BiBBags()) do for slot = 1, K.numSlots(bag) do
    local r = K.slotInfo(bag, slot)
    if r and r.id == id then r.bag, r.slot, r.count, r.guid = bag, slot, r.count or 1, guid(bag, slot); l[#l + 1] = r end
  end end
  return l
end
-- e is about to be taken although nobody wants it: everything of it you have right now is yours
local function note(e)
  local id = e.r.id
  local p = L.pend[id] or { n = 0, ids = {} }
  L.pend[id] = p
  p.own = {}
  for _, r in ipairs(stacks(id)) do if r.guid and not p.ids[r.guid] then p.own[r.guid] = true end end
  for i = 1, 19 do local g = guid(i); if g then p.own[g] = true; p.ids[g] = nil end end
  e.bin = true
end
-- it really left the body
local function came(e)
  local p = e.bin and L.pend[e.r.id]
  e.bin = nil
  if not p then return end
  p.n, p.at = p.n + e.count, GetTime()
  C_Timer.After(2.1, function() L.findBad(); if L.drawBin then L.drawBin() end end)
end
local function onWay(id) for _, e in pairs(L.loot) do if e.bin and e.r and e.r.id == id then return true end end end
function L.findBad()
  wipe(L.bad)
  local c = L.c()
  if not c.lf or c.lfDo ~= "delete" then wipe(L.pend) return end
  for id, p in pairs(L.pend) do
    local way = onWay(id)
    local fresh = way or p.at and GetTime() - p.at < 2      -- (the bags and the body don't always tell in the same order)
    local mine, sum = {}, 0
    for _, r in ipairs(stacks(id)) do
      local g = r.guid
      if g and not p.own[g] then
        local had = p.ids[g]
        if fresh then p.ids[g] = r.count                      -- (it came just now, or something went on top of it)
        elseif not had or r.count > had then p.ids[g] = nil; p.own[g] = true      -- (came another way, or you put yours on it)
        else p.ids[g] = r.count end
        if p.ids[g] then mine[#mine + 1] = r; sum = sum + r.count end
      end
    end
    if sum > p.n then
      if not way then L.pend[id] = nil end                 -- (more than came off bodies: it can't be told apart)
    else
      if not fresh then p.n = sum; if sum == 0 then L.pend[id] = nil end end
      -- (what the clean-up list never suggests for being yours isn't deleted here either)
      local keep = K.inSet(id) or S.BiBIsTracked and S.BiBIsTracked(id) or S.BiBHearth and S.BiBHearth.find and S.BiBHearth.find(id)
      for _, r in ipairs(mine) do
        r.unwanted = true
        K.itemData(r); r.quest, r.questStart = K.questInfo(r.bag, r.slot)
        if not keep and not r.locked and not L.wanted(r) then L.bad[#L.bad + 1] = r end
      end
    end
  end
  table.sort(L.bad, function(x, y) local v, w = L.worth(x), L.worth(y); if v ~= w then return v < w end; if x.bag ~= y.bag then return x.bag < y.bag end return x.slot < y.slot end)
end
-- "Really delete?" is on the button: a double click isn't a yes
function L.ask() L.askedAt = GetTime() end
function L.tooFast() return L.askedAt ~= nil and GetTime() - L.askedAt < 0.5 end
function L.due() return L.bad[1] ~= nil and (L.c().lfWhen ~= "low" or L.free() < 5) end
-- your own click deletes one too: not for green and better while "Ask again" is on
function L.ownClick(how)
  local c = L.c()
  if not (c.lf and c.lfDo == "delete" and c.lfOwn) or L.log(how).off or combat() or not L.due() then return false end
  for _, r in ipairs(L.bad) do
    if not (c.lfAsk and (r.quality or 1) >= 2) then return (L.delete(r, how)) end      -- (one a click, whatever comes of it)
  end
  return false
end
-- the click on a body: right mouse button down on something dead
local hooked
function L.hookWorld()
  if hooked or not (WorldFrame and WorldFrame.HookScript) then return end
  hooked = true
  WorldFrame:HookScript("OnMouseDown", function(_, b)
    if b ~= "RightButton" or not L.bad[1] or not L.c().lf then return end
    local ok, dead = pcall(function() return clean(UnitExists("mouseover")) and clean(UnitIsDead("mouseover")) and not clean(UnitIsPlayer("mouseover")) end)
    if ok and dead then L.ownClick("world") end
  end)
end

---------------------------------------------------------------------------
-- Auto loot: with the filter on B.O.A.B. takes the loot itself, or the game would take everything first. The game's own
-- setting is off meanwhile (that also keeps quick-loot addons quiet) and comes back when the filter goes off or you log out
---------------------------------------------------------------------------
local ours
local function store() local g = K.G(); g.lootAuto = type(g.lootAuto) == "table" and g.lootAuto or {}; return g.lootAuto, K.charKey() or "?" end
local function cvar(v)
  local get, set = (C_CVar and C_CVar.GetCVar) or GetCVar, (C_CVar and C_CVar.SetCVar) or SetCVar
  if v == nil then local ok, x = pcall(get, "autoLootDefault"); return ok and tostring(clean(x)) == "1" end
  ours = true; pcall(set, "autoLootDefault", v and "1" or "0"); ours = nil
end
-- is auto loot on for this character (the one you chose, whoever does it)
function L.auto() local t, k = store(); if t[k] ~= nil then return t[k] == true end return cvar() end
function L.setAuto(v) local t, k = store(); if L.c().lf then t[k] = v and true or false; cvar(false) else t[k] = nil; cvar(v) end end
function L.applyAuto()
  local t, k = store()
  if L.c().lf then
    if t[k] == nil then t[k] = cvar() elseif cvar() then t[k] = true end
    if cvar() then cvar(false) end
  elseif t[k] ~= nil then if t[k] then cvar(true) end; t[k] = nil end
end
S:On("CVAR_UPDATE", function(_, name, v)
  if ours or name ~= "autoLootDefault" or not S.db or not L.c().lf then return end
  if tostring(v) == "1" then L.setAuto(true) end
end)
S:On("PLAYER_LOGOUT", function()
  if not S.db then return end
  local c, k2 = L.c(), rawget(_G, "KeepOrTossDB")
  if c.lf then local t, k = store(); if t[k] then cvar(true) end end
  if c.kotWas and type(k2) == "table" then k2.makeRoomLooting = true end      -- (its own again, should B.O.A.B. not be there next time)
end)

---------------------------------------------------------------------------
-- The body you're looting: L.loot = { [slot] = { slot, r, name, icon, count, quality, kind, locked, want, why, gone } }
---------------------------------------------------------------------------
L.loot, L.open = {}, false
local function readSlot(i)
  local ok, icon, name, count, cur, q, locked, isQuest, questID = pcall(GetLootSlotInfo, i)
  if not ok or not clean(icon) then return nil end
  local kind = GetLootSlotType and clean(GetLootSlotType(i)) or 1
  if kind == 0 then return nil end
  local e = { slot = i, icon = clean(icon), name = clean(name) or "", count = tonumber(clean(count)) or 1, quality = tonumber(clean(q)) or 1, locked = clean(locked) and true or false, want = true, why = "" }
  if kind == 2 then e.kind, e.quality = "money", 1; e.name = e.name:gsub("\n", " ")
  elseif kind == 3 then e.kind = "currency"
  else
    e.kind = "item"
    e.link = clean(GetLootSlotLink(i))
    e.r = e.link and L.item(e.link, e.count) or { count = e.count }
    e.r.quality, e.r.name = e.quality, e.r.name or (e.name ~= "" and e.name or nil)
    e.r.quest, e.r.questStart = (clean(isQuest) or clean(questID)) and true or false, clean(questID) and true or false
    if L.c().lf then e.want, e.why = L.wanted(e.r) end
  end
  return e
end
function L.read()
  local was = L.loot
  L.loot = {}
  for i = 1, tonumber(clean(GetNumLootItems())) or 0 do L.loot[i] = readSlot(i); if L.loot[i] and was[i] then L.loot[i].asked, L.loot[i].bin = was[i].asked, was[i].bin end end
end
-- a body you can skin: a beast or dragonkin, and you know how
local function canSkin()
  if not L.profs()[393] then return false end
  local D = L.db()
  if not (D and D.ctype and GetLootSourceInfo) then return true end      -- (can't tell: as if)
  for i in pairs(L.loot) do
    local ok, guid = pcall(GetLootSourceInfo, i)
    guid = ok and clean(guid)
    local kind, npc
    if type(guid) == "string" then kind, npc = guid:match("^(%a+)%-.-%-(%d+)%-%x+$") end
    if kind == "Creature" then local t = D.ctype[tonumber(npc)]; t = type(t) == "table" and t[1]; if t == nil or t == "Beast" or t == "Dragonkin" then return true end end
  end
  return false
end
function L.threshold()
  local ok, q = pcall(function() local f = C_PartyInfo and C_PartyInfo.GetLootThreshold or GetLootThreshold; return f and f() end)
  return ok and q or nil
end
-- there's a stack of it in your bags that it can go on
-- (put: what this body already gave to your stacks)
local function fits(e, put)
  local most = e.r and tonumber(e.r.maxStack) or 1
  if most < 2 then return false end
  for _, r in ipairs(stacks(e.r.id)) do
    local k = r.bag .. ":" .. r.slot
    if r.count + (put[k] or 0) + e.count <= most then put[k] = (put[k] or 0) + e.count; return true end
  end
  return false
end
-- take what you want (all: the rest too)
function L.take(all)
  local c, left = L.c(), {}
  local bin = c.lf and c.lfDo == "delete"
  local skin = c.lf and not bin and c.lfSkin and canSkin()
  local room = L.free()
  local put = {}
  -- you're the master looter: what has to be handed out waits for a click of yours on it
  local m, who = L.master()
  local over = m and (who == nil or who == 0) and (tonumber(clean(L.threshold())) or 2) or 99
  local function mine(e) return e.kind ~= "item" or e.quality < over end
  local function get(i, e) e.asked, L.took = true, true; LootSlot(i) end
  local last = tonumber(clean(GetNumLootItems())) or 0
  for i = last, 1, -1 do                                 -- (what you want first: the rest may not take its place)
    local e = L.loot[i]
    if e and not e.gone and not e.locked and e.want and mine(e) then
      if e.kind == "item" and not (bin and fits(e, put)) then room = room - 1 end
      get(i, e)
    end
  end
  for i = last, 1, -1 do
    local e = L.loot[i]
    if e and not e.gone and not e.locked and not e.want then
      if not mine(e) then left[#left + 1] = e
      elseif all or skin or bin and room > 0 then
        if not all and bin and e.r and e.r.id and not e.bin then note(e); room = room - 1 end
        get(i, e)
      else left[#left + 1] = e end
    end
  end
  return left
end
local function tell(left)
  if not L.c().lfTell or not left[1] then return end
  local t = {}
  for _, e in ipairs(left) do t[#t + 1] = (e.link or e.name) .. (e.count > 1 and " x" .. e.count or "") end
  L.say("Left behind: " .. table.concat(t, ", ") .. ".")
end
-- nothing you want is left on the body, and nothing asked for is still on its way
function L.done()
  for _, e in pairs(L.loot) do if not e.gone and not e.locked and (e.want or e.asked) then return false end end
  return true
end
-- master loot: only the game's window can hand things out
function L.master()
  local ok, m, who, raid = pcall(function() if C_PartyInfo and C_PartyInfo.GetLootMethod then return C_PartyInfo.GetLootMethod() end end)
  m, who, raid = ok and clean(m), ok and clean(who) or nil, ok and clean(raid) or nil
  if who == nil and raid and UnitIsUnit then who = clean(UnitIsUnit("raid" .. raid, "player")) and 0 or 1 end
  return m == (Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter or 2), who      -- (who: 0 = you, 1 to 4 = your party)
end
local passed
function L.pass(game)
  local c = L.c()
  if passed or not c.lf then return end
  -- (your auto loot key: the game's own setting is off meanwhile, so the key makes the game itself take everything, this once.
  -- The game says so itself: the key may be up again by now)
  if clean(game) or IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE") then L.key = true end
  L.byHand = L.key or not L.auto()
  if L.byHand then return end
  passed = true
  tell(L.take())
end
local function shut()
  if not L.open or not L.done() then return end
  local m, who = L.master()
  if m and (who == nil or who == 0) then return end        -- (you hand the loot out, or that can't be told: the body stays open)
  local c = L.c()
  local auto, any = c.lf and not L.byHand, false
  for _, e in pairs(L.loot) do if not e.gone then any = true end end
  local close = auto
  if c.lw then close = c.lwShut and (auto or L.took) or not any end      -- (by hand: not before you took something)
  if close then CloseLoot() end
end
S:On("LOOT_READY", function(_, auto)
  if not S.db then return end
  local c = L.c()
  if not (c.lf or c.lw or c.fb) then return end
  if not L.open then passed, L.open, L.took, L.byHand, L.key = nil, true, nil, true, nil end
  L.read(); L.pass(auto)
end)
S:On("LOOT_OPENED", function(_, auto)
  if not S.db then return end
  local c = L.c()
  if not (c.lf or c.lw or c.fb) then return end
  if not L.open then passed, L.open, L.took, L.byHand, L.key = nil, true, nil, true, nil end
  L.read(); L.pass(auto)
  if L.showLoot then L.showLoot(clean(auto) and not c.lf) end
  C_Timer.After(0.05, shut)
end)
S:On("LOOT_SLOT_CLEARED", function(_, i)
  local e = L.loot[i]
  if not e then return end
  e.gone = true
  if e.bin then came(e); L.findBad() end
  if L.drawLoot then L.drawLoot() end
  if L.helperStep then L.helperStep() end
  C_Timer.After(0.05, shut)
end)
S:On("LOOT_SLOT_CHANGED", function(_, i)
  if not L.open then return end
  L.loot[i] = readSlot(i)
  if L.drawLoot then L.drawLoot() end
end)
S:On("LOOT_CLOSED", function()
  L.open, passed = false, nil
  wipe(L.loot)
  L.findBad()
  if L.hideLoot then L.hideLoot() end
  if L.helperStep then L.helperStep() end
end)
S:On("UI_ERROR_MESSAGE", function(_, a, msg)
  if not S.db then return end
  msg = clean(type(a) == "string" and a or msg)
  if msg ~= nil and msg == ERR_INV_FULL and L.open and L.on("fb") and L.c().fbOpen and L.showHelper then L.showHelper() end
end)

---------------------------------------------------------------------------
-- Tooltips: what it's for, and Loot Information. Lines only - never shown, moved or resized from here
---------------------------------------------------------------------------
local function npcName(D, id) local r = D.npc and D.npc[id]; return type(r) == "table" and r[1] or nil end
local function objName(D, id) local r = D.obj and D.obj[id]; return type(r) == "table" and r[1] or type(r) == "string" and r or nil end
local function pct(v) v = v / 100; return v >= 10 and string.format("%d%%", v + 0.5) or v >= 1 and string.format("%.1f%%", v) or string.format("%.2f%%", v) end
L.pct = pct
---------------------------------------------------------------------------
-- Where it comes from, the closest to you first (user 2026-12-26: "it should show closest options"). ForeverDB's spawn
-- points: spw = the world (yards), spm = map spots (0-1000). Inside a dungeon counts as its door
---------------------------------------------------------------------------
local geo
-- ForeverDB says "the world" for these three: their rows in `dng`
local DOOR = { [229] = 1583, [230] = 1584, [249] = 2159 }
local function geography(D)
  if geo and geo.of == D then return geo end
  geo = { of = D, map = {}, door = {} }
  for _, r in pairs(type(D.umaa) == "table" and D.umaa or {}) do      -- { map, continent, area, the part of the map (0-1): x, y, x, y, its corners in the world }
    if r[1] ~= 947 and not geo.map[r[1]] and tonumber(r[12]) then geo.map[r[1]] = r end
  end
  local function door(inst, row)
    if type(row) ~= "table" or type(row[3]) ~= "table" or geo.door[inst] then return end
    local l = { name = row[1] }
    for i = 1, #row[3] - 2, 3 do
      local c, x, y = geo.at(row[3][i], row[3][i + 1], row[3][i + 2])
      if c then l[#l + 1] = { c, x, y } end
    end
    if l[1] then geo.door[inst] = l end
  end
  function geo.at(ui, mx, my)
    local r = geo.map[ui]
    if not r then return nil end
    local u, v = (mx / 1000 - r[4]) / (r[6] - r[4]), (my / 1000 - r[5]) / (r[7] - r[5])
    return r[2], r[11] - v * (r[11] - r[8]), r[12] - u * (r[12] - r[9])
  end
  local ids = {}
  for id in pairs(type(D.dng) == "table" and D.dng or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local a = type(D.area) == "table" and D.area[id]
    if type(a) == "table" and tonumber(a[2]) and a[2] > 1 then door(a[2], D.dng[id]) end
  end
  for inst, id in pairs(DOOR) do door(inst, type(D.dng) == "table" and D.dng[id]) end
  return geo
end
-- you: { continent, x, y, inst = the dungeon you're in }; nil when it can't be known
local function myPlace(D)
  local g = geography(D)
  local ok, x, y, _, i = pcall(UnitPosition or error, "player")
  x, y, i = ok and clean(x) or nil, ok and clean(y) or nil, ok and clean(i) or nil
  local at
  if IsInInstance and clean(IsInInstance()) and GetInstanceInfo then
    local ok2, id = pcall(function() return clean((select(8, GetInstanceInfo()))) end)
    at = ok2 and tonumber(id) or nil
  end
  if not at and type(x) == "number" and type(y) == "number" and type(i) == "number" then
    if not g.door[i] then return { i, x, y } end
    at = i
  end
  if not at then return nil end
  local d = g.door[at] and g.door[at][1]
  return d and { d[1], d[2], d[3], inst = at } or { -1, 0, 0, inst = at }      -- (a dungeon whose door isn't known: only what's in it is near)
end
-- how far the closest spawn of "c123" / "o45" is (nil: not on your continent, or not known) and where that is:
-- { map = } or { i, x, y } or { inst = }
local function closest(D, key, me)
  local g = geography(D)
  local best, at, any
  local function try(c, x, y, ui, inst)
    if me and c == me[1] then
      local d = (x - me[2]) ^ 2 + (y - me[3]) ^ 2
      if not best or d < best then best, at = d, inst and { inst = inst } or ui and { map = ui } or { c, x, y } end
    end
  end
  local w = type(D.spw) == "table" and D.spw[key]
  for _, l in ipairs(type(w) == "table" and w or {}) do
    local c = l[1]
    if me and me.inst == c then return 0, { inst = c, here = true } end
    local door = g.door[c]
    if door then
      any = any or { inst = c }
      for _, d in ipairs(door) do try(d[1], d[2], d[3], nil, c) end
    elseif c > 1 and not (me and me[1] == c) then any = any or { inst = c }
    else
      any = any or { c, l[2], l[3] }
      if me and me[1] == c then for i = 2, #l - 1, 2 do
        local d = (l[i] - me[2]) ^ 2 + (l[i + 1] - me[3]) ^ 2
        if not best or d < best then best, at = d, { c, l[i], l[i + 1] } end
      end end
    end
  end
  local m = type(D.spm) == "table" and D.spm[key]
  for ui, l in pairs(type(m) == "table" and m or {}) do
    if type(l) == "table" and l[2] then
      any = any or { map = ui }
      for i = 1, #l - 1, 2 do
        local c, x, y = g.at(ui, l[i], l[i + 1])
        if c then try(c, x, y, ui) end
      end
    end
  end
  return best and math.sqrt(best) or nil, at or any
end
local function mapName(ui)
  local ok, i = pcall(function() return C_Map.GetMapInfo(ui) end)
  return ok and type(i) == "table" and clean(i.name) or nil
end
local function placeName(D, p)
  if not p then return nil end
  if p.inst then
    local ok, n = pcall(function() return clean(GetRealZoneText(p.inst)) end)
    if ok and type(n) == "string" and n ~= "" then return n end
    local d = geography(D).door[p.inst]
    return d and d.name or "a dungeon"
  end
  if p.map then return mapName(p.map) end
  local ok, n = pcall(function()
    local v = CreateVector2D(p[2], p[3])
    local ui, pos = C_Map.GetMapPosFromWorldPos(p[1], v)
    if not ui then return nil end
    local x, y = pos:GetXY()
    local i = C_Map.GetMapInfoAtPosition and C_Map.GetMapInfoAtPosition(ui, x, y)
    return type(i) == "table" and i.name or mapName(ui)
  end)
  return ok and clean(n) or nil
end
-- yours or your enemy's: "A", "H", "AH" (both, or simply neutral: a boar) in ForeverDB's nfac
local function side() local ok, f = pcall(UnitFactionGroup, "player"); f = ok and clean(f); return f == "Alliance" and "A" or f == "Horde" and "H" or nil end
-- only there during a game event (27 = every night)
local function eventOnly(D, npc)
  local l = type(D.nevent) == "table" and D.nevent[npc]
  if type(l) ~= "table" or not l[1] then return false end
  for _, e in ipairs(l) do if e == 27 then return false end end
  return true
end
-- l = { { "c" / "o" / "i", id, chance, name }, ... }, best chance first. Back: the same by distance, one for each name
local function byDistance(D, l, me)
  for k, s in ipairs(l) do
    s.k, s.d, s.at, s.poor = s.k or k, nil, nil, nil
    if s[1] ~= "i" then s.d, s.at = closest(D, s[1] .. s[2], me) end
    s.late = s[1] == "c" and eventOnly(D, s[2]) and 1 or 0
  end
  table.sort(l, function(a, b)
    if a.late ~= b.late then return a.late < b.late end
    if (a.d == nil) ~= (b.d == nil) then return a.d ~= nil end
    if a.d and a.d ~= b.d then return a.d < b.d end
    return a.k < b.k
  end)
  -- close by, but it hardly ever drops it, and something about as close drops it ten times as often: further down
  local top, j = 0, 1
  for _, s in ipairs(l) do
    if s.d and s.late == 0 then
      while l[j] and l[j].d and l[j].late == 0 and l[j].d <= s.d * 2 + 200 do top = math.max(top, l[j][3]); j = j + 1 end
      s.poor = s[3] > 0 and s[3] * 10 <= top
    end
  end
  local out, seen = {}, {}
  -- (near and worth it, near but it hardly drops it, then what's far away, nowhere, or only there during an event)
  for pass = 1, 3 do for _, s in ipairs(l) do
    if pass == (s.poor and 2 or s.d and s.late == 0 and 1 or 3) and not seen[s[4]] then seen[s[4]] = true; out[#out + 1] = s end
  end end
  return out
end
local function yards(d)
  if d < 10 then return "right here" end
  d = math.floor(d / 10 + 0.5) * 10
  return (d >= 1000 and math.floor(d / 1000) .. "," .. string.format("%03d", d % 1000) or tostring(d)) .. " yd"
end
local function far(s, me) if s.at and s.at.here then return "in here" end return s.d and yards(s.d) or me and me[1] >= 0 and s.at and "far away" or nil end
local RANK = { [1] = " elite", [2] = " rare elite", [3] = " boss", [4] = " rare" }
local infoCache, nearCache = {}, {}
-- from ForeverDB, what doesn't change while you walk: { rate =, src = { drops }, vend = { vendors }, rest = { { which tick, text }, ... } }
local function info(id)
  local o = infoCache[id]
  if o then return o end
  local D = L.db()
  if not D then return nil end
  o = { src = {}, vend = {}, rest = {} }
  local mine, all, src = side(), {}, {}
  for _, t in ipairs({ { "drop", "c" }, { "odrop", "o" }, { "idrop", "i" } }) do
    local r = type(D[t[1]]) == "table" and D[t[1]][id]
    for i = 1, type(r) == "table" and #r - 1 or 0, 2 do src[#src + 1] = { t[2], r[i], tonumber(r[i + 1]) or 0 } end
  end
  table.sort(src, function(a, b) if a[3] ~= b[3] then return a[3] > b[3] end return a[2] < b[2] end)
  local nfac = type(D.nfac) == "table" and D.nfac or {}
  for _, s in ipairs(src) do
    s[4] = s[1] == "c" and npcName(D, s[2]) or s[1] == "o" and objName(D, s[2]) or s[1] == "i" and type(D.item) == "table" and type(D.item[s[2]]) == "table" and D.item[s[2]][1] or nil
    if s[4] then
      all[#all + 1] = s
      local f = s[1] == "c" and nfac[s[2]]
      if not f or f ~= mine then o.src[#o.src + 1] = s end      -- (you can't fight your own)
    end
  end
  if not o.src[1] then o.src = all end
  local top = o.src[1]
  if top then o.rate = top[3] > 0 and "Drops: " .. pct(top[3]) .. " at best" or "Drops: how often isn't known" end
  if not o.src[1] and type(D.world) == "table" and D.world[id] then o.rest[#o.rest + 1] = { "From", "Drops anywhere from level " .. tostring(D.world[id]) } end
  local v, any = type(D.vend) == "table" and D.vend[id], {}
  for _, x in ipairs(type(v) == "table" and v or {}) do
    local n = npcName(D, x)
    if n then
      local s, f = { "c", x, 0, n }, nfac[x]
      any[#any + 1] = s
      if not f or f == "AH" or f == mine or not mine then o.vend[#o.vend + 1] = s end      -- (the other side's won't sell to you)
    end
  end
  if not o.vend[1] then o.vend = any end
  local q = type(D.rew) == "table" and D.rew[id]
  if type(q) == "table" and q[1] then o.rest[#o.rest + 1] = { "From", "Reward: " .. questName(D, q[1]) .. (#q > 1 and " and " .. (#q - 1) .. " more" or "") } end
  local m = type(D.rmade) == "table" and D.rmade[id]
  local rec = type(m) == "table" and m[1] and D.recipe and D.recipe[m[1]]
  if type(rec) == "table" and rec.s then o.rest[#o.rest + 1] = { "From", "Made with " .. lineName(rec.s) .. (tonumber(rec.l) and rec.l > 1 and " (" .. rec.l .. ")" or "") } end
  infoCache[id] = o
  return o
end
-- the closest three that drop it and the closest that sells it, from where you stand. A tooltip asks again and again: worked
-- out anew only after 25 yards, or in another place
local function near(id, o)
  local D = L.db()
  local me = myPlace(D)
  local n = nearCache[id]
  if n and (n.me == nil) == (me == nil) and (not me or n.me[1] == me[1] and n.me.inst == me.inst and (n.me[2] - me[2]) ^ 2 + (n.me[3] - me[3]) ^ 2 < 625) then return n end
  if (L.nearN or 0) > 60 then wipe(nearCache); L.nearN = 0 end
  n = { me = me, drop = {}, sell = {} }
  local function pick(from, into, max)
    local l = byDistance(D, from, me)
    for i = 1, math.min(max, #l) do
      local s = l[i]
      local r = s[1] == "c" and D.npc[s[2]] or {}
      local lv = tonumber(r[3])
      into[i] = { name = s[4], rate = s[3], far = far(s, me), d = s.d, place = placeName(D, s.at), late = s.late == 1,
        level = lv and lv > 0 and " (" .. lv .. (tonumber(r[4]) and r[4] ~= lv and "-" .. r[4] or "") .. (RANK[r[5]] or "") .. ")" or RANK[r[5]] and " (" .. RANK[r[5]]:sub(2) .. ")" or "" }
    end
    into.more = #l - #into
    into.inOrder = #into > 1 and into[1].d ~= nil      -- (true to "closest first": each one is farther than the one before)
    for i = 2, #into do if into[i].d and (not into[i - 1].d or into[i].d < into[i - 1].d) then into.inOrder = false end end
  end
  pick(o.src, n.drop, 3); pick(o.vend, n.sell, 1)
  nearCache[id] = n; L.nearN = (L.nearN or 0) + 1
  return n
end
L.near = function(id) local o = info(id); return o and near(id, o) end
local ICOL = { Rate = { 0.66, 0.86, 0.6 }, From = { 0.95, 0.95, 0.95 }, Zone = { 0.79, 0.72, 0.67 }, Vend = { 0.94, 0.84, 0.54 }, Ah = { 0.94, 0.84, 0.54 }, Use = { 0.62, 0.85, 0.91 } }
-- { { text, colour, what stands at the right }, ... }
function L.infoLines(r, noUse)
  local c, out = L.c(), {}
  local o = info(r.id)
  if o then
    if c.liRate and o.rate then out[#out + 1] = { o.rate, ICOL.Rate } end
    if (c.liFrom or c.liZone) and (o.src[1] or o.vend[1]) then
      local n = near(r.id, o)
      local function one(x, lead, rate)
        local t = lead
        if c.liFrom then t = t .. x.name .. (c.liZone and x.level or "") .. (x.late and ", only during an event" or "") end
        if c.liZone and x.place then t = t .. (c.liFrom and ", " or "") .. x.place end
        local right = {}
        if rate and c.liRate and x.rate > 0 then right[1] = pct(x.rate) end
        if c.liZone and x.far then right[#right + 1] = x.far end
        if t ~= lead or right[1] then out[#out + 1] = { t, c.liFrom and ICOL.From or ICOL.Zone, right[1] and table.concat(right, ", ") or nil } end
      end
      if n.drop[1] then
        if c.liFrom then
          out[#out + 1] = { n.drop.inOrder and "Drops from, closest first:" or "Drops from:", ICOL.Zone }
          for _, x in ipairs(n.drop) do one(x, "  ", true) end
          if n.drop.more > 0 then out[#out + 1] = { "  and " .. n.drop.more .. " more", ICOL.Zone } end
        else one(n.drop[1], n.drop[1].d and (n.drop.inOrder or not n.drop[2]) and "Closest: " or "Where: ", false) end
      end
      if n.sell[1] and c.liFrom then
        one(n.sell[1], "Sold by ", false)
        if n.sell.more > 0 then out[#out + 1] = { "  and " .. n.sell.more .. " more who sell it", ICOL.Zone } end
      end
    end
    if c.liFrom then for _, x in ipairs(o.rest) do out[#out + 1] = { x[2], ICOL.From } end end
  end
  local n = r.count and r.count > 1 and r.count or nil
  if c.liVend and (r.price or 0) > 0 then out[#out + 1] = { "A vendor pays " .. S.BiBMoney(r.price) .. (n and ", " .. S.BiBMoney(r.price * n) .. " for " .. n or ""), ICOL.Vend } end
  local a = c.liAh and L.auction(r)
  if a then out[#out + 1] = { "Auction: about " .. S.BiBMoney(a) .. (n and ", " .. S.BiBMoney(a * n) .. " for " .. n or ""), ICOL.Ah } end
  if c.liUse and not noUse then for _, u in ipairs(L.uses(r)) do if u[1] ~= "ah" then out[#out + 1] = { u[2], ICOL.Use } break end end end
  return out
end
-- what a creature can drop: { { id, chance }, ... }, the good ones first
local mobCache = {}
function L.drops(npc)
  local l = mobCache[npc]
  if l then return l end
  local D = L.db()
  if not D or type(D.drop) ~= "table" then return {} end
  l = {}
  for item, r in pairs(D.drop) do for i = 1, #r - 1, 2 do
    if r[i] == npc then local t = D.item and D.item[item]; if type(t) == "table" then l[#l + 1] = { item, tonumber(r[i + 1]) or 0, t[1], tonumber(t[2]) or 1 } end break end
  end end
  table.sort(l, function(a, b)
    local x, y = math.min(a[4], 2), math.min(b[4], 2)      -- (greens and better, whites, greys; the likely ones first)
    if x ~= y then return x > y end
    if a[2] ~= b[2] then return a[2] > b[2] end
    return a[1] < b[1]
  end)
  mobCache[npc] = l
  return l
end
local function held(c)
  if c.liWhen == "always" then return true end
  local key = c.liWhen == "alt" and IsAltKeyDown or c.liWhen == "shift" and IsShiftKeyDown
  return key and key() and true or false
end
-- the little ones that show what you wear: Shift brings those up as well, and there it would only be in the way
local function comparing(tt)
  for _, n in ipairs({ "GameTooltip", "ItemRefTooltip" }) do
    local g = rawget(_G, n)
    for _, s in ipairs(type(g) == "table" and type(g.shoppingTooltips) == "table" and g.shoppingTooltips or {}) do if s == tt then return true end end
  end
  return false
end
-- the loot information in a tooltip right now: { on = to be seen, { line number, left text, right text }, ... }
local lines = setmetatable({}, { __mode = "k" })
local function side2(tt, i, right)
  local f = right and tt.GetRightLine or tt.GetLeftLine
  if f then return f(tt, i) end
  local n = tt.GetName and tt:GetName()
  return n and rawget(_G, n .. (right and "TextRight" or "TextLeft") .. i) or nil
end
local function text(f) local t = f and f.GetText and clean(f:GetText()); return type(t) == "string" and t or "" end
-- the lines from number `from` on are ours
local function ours(tt, from)
  local l = { on = true }
  lines[tt] = l
  for i = from, tt.NumLines and tonumber(clean(tt:NumLines())) or 0 do l[#l + 1] = { i, text(side2(tt, i)), text(side2(tt, i, true)) } end
end
-- blank them, or write them again. Only ours, and only if they're still the ones that were put there: the rest of the tooltip,
-- the game's and other addons', isn't touched. (Never made again from here: that would leave marks on the game's own tooltip)
local function write(tt, l, on)
  for _, x in ipairs(l) do if text(side2(tt, x[1])) ~= (on and "" or x[2]) then lines[tt] = nil return false end end
  for _, x in ipairs(l) do
    side2(tt, x[1]):SetText(on and x[2] or "")
    if x[3] ~= "" then side2(tt, x[1], true):SetText(on and x[3] or "") end
  end
  l.on = on
  tt:Show()                                              -- (it measures itself again)
  return true
end
local function heading(tt, t) local g = K.TH().gold; tt:AddLine(" "); tt:AddLine(t, g[1], g[2], g[3]) end
-- more: only the loot information, under what's there already (the key went down while the tooltip was up)
local function onItem(tt, data, more)
  if not more then lines[tt] = nil end
  if not S.db or combat() or type(data) ~= "table" or (tt.IsForbidden and tt:IsForbidden()) then return end
  local id = clean(data.id)
  if type(id) ~= "number" then return end
  local c = L.c()
  local tip, li = c.ip and c.ipTip, L.on("li") and held(c) and not (c.liWhen == "shift" and comparing(tt))
  if not (tip and not more) and not li then return end
  local link = clean(data.hyperlink)
  local r = L.item(type(link) == "string" and link:find("item:") and link or id)
  if not r then return end
  if r.id ~= id then r = L.item(id) end                       -- (a recipe's tooltip can carry the link of what it makes)
  local u = tip and not more and L.uses(r) or {}
  if u[1] then
    heading(tt, "What it's for")
    for _, x in ipairs(u) do local col = L.TYPE[x[1]].col; tt:AddLine(x[2], col[1], col[2], col[3]) end
  end
  if li then
    local l = L.infoLines(r, tip)
    local from = (tt.NumLines and tonumber(clean(tt:NumLines())) or 0) + 1
    if l[1] then heading(tt, "Loot Information"); for _, x in ipairs(l) do
      if x[3] then tt:AddDoubleLine(x[1], x[3], x[2][1], x[2][2], x[2][3], 0.8, 0.8, 0.8) else tt:AddLine(x[1], x[2][1], x[2][2], x[2][3]) end
    end; ours(tt, from) end
  end
end
local function onUnit(tt, data, more)
  if not more then lines[tt] = nil end
  if not S.db or combat() or type(data) ~= "table" or (tt.IsForbidden and tt:IsForbidden()) then return end
  local c = L.c()
  if not (L.on("li") and c.liMob and held(c)) then return end
  local guid = clean(data.guid)
  local kind, npc
  if type(guid) == "string" then kind, npc = guid:match("^(%a+)%-.-%-(%d+)%-%x+$") end
  if kind ~= "Creature" and kind ~= "Vehicle" then return end
  if UnitCanAttack then local ok, v = pcall(UnitCanAttack, "player", "mouseover"); if ok and clean(v) == false then return end end
  local l = L.drops(tonumber(npc))
  if not l[1] then return end
  local from = (tt.NumLines and tonumber(clean(tt:NumLines())) or 0) + 1
  heading(tt, "Can drop")
  for i = 1, math.min(6, #l) do
    local x = l[i]
    local a, b, d = K.qColor(x[4])
    tt:AddDoubleLine(x[3], x[2] > 0 and pct(x[2]) or "?", a or 1, b or 1, d or 1, 0.8, 0.8, 0.8)
  end
  if #l > 6 then tt:AddLine("and " .. (#l - 6) .. " more", 0.6, 0.6, 0.6) end
  ours(tt, from)
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  local T = Enum.TooltipDataType
  TooltipDataProcessor.AddTooltipPostCall(T.Item, function(tt, data) onItem(tt, data) end)
  TooltipDataProcessor.AddTooltipPostCall(T.Unit, function(tt, data) onUnit(tt, data) end)
  -- the key goes down or up while you're pointing at something: the lines come under what's there, or go blank
  S:On("MODIFIER_STATE_CHANGED", function()
    if not S.db or combat() or not L.on("li") or L.c().liWhen == "always" then return end
    local on = held(L.c())
    for _, n in ipairs({ "GameTooltip", "ItemRefTooltip" }) do
      local tt = rawget(_G, n)
      if type(tt) == "table" and tt.GetPrimaryTooltipData and not (tt.IsForbidden and tt:IsForbidden()) and tt:IsShown() then
        local ok, data = pcall(tt.GetPrimaryTooltipData, tt)
        local kind = ok and type(data) == "table" and clean(data.type)
        local add = kind == T.Item and onItem or kind == T.Unit and onUnit
        local l = lines[tt]
        if not add then lines[tt] = nil                  -- (something else by now)
        elseif l and l.on ~= on then pcall(write, tt, l, on)
        elseif on and not l then
          pcall(add, tt, data, true)
          if lines[tt] then tt:Show() end
        end
      end
    end
  end)
end
L.onItem, L.onUnit = onItem, onUnit

---------------------------------------------------------------------------
-- Keep or Toss: its own full-bag card stays away while B.O.A.B.'s helper is on (user 2026-12-26: "Replace it")
---------------------------------------------------------------------------
function L.otherHelper()
  local k = rawget(_G, "KeepOrTossDB")
  if type(k) ~= "table" then return end
  local c = L.c()
  if L.on("fb") then
    if k.makeRoomLooting then c.kotWas = true; k.makeRoomLooting = false end
  elseif c.kotWas then c.kotWas = nil; k.makeRoomLooting = true end
end

-- a switch was flipped, or it's the start
function L.apply()
  if not S.db then return end
  local c = L.c()
  L.applyAuto(); L.otherHelper()
  if L.hushAll then L.hushAll() end
  if c.lf and c.lfDo == "delete" then L.hookWorld() end
  if L.needsDB() then L.db(true) end
  L.stale()
end
S:Listen("LOGIN", function() C_Timer.After(1, function() readProfs(); L.applyAuto(); L.otherHelper() end); C_Timer.After(6, L.apply) end)
S:On("PLAYER_REGEN_ENABLED", function() if S.db and L.needsDB() and not rawget(_G, "ForeverDB") then L.db(true) end end)
S:On("SKILL_LINES_CHANGED", function() if S.db then readProfs(); staleSoon() end end)
for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED", "NEW_RECIPE_LEARNED" }) do S:On(e, staleSoon) end
S:On("BAG_UPDATE_DELAYED", function()
  if not S.db then return end
  if (next(L.pend) or L.bad[1]) and not L.settling then      -- (the bags and the body don't always tell in the same order)
    L.settling = true
    C_Timer.After(0.4, function() L.settling = nil; L.findBad(); if L.drawBin then L.drawBin() end end)
  end
  if L.bagsMoved then L.bagsMoved() end
end)
