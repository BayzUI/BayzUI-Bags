local _, ns = ...

local H = {}; ns.History = H
local queue, head, tail = {}, 1, 0
local cache = {}
local serial = 0
local DAY = 86400
local DAY_LIMIT = 1000000
local SAME_LOOKUP = 300
local MAX_POINTS = 200
local function recordDay(first)
    first = tonumber(first)
    if not first then return nil end
    if first < DAY_LIMIT then return first end
    return math.floor(first / DAY)
end

function H.Day(stamp) return math.floor((tonumber(stamp) or time()) / DAY) end
function H.Keep() return math.max(30, math.min(120, tonumber(ns.cfg and ns.cfg.historyDays) or 60)) end
local function store(create, marketKey)
    if not ns.db then return nil end
    if type(ns.db.history) ~= "table" then ns.db.history = {} end
    local key = marketKey or ns.market
    local m = ns.db.history[key]
    if type(m) ~= "table" then
        if not create then return nil end
        m = {}; ns.db.history[key] = m
    end
    return m
end

local function prune(s, minDay)
    while s and s ~= "" do
        local day = recordDay(s:match("^(%d+)"))
        if not day or day >= minDay then return s end
        local cut = s:find(";", 1, true)
        if not cut then return nil end
        s = s:sub(cut + 1)
    end
    return nil
end

