local _, ns = ...
local AH = {}; ns.Auction = AH
local function now() return GetTime() end
function AH.Changed()
    AH.revision = (AH.revision or 0) + 1
    ns.viewDirty = true
    if ns.WakeEvents then ns.WakeEvents() end
end
function AH.MarkSyncDirty()
    AH.syncDirty = true
    if ns.WakeEvents then ns.WakeEvents() end
end
function AH.Message(message, quiet)
    AH.status = message
    if not quiet then ns.Print(message) end
    ns.Refresh(true)
end
function AH.NativeCount()
    if not C_AuctionHouse or not C_AuctionHouse.GetNumReplicateItems then return 0 end
    local ok, count = pcall(C_AuctionHouse.GetNumReplicateItems)
    return ok and tonumber(count) or 0
end
function AH.TooltipActive()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if loaded then return loaded("BayzUI-Tooltip") and true or false end
    return _G.BayzUI_Tooltip ~= nil
end

local function sharedQuantity(tooltip, key, stamp)
    local quantities, at = tooltip.auctionQuantities, tonumber(tooltip.auctionQuantityTime)
    if type(quantities) ~= "table" or not at or math.abs(at - stamp) > 120 then return nil end
    return tonumber(quantities[key] or quantities[tonumber(key) or key])
end
local function syncPricesWork()
    if not ns.db or not AH.TooltipActive() or type(BayzUI_TooltipDB) ~= "table" then return end
    local tooltip = BayzUI_TooltipDB
    tooltip.auctionPrices = type(tooltip.auctionPrices) == "table" and tooltip.auctionPrices or {}
    tooltip.auctionTimes = type(tooltip.auctionTimes) == "table" and tooltip.auctionTimes or {}
    tooltip.BayzUIBagsPriceScopes = type(tooltip.BayzUIBagsPriceScopes) == "table" and tooltip.BayzUIBagsPriceScopes or {}
    local market = ns.db.markets[ns.market] or { items = {} }
    market.items = market.items or {}
    local changed, latest, keys = false, market.updatedTime or 0, {}
    local processed = 0
    local function yieldBatch()
        processed = processed + 1
        if processed >= 128 or (AH.syncSliceStart and debugprofilestop() - AH.syncSliceStart >= 1.5) then
            processed = 0; coroutine.yield()
        end
    end
    for key, unit in pairs(tooltip.auctionPrices) do
        local id, price = tonumber(key), tonumber(unit)
        if id and id > 0 and price and price > 0 then
            keys[id] = key
            local stamp = tonumber(tooltip.auctionTimes[key])
            local old = market.items[id]
            local scope = tooltip.BayzUIBagsPriceScopes[id]
            local otherMarket = scope and scope.market ~= ns.market and scope.unit == price and scope.time == stamp

            if not otherMarket and (not old or (stamp and (not old.time or stamp >= old.time))) then
                if not old or old.unit ~= price or old.time ~= stamp then
                    market.items[id] = { unit = price, time = stamp, source = "BayzUI Tooltip", mode = "shared" }
                    changed = true
                    if stamp then ns.History.Queue(id, price, sharedQuantity(tooltip, key, stamp), stamp, ns.market) end
                end
                if not scope or scope.market ~= ns.market or scope.unit ~= price or scope.time ~= stamp then
                    tooltip.BayzUIBagsPriceScopes[id] = { market = ns.market, unit = price, time = stamp }
                end
            end
            if not otherMarket then latest = math.max(latest, stamp or 0) end
        end
        yieldBatch()
    end
    for id, price in pairs(market.items) do
        local key = keys[id] or id
        local oldStamp = tonumber(tooltip.auctionTimes[key])
        local scope = tooltip.BayzUIBagsPriceScopes[id]
        if not tooltip.auctionPrices[key] or (scope and scope.market ~= ns.market) or (price.time and (not oldStamp or price.time > oldStamp)) then
            tooltip.auctionPrices[key], tooltip.auctionTimes[key] = price.unit, price.time
            tooltip.BayzUIBagsPriceScopes[id] = { market = ns.market, unit = price.unit, time = price.time }
            changed = true
        end
        latest = math.max(latest, price.time or 0)
        yieldBatch()
    end
    if latest > 0 then market.updatedTime = latest end
    if latest > (tonumber(tooltip.auctionLastScan) or 0) then tooltip.auctionLastScan = latest end
    ns.db.markets[ns.market] = market
    if changed then AH.Changed() end
