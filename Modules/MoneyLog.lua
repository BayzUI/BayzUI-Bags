local _, ns = ...

local MoneyLog = {}; ns.MoneyLog = MoneyLog

local WAIT, KEEP, NAMES = .6, 4, 3
local MAIL_KEEP = 10
local BULK_WAIT = 6.5
local WHISPER_MAX = 250
local notes = {}
local pending = { gain = 0, cost = 0 }
local money, flushing = nil, false
local sessionStartAt = nil
local sessionNet = 0
local TRADE_HISTORY_MAX = 100

local function now() return GetTime and GetTime() or 0 end

local function todayKey()
    return (type(date) == "function" and date("%Y-%m-%d")) or "today"
end

local function currentHour()
    local h = type(date) == "function" and tonumber(date("%H")) or 0
    return (h and h >= 0 and h <= 23) and h or 0
end

function MoneyLog.RecordLedger(delta)
    delta = math.floor(tonumber(delta) or 0)
    if delta == 0 then return end
    if not sessionStartAt then sessionStartAt = now() end
    sessionNet = sessionNet + delta
    if not ns.db then return end
    ns.db.goldLedger = type(ns.db.goldLedger) == "table" and ns.db.goldLedger or {}
    local day = todayKey()
    local rec = ns.db.goldLedger[day]
    if type(rec) ~= "table" then
        rec = { gain = 0, spend = 0, hours = {} }
        ns.db.goldLedger[day] = rec
    end
    rec.hours = type(rec.hours) == "table" and rec.hours or {}
    local hr = currentHour()
    local slot = rec.hours[hr]
    if type(slot) ~= "table" then
        slot = { g = 0, s = 0 }
        rec.hours[hr] = slot
    end
    if delta > 0 then
        rec.gain = (rec.gain or 0) + delta
        slot.g = (slot.g or 0) + delta
    else
        rec.spend = (rec.spend or 0) - delta
        slot.s = (slot.s or 0) - delta
    end

    local keys = {}
    for k in pairs(ns.db.goldLedger) do keys[#keys + 1] = k end
    if #keys > 14 then
        table.sort(keys)
        for i = 1, #keys - 14 do ns.db.goldLedger[keys[i]] = nil end
    end
end

function MoneyLog.LedgerSummary()
    local day = todayKey()
    local rec = ns.db and type(ns.db.goldLedger) == "table" and ns.db.goldLedger[day] or nil
    local gain = (rec and tonumber(rec.gain)) or 0
    local spend = (rec and tonumber(rec.spend)) or 0
    local net = gain - spend
    local elapsed = sessionStartAt and math.max(0, now() - sessionStartAt) or 0
    local gph = elapsed >= 60 and math.floor(sessionNet / (elapsed / 3600) + 0.5) or 0
    local goalCopper = (ns.cfg and tonumber(ns.cfg.goldDailyGoal) or 0) * 10000
    local goalPct = goalCopper > 0 and math.max(0, math.min(999, math.floor((net / goalCopper) * 100 + 0.5))) or nil
    local hours = {}
    local rawHours = rec and type(rec.hours) == "table" and rec.hours or {}
    for h = 0, 23 do
        local s = rawHours[h]
        local hg = (type(s) == "table" and tonumber(s.g)) or 0
        local hs = (type(s) == "table" and tonumber(s.s)) or 0
        hours[h] = { gain = hg, spend = hs, net = hg - hs }
    end
    return {
        day = day,
        todayGain = gain,
        todaySpend = spend,
        todayNet = net,
        sessionNet = sessionNet,
        sessionElapsed = elapsed,
        gph = gph,
        goalCopper = goalCopper,
        goalPct = goalPct,
        hours = hours,
    }
end

function MoneyLog.RecordTrade(partner, giveText, getText, giveMoney, getMoney)
    if not ns.db then return end
    ns.db.tradeHistory = type(ns.db.tradeHistory) == "table" and ns.db.tradeHistory or {}
    local entry = {
        at = (type(time) == "function" and time()) or 0,
        stamp = (type(date) == "function" and date("%m-%d %H:%M")) or "",
        char = ns.player or "",
        partner = tostring(partner or "?"),
        give = tostring(giveText or ""),
        get = tostring(getText or ""),
        giveMoney = tonumber(giveMoney) or 0,
        getMoney = tonumber(getMoney) or 0,
    }
    table.insert(ns.db.tradeHistory, 1, entry)
    while #ns.db.tradeHistory > TRADE_HISTORY_MAX do
        table.remove(ns.db.tradeHistory)
    end
    return entry
end

function MoneyLog.GetTradeHistory(query)
    local all = ns.db and type(ns.db.tradeHistory) == "table" and ns.db.tradeHistory or {}
    local q = type(query) == "string" and query:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    if q == "" then return all end
    local out = {}
    for i = 1, #all do
        local r = all[i]
        local hay = (tostring(r.partner or "") .. " " .. tostring(r.give or "") .. " " .. tostring(r.get or "")):lower()
        if hay:find(q, 1, true) then out[#out + 1] = r end
    end
    return out
end
local muteGainUntil, muteCostUntil = 0, 0
local visit

local function enabled() return ns.cfg and ns.cfg.moneyLog ~= false end
local function after(delay, fn) if C_Timer and C_Timer.After then C_Timer.After(delay, fn) else fn() end end
local function passOk(ok, ...)
    if ok then return ... end
    return nil
end
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    return passOk(pcall(fn, ...))
end
local function secret(value) return type(issecretvalue) == "function" and issecretvalue(value) and true or false end
local function hook(name, fn)
    if type(_G[name]) == "function" then hooksecurefunc(name, fn) end
end
local function hookTable(tbl, name, fn)
    if type(tbl) == "table" and type(tbl[name]) == "function" then hooksecurefunc(tbl, name, fn) end
end
local function itemLinkByID(id)
    id = tonumber(id)
    if not id then return nil end
    local getInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    local _, link = call(getInfo, id)
    return type(link) == "string" and link or nil
end

local function unitDisplayName(unit)
    local first, second = call(UnitName, unit)
    if type(first) ~= "string" or first == "" then return nil end
    if secret(first) or secret(second) then return nil end
    if type(second) == "string" and second ~= "" and second ~= GetRealmName() then return first .. " " .. second end
    return first
end

function MoneyLog.Note(sign, label, text, count, quiet, keep)
    local t = now()

    if #notes > 0 then
        local live = {}
        for _, old in ipairs(notes) do
            if t - old.time <= old.keep then live[#live + 1] = old end
        end
        notes = live
    end
    local n = { sign = sign, label = label, text = text, count = count, quiet = quiet, time = t, keep = keep or KEEP }
    notes[#notes + 1] = n
    return n
end

function MoneyLog.Mute(kind, seconds)
    local untilTime = now() + (seconds or 1)
    if kind == "gain" then muteGainUntil = math.max(muteGainUntil, untilTime)
    else muteCostUntil = math.max(muteCostUntil, untilTime) end
end
MoneyLog.gainMuted = nil

-- 우편을 연달아 받으면 돈이 나뉘어 들어온다. 아직 들어오지 않은 우편의 메모는 다음 돈을 위해 남긴다.
local function notYetPaid(sign, amount)
    local t, left, late, paid = now(), amount, {}, false
    for _, n in ipairs(notes) do
        if n.sign == sign and n.amount and t - n.time <= n.keep then
            if n.amount <= left then left, paid = left - n.amount, true
            else late[n] = true end
        end
    end
    return paid and late or {}
end

local function describe(sign, amount)
    local late = notYetPaid(sign, amount)
    local t, keep, groups, order = now(), {}, {}, {}
    local any, quiet = false, true
    for _, n in ipairs(notes) do
        if t - n.time > n.keep then

        elseif late[n] then
            keep[#keep + 1] = n
        elseif n.sign == sign or n.sign == 0 then
            any = true
            if not n.quiet then quiet = false end
            local g = groups[n.label]
            if not g then g = { label = n.label, items = {}, count = 0 }; groups[n.label] = g; order[#order + 1] = g end
            g.count = g.count + 1
            if n.text then g.items[#g.items + 1] = n.text .. ((n.count or 1) > 1 and (" x" .. n.count) or "") end
            if n.sign == 0 then keep[#keep + 1] = n end
        else
            keep[#keep + 1] = n
        end
    end
    notes = keep
    if not any then return ns.Text("moneyOther"), false end
    if quiet then return nil, true end
    local parts = {}
    for _, g in ipairs(order) do
        local text = g.label
        if #g.items > 0 then
            local shown = {}
            for i = 1, math.min(#g.items, NAMES) do shown[i] = g.items[i] end
            text = text .. " " .. table.concat(shown, ", ")
            if #g.items > NAMES then text = text .. " " .. ns.Text("saleMore"):format(#g.items - NAMES) end
        end
        parts[#parts + 1] = text
    end
    return table.concat(parts, " · "), false, #order == 1 and order[1] or nil
end

local bulkMoney = {}

local function reportMoney(sign, amount, text, group)
    local prefix = sign == 1 and "|cff7fd07f+" or "|cffe7a070-"
    local bulkLabel = ns.Text(sign == 1 and "moneySell" or "moneyAHDeposit")
    if not group or group.label ~= bulkLabel then
        ns.Print(prefix .. ns.Money(amount) .. "|r  " .. text)
        if visit then visit.lines = visit.lines + 1 end
        return
    end
    local batch = bulkMoney[sign]
    local first = not batch
    if first then
        batch = { amount = 0, count = 0, items = {} }
        bulkMoney[sign] = batch
    end
    batch.amount, batch.count = batch.amount + amount, batch.count + group.count
    for _, item in ipairs(group.items) do
        batch.itemCount = (batch.itemCount or 0) + 1
        if #batch.items < NAMES then batch.items[#batch.items + 1] = item end
    end
    if not first then return end
    after(BULK_WAIT, function()
        bulkMoney[sign] = nil
        if not enabled() then return end
        local summary = bulkLabel
        if #batch.items > 0 then
            summary = summary .. " " .. table.concat(batch.items, ", ")
            if batch.itemCount > NAMES then
                summary = summary .. " " .. ns.Text("saleMore"):format(batch.itemCount - NAMES)
            end
        elseif batch.count > 1 then
            summary = summary .. " ×" .. batch.count
        end
        ns.Print(prefix .. ns.Money(batch.amount) .. "|r  " .. summary)
    end)
end

local function flush()
    flushing = false
    local gain, cost = pending.gain, pending.cost
    pending.gain, pending.cost = 0, 0
    if gain > 0 then
        local what, quiet, group = describe(1, gain)
        if not quiet then reportMoney(1, gain, what, group) end
    end
    if cost > 0 then
        local what, quiet, group = describe(-1, cost)
        if not quiet then reportMoney(-1, cost, what, group) end
    end
end

local function onMoney()
    local current = call(GetMoney) or 0
    local last = money
    money = current
    if not last or current == last then return end
    local delta = current - last
    MoneyLog.RecordLedger(delta)
    if visit then
        if delta > 0 then visit.gain = visit.gain + delta else visit.cost = visit.cost - delta end
    end
    if not enabled() then return end
    if delta > 0 then
        if now() < muteGainUntil or (MoneyLog.gainMuted and MoneyLog.gainMuted()) then return end
        pending.gain = pending.gain + delta
    else
        if now() < muteCostUntil then return end
        pending.cost = pending.cost - delta
    end
    if not flushing then flushing = true; after(WAIT, flush) end
end

local function merchantOpen() return ns.state and ns.state.merchant end

hookTable(C_Container, "UseContainerItem", function(bag, slot)
    if not merchantOpen() or not ns.API then return end
    local item = ns.API.Item(bag, slot)
    if item and item.link then MoneyLog.Note(1, ns.Text("moneySell"), item.link, item.count or 1) end
end)
if not (C_Container and C_Container.UseContainerItem) then
    hook("UseContainerItem", function(bag, slot)
        if not merchantOpen() or not ns.API then return end
        local item = ns.API.Item(bag, slot)
        if item and item.link then MoneyLog.Note(1, ns.Text("moneySell"), item.link, item.count or 1) end
    end)
end
hook("BuyMerchantItem", function(index, quantity)
    local link = call(GetMerchantItemLink, index)
    local count = tonumber(quantity)
    if not count then
        local info = C_MerchantFrame and call(C_MerchantFrame.GetItemInfo, index)
        count = type(info) == "table" and tonumber(info.stackCount) or 1
    end
    MoneyLog.Note(-1, ns.Text("moneyBuy"), type(link) == "string" and link or nil, count)
end)
hook("BuybackItem", function(index)
    local link = call(GetBuybackItemLink, index)
    MoneyLog.Note(-1, ns.Text("spendBuyback"), type(link) == "string" and link or nil)
end)
hook("RepairAllItems", function() MoneyLog.Note(-1, ns.Text("spendRepair")) end)
hook("TakeTaxiNode", function(slot)
    local name = call(TaxiNodeName, slot)
    MoneyLog.Note(-1, ns.Text("moneyFlight"), type(name) == "string" and name or nil)
end)
hook("BuyTrainerService", function(index)
    local name = call(GetTrainerServiceInfo, index)
    MoneyLog.Note(-1, ns.Text("moneyTrainer"), type(name) == "string" and name or nil)
end)
hook("SendMail", function(recipient)
    MoneyLog.Note(-1, ns.Text("moneyMail"), type(recipient) == "string" and ("→ " .. recipient) or nil)
end)
local function mailSender(index)
    local _, _, sender, _, gold, cod = call(GetInboxHeaderInfo, index)
    return type(sender) == "string" and sender or nil, tonumber(gold) or 0, tonumber(cod) or 0
end
local function mailMoney(sender, gold)
    local n = MoneyLog.Note(1, ns.Text("moneyMail"), sender, nil, nil, MAIL_KEEP)
    if gold > 0 then n.amount = gold end
end
hook("TakeInboxMoney", function(index) mailMoney(mailSender(index)) end)
local function mailItem(index)
    local sender, gold, cod = mailSender(index)
    if cod > 0 then MoneyLog.Note(-1, ns.Text("moneyCOD"), sender) end
    if gold > 0 then mailMoney(sender, gold) end
end
hook("TakeInboxItem", mailItem)
hook("AutoLootMailItem", mailItem)
hookTable(C_AuctionHouse, "PostItem", function() MoneyLog.Note(-1, ns.Text("moneyAHDeposit")) end)
hookTable(C_AuctionHouse, "PostCommodity", function() MoneyLog.Note(-1, ns.Text("moneyAHDeposit")) end)
hookTable(C_AuctionHouse, "PlaceBid", function() MoneyLog.Note(-1, ns.Text("moneyAHBuy"), nil, nil, nil, 10) end)
hookTable(C_AuctionHouse, "ConfirmCommoditiesPurchase", function(itemID, quantity)
    MoneyLog.Note(-1, ns.Text("moneyAHBuy"), itemLinkByID(itemID), tonumber(quantity), nil, 10)
end)
hookTable(C_AuctionHouse, "CancelAuction", function() MoneyLog.Note(-1, ns.Text("moneyAHCancel")) end)
hook("ConfirmTalentWipe", function() MoneyLog.Note(-1, ns.Text("moneyRespec")) end)
hook("PurchaseSlot", function() MoneyLog.Note(-1, ns.Text("moneyBankSlot")) end)
hook("DepositGuildBankMoney", function() MoneyLog.Note(-1, ns.Text("moneyGuildBank")) end)
hook("WithdrawGuildBankMoney", function() MoneyLog.Note(1, ns.Text("moneyGuildBank")) end)

local trade

local function plainMoney(copper)
    copper = math.floor(tonumber(copper) or 0)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. ns.Text("coinGold") end
    if s > 0 then parts[#parts + 1] = s .. ns.Text("coinSilver") end
    if c > 0 or #parts == 0 then parts[#parts + 1] = c .. ns.Text("coinCopper") end
    return table.concat(parts, " ")
end
local function tradeItems(getLink, getInfo)
    local list = {}
    for i = 1, (MAX_TRADABLE_ITEMS or 6) do
        local link = call(getLink, i)
        if type(link) == "string" and link ~= "" then
            local _, _, count = call(getInfo, i)
            list[#list + 1] = { link = link, count = tonumber(count) or 1 }
        end
    end
    return list
end
local function snapshot()
    if not trade then return end
    trade.give = tradeItems(GetTradePlayerItemLink, GetTradePlayerItemInfo)
    trade.get = tradeItems(GetTradeTargetItemLink, GetTradeTargetItemInfo)
    trade.giveMoney = tonumber(call(GetPlayerTradeMoney)) or 0
    trade.getMoney = tonumber(call(GetTargetTradeMoney)) or 0
end

local function sidePieces(items, copper)
    local pieces = {}
    local totals, order = {}, {}
    for _, it in ipairs(items or {}) do
        local key = it.link
        local payload = key:match("|Hitem:([^|]+)|h")
        if payload then
            local fields = {}
            for field in (payload .. ":"):gmatch("(.-):") do fields[#fields + 1] = field end

            if fields[8] and (tonumber(fields[7]) or 0) == 0 then fields[8] = "" end
            key = "item:" .. table.concat(fields, ":")
        end
        if not totals[key] then
            totals[key] = { link = it.link, count = 0 }
            order[#order + 1] = totals[key]
        end
        totals[key].count = totals[key].count + it.count
    end
    for _, it in ipairs(order) do
        pieces[#pieces + 1] = it.link .. (it.count > 1 and (" x" .. it.count) or "")
    end
    if (copper or 0) > 0 then pieces[#pieces + 1] = plainMoney(copper) end
    return pieces
end

local function whisperLines(heading, pieces)
    local lines, line = {}, heading
    for i, piece in ipairs(pieces) do
        local add = (line == heading and "" or ", ") .. piece
        if #line + #add > WHISPER_MAX and line ~= heading then
            lines[#lines + 1] = line
            line = heading .. piece
        else
            line = line .. add
        end
    end
    lines[#lines + 1] = line
    return lines
end
local function sendWhisper(text, target)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or _G.SendChatMessage
    if type(send) == "function" then pcall(send, text, "WHISPER", nil, target) end
end
-- 전투 중에는 귓속말이 막히므로 모아 두었다가 전투가 끝나면 순서대로 보낸다.
local waitingWhispers, whisperRetry = {}, false
local function whisperLocked()
    if InCombatLockdown and InCombatLockdown() then return true end
    if C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function" then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if ok and locked == true then return true end
    end
    return false
end
local flushWhispers
function flushWhispers()
    if #waitingWhispers == 0 then return end
    if whisperLocked() then
        -- 전투는 끝났는데 채팅만 아직 막혀 있으면 잠시 뒤 다시 본다.
        if not whisperRetry and not (InCombatLockdown and InCombatLockdown()) then
            whisperRetry = true
            after(3, function() whisperRetry = false; flushWhispers() end)
        end
        return
    end
    local list = waitingWhispers
    waitingWhispers = {}
    for _, w in ipairs(list) do sendWhisper(w[1], w[2]) end
end
local function queueWhisper(text, target)
    waitingWhispers[#waitingWhispers + 1] = { text, target }
end
local function tradeCompleted()
    local t = trade
    if not t or t.reported then return end
    t.reported = true
    local give = sidePieces(t.give, t.giveMoney)
    local get = sidePieces(t.get, t.getMoney)
    if #give == 0 and #get == 0 then return end
    local none = ns.Text("tradeNothing")
    local giveStr = #give > 0 and table.concat(give, ", ") or none
    local getStr = #get > 0 and table.concat(get, ", ") or none
    MoneyLog.RecordTrade(t.display or t.name or "?", giveStr, getStr, t.giveMoney, t.getMoney)
    if enabled() then
        ns.Print(ns.Text("tradeDone"):format(t.display or t.name or "?", giveStr, getStr))
    end
    if ns.cfg and ns.cfg.tradeWhisper and t.name then
        local lines = {}
        for _, l in ipairs(whisperLines(ns.Text("tradeWhisperGive"), #give > 0 and give or { none })) do lines[#lines + 1] = l end
        for _, l in ipairs(whisperLines(ns.Text("tradeWhisperGet"), #get > 0 and get or { none })) do lines[#lines + 1] = l end
        for _, l in ipairs(lines) do queueWhisper(l, t.name) end
        flushWhispers()
    end
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_MONEY", "CHAT_MSG_MONEY", "QUEST_TURNED_IN", "MERCHANT_SHOW", "MERCHANT_CLOSED",
    "TRADE_SHOW", "TRADE_CLOSED", "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED", "TRADE_MONEY_CHANGED",
    "TRADE_ACCEPT_UPDATE", "UI_INFO_MESSAGE", "UI_ERROR_MESSAGE", "CHAT_MSG_SYSTEM", "PLAYER_REGEN_ENABLED" }) do
    pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "PLAYER_MONEY" then onMoney()
    elseif event == "PLAYER_REGEN_ENABLED" then flushWhispers()
    elseif event == "PLAYER_LOGIN" then
        money = call(GetMoney)
        sessionStartAt = now()
    elseif event == "CHAT_MSG_MONEY" then
        MoneyLog.Note(1, ns.Text("moneyLoot"), nil, nil, true)
    elseif event == "QUEST_TURNED_IN" then
        local title = C_QuestLog and call(C_QuestLog.GetTitleForQuestID, a1)
        MoneyLog.Note(1, ns.Text("moneyQuest"), type(title) == "string" and title or nil)
    elseif event == "MERCHANT_SHOW" then
        visit = { gain = 0, cost = 0, lines = 0 }
    elseif event == "MERCHANT_CLOSED" then
        local v = visit
        visit = nil
        if v and enabled() and (v.lines > 1 or (v.gain > 0 and v.cost > 0)) then
            after(WAIT + .1, function()
                ns.Print(ns.Text("merchantTotal"):format(ns.Money(v.gain), ns.Money(v.cost)))
            end)
        end
    elseif event == "TRADE_SHOW" then

        local display = unitDisplayName("NPC")
        trade = { name = display, display = display }
        trade.note = MoneyLog.Note(0, ns.Text("moneyTrade"), trade.display, nil, nil, 3600)
        snapshot()
    elseif event == "TRADE_PLAYER_ITEM_CHANGED" or event == "TRADE_TARGET_ITEM_CHANGED" or event == "TRADE_MONEY_CHANGED" then
        snapshot()
    elseif event == "TRADE_ACCEPT_UPDATE" then
        snapshot()
        if trade then trade.accepted = (a1 == 1 or a1 == true) and (a2 == 1 or a2 == true) end
    elseif event == "UI_INFO_MESSAGE" then
        if trade and ERR_TRADE_COMPLETE and a2 == ERR_TRADE_COMPLETE then tradeCompleted() end
    elseif event == "CHAT_MSG_SYSTEM" then
        if trade and ERR_TRADE_COMPLETE and a1 == ERR_TRADE_COMPLETE then tradeCompleted() end
    elseif event == "UI_ERROR_MESSAGE" then

        if trade then trade.failed = true end
    elseif event == "TRADE_CLOSED" then
        local t = trade
        if t then

            if t.note then t.note.time, t.note.keep = now(), 3 end

            if t.accepted then
                after(1, function() if trade == t and not t.failed then tradeCompleted() end end)
            end
            after(2, function() if trade == t then trade = nil end end)
        end
    end
end)

local ledgerFrame

local function buildLedgerWindow()
    if ledgerFrame then return ledgerFrame end
    local UI = ns.UI
    local f = CreateFrame("Frame", "BayzUIBagsLedgerFrame", UIParent, "BackdropTemplate")
    f:SetSize(520, 420)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    if UI and UI.Surface then UI.Surface(f) else
        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.06, 0.08, 0.13, 0.96)
    end
    if ns.Skin and ns.Skin.Window then pcall(ns.Skin.Window, f) end

    local isKo = function() return ns.Lang and ns.Lang("ko", "en") == "ko" end
    f.headerBg = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.headerBg:SetPoint("TOPLEFT", 1, -1); f.headerBg:SetPoint("TOPRIGHT", -1, -1); f.headerBg:SetHeight(40)
    if UI and UI.Theme and UI.Theme.panel then f.headerBg:SetColorTexture(unpack(UI.Theme.panel))
    else f.headerBg:SetColorTexture(0.114, 0.157, 0.192, 0.96) end
    f.brandLine = f:CreateTexture(nil, "ARTWORK")
    f.brandLine:SetPoint("TOPLEFT", 1, -40); f.brandLine:SetPoint("TOPRIGHT", -1, -40); f.brandLine:SetHeight(2)
    if UI and UI.Theme and UI.Theme.accent then f.brandLine:SetColorTexture(unpack(UI.Theme.accent))
    else f.brandLine:SetColorTexture(0.94, 0.72, 0.42, 1) end
    f.brandIcon = f:CreateTexture(nil, "ARTWORK")
    f.brandIcon:SetSize(20, 20); f.brandIcon:SetPoint("TOPLEFT", 12, -10)
    f.brandIcon:SetTexture("Interface\\AddOns\\BayzUI-Bags\\Media\\Icon")
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOPLEFT", 38, -12)
    f.title:SetTextColor(0.95, 0.78, 0.35)
    if ns.Skin and ns.Skin.Header then pcall(ns.Skin.Header, f, f.brandLine, f.headerBg) end

    local closeBtn
    if UI and UI.CloseButton then
        closeBtn = UI.CloseButton(f, function() f:Hide() end)
        closeBtn:ClearAllPoints()
        closeBtn:SetPoint("TOPRIGHT", -8, -8)
        closeBtn:SetSize(24, 24)
    else
        closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        closeBtn:SetPoint("TOPRIGHT", -4, -4)
        closeBtn:SetScript("OnClick", function() f:Hide() end)
    end
    f.closeBtn = closeBtn

    f.tab = "ledger"
    local tabLedger = UI and UI.Button and UI.Button(f, isKo() and "골드 원장 (24시간)" or "Gold Ledger (24h)", 168, function()
        f.tab = "ledger"; f._refresh()
    end) or CreateFrame("Button", nil, f)
    tabLedger:SetPoint("TOPLEFT", 16, -48)
    local tabTrades = UI and UI.Button and UI.Button(f, isKo() and "거래 내역" or "Trade History", 140, function()
        f.tab = "trades"; f._refresh()
    end) or CreateFrame("Button", nil, f)
    tabTrades:SetPoint("LEFT", tabLedger, "RIGHT", 8, 0)
    f.tabs = { ledger = tabLedger, trades = tabTrades }

    local ledgerPane = CreateFrame("Frame", nil, f)
    ledgerPane:SetPoint("TOPLEFT", 16, -80)
    ledgerPane:SetPoint("BOTTOMRIGHT", -16, 16)
    f.summaryText = ledgerPane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.summaryText:SetPoint("TOPLEFT", 4, -4)
    f.summaryText:SetWidth(476)
    f.summaryText:SetJustifyH("LEFT")

    local chart = CreateFrame("Frame", nil, ledgerPane)
    chart:SetPoint("TOPLEFT", 4, -76)
    chart:SetPoint("BOTTOMRIGHT", -4, 24)
    local chartBg = chart:CreateTexture(nil, "BACKGROUND")
    chartBg:SetAllPoints()
    chartBg:SetColorTexture(0.04, 0.06, 0.10, 0.85)
    local midLine = chart:CreateTexture(nil, "BORDER")
    midLine:SetPoint("LEFT", 0, 0)
    midLine:SetPoint("RIGHT", 0, 0)
    midLine:SetHeight(1)
    midLine:SetColorTexture(0.45, 0.52, 0.62, 0.5)

    f.bars = {}
    for h = 0, 23 do
        local bar = chart:CreateTexture(nil, "ARTWORK")
        bar:SetWidth(14)
        bar:Hide()
        f.bars[h] = bar
        if h % 4 == 0 then
            local lbl = ledgerPane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lbl:SetPoint("TOPLEFT", chart, "BOTTOMLEFT", 6 + h * 19, -4)
            lbl:SetText(string.format("%02d", h))
            lbl:SetTextColor(0.65, 0.72, 0.80)
        end
    end

    local tradesPane = CreateFrame("Frame", nil, f)
    tradesPane:SetPoint("TOPLEFT", 16, -80)
    tradesPane:SetPoint("BOTTOMRIGHT", -16, 16)
    tradesPane:Hide()

    local search
    if UI and UI.Edit then
        search = UI.Edit(tradesPane, 320, 24)
        search:SetPoint("TOPLEFT", 2, -2)
    else
        search = CreateFrame("EditBox", nil, tradesPane, "InputBoxTemplate")
        search:SetSize(320, 24)
        search:SetPoint("TOPLEFT", 8, -4)
        search:SetAutoFocus(false)
    end
    search:SetScript("OnTextChanged", function() f._tradeOffset = 0; f._renderTrades() end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.tradeSearch = search

    f._tradeOffset = 0
    local TRADE_ROWS = 10
    tradesPane:EnableMouseWheel(true)
    tradesPane:SetScript("OnMouseWheel", function(_, delta)
        local list = MoneyLog.GetTradeHistory(search:GetText())
        local maxOff = math.max(0, #list - TRADE_ROWS)
        f._tradeOffset = math.max(0, math.min(maxOff, f._tradeOffset - delta * 2))
        f._renderTrades()
    end)

    f.tradeRows = {}
    for i = 1, TRADE_ROWS do
        local row = CreateFrame("Frame", nil, tradesPane)
        row:SetPoint("TOPLEFT", 2, -34 - (i - 1) * 28)
        row:SetPoint("TOPRIGHT", -2, -34 - (i - 1) * 28)
        row:SetHeight(26)
        local rbg = row:CreateTexture(nil, "BACKGROUND")
        rbg:SetAllPoints()
        rbg:SetColorTexture(0.08, 0.11, 0.17, i % 2 == 0 and 0.65 or 0.40)
        row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.left:SetPoint("LEFT", 6, 0)
        row.left:SetWidth(170)
        row.left:SetJustifyH("LEFT")
        row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.right:SetPoint("LEFT", row.left, "RIGHT", 6, 0)
        row.right:SetPoint("RIGHT", -6, 0)
        row.right:SetJustifyH("LEFT")
        f.tradeRows[i] = row
    end

    f._renderTrades = function()
        local list = MoneyLog.GetTradeHistory(search:GetText())
        for i = 1, TRADE_ROWS do
            local row = f.tradeRows[i]
            local rec = list[f._tradeOffset + i]
            if rec then
                row.left:SetText(string.format("|cff9fb0c2%s|r %s", rec.stamp or "", rec.partner or "?"))
                row.right:SetText(string.format("|cffe7a070-%s|r  |cff7fd07f+%s|r", rec.give or "-", rec.get or "-"))
                row:Show()
            else
                row:Hide()
            end
        end
    end

    f._refresh = function()
        local ko = isKo()
        f.title:SetText(ko and "BayzUI - 가방 · 골드 원장 & 거래 내역" or "BayzUI - Bags · Gold Ledger & Trades")
        local showLedger = f.tab ~= "trades"
        if UI and UI.Selected then
            UI.Selected(tabLedger, showLedger)
            UI.Selected(tabTrades, not showLedger)
        end
        ledgerPane:SetShown(showLedger)
        tradesPane:SetShown(not showLedger)
        if showLedger then
            local sum = MoneyLog.LedgerSummary()
            local goalLine = ""
            if sum.goalCopper > 0 then
                goalLine = string.format("\n%s: %s (%d%%)", ko and "일일 목표" or "Daily Goal", ns.Money(sum.goalCopper), sum.goalPct or 0)
            end
            local function signedMoney(v)
                v = tonumber(v) or 0
                if v < 0 then
                    return "|cffe77070-" .. ns.Money(math.abs(v)) .. "|r"
                elseif v > 0 then
                    return "|cff7fd07f+" .. ns.Money(v) .. "|r"
                end
                return ns.Money(0)
            end
            f.summaryText:SetText(string.format(
                "%s: |cff7fd07f+%s|r   %s: |cffe77070-%s|r   %s: %s\n%s: %s   GPH: %s%s",
                ko and "오늘 수입" or "Today +", ns.Money(sum.todayGain),
                ko and "지출" or "Spend -", ns.Money(sum.todaySpend),
                ko and "순수익" or "Net", signedMoney(sum.todayNet),
                ko and "이번 세션" or "Session", signedMoney(sum.sessionNet),
                signedMoney(sum.gph), goalLine))
            local peak = 1
            for h = 0, 23 do
                local v = math.abs(sum.hours[h].net)
                if v > peak then peak = v end
            end
            local halfH = 92
            for h = 0, 23 do
                local bar = f.bars[h]
                local net = sum.hours[h].net
                bar:ClearAllPoints()
                if net ~= 0 then
                    local bh = math.max(3, math.floor((math.abs(net) / peak) * halfH))
                    bar:SetHeight(bh)
                    if net > 0 then
                        bar:SetColorTexture(0.35, 0.82, 0.45, 0.9)
                        bar:SetPoint("BOTTOMLEFT", chart, "LEFT", 6 + h * 19, 1)
                    else
                        bar:SetColorTexture(0.90, 0.36, 0.36, 0.9)
                        bar:SetPoint("TOPLEFT", chart, "LEFT", 6 + h * 19, -1)
                    end
                    bar:Show()
                else
                    bar:Hide()
                end
            end
        else
            f._renderTrades()
        end
    end

    if UI and UI.AddSpecialFrame then UI.AddSpecialFrame("BayzUIBagsLedgerFrame")
    elseif UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "BayzUIBagsLedgerFrame" end
    local pad = rawget(_G, "BayzUI_GamePad")
    if type(pad) == "table" and type(pad.KeepOnScreen) == "function" then pcall(pad.KeepOnScreen, f) end
    f:Hide()
    ledgerFrame = f
    return f
end

function ns.OpenLedgerWindow(tab)
    local f = buildLedgerWindow()
    if tab then f.tab = tab end
    f._refresh()
    f:Show()
    return f
end