function H.MergeRecords(a, b)
    if type(a) ~= "string" or a == "" then return type(b) == "string" and b or nil end
    if type(b) ~= "string" or b == "" then return a end
    local records, seen = {}, {}
    for _, s in ipairs({ a, b }) do
        for record in s:gmatch("[^;]+") do
            local first = tonumber(record:match("^(%d+):"))
            if first and not seen[record] then
                seen[record] = true
                records[#records + 1] = { at = first < DAY_LIMIT and first * DAY or first, record = record }
            end
        end
    end
    table.sort(records, function(x, y)
        if x.at ~= y.at then return x.at < y.at end
        return x.record < y.record
    end)
    local out = {}
    for i = math.max(1, #records - MAX_POINTS + 1), #records do out[#out + 1] = records[i].record end
    return table.concat(out, ";")
end

function H.Record(id, unit, qty, stamp, marketKey)
    id, unit, qty = tonumber(id), tonumber(unit), tonumber(qty)
    if not id or not unit or unit <= 0 or unit ~= unit then return end
    unit = math.floor(unit + .5)
    qty = qty and qty > 0 and math.floor(qty) or nil
    stamp = math.floor(tonumber(stamp) or time())
    local today, day = H.Day(), H.Day(stamp)
    local minDay = today - H.Keep() + 1
    if day < minDay or day > today + 1 then return end
    local key = marketKey or ns.market
    local m = store(true, key)
    if not m then return end
    local cacheKey = key == ns.market and id or (key .. ":" .. id)
    local s = m[id]
    local record = stamp .. ":" .. unit .. ":" .. (qty or "")
    if type(s) ~= "string" or s == "" then m[id] = record; cache[cacheKey] = nil; return end
    local cut = s:match(".*();")
    local last = cut and s:sub(cut + 1) or s
    local lastFirst, _, lastQty = last:match("^(%d+):(%d+):(%d*)$")
    lastFirst = tonumber(lastFirst)
    if not lastFirst then
        m[id] = record
    elseif lastFirst >= DAY_LIMIT and stamp - lastFirst >= 0 and stamp - lastFirst < SAME_LOOKUP then

        m[id] = (cut and s:sub(1, cut) or "") .. stamp .. ":" .. unit .. ":" .. (qty or lastQty or "")
    elseif (lastFirst >= DAY_LIMIT and stamp > lastFirst) or (lastFirst < DAY_LIMIT and day >= lastFirst) then
        s = prune(s .. ";" .. record, minDay) or record

        local count = select(2, s:gsub(";", ";")) + 1
        while count > MAX_POINTS do
            local at = s:find(";", 1, true)
            if not at then break end
            s = s:sub(at + 1); count = count - 1
        end
        m[id] = s
    else return end
    cache[cacheKey] = nil
end

function H.Queue(id, unit, qty, stamp, marketKey)
    tail = tail + 1
    queue[tail] = { id, unit, qty, stamp or time(), marketKey or (ns.ActiveMarket and ns.ActiveMarket()) or ns.market }
    if ns.WakeEvents then ns.WakeEvents() end
end
function H.HasWork()
    return head <= tail or H.maintenance ~= nil
end
function H.Tick()
    if not ns.db then return end
    if head <= tail then
        local clock = debugprofilestop
        local start, done = clock and clock(), 0
        while head <= tail do
            local r = queue[head]; queue[head] = nil; head = head + 1
            H.Record(r[1], r[2], r[3], r[4], r[5]); done = done + 1
            if (start and clock() - start >= 2) or (not start and done >= 200) then break end
        end
        if head > tail then queue, head, tail = {}, 1, 0; ns.viewDirty = true end
        return
    end
    if H.maintenance then
        local ok = coroutine.resume(H.maintenance)
        if not ok or coroutine.status(H.maintenance) == "dead" then H.maintenance = nil end
    end
end

function H.Init()
    if type(ns.db.history) ~= "table" then ns.db.history = {} end
    if type(ns.db.historySeeded) ~= "table" then ns.db.historySeeded = {} end
    if not ns.db.historySeeded[ns.market] then
        ns.db.historySeeded[ns.market] = true
        local market = ns.db.markets[ns.market]
        for id, p in pairs(market and market.items or {}) do
            if type(p) == "table" and p.time then H.Queue(id, p.unit, nil, p.time, ns.market) end
        end
    end
    H.maintenance = coroutine.create(function()
        local m = store(false, ns.market)
        if not m then return end
        local minDay, n, ids = H.Day() - H.Keep() + 1, 0, {}
        for id in pairs(m) do ids[#ids + 1] = id end
        for _, id in ipairs(ids) do
            local s = m[id]
            local kept = type(s) == "string" and prune(s, minDay) or nil
            if kept ~= s then m[id] = kept; cache[id] = nil end
            n = n + 1
            if n % 200 == 0 then coroutine.yield() end
        end
    end)
    if ns.WakeEvents then ns.WakeEvents() end
end
local function entryFor(id, marketKey)
    id = tonumber(id)
    local key = marketKey or ns.market
    local m = id and store(false, key)
    local s = m and m[id]
    if type(s) ~= "string" then return nil end
    local cacheKey = key == ns.market and id or (key .. ":" .. id)
    local c = cache[cacheKey]
    if c and c.s == s and c.market == key then return c end
    serial = serial + 1
    c = { s = s, market = key, version = serial }
    cache[cacheKey] = c
    return c
end

function H.TrendVersion(id, marketKey)
    local c = entryFor(id, marketKey)
    return c and c.version or 0
end

function H.Points(id, marketKey)
    local c = entryFor(id, marketKey)
    if not c then return {} end
    if c.points then return c.points end
    local points = {}
    for d, p, q in c.s:gmatch("(%d+):(%d+):(%d*)") do
        local first = tonumber(d)
        local day = recordDay(first)

        local t = first < DAY_LIMIT and (first + 0.5) or (first / DAY)
        points[#points + 1] = { day = day, t = t, price = tonumber(p), qty = tonumber(q) }
    end
    c.points = points
    return points
end

function H.Average(id, days, beforeDay, marketKey)
    local points = H.Points(id, marketKey)
    beforeDay = beforeDay or (H.Day() + 1)
    local sum, n = 0, 0
    for _, p in ipairs(points) do
        if p.day < beforeDay and p.day >= beforeDay - days then sum, n = sum + p.price, n + 1 end
    end
    return n > 0 and sum / n or nil, n
end
H.TREND_DAYS = 7

function H.Trend(id, marketKey)
    local c = entryFor(id, marketKey)
    if not c then return nil end
    if c.last then return c.last.price, c.pct, c.last end
    local points = H.Points(id, marketKey)
    local last = points[#points]
    if not last then return nil end
    local base = H.Average(id, H.TREND_DAYS, last.day, marketKey)
    local pct = base and base > 0 and (last.price - base) / base * 100 or nil
    c.last, c.pct = last, pct
    return last.price, pct, last
end

function H.TrendText(id)
    local _, pct = H.Trend(id)
    if not pct then return nil end
    local days = string.format(ns.Text("trendDays"), H.TREND_DAYS)
    local rounded = math.floor(math.abs(pct) + .5)
    local body
    if rounded < 1 then body = "|cffa7b9c5―0%|r"
    elseif pct > 0 then body = "|cff7ddc8a▲" .. rounded .. "%|r"
    else body = "|cffe87c70▼" .. rounded .. "%|r" end
    return body .. " |cff8398a6" .. days .. "|r"
end

function H.TrendLine(id)
    local price = H.Trend(id)
    if not price then return nil end
    local trend = H.TrendText(id)
    return "|cffa7b9c5" .. ns.T("prices") .. "|r " .. ns.MoneyShort(price) .. (trend and ("  " .. trend) or "")
end

function ns.PriceTrendText(itemID)
    if not ns.db or not ns.cfg or not ns.cfg.tooltipTrend then return nil end
    local ok, text = pcall(H.TrendText, itemID)
    return ok and text or nil
end