end
local function tooltipScans()
    local tt = _G.BayzUI_Tooltip
    local metrics = type(tt) == "table" and tt.metrics
    return type(metrics) == "table" and tonumber(metrics.scans) or nil
end
local function syncSignature(source)
    local market = ns.db and ns.db.markets and ns.db.markets[ns.market]
    local prices = type(source.auctionPrices) == "table" and source.auctionPrices or nil
    local firstKey, firstVal
    if prices then firstKey, firstVal = next(prices) end
    return {
        market = ns.market,
        source = source,
        prices = source.auctionPrices,
        times = source.auctionTimes,
        quantities = source.auctionQuantities,
        lastScan = tonumber(source.auctionLastScan) or 0,
        qtyTime = tonumber(source.auctionQuantityTime) or 0,
        lastScanMarket = source.auctionLastScanMarket,
        marketUpdated = (type(market) == "table" and tonumber(market.updatedTime)) or 0,
        marketRev = AH.revision or 0,
        scans = tooltipScans(),
        firstKey = firstKey,
        firstVal = firstVal,
    }
end
local function sameSignature(a, b)
    return a and b
        and a.market == b.market
        and a.source == b.source
        and a.prices == b.prices
        and a.times == b.times
        and a.quantities == b.quantities
        and a.lastScan == b.lastScan
        and a.qtyTime == b.qtyTime
        and a.lastScanMarket == b.lastScanMarket
        and a.marketUpdated == b.marketUpdated
        and a.marketRev == b.marketRev
        and a.scans == b.scans
        and a.firstKey == b.firstKey
        and a.firstVal == b.firstVal
end
function AH.SyncPrices(force)
    local source = BayzUI_TooltipDB
    if not ns.db or not AH.TooltipActive() or type(source) ~= "table" then AH.syncWork = nil; return end
    local context = AH.syncContext
    if AH.syncWork and (not context or context.market ~= ns.market or context.source ~= source or context.prices ~= source.auctionPrices or context.times ~= source.auctionTimes) then AH.syncWork = nil end
    if not AH.syncWork then
        source.auctionPrices = type(source.auctionPrices) == "table" and source.auctionPrices or {}
        source.auctionTimes = type(source.auctionTimes) == "table" and source.auctionTimes or {}
        local sig = syncSignature(source)
        if not force and not AH.syncDirty and sameSignature(AH.syncState, sig) then return end
        AH.syncDirty = nil
        AH.syncStartedSig = sig
        AH.syncContext = { market = ns.market, source = source, prices = source.auctionPrices, times = source.auctionTimes }
        AH.syncWork = coroutine.create(syncPricesWork)
    end
    AH.syncSliceStart = debugprofilestop and debugprofilestop()
    local ok, err = coroutine.resume(AH.syncWork)
    if not ok then AH.syncWork = nil; AH.syncState = nil; AH.status = tostring(err); return end
    if coroutine.status(AH.syncWork) == "dead" then
        AH.syncWork = nil
        local started = AH.syncStartedSig
        AH.syncStartedSig = nil
        local currentScans = tooltipScans()
        if not AH.syncDirty and started and started.scans == currentScans
            and started.source == source and started.prices == source.auctionPrices
            and started.times == source.auctionTimes then
            AH.syncState = syncSignature(source)
        else
            AH.syncState = nil
        end
    elseif ns.WakeEvents then
        ns.WakeEvents()
    end
