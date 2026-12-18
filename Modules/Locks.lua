local _, ns = ...

local L = {}; ns.Locks = L
local ACCOUNT = "*"
local function lists()
    if not ns.db then return nil end
    if type(ns.db.locks) ~= "table" then ns.db.locks = {} end
    return ns.db.locks
end
local function list(key, create)
    local all = lists()
    if not all then return nil end
    local t = all[key]
    if type(t) ~= "table" then
        if not create then return nil end
        t = {}; all[key] = t
    end
    return t
end

function L.Kind(id, charKey)
    id = tonumber(id)
    if not id or not ns.cfg or not ns.cfg.itemLock then return nil end
    local own = list(charKey or ns.player, false)
    if own and own[id] then return "char" end
    local account = list(ACCOUNT, false)
    if account and account[id] then return "account" end
    return nil
end
function L.IsLocked(id, charKey) return L.Kind(id, charKey) ~= nil end

function L.Toggle(id, accountWide)
    id = tonumber(id)
    if not id or not ns.cfg.itemLock then return end
    local t = list(accountWide and ACCOUNT or ns.player, true)
    if t[id] then t[id] = nil else t[id] = true end

    if not t[id] then
        local other = list(accountWide and ns.player or ACCOUNT, false)
        if other then other[id] = nil end
    end
    local name = ns.API.Info(id) or ("#" .. id)
    local key = t[id] and (accountWide and "lockAccountOn" or "lockOn") or "lockOff"
    ns.Print(string.format(ns.Text(key), name))
    ns.viewDirty = true
end
function L.ClearAll()
    local all = lists()
    if not all then return end
    all[ns.player], all[ACCOUNT] = nil, nil
    ns.viewDirty = true
end
function L.Count()
    local n = 0
    for _, key in ipairs({ ns.player, ACCOUNT }) do
        for _ in pairs(list(key, false) or {}) do n = n + 1 end
    end
    return n
end

local RETRY_AFTER = 3
local atMerchant, seen, scheduled = false, nil, false
local pending
local schedule

local function callSafe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return a end
    return nil
end
local function idOfLink(link)
    if type(link) ~= "string" or (type(issecretvalue) == "function" and issecretvalue(link)) then return nil end
    return tonumber(link:match("item:(%d+)"))
end
local function buybackRows()
    local rows = {}
    local n = tonumber(callSafe(GetNumBuybackItems)) or 0
    for i = 1, math.min(n, 50) do
        local link = callSafe(GetBuybackItemLink, i)
        rows[i] = type(link) == "string" and link or false
    end
    return rows
end
local function without(rows, index)
    local out = {}
    for j, link in ipairs(rows) do if j ~= index then out[#out + 1] = link end end
    return out
end

function L.NewBuybackRows(before, rows)
    local left = {}
    for _, link in ipairs(before or {}) do
        if link then left[link] = (left[link] or 0) + 1 end
    end
    local new = {}
    for i, link in ipairs(rows or {}) do
        if link then
            if (left[link] or 0) > 0 then left[link] = left[link] - 1 else new[#new + 1] = i end
        end
    end
    return new
end
local function bagsHaveRoom()
    local getFree = C_Container and C_Container.GetContainerNumFreeSlots or _G.GetContainerNumFreeSlots
    if type(getFree) ~= "function" then return true end
    for bag = 0, (NUM_BAG_SLOTS or 4) + 1 do
        local free = callSafe(getFree, bag)
        if type(free) == "number" and free > 0 then return true end
    end
    return false
end

function L.CheckBuyback()
    if not atMerchant or type(BuybackItem) ~= "function" then return end
    local rows = buybackRows()
    if not seen then seen = rows; return end
    local new = L.NewBuybackRows(seen, rows)
    seen = rows
    local now = GetTime and GetTime() or 0
    if pending then
        local again
        for k = #new, 1, -1 do
            if rows[new[k]] == pending.link then again = k; break end
        end
        if not again then
            pending = nil
        elseif now - pending.at < RETRY_AFTER then

            seen = without(rows, new[again])
            if C_Timer and C_Timer.After then C_Timer.After(RETRY_AFTER, function() schedule() end) end
            return
        else
            ns.Print(string.format(ns.Text("lockBuybackFailed"), pending.link))
            pending = nil
            table.remove(new, again)
        end
    end

    for k = #new, 1, -1 do
        local i = new[k]
        local link = rows[i]
        local id = idOfLink(link)
        if id and L.IsLocked(id) then
            if not bagsHaveRoom() then
                ns.Print(string.format(ns.Text("lockBuybackFailed"), link))
            elseif pcall(BuybackItem, i) then
                pending = { link = link, at = now }
                seen = without(rows, i)
                ns.Print(string.format(ns.Text("lockBoughtBack"), link))
                return
            end
        end
    end
end

schedule = function()
    if scheduled or not atMerchant then return end
    scheduled = true
    local function run() scheduled = false; L.CheckBuyback() end
    if C_Timer and C_Timer.After then C_Timer.After(0.1, run) else run() end
end

local watch = CreateFrame("Frame")
for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_UPDATE", "BAG_UPDATE_DELAYED" }) do
    pcall(watch.RegisterEvent, watch, event)
end
watch:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_SHOW" then
        atMerchant = true
        seen, pending = nil, nil
        L.CheckBuyback()
    elseif event == "MERCHANT_CLOSED" then
        atMerchant, seen, pending = false, nil, nil
    else
        schedule()
    end
end)
