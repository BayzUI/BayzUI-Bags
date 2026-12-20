local _, ns = ...
function ns.CategoryName(id)
    if id == "reagentBag" then return ns.Text("reagentBag") end
    if id == "emptyBags" then return ns.Text("emptyBags") end
    for _, c in ipairs(ns.cfg.custom) do if c.id == id then return c.name end end
    return ns.T(id)
end
function ns.CategoryConfig(id)
    local cfg = ns.cfg.categories[id]
    if type(cfg) ~= "table" then cfg = {}; ns.cfg.categories[id] = cfg end
    return cfg
end
local STALE_LOCAL_PRICE = 48 * 3600

local function readCommunityQuote(id)
    if ns.Auction and type(ns.Auction.ReadCommunityPrice) == "function" then
        return ns.Auction.ReadCommunityPrice(id)
    end
    local share = _G.BayzUI_Share
    if type(share) ~= "table" or type(share.GetCommunityPrice) ~= "function" then return nil end
    local ok, a, b, c = pcall(share.GetCommunityPrice, id)
    if not ok or a == nil then return nil end
    local price, reporters, updatedAt
    if type(a) == "table" then
        price = tonumber(a.price or a.unit or a.median or a.p or a[1])
        reporters = tonumber(a.reporters or a.count or a.n or a.voters or a[2]) or 1
        updatedAt = tonumber(a.time or a.t or a.updatedAt or a.at or a[3])
    else
        price = tonumber(a)
        reporters = tonumber(b) or 1
        updatedAt = tonumber(c)
    end
    if not price or price <= 0 then return nil end
    return math.floor(price + 0.5), math.max(1, math.floor(reporters)), updatedAt
end

function ns.Price(id, localOnly)
    local market = ns.db and ns.db.markets and ns.db.markets[ns.market]
    local quote = market and market.items and market.items[id]
    if localOnly then
        return quote
    end
    local nowTs = (type(GetServerTime) == "function" and GetServerTime()) or (type(time) == "function" and time()) or 0
    local localUnit = type(quote) == "table" and tonumber(quote.unit) or nil
    local localTime = type(quote) == "table" and tonumber(quote.time) or nil
    local localFresh = localUnit and localUnit > 0
        and (not localTime or localTime <= 0 or nowTs <= 0 or (nowTs - localTime) <= STALE_LOCAL_PRICE)
    if localFresh then
        return quote
    end
    local cPrice, cReporters, cTime = readCommunityQuote(id)
    if cPrice and cPrice > 0 then
        return {
            unit = cPrice,
            time = cTime or nowTs,
            mode = "community",
            source = "BayzUI Community",
            community = true,
            reporters = cReporters or 1,
        }
    end
    return quote
end

function ns.GetPriceWithSource(id, localOnly)
    local quote = ns.Price(id, localOnly)
    if type(quote) ~= "table" or not tonumber(quote.unit) or tonumber(quote.unit) <= 0 then
        return nil
    end
    return quote, quote.community == true and "community" or (quote.mode or "local")