end
function AH.SyncNeutralPrices()
    if not ns.db or not AH.TooltipActive() or type(BayzUI_TooltipDB) ~= "table" then return end
    local nKey = ns.NeutralMarket and ns.NeutralMarket()
    if not nKey then return end
    local tooltip = BayzUI_TooltipDB
    if type(tooltip.neutralAuctionPrices) ~= "table" then return end
    local times = type(tooltip.neutralAuctionTimes) == "table" and tooltip.neutralAuctionTimes or {}
    local scopes = type(tooltip.neutralAuctionScopes) == "table" and tooltip.neutralAuctionScopes or {}
    local market = ns.db.markets[nKey] or { items = {} }
    market.items = market.items or {}
    local changed, latest = false, market.updatedTime or 0
    for key, unit in pairs(tooltip.neutralAuctionPrices) do
        local id, price = tonumber(key), tonumber(unit)
        if id and id > 0 and price and price > 0 then
            local stamp = tonumber(times[key])
            local scope = scopes[id]
            local otherMarket = scope and scope.market ~= nKey and scope.unit == price and scope.time == stamp
            local old = market.items[id]
            if not otherMarket and (not old or (stamp and (not old.time or stamp >= old.time))) then
                if not old or old.unit ~= price or old.time ~= stamp then
                    market.items[id] = { unit = price, time = stamp, source = "BayzUI Tooltip", mode = "shared" }
                    changed = true
                    if stamp then
                        local qTime = tonumber(tooltip.neutralAuctionQuantityTime)
                        local qTbl = tooltip.neutralAuctionQuantities
                        local qty = qTime and math.abs(qTime - stamp) <= 120 and type(qTbl) == "table"
                            and tonumber(qTbl[key] or qTbl[id]) or nil
                        ns.History.Queue(id, price, qty, stamp, nKey)
                    end
                end
            end
            if not otherMarket then latest = math.max(latest, stamp or 0) end
        end
    end
    if latest > 0 then market.updatedTime = latest end
    ns.db.markets[nKey] = market
    if changed then AH.Changed() end
end
local function legacyEntry(index)
    local name, _, count, _, _, _, r7, _, r9, r10, _, _, _, _, _, _, itemID, complete = GetAuctionItemInfo("list", index)
    local link = GetAuctionItemLink and GetAuctionItemLink("list", index)
    itemID = tonumber(itemID) or (link and tonumber(link:match("item:(%d+)")))

    local buyout = type(r7) == "number" and r9 or r10
    return name, count, buyout, itemID, complete
end
function AH.DecodeLegacy(index) return legacyEntry(index) end

local COMMUNITY_TOP_LIMIT = 40
local QUOTE_REPORT_COOLDOWN = 60
local lastQuoteReported = {}

function AH.ReadCommunityPrice(id)
    id = tonumber(id)
    if not id or id <= 0 then return nil end
    local share = _G.BayzUI_Share
    if type(share) ~= "table" or type(share.GetCommunityPrice) ~= "function" then return nil end
    local ok, a, b, c = pcall(share.GetCommunityPrice, id)
    if not ok or a == nil then return nil end
    local price, reporters, updatedAt
    if type(a) == "table" then
        price = tonumber(a.price or a.unit or a.median or a.p or a[1])
        reporters = tonumber(a.reporters or a.count or a.n or a.voters or a[2]) or 1
        updatedAt = tonumber(a.time or a.t or a.updatedAt or a.at or a[3])
        if not updatedAt and tonumber(a.age) then
            updatedAt = ((GetServerTime and GetServerTime()) or time()) - tonumber(a.age)
        end
    else
        price = tonumber(a)
        reporters = tonumber(b) or 1
        updatedAt = tonumber(c)
    end
    if not price or price <= 0 then return nil end
    reporters = math.max(1, math.floor(reporters))
    return math.floor(price + 0.5), reporters, updatedAt
end

