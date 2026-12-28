-- B.O.A.B. - the Looting tab of the settings (rev 54): a tile for each part, a click opens it (layout C, user 2026-12-26).
-- BOAB.lua's drawer calls L.page(p, kit) once; kit has its row makers. Every row belongs to a part (r.part) and shows while
-- D.lootPart is that part; with none picked the tiles show.
local _, own = ...
local S, K, L = own.S, own.K, own.Loot
if not S or not K or not L then return end
local UI, TH = own.UI or S.UI, K.TH
local floor = math.floor

function L.title(D) for _, x in ipairs(L.PARTS) do if x[1] == D.lootPart then return x[2] end end return "Looting" end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end
local LOOKS = { list = "List", cards = "Cards", tiles = "Tiles", bars = "Bars", small = "Small", window = "One window", strip = "Strip at the mouse", bag = "At my bags" }
-- a part in a few words, for its tile
function L.sum(k)
  local c = L.c()
  if k == "li" and not L.hasDB() then return "Needs the ForeverDB addon" end
  if not c[k] then return "Off" end
  if k == "lw" then return LOOKS[c.lwLook] .. ", " .. (c.lwAt == "mouse" and "at the mouse" or "in its own place") end
  if k == "lf" then
    local t = {}
    for q = 0, 3 do if c.lfQ[q] ~= "take" then t[#t + 1] = L.QNAME[q]:lower() .. (c.lfQ[q] == "use" and " without a use" or "") end end
    return (c.lfDo == "delete" and "Deletes " or "Leaves ") .. (t[1] and table.concat(t, ", ") or "only what your lists and rules say")
  end
  if k == "rw" then return LOOKS[c.rwLook] .. ", growing " .. (c.rwGrow == "side" and "sideways" or c.rwGrow) end
  if k == "wf" then return "At " .. c.wfAt .. " free slots" end
  if k == "fb" then return LOOKS[c.fbLook] end
  if k == "ds" then return "Cheapest first, by " .. (c.dsPrice == "vendor" and "vendor price" or c.dsPrice == "auction" and "auction price" or "the higher price") end
  if k == "ip" then local n = 0; for _, t in ipairs(L.TYPES) do if c["ip" .. t[1]] then n = n + 1 end end return n .. " of " .. #L.TYPES .. " purposes" end
  local n = 0; for _, x in ipairs({ "Rate", "From", "Zone", "Vend", "Ah", "Use", "Mob" }) do if c["li" .. x] then n = n + 1 end end
  return n .. " of 7 lines"
end
function L.set(k, v)
  L.c()[k] = v
  if k == "fb" and v and not L.c().ds then L.c().ds = true end      -- (the helper has nothing to suggest without them)
  L.apply()
  if k == "wf" and L.warnNow then L.warnNow() end
end

function L.page(p, kit)
  local D, IW = kit.D, kit.IW
  local at = nil                                         -- the part the rows being made belong to
  local function when(w) local k = at; return function() return D.lootPart == k and (not w or w()) and true or false end end
  local function mark() p.rows[#p.rows].part = at end
  local function val(k) return function() return L.c()[k] end end
  local function put(k, after) return function(v) L.c()[k] = v; if after then after(v) else L.apply() end end end
  local function show() L.redraw() end
  local function tick(text, k, tip, w, off) kit.tick(p, text, type(k) == "table" and k[1] or val(k), type(k) == "table" and k[2] or put(k), tip, when(w), off); mark() end
  local function choice(text, l, k, w) kit.choice(p, text, l, type(k) == "table" and k[1] or val(k), type(k) == "table" and k[2] or put(k), when(w)); mark() end
  local function slide(text, a, b, st, k, fmt, w) kit.slide(p, text, a, b, st, val(k), put(k, show), fmt, when(w)); mark() end
  local function head(t, w) kit.head(p, t, when(w)); mark() end
  local function note(t, h, w) kit.note(p, t, h, when(w)); mark() end
  local function buttons(l, w) kit.buttons(p, l, when(w)); mark() end
  local function text(fn, h, w)                          -- (a note that changes)
    local f = CreateFrame("Frame", nil, p.frame); f:SetSize(IW, h)
    local t = UI:Text(f, "", "small"); t:SetPoint("TOPLEFT", 0, -2); t:SetWidth(IW)
    kit.add(p, f, h, when(w), function() t:SetText(fn()) end); mark()
  end
  local function o(v, t, w, tip) return { value = v, text = t, w = w, tip = tip } end

  -- the tiles ----------------------------------------------------------------------------------------
  buttons({ { "Switch everything on", 160, function() for _, x in ipairs(L.PARTS) do L.c()[x[1]] = true end; L.apply(); if L.warnNow then L.warnNow() end; D.refresh() end, "All eight parts. Click a tile to change how one works, or switch one off." },
    { "Everything off", 120, function() for _, x in ipairs(L.PARTS) do L.c()[x[1]] = false end; L.apply(); if L.warnNow then L.warnNow() end; D.refresh() end, "The game does what it always did." },
    { "Edit layout", 100, function() L.editLayout() end, "Move and resize every window of this tab, each with an example in it." } })
  local TW, TH1, GAP = floor((IW - 8) / 2), 92, 8
  local f = CreateFrame("Frame", nil, p.frame); f:SetSize(IW, 4 * (TH1 + GAP))
  local tiles = {}
  for i, x in ipairs(L.PARTS) do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(TW, TH1); b:SetPoint("TOPLEFT", (i - 1) % 2 * (TW + GAP), -floor((i - 1) / 2) * (TH1 + GAP))
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); K.edgeLines(b)
    b.icon = UI:Icon(b, x[3], 26); b.icon:SetPoint("TOPLEFT", 10, -9)
    b.name = UI:Text(b, x[2]); b.name:SetPoint("TOPLEFT", 10, -41); b.name:SetPoint("RIGHT", -8, 0); b.name:SetWordWrap(false)
    b.sum = UI:Text(b, "", "small"); b.sum:SetPoint("TOPLEFT", 10, -57); b.sum:SetPoint("RIGHT", -8, 0); b.sum:SetWordWrap(true); if b.sum.SetMaxLines then b.sum:SetMaxLines(2) end
    local s = CreateFrame("Button", nil, b); s:SetSize(38, 20); s:SetPoint("TOPRIGHT", -8, -9)
    s.bg = s:CreateTexture(nil, "BACKGROUND"); s.bg:SetAllPoints(); s.knob = s:CreateTexture(nil, "ARTWORK"); s.knob:SetSize(15, 14); K.edgeLines(s)
    function b.paint()
      local th = TH()
      local need = x[1] == "li" and not L.hasDB()
      local on = L.c()[x[1]] and not need
      local g, e, fl, m = th.gold, th.edge, th.field, th.muted
      local bg = b.hot and th.panel2 or th.panel
      b.bg:SetColorTexture(bg[1], bg[2], bg[3], 1)
      local c = (b.hot or on) and g or e; K.setEdge(b, c[1], c[2], c[3], b.hot and 1 or on and 0.55 or 1)
      c = on and g or m; b.icon:SetVertexColor(c[1], c[2], c[3], 1); b.name:SetTextColor(c[1], c[2], c[3])
      if on then s.bg:SetColorTexture(g[1] * 0.35, g[2] * 0.35, g[3] * 0.35, 1) else s.bg:SetColorTexture(fl[1], fl[2], fl[3], 1) end
      K.setEdge(s, c[1], c[2], c[3], 1); s.knob:SetColorTexture(c[1], c[2], c[3], 1)
      s.knob:ClearAllPoints(); s.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
      b.sum:SetText(L.sum(x[1])); b:SetAlpha(need and 0.6 or 1)
    end
    b:SetScript("OnEnter", function() b.hot = true; b.paint() end); b:SetScript("OnLeave", function() b.hot = false; b.paint() end)
    b:SetScript("OnClick", function() D.lootPart = x[1]; if D.scroll then D.scroll:SetVerticalScroll(0) end; GameTooltip:Hide(); D.refresh() end)
    UI:Tip(b, x[2], x[4])
    s:SetScript("OnClick", function()
      if x[1] == "li" and not L.hasDB() then D.lootPart = "li" else L.set(x[1], not L.c()[x[1]]) end      -- (nothing to switch on: it says what's missing)
      D.refresh()
    end)
    b.id, b.switch, tiles[i] = x[1], s, b
  end
  D.lootTiles = tiles
  kit.add(p, f, 4 * (TH1 + GAP), when(), function() for _, b in ipairs(tiles) do b.paint() end end)
  p.rows[#p.rows].name, p.rows[#p.rows].words = "The parts of the Looting tab", "loot window filter roll warning full helper delete purpose information tiles"

  -- a part: back, its switch, what it does
  local function part(k, ex, w)
    at = k
    local x; for _, q in ipairs(L.PARTS) do if q[1] == k then x = q end end
    local l = { { "All parts", 90, function() D.lootPart = nil; if D.scroll then D.scroll:SetVerticalScroll(0) end; D.refresh() end } }
    if ex then l[2] = { "Show me", 90, ex, "An example with the settings as they are now. Nothing happens to your items." } end
    if k == "lw" or k == "lf" or k == "rw" or k == "wf" or k == "fb" or k == "ds" or k == "ip" then l[#l + 1] = { "Edit layout", 90, function() L.editLayout(k) end, "Move and resize the windows of the Looting tab." } end
    buttons(l)
    note(x[4], 32)
    tick(x[2], { function() return L.c()[k] and (k ~= "li" or L.hasDB()) end, function(v) L.set(k, v) end }, nil, w)
  end

  -- loot window --------------------------------------------------------------------------------------
  part("lw", function() L.showLoot(false, true) end)
  choice("Look", { o("list", "List", 60), o("cards", "Cards", 60), o("tiles", "Tiles", 60) }, { val("lwLook"), put("lwLook", show) })
  choice("Where", { o("mouse", "At the mouse", 100), o("own", "Its own place", 100, "Drag its title bar to where you want it.") }, "lwAt")
  tick("Say what each item is for", "lwWhy"); tick("Show what it's worth", "lwPrice", "The higher of the vendor and the auction price.")
  tick("\"Take all\" button", "lwAll"); tick("Close when all I want is taken", "lwShut")
  slide("Size", 0.7, 1.5, 0.05, "lwSize", function(v) return floor(v * 100 + 0.5) .. "%" end)
  note("Right-click an item in it to always keep it or never want it. With master loot the game's own window opens: only that one can hand things out.", 32)

  -- loot filters -------------------------------------------------------------------------------------
  part("lf")
  local function quick() local e = rawget(_G, "EllesmereUIDB"); return type(e) == "table" and e.quickLoot and true or false end
  note("|cffff9a7aEllesmereUI's Quick Loot is on: it takes everything before the filter can look.|r", 20, quick)
  buttons({ { "Turn Quick Loot off", 150, function() local e, f1 = rawget(_G, "EllesmereUIDB"), rawget(_G, "EllesmereUI"); e.quickLoot = false; if f1 and f1._applyQuickLoot then pcall(f1._applyQuickLoot) end; D.refresh() end } }, quick)
  tick("Take what I want by itself (auto loot)", { function() return L.auto() end, function(v) L.setAuto(v) end }, "While the filter is on, B.O.A.B. does the auto loot, so the game's own setting shows as off. It comes back when you switch the filter off. Off: click what you want yourself. Your auto loot key (Shift) takes everything, just that once.")
  choice("What I don't want", { o("leave", "Leave behind", 100, "It stays on the body. A body with something on it can't be skinned."), o("delete", "Delete", 80, "It goes in your bags and gets deleted: one click, one stack, that's the game's own rule.") }, "lfDo")
  head("What do I want?")
  for q = 0, 3 do
    choice(L.QNAME[q], { o("take", "Yes", 50, "Always."), o("use", "If useful", 80, "Only what has a use (Item Purpose says for what)."), o("leave", "No", 50, "Not wanted.") },
      { function() return L.c().lfQ[q] end, function(v) L.c().lfQ[q] = v; L.apply() end })
  end
  note("Quest items, keys, bags and purple items are always wanted (only your Never list can turn the last three away).", 32)
  tick("Always want what has a use", "lfPurpose", "Also in a colour you said no to.")
  slide("And what's worth over", 0, 100, 1, "lfMin", function(v) v = floor(v + 0.5); return v == 0 and "off" or v .. " s" end)
  slide("Or a full stack over", 0, 500, 5, "lfStack", function(v)
    v = floor(v / 5 + 0.5) * 5
    return v == 0 and "off" or v < 100 and v .. " s" or floor(v / 100) .. "g" .. (v % 100 > 0 and " " .. v % 100 .. "s" or "")
  end)
  p.rows[#p.rows].words = "stack stackable worth value price gold silver"
  note("The first counts what you found, say 2 Linen Cloth. This one counts a full stack of it, and only for things that stack. Vendor or auction price, whichever is higher.", 46)
  head("My own rules")
  note("The first one that fits decides, before the colours above.", 18)
  do                                                      -- the rules
    local r = CreateFrame("Frame", nil, p.frame); r:SetSize(IW, 24)
    local rows, n = {}, 0
    local function line(i)
      local b = CreateFrame("Frame", nil, r); b:SetSize(IW, 24); b:SetPoint("TOPLEFT", 0, -(i - 1) * 24)
      b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.03 or 0.06)
      b.use = UI:Check(b, "", false, function(v) L.c().rules[i].off = not v or nil; L.apply(); D.refresh() end); b.use:SetPoint("LEFT", 5, 0)
      b.t = UI:Text(b, ""); b.t:SetPoint("LEFT", 30, 0); b.t:SetPoint("RIGHT", -160, 0); b.t:SetWordWrap(false)
      -- weapons and armour: which types
      b.types = CreateFrame("Button", nil, b); b.types:SetSize(20, 20); b.types:SetPoint("RIGHT", -162, 0)
      local ic = UI:Icon(b.types, "edit", 14); ic:SetPoint("CENTER"); UI:Skin(ic, function(self, th) self:SetVertexColor(th.gold[1], th.gold[2], th.gold[3]) end)
      b.types:SetScript("OnClick", function() L.gearWindow(L.c().rules[i].v, L.c().rules[i]) end)
      UI:Tip(b.types, "Which types?", "Two-handed, daggers, cloth, plate... this rule is about.")
      -- (a long one is cut off: all of it on hover)
      UI:Tip(b, "This rule", function() local x = L.c().rules[i]; return x and L.ruleText(x) or "" end)
      b:EnableMouse(true); if b.SetMouseClickEnabled then b:SetMouseClickEnabled(false) end
      b.how = UI:Button(b, "", 74, 18, function() L.c().rules[i].keep = not L.c().rules[i].keep; L.apply(); D.refresh() end, "Click to turn it round."); b.how:SetPoint("RIGHT", -84, 0)
      local function move(d) return function() local t = L.c().rules; if t[i + d] then t[i], t[i + d] = t[i + d], t[i]; L.apply(); D.refresh() end end end
      b.up = UI:Button(b, "^", 24, 18, move(-1)); b.up:SetPoint("RIGHT", -56, 0); b.down = UI:Button(b, "v", 24, 18, move(1)); b.down:SetPoint("RIGHT", -30, 0)
      b.x = UI:Button(b, "x", 24, 18, function() table.remove(L.c().rules, i); L.apply(); D.refresh() end, "Take this rule away."); b.x:SetPoint("RIGHT", -3, 0)
      rows[i] = b
      return b
    end
    D.ruleRows = rows
    kit.add(p, r, function() return n * 24 + 4 end, when(), function()
      local t = L.c().rules; n = #t
      for i, x in ipairs(t) do
        local b = rows[i] or line(i)
        b.t:SetText(L.ruleText(x)); b.t:SetAlpha(x.off and 0.5 or 1); b.use:SetChecked(not x.off)
        local gear = x.by == "kind" and L.GEAR[x.v] ~= nil
        b.types:SetShown(gear); b.t:SetPoint("RIGHT", gear and -184 or -160, 0); b.how:SetText(x.keep and "I want it" or "I don't")
        b.up:SetEnabled(i > 1); b.down:SetEnabled(i < n); b:Show()
      end
      for i = n + 1, #rows do rows[i]:Hide() end
      r:SetHeight(math.max(1, n * 24))
    end); mark()
    p.rows[#p.rows].name, p.rows[#p.rows].words = "My own loot rules", "rule filter kind worth name item level colour weapon armour two-handed 2h one-handed 1h cloth leather mail plate shield type"
  end
  local function newRule(by, v)
    C_Timer.After(0, function() UI:Menu(nil, { { text = L.ruleText({ by = by, v = v }), title = true },
      { text = "I want it", func = function() table.insert(L.c().rules, { by = by, v = v, keep = true }); L.apply(); D.refresh() end },
      { text = "I don't want it", func = function() table.insert(L.c().rules, { by = by, v = v, keep = false }); L.apply(); D.refresh() end } }) end)
  end
  -- which types of weapons (2) or armour (4). rule: the one to change, nil = a new one. Nothing counts before a button below is pressed
  local gw
  p.frame:HookScript("OnHide", function() if gw then gw:Hide() end end)
  function L.gearWindow(v, rule)
    local pick, set = {}, L.c()
    if rule then
      for _, g in ipairs(L.GEAR[v]) do for _, x in ipairs(g[2]) do if not rule.only or rule.only[x[1]] then pick[x[1]] = true end end end
    end
    if not gw then
      gw = UI:Window("CC_BOABGearTypes", "", 330, 400)
      gw.checks, gw.heads = {}, {}
      gw.note = UI:Text(gw, "", "small"); gw.note:SetPoint("TOPLEFT", 16, -38); gw.note:SetWidth(298)
      gw.yes = UI:Button(gw, "I want these", 144, 24, function() gw.done(true) end); gw.yes:SetPoint("BOTTOMLEFT", 16, 14)
      gw.no = UI:Button(gw, "I don't want these", 144, 24, function() gw.done(false) end); gw.no:SetPoint("BOTTOMRIGHT", -16, 14)
    end
    local used, heads = 0, 0
    local function fresh()
      for i = 1, used do local c = gw.checks[i]; c:SetChecked(pick[c.key] and true or false) end
      gw.yes:SetEnabled(next(pick) ~= nil); gw.no:SetEnabled(next(pick) ~= nil)
    end
    for _, c in ipairs(gw.checks) do c:Hide() end
    for _, h in ipairs(gw.heads) do h:Hide() end
    gw.title:SetText(v == 2 and "Which weapons?" or "Which armour?")
    gw.note:SetText("|cff888888Tick the types this rule is about, then say if you want them.|r")
    local y = -70
    for _, g in ipairs(L.GEAR[v]) do
      heads = heads + 1
      local h = gw.heads[heads]
      if not h then
        h = CreateFrame("Frame", nil, gw); h:SetSize(298, 20)
        h.t = UI:Text(h, ""); h.t:SetPoint("LEFT")
        UI:Skin(h.t, function(self, th) self:SetTextColor(th.gold[1], th.gold[2], th.gold[3]) end)
        h.all = UI:Button(h, "All", 44, 18, function() h.flip() end, "All of these, or none."); h.all:SetPoint("RIGHT")
        gw.heads[heads] = h
      end
      h.t:SetText(g[1]); h:ClearAllPoints(); h:SetPoint("TOPLEFT", 16, y); h:Show()
      h.flip = function()
        local all = true
        for _, x in ipairs(g[2]) do if not pick[x[1]] then all = false end end
        for _, x in ipairs(g[2]) do pick[x[1]] = not all or nil end
        fresh()
      end
      y = y - 24
      local wide = v == 4 and g[1] == "The rest"
      for i, x in ipairs(g[2]) do
        used = used + 1
        local c = gw.checks[used]
        if not c then c = UI:Check(gw, "", false)
          c:HookScript("OnClick", function(self) self.set(self:GetChecked() and true or false) end)
          c:Hide()                                       -- (its clickable width follows the label when it shows)
          gw.checks[used] = c
        end
        local col = wide and 0 or (i - 1) % 2
        c.key = x[1]; c.set = function(on) pick[c.key] = on or nil; fresh() end
        c.label:SetText(x[2]); c:ClearAllPoints(); c:SetPoint("TOPLEFT", 20 + col * 148, y); c:Show()
        if wide or col == 1 or i == #g[2] then y = y - 24 end
      end
      y = y - 6
    end
    gw:SetHeight(-y + 48)
    gw.done = function(keep)
      if not next(pick) then return end
      local rules, only = L.c().rules, {}
      local all = true
      for _, g in ipairs(L.GEAR[v]) do for _, x in ipairs(g[2]) do if pick[x[1]] then only[x[1]] = true else all = false end end end
      if all then only = nil end
      local at
      for i, r in ipairs(rules) do if r == rule then at = i end end
      -- (the rule was taken away meanwhile, or these are another character's settings now)
      if rule and not at or L.c() ~= set then gw:Hide(); L.say("That rule isn't there any more, so nothing was changed.") return end
      if at then rule.only, rule.keep = only, keep
      elseif #rules >= 20 then L.say("That's 20 rules already. Take one away first.") return
      else rules[#rules + 1] = { by = "kind", v = v, keep = keep, only = only } end
      gw:Hide(); L.apply(); D.refresh()
    end
    fresh(); gw:Show(); gw:Raise()
  end
  local function askNumber(by, q) C_Timer.After(0, function() UI:Prompt(q, "", function(v) v = tonumber(v); if v and v > 0 then newRule(by, floor(v)) end end) end) end
  function L.ruleMenu()
    if #L.c().rules >= 20 then L.say("That's 20 rules already. Take one away first.") return end
    UI:Menu(nil, { { text = "A new rule: when...", title = true },
      { text = "its kind is...", func = function() C_Timer.After(0, function()
        local l = { { text = "Kind", title = true } }
        for _, t in ipairs(S.BiBTypes) do if type(t.id) == "number" then l[#l + 1] = { text = t.name .. (L.GEAR[t.id] and "..." or ""), func = function() if L.GEAR[t.id] then C_Timer.After(0, function() L.gearWindow(t.id) end) else newRule("kind", t.id) end end } end end
        UI:Menu(nil, l) end) end },
      { text = "its colour is...", func = function() C_Timer.After(0, function()
        local l = { { text = "Colour", title = true } }
        for q = 0, 4 do l[#l + 1] = { text = L.QNAME[q], func = function() newRule("colour", q) end } end
        UI:Menu(nil, l) end) end },
      { text = "it's worth less than...", func = function() askNumber("under", "Worth less than how many silver?") end },
      { text = "it's worth more than...", func = function() askNumber("over", "Worth more than how many silver?") end },
      { text = "a full stack is worth less than...", func = function() askNumber("sunder", "A full stack worth less than how many silver?") end },
      { text = "a full stack is worth more than...", func = function() askNumber("sover", "A full stack worth more than how many silver?") end },
      { text = "it's gear under item level...", func = function() askNumber("ilvl", "Weapons and armour under which item level?") end },
      { text = "its name has...", func = function() C_Timer.After(0, function() UI:Prompt("Which words in the name?", "", function(v) v = v:gsub("|", ""):sub(1, 40); if v ~= "" then newRule("name", v) end end) end) end },
      { text = "I can't use it", func = function() newRule("cant", true) end } })
  end
  buttons({ { "New rule...", 110, function() L.ruleMenu() end } })
  head("My lists")
  local function list(k, other, title, say)
    return function()
      K.itemWindow({ title = function() return title end, note = function() return "|cff888888" .. say .. "|r" end, items = function() return L.c()[k] end,
        add = function(id, name) L.c()[k][id] = name; L.c()[other][id] = nil; L.apply(); D.refresh() end, del = function(id) L.c()[k][id] = nil; L.apply(); D.refresh() end })
    end
  end
  text(function() return "|cff888888These come before the colours and rules. Always: " .. count(L.c().keep) .. " items. Never: " .. count(L.c().never) .. " items.|r" end, 18)
  buttons({ { "Always want...", 110, list("keep", "never", "Always want these", "Drag items here from your bags. The filter always takes them and they're never suggested to delete."), "Items the filter always takes." },
    { "Never want...", 110, list("never", "keep", "Never want these", "Drag items here from your bags. The filter leaves them behind or deletes them, and they go first when you need room."), "Items the filter never wants." } })
  local function leaves() return L.c().lfDo == "leave" end
  local function deletes() return L.c().lfDo == "delete" end
  head("Leave behind", leaves)
  tick("Take everything when I can skin the body", "lfSkin", "Needs Skinning. A body has to be empty before it can be skinned.", leaves)
  head("Delete", deletes)
  choice("Delete", { o("always", "Always", 80), o("low", "Under 5 free slots", 140) }, "lfWhen", deletes)
  tick("My next loot click deletes one too", "lfOwn", "Your click on a body, or in B.O.A.B.'s loot window, also deletes one thing the filter took and you don't want. What you had before, or got another way, is never touched. B.O.A.B. tries it and keeps count below: if the game says no it switches that way off by itself, and the Delete button does it.", deletes)
  tick("Ask again for green and better", "lfAsk", "Those only go by the Delete button, with a second click.", deletes)
  text(function()
    local function one(how, name)
      local t = L.log(how)
      return name .. ": " .. (t.off and "|cffff9a7athe game says no, it's off|r" or t.ok > 0 and "|cffa9dc9aworks (" .. t.ok .. " deleted" .. (t.no > 0 and ", " .. t.no .. " refused" or "") .. ")|r" or t.no > 0 and "|cffffd27arefused once, trying again|r" or "|cff888888not tried yet|r")
    end
    return one("world", "Click on a body") .. "\n" .. one("loot", "Click in the loot window") .. "\n" .. one("button", "The Delete button")
  end, 46, function() return deletes() and L.c().lfOwn end)
  buttons({ { "Try again", 90, function() for _, h in ipairs({ "world", "loot" }) do local t = L.log(h); t.ok, t.no, t.off, t.why = 0, 0, nil, nil end; D.refresh() end, "Forget the count and let your clicks try once more." } },
    function() return deletes() and L.c().lfOwn and (L.log("world").off or L.log("loot").off) and true or false end)
  tick("Say what was left behind or deleted", "lfTell", "In the chat window, only for you.")

  -- roll windows -------------------------------------------------------------------------------------
  part("rw", function() L.exampleRolls() end)
  note("|cffffd27aEllesmereUI can show rolls too. If you see both, switch one off.|r", 18, function() return K.loaded("EllesmereUIQoL") end)
  choice("Look", { o("bars", "Bars", 60), o("cards", "Cards", 60), o("small", "Small", 60) }, { val("rwLook"), put("rwLook", show) })
  choice("More rolls go", { o("down", "Down", 60), o("up", "Up", 60), o("side", "Beside", 60) }, { val("rwGrow"), put("rwGrow", show) })
  slide("Width", 180, 460, 10, "rwWide", function(v) return floor(v + 0.5) .. " px" end)
  tick("Time left", { val("rwBar"), put("rwBar", show) }); tick("Who rolled what", { val("rwWho"), put("rwWho", show) }, "The game only tells for bosses.")
  tick("Say what the item is for", { val("rwHint"), put("rwHint", show) }); tick("Border in the item's colour", { val("rwEdge"), put("rwEdge", show) })
  tick("Warn me 10 seconds before the end", "rwWarn", "Words across the screen when a roll is about to end and you haven't chosen yet. Move them with \"Edit layout\".")
  tick("Raid countdown sound with it", "rwSound", "One for every second, like the countdown before a pull.")
  tick("Pass by itself on what I can't use", "rwPass", "Only when the game doesn't let you roll Need and it's red for you: another class's gear, a recipe you know...")
  note("Drag a roll to move them all.", 18)

  -- bags almost full ---------------------------------------------------------------------------------
  part("wf", function() L.exampleWarn() end)
  slide("Warn me at", 1, 20, 1, "wfAt", function(v) return floor(v + 0.5) .. " free" end)
  tick("Badge", "wfBadge", "A small bag with the number of free slots, there while it's low. Drag it where you like.")
  tick("Banner", "wfBanner", "Words across the screen for a few seconds.")
  tick("Glow round the screen", "wfGlow", "In the corner of your eye, for a few seconds.")
  tick("Sound", "wfSound"); tick("Once more at the last free slot", "wfLast"); tick("Not in cities and inns", "wfCity")

  -- full bag helper ----------------------------------------------------------------------------------
  part("fb", function() L.showHelper(true) end)
  choice("Look", { o("window", "One window", 90), o("strip", "Strip", 60, "Small, at the mouse: flip through the suggestions with the arrows."), o("bag", "At my bags", 90, "The strip on top of your bags, with numbers on what could go.") }, { val("fbLook"), function(v) L.hideHelper(); L.c().fbLook = v end })
  tick("Open by itself when something won't fit", "fbOpen"); tick("Take the new item right after deleting", "fbTake")
  slide("Suggestions", 1, 6, 1, "fbN", function(v) return tostring(floor(v + 0.5)) end)
  tick("Number them in my bags", "fbMarks", "While your bags are open.")
  tick("Say when stacks could be put together", "fbStack", "It only says so: B.O.A.B. never moves your items.")
  note("What it suggests is up to \"Delete suggestions\".", 18)
  note("Keep or Toss shows no card of its own while this is on. It gets it back when you switch this off.", 32, function() return type(rawget(_G, "KeepOrTossDB")) == "table" end)

  -- delete suggestions -------------------------------------------------------------------------------
  part("ds", function() L.showClean() end)
  choice("What it's worth", { o("vendor", "Vendor", 64), o("auction", "Auction", 68), o("higher", "Higher one", 84) }, "dsPrice")
  tick("Ask again for green and better", "dsAsk", "The first click on Delete asks, the second does it.")
  head("Never suggest")
  tick("What my professions use", "dsProf"); tick("What my class uses", "dsClass", "Also food, potions and everything else you can use."); tick("What my other characters use", "dsAlt")
  note("Never suggested either: what a quest wants, keys, bags, purple items, your active bar, what you keep count of, and what no vendor buys.", 32)
  note("|cffffd27aWithout ForeverDB only grey things are suggested: the rest can't be looked up.|r", 18, function() return not L.hasDB() end)

  -- item purpose -------------------------------------------------------------------------------------
  part("ip")
  head("Show it")
  tick("In the tooltip", "ipTip"); tick("As badges on my items", "ipMark"); tick("A row under my bags to pick one", "ipRow", "Click a purpose and the rest of your bags goes dark.")
  tick("A card with everything (Alt + left-click an item)", "ipCard", "It's in the item menu too.")
  head("Check for")
  for _, t in ipairs(L.TYPES) do
    local r, g, b = t[4][1] * 255, t[4][2] * 255, t[4][3] * 255
    kit.tick(p, string.format("|T%s:16:16:0:0:32:32:0:32:0:32:%d:%d:%d|t  %s", t[3], r, g, b, t[2]), t[1] == "quest" and function() return true end or val("ip" .. t[1]), t[1] == "quest" and function() end or put("ip" .. t[1]),
      t[1] == "quest" and "Always on: nothing a quest wants may get lost." or nil, when(), t[1] == "quest" and function() return true end or nil); mark()
    if t[1] == "ah" then slide("A lot is", 1, 50, 1, "ipMin", function(v) return floor(v + 0.5) .. " gold" end, val("ipah")) end
  end
  note("All the other parts of this tab use the same ticks.", 18)
  note("|cffffd27aWithout ForeverDB it can't look up professions, reputation and quests you don't have yet.|r", 32, function() return not L.hasDB() end)

  -- loot information ---------------------------------------------------------------------------------
  local db = L.hasDB
  part("li", nil, function() return db() end)
  text(function() return "|cffffd27aThis needs the ForeverDB addon.|r It's free, and it isn't installed or switched on right now.\n\nWith it, tooltips tell you:\n   - how often something drops\n   - who drops it, sells it or gives it, and where\n   - what a creature can drop\n   - what it's used for\n   - what it sells for\n\nGet ForeverDB from CurseForge, restart the game, and switch this on." end, 160, function() return not db() end)
  head("Show", db)
  tick("How often it drops", "liRate", nil, db); tick("Who drops it, sells it or gives it", "liFrom", "The three closest to you that drop it, and the closest that sells it. One close by that hardly ever drops it makes room for a better one near it.", db); tick("Where they are", "liZone", "The place, and how far it is from you in a straight line. For something inside a dungeon: how far its door is.", db)
  tick("On creatures: what they can drop", "liMob", nil, db); tick("What a vendor pays", "liVend", nil, db); tick("What it sells for at auction", "liAh", "From Auctionator, or your own newest scan.", db); tick("What it's used for", "liUse", nil, db)
  choice("Show it", { o("shift", "Holding Shift", 104), o("alt", "Holding Alt", 92), o("always", "Always", 66) }, "liWhen", db)
  note("Not in a fight: the game hides too much then.", 18, db)
  at = nil
end
-- the button "Edit layout" (LootLayout.lua: a new file, so it isn't there before the game was closed once)
function L.editLayout(part)
  if L.layoutStart then L.layoutStart(part) else L.say("Close the game completely and start it again: the layout is a new file.") end
end