end
function ns.BuildModel(snapshot, query)
    local predicate, err = ns.Search.Compile(query, true)
    if not predicate then return {}, err end
    local sections, map = {}, {}
    for _, raw in ipairs(snapshot and snapshot.items or {}) do
        local e = ns.Enrich(ns.Copy(raw))
        if predicate(e) then
            local cat = ns.Category(e)
            if ns.CategoryConfig(cat).disabled then cat = "other" end
            local cfg = ns.CategoryConfig(cat)
            if not cfg.hidden and (not ns.filterCategory or ns.filterCategory == cat) then
                local section = map[cat]
                if not section then
                    section = { id = cat, name = ns.CategoryName(cat), items = {}, count = 0, value = 0, priced = 0, pinned = cfg.pinned }
                    map[cat] = section; sections[#sections + 1] = section
                end
                section.count = section.count + e.count
                local price = ns.Price(e.id)
                if price then section.value = section.value + price.unit * e.count; section.priced = section.priced + e.count end

                e.sources = { raw }; section.items[#section.items + 1] = e
            end
        end
    end
    local function sortItems(a, b)
        local qa, qb = a.quality or 0, b.quality or 0
        if ns.cfg.itemSort == "quality" and qa ~= qb then return qa > qb end
        local na, nb = a.name or "", b.name or ""
        if na ~= nb then return na < nb end
        if qa ~= qb then return qa > qb end
        local ba, bb = a.bag or 0, b.bag or 0
        if ba ~= bb then return ba < bb end
        return (a.slot or 0) < (b.slot or 0)
    end
    for _, s in ipairs(sections) do table.sort(s.items, sortItems) end

    local reagentCfg = ns.CategoryConfig("reagentBag")
    if (query == nil or query == "") and ns.storage == "bags" and ns.cfg.view == "sections"
        and not reagentCfg.disabled and not reagentCfg.hidden
        and (not ns.filterCategory or ns.filterCategory == "reagentBag") then
        local hasBag = false
        for _, container in ipairs(snapshot and snapshot.containers or {}) do
            if ns.BagKind(container, "bags") == "reagent" then hasBag = true; break end
        end
        if not hasBag then
            for _, slot in ipairs(snapshot and snapshot.free or {}) do
                if ns.BagKind(slot, "bags") == "reagent" then hasBag = true; break end
            end
        end
        if hasBag and not map.reagentBag then
            local section = { id = "reagentBag", name = ns.CategoryName("reagentBag"), items = {}, count = 0, value = 0,
                        priced = 0, pinned = reagentCfg.pinned }
            map.reagentBag = section; sections[#sections + 1] = section
        end
    end

    local emptyCfg = ns.CategoryConfig("emptyBags")
    if (query == nil or query == "") and ns.cfg.emptySlots
        and not emptyCfg.disabled and not emptyCfg.hidden
        and (not ns.filterCategory or ns.filterCategory == "emptyBags") then
        local groups, totalFree = ns.BuildEmptyBagGroups(snapshot, ns.storage)
        if totalFree > 0 or ns.filterCategory == "emptyBags" then
            local flat = {}
            for _, g in ipairs(groups) do
                for _, slot in ipairs(g.slots) do flat[#flat + 1] = slot end
            end
            local section = {
                id = "emptyBags",
                name = ns.CategoryName("emptyBags"),
                items = flat,
                emptyGroups = groups,
                count = totalFree,
                value = 0,
                priced = 0,
                pinned = emptyCfg.pinned,
                fullWidth = true,
                isEmptyBags = true,
            }
            map.emptyBags = section
            sections[#sections + 1] = section
        end
    end

    if (query == nil or query == "") and not ns.filterCategory then
        for _, id in ipairs(ns.MAIN_SECTIONS) do
            local cfg = ns.CategoryConfig(id)
            if not map[id] and not cfg.hidden and not cfg.disabled then
                local section = { id = id, name = ns.CategoryName(id), items = {}, count = 0, value = 0, priced = 0, pinned = cfg.pinned }
                map[id] = section; sections[#sections + 1] = section
            end
        end
    end
    table.sort(sections, function(a, b)
        if not not a.pinned ~= not not b.pinned then return a.pinned == true end
        local ra, rb = ns.SectionRank(a.id), ns.SectionRank(b.id)
        if ra ~= rb then return ra < rb end
        return tostring(a.id) < tostring(b.id)
    end)
    return sections
end

ns.MAIN_SECTIONS = { "consumable", "equipment", "materials", "quest", "other" }
local SECTION_RANK = { consumable = 1, equipment = 2, materials = 3, quest = 4, other = 5, recipe = 6, junk = 7, new = 900,
    reagentBag = 950, keys = 1000, emptyBags = 1100 }

local OWN_ROW = { keys = true, reagentBag = true, emptyBags = true }
function ns.SectionRows(sections, lanes)
    lanes = math.max(1, tonumber(lanes) or 1)
    local rows, row = {}, {}
    for _, section in ipairs(sections) do
        if OWN_ROW[section.id] then
            if #row > 0 then rows[#rows + 1] = row end
            rows[#rows + 1], row = { section }, {}
        else
            row[#row + 1] = section
            if #row >= lanes then rows[#rows + 1], row = row, {} end
        end
    end
    if #row > 0 then rows[#rows + 1] = row end
    return rows
end
function ns.SectionRank(id)
    local rank = SECTION_RANK[id]
    if rank then return rank end

    for i, c in ipairs(ns.cfg and ns.cfg.custom or {}) do if c.id == id then return 100 + i end end
    return 800
end