function AH.ReportCommunitySnapshot(priceMap, qtyMap)
    local share = _G.BayzUI_Share
    if type(share) ~= "table" or type(share.ReportMarketSnapshot) ~= "function" then return 0 end
    if type(priceMap) ~= "table" then return 0 end
    local list = {}
    for id, rawPrice in pairs(priceMap) do
        local itemID = tonumber(id)
        local unit = tonumber(rawPrice)
        if itemID and itemID > 0 and itemID == math.floor(itemID) and unit and unit > 0 then
            local q = type(qtyMap) == "table" and tonumber(qtyMap[itemID] or qtyMap[id]) or 1
            list[#list + 1] = {
                id = itemID,
                itemID = itemID,
                price = math.floor(unit + 0.5),
                unit = math.floor(unit + 0.5),
                qty = math.max(1, math.floor(q or 1)),
            }
        end
    end
    if #list == 0 then return 0 end
    table.sort(list, function(a, b)
        if a.qty ~= b.qty then return a.qty > b.qty end
        if a.price ~= b.price then return a.price > b.price end
        return a.id < b.id
    end)
    local entries = {}
    local cap = math.min(#list, COMMUNITY_TOP_LIMIT)
    for i = 1, cap do
        local row = list[i]
        entries[i] = {
            row.id, row.price, row.qty,
            id = row.id, itemID = row.id,
            price = row.price, unit = row.price,
            qty = row.qty,
        }
    end
    pcall(share.ReportMarketSnapshot, entries)
    return #entries
end

function AH.RecordQuote(id, unit, quantity)
    id, unit = tonumber(id), tonumber(unit)
    if not ns.db or not id or not unit or unit <= 0 then return end
    local isNeutral = ns.IsNeutralAuction and ns.IsNeutralAuction() or false
    local marketKey = (ns.ActiveMarket and ns.ActiveMarket()) or ns.market
    local ts = time()
    ns.History.Queue(id, unit, quantity, ts, marketKey)
    if isNeutral then
        local market = ns.db.markets[marketKey] or { items = {} }
        market.items = market.items or {}
        market.items[id] = { unit = unit, time = ts, mode = "search" }
        market.updatedTime = math.max(tonumber(market.updatedTime) or 0, ts)
        ns.db.markets[marketKey] = market
        if AH.TooltipActive() and type(BayzUI_TooltipDB) == "table" then
            BayzUI_TooltipDB.neutralAuctionPrices = type(BayzUI_TooltipDB.neutralAuctionPrices) == "table" and BayzUI_TooltipDB.neutralAuctionPrices or {}
            BayzUI_TooltipDB.neutralAuctionTimes = type(BayzUI_TooltipDB.neutralAuctionTimes) == "table" and BayzUI_TooltipDB.neutralAuctionTimes or {}
            BayzUI_TooltipDB.neutralAuctionScopes = type(BayzUI_TooltipDB.neutralAuctionScopes) == "table" and BayzUI_TooltipDB.neutralAuctionScopes or {}
            BayzUI_TooltipDB.neutralAuctionPrices[id] = unit
            BayzUI_TooltipDB.neutralAuctionTimes[id] = ts
            BayzUI_TooltipDB.neutralAuctionScopes[id] = { market = marketKey, unit = unit, time = ts }
        end
        AH.Changed()
        return
    end
    local tNow = now()
    if not lastQuoteReported[id] or (tNow - lastQuoteReported[id]) >= QUOTE_REPORT_COOLDOWN then
        lastQuoteReported[id] = tNow
        AH.ReportCommunitySnapshot({ [id] = unit }, { [id] = tonumber(quantity) or 1 })
    end
    if AH.TooltipActive() then AH.MarkSyncDirty(); return end
    local market = ns.db.markets[marketKey] or { items = {} }
    market.items = market.items or {}
    market.items[id] = { unit = unit, time = ts, mode = "search" }
    ns.db.markets[marketKey] = market
    AH.Changed()
end
function AH.Stop(message)
    AH.job = nil
    if message then AH.status = message; ns.Print(message) end
    ns.Refresh(true)
end
local function finish()
    local job = AH.job
    if not job then return end
    local marketKey = job.market or ((ns.ActiveMarket and ns.ActiveMarket()) or ns.market)
    local market = ns.db.markets[marketKey] or { items = {} }
    market.items = market.items or {}
    local stamp, count = job.snapshotTime or time(), 0
    if job.snapshotTime == false then stamp = nil end
    for id, price in pairs(job.result) do
        if not job.filter or job.filter[id] then
            local previous = market.items[id]
            if not previous or (stamp and (not previous.time or stamp >= previous.time)) then
                market.items[id] = { unit = price, time = stamp, mode = job.mode }
            end
            ns.History.Queue(id, price, job.qty and job.qty[id], stamp or time(), marketKey)
            count = count + 1
        end
    end
    if count == 0 then AH.Stop(ns.Text("ahEmpty")); return end
    if job.mode == "full" and stamp then market.fullScan = stamp end
    if job.replicate then market.replicaTime, market.replicaCount = stamp, job.count end
    ns.db.markets[marketKey] = market
    if not job.neutral then AH.ReportCommunitySnapshot(job.result, job.qty) end
    AH.Changed()
    local message = ns.T("done") .. ": " .. tostring(count)
    if (job.skipped or 0) > 0 then message = message .. " · " .. ns.Text("ahPartial") .. " " .. job.skipped end
    if job.passive then AH.status = message; AH.Stop() else AH.Stop(message) end
end
local function requestReplicate(job)
    local api = C_AuctionHouse
    if api.IsThrottledMessageSystemReady and not api.IsThrottledMessageSystemReady() then
        AH.status = ns.Text("ahBusy"); return
    end
    job.pendingReplicate, job.waiting = nil, true
    local ok, err = pcall(api.ReplicateItems)
    if not ok then AH.Stop(tostring(err)); return end
    local marketKey = job.market or ((ns.ActiveMarket and ns.ActiveMarket()) or ns.market)
    local market = ns.db.markets[marketKey] or { items = {} }
    market.requested = time(); ns.db.markets[marketKey] = market
    AH.status = ns.Text("ahWaiting")
end
function AH.IsOpen()
    return ns.state.auction or (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown())
end
local function sendQuery(job)
    if not ns.state.auction then AH.Stop(); return end
    local can, all = CanSendAuctionQuery()
    if (job.mode == "full" and not all) or (job.mode ~= "full" and not can) then return end
    local name = job.mode == "bags" and job.queue[job.queueIndex] or ""
    if not name then finish(); return end
    if #name > 63 then AH.Stop(ns.Text("ahUnsupported")); return end
    job.waiting, job.pending, job.deadline = true, false, now() + 30
    AH.sending = true
    local ok, err = pcall(QueryAuctionItems, name, nil, nil, job.page, nil, nil, job.mode == "full", job.mode == "bags", nil)
    AH.sending = false
    if not ok then AH.Stop(tostring(err)) end
end
function AH.Start(mode)
    if AH.TooltipActive() then
        if ns.IsNeutralAuction and ns.IsNeutralAuction() then AH.SyncNeutralPrices() else AH.SyncPrices(true) end
        AH.Message(ns.Text("ahShared"), true); return
    end
    if AH.job then return end
    if not AH.IsOpen() then AH.Message(ns.Text("ahClosed")); return end
    ns.state.auction = true
    local isNeutral = ns.IsNeutralAuction and ns.IsNeutralAuction() or false
    local marketKey = (ns.ActiveMarket and ns.ActiveMarket()) or ns.market
    AH.status = ns.Text("ahWaiting")
    mode = mode == "bags" and "bags" or "full"
    if C_AuctionHouse and C_AuctionHouse.ReplicateItems and C_AuctionHouse.GetReplicateItemInfo and C_AuctionHouse.GetNumReplicateItems then
        local market = ns.db.markets[marketKey]
        local job = { mode = mode, replicate = true, pendingReplicate = true, result = {}, qty = {}, deadline = now() + 30,
            market = marketKey, neutral = isNeutral }
        if mode == "bags" then
            job.filter = {}
            local char = ns.db.characters[ns.player]
            for _, e in ipairs(char and char.bags and char.bags.items or {}) do job.filter[e.id] = true end
        end
        local nativeCount = AH.NativeCount()
        if nativeCount > 0 then
            job.pendingReplicate, job.waiting = nil, true; AH.job = job
            if not AH.replicaReady then
                AH.replicaTime = market and market.replicaCount == nativeCount and market.replicaTime or false
            end
            AH.status = ns.Text("ahCached")
            AH.Results(true, true)
        else AH.job = job; requestReplicate(job) end
    else
        if not QueryAuctionItems or not CanSendAuctionQuery or not GetAuctionItemInfo or not GetNumAuctionItems then AH.Message(ns.Text("ahUnsupported")); return end
        local can, all = CanSendAuctionQuery()
        if (mode == "full" and not all) or (mode ~= "full" and not can) then AH.Message(ns.Text("ahBusy")); return end
        local job = { mode = mode, result = {}, qty = {}, queue = {}, queueIndex = 1, page = 0,
            market = marketKey, neutral = isNeutral }
        if mode == "bags" then
            local seen = {}
            local char = ns.db.characters[ns.player]
            for _, e in ipairs(char and char.bags and char.bags.items or {}) do
                local name = ns.API.Info(e.link)
                if name and not seen[name] then seen[name] = true; job.queue[#job.queue + 1] = name end
            end
            table.sort(job.queue)
        end
        AH.job = job; sendQuery(job)
    end
    ns.Refresh()
    if AH.job and ns.WakeEvents then ns.WakeEvents() end
end
function AH.Results(replicate, cached)
    local job = AH.job

    if replicate and AH.NativeCount() <= 0 then return end
    if replicate and ns.state.auction then
        if not cached then AH.replicaReady, AH.replicaTime = true, time() end

        if not job and AH.TooltipActive() then return end
        if not job then
            job = { mode = "full", replicate = true, waiting = true, result = {}, qty = {}, passive = true,
                market = (ns.ActiveMarket and ns.ActiveMarket()) or ns.market,
                neutral = ns.IsNeutralAuction and ns.IsNeutralAuction() or false }
            AH.job = job
        elseif job.pendingReplicate then job.pendingReplicate, job.waiting = nil, true end
        if not cached and job.replicate then job.snapshotTime = AH.replicaTime end
    end
    if not job or not job.waiting or not not job.replicate ~= not not replicate then return end
    local count, total
    if replicate then count = C_AuctionHouse.GetNumReplicateItems(); total = count
    else count, total = GetNumAuctionItems("list") end
    if (count or 0) == 0 and (total or 0) > 0 then return end
    job.waiting, job.reading = false, true
    job.count, job.total, job.index, job.retry = count or 0, total or count or 0, 1, 0
    job.pendingRows, job.retryPass, job.stalls, job.keepRetrying = {}, 0, 0, nil
    job.pageResult, job.pageQty, job.deadline = {}, {}, now() + 30
    if replicate then job.snapshotTime = AH.replicaTime else job.snapshotTime = nil end
    if ns.WakeEvents then ns.WakeEvents() end
end
local function readRow(j, index)
    local ok, count, buyout, id, complete
    if not j.replicate then
        local _, c, b, iid, done
        ok, _, c, b, iid, done = pcall(legacyEntry, index)
        count, buyout, id, complete = c, b, iid, done
    else
        local a1, _, a3, _, _, _, _, _, _, a10, _, _, _, _, _, _, a17, a18
        ok, a1, _, a3, _, _, _, _, _, _, a10, _, _, _, _, _, _, a17, a18 = pcall(C_AuctionHouse.GetReplicateItemInfo, index - 1)
        if not ok then return false end
        id = tonumber(a17)
        if not id and C_AuctionHouse.GetReplicateItemLink then
            local okL, link = pcall(C_AuctionHouse.GetReplicateItemLink, index - 1)
            id = okL and link and tonumber(link:match("item:(%d+)"))
        end
        count, buyout, complete = a3, a10, a18
    end
    if not ok or not id or type(count) ~= "number" or type(buyout) ~= "number" then
        if id and C_Item and C_Item.RequestLoadItemDataByID then
            j.requested = j.requested or {}
            if not j.requested[id] then
                j.requested[id] = true
                pcall(C_Item.RequestLoadItemDataByID, id)
            end
        end
        return false
    end
    if count > 0 and buyout > 0 then
        local unit = buyout / count
        if not j.pageResult[id] or unit < j.pageResult[id] then j.pageResult[id] = unit end
        j.pageQty[id] = (j.pageQty[id] or 0) + count
        return true
    end
    if complete == false then
        if C_Item and C_Item.RequestLoadItemDataByID then
            j.requested = j.requested or {}
            if not j.requested[id] then
                j.requested[id] = true
                pcall(C_Item.RequestLoadItemDataByID, id)
            end
        end
        return false
    end
    return true
end

local RETRY_STALLS, RETRY_MAX = 4, 30
local SCAN_BUDGET_MS = 3.5
function AH.KeepRetrying(j, before, after)
    if after <= 0 then return false end
    j.stalls = (after < before) and 0 or ((j.stalls or 0) + 1)
    return j.stalls < RETRY_STALLS and (j.retryPass or 0) < RETRY_MAX
end

function AH.ReplicateSteady(j, count)
    count = tonumber(count) or 0
    if count <= 0 then j.seenCount, j.steady = nil, 0; return false end
    if j.seenCount == count then j.steady = (j.steady or 0) + 1 else j.seenCount, j.steady = count, 0 end
    return j.steady >= 4
end
function AH.Tick()
    local j = AH.job
    if not j then return end
    if AH.TooltipActive() then AH.Stop(ns.Text("ahShared")); AH.SyncPrices(true); return end
    if not ns.state.auction then AH.Stop(); return end
    if j.deadline and now() > j.deadline then AH.Stop(ns.Text("timeout")); return end
    if j.pendingReplicate then requestReplicate(j); return end
    if j.pending then sendQuery(j); return end
    if j.replicate and j.waiting and AH.ReplicateSteady(j, AH.NativeCount()) then

        AH.Results(true); j = AH.job
    end
    if not j.reading then return end
    local profStop = type(debugprofilestop) == "function" and debugprofilestop or nil
    local t0 = profStop and profStop() or nil
    if j.retryAt then
        if now() < j.retryAt then return end
        if not j.retryList then
            j.retryPass = (j.retryPass or 0) + 1
            j.retryList, j.retryPos, j.retryNext, j.retryBefore = j.pendingRows, 1, {}, #j.pendingRows
            j.pendingRows = {}
        end
        local list, pos, nextPend = j.retryList, j.retryPos, j.retryNext
        local total = #list
        local steps = 0
        while pos <= total do
            local idx = list[pos]
            if not readRow(j, idx) then nextPend[#nextPend + 1] = idx end
            pos = pos + 1
            steps = steps + 1
            if t0 then
                if steps % 32 == 0 and (profStop() - t0) >= SCAN_BUDGET_MS then break end
            elseif steps >= 400 then break end
        end
        j.retryPos = pos
        if pos <= total then
            j.deadline = now() + 30
            return
        end
        j.pendingRows = nextPend
        j.keepRetrying = AH.KeepRetrying(j, j.retryBefore or total, #nextPend)
        j.retryAt, j.retryList, j.retryPos, j.retryNext, j.retryBefore = nil, nil, nil, nil, nil
    end
    local steps = 0
    while j.index <= j.count do
        if not readRow(j, j.index) then j.pendingRows[#j.pendingRows + 1] = j.index end
        j.index, j.retry = j.index + 1, 0
        steps = steps + 1
        if t0 then
            if steps % 32 == 0 and (profStop() - t0) >= SCAN_BUDGET_MS then break end
        elseif steps >= 400 then break end
    end
    j.deadline = now() + 30
    if ns.window and ns.window:IsShown() and ns.mode == "prices" then
        ns.window.status:SetText(ns.T("scan") .. " · " .. math.min(j.index - 1, j.count) .. "/" .. j.count)
    end
    if j.index <= j.count then return end
    if #j.pendingRows > 0 and (j.retryPass == 0 or j.keepRetrying) then j.retryAt = now() + .25; return end
    j.skipped = (j.skipped or 0) + #j.pendingRows
    for id, price in pairs(j.pageResult) do
        if not j.result[id] or price < j.result[id] then j.result[id] = price end
    end
    j.qty = j.qty or {}
    for id, quantity in pairs(j.pageQty or {}) do j.qty[id] = (j.qty[id] or 0) + quantity end
    j.reading = false
    if j.mode == "bags" and not j.replicate then
        if (j.page + 1) * 50 < j.total and j.count > 0 then j.page = j.page + 1
        else j.queueIndex, j.page = j.queueIndex + 1, 0 end
        if not j.queue[j.queueIndex] then finish(); return end
        j.pending, j.deadline = true, now() + 30
    else finish() end
end
function AH.InstallHook()
    if QueryAuctionItems and hooksecurefunc then
        hooksecurefunc("QueryAuctionItems", function()
            if AH.job and not AH.sending and not AH.job.replicate then AH.Stop(ns.T("stop")) end
        end)
    end
end
