local _, ns = ...
local initDB = ns.InitDB
local points = {
    CENTER = true, TOP = true, BOTTOM = true, LEFT = true, RIGHT = true,
    TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true,
}
local function finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end
local function normalizePlace(pos)
    if type(pos) ~= "table" then return nil end
    if points[pos[1]] and points[pos[2]] and finite(pos[3]) and finite(pos[4]) then
        return { pos[1], pos[2], pos[3], pos[4] }
    end
    if points[pos[1]] and pos[2] == "UIParent" and points[pos[3]] and finite(pos[4]) and finite(pos[5]) then
        return { pos[1], pos[3], pos[4], pos[5] }
    end
    return nil
end

local DIRECT_KEYS = {
    "autoSellJunk", "autoRepair", "moneyLog", "tradeWhisper", "itemLock",
    "labels", "itemLevel", "emptySlots", "newSection", "itemSort",
    "columns", "sectionColumns", "size", "scale", "opacity", "language",
    "ahSell", "ahAutoScan", "ahBuyPanel", "tooltipTrend", "historyDays",
    "ahUndercutMode", "ahUndercutCopper", "ahUndercutPercent",
}

local function mergeSeriesHistory(db, source)
    if type(source.series) ~= "table" or db.importedBagsV2Series then return end
    db.history = type(db.history) == "table" and db.history or {}
    for marketKey, entries in pairs(source.series) do
        if type(marketKey) == "string" and marketKey ~= "" and type(entries) == "table" then
            local hist = type(db.history[marketKey]) == "table" and db.history[marketKey] or {}
            for id, rec in pairs(entries) do
                local num = tonumber(id)
                if num and num > 0 and type(rec) == "table" and type(rec.days) == "table" then
                    local counts = type(rec.counts) == "table" and rec.counts or {}
                    local list = {}
                    for d, u in pairs(rec.days) do
                        local dayNum, unitNum = tonumber(d), tonumber(u)
                        if dayNum and dayNum > 0 and finite(dayNum) and unitNum and unitNum > 0 and finite(unitNum) then
                            local q = tonumber(counts[d])
                            local qtyPart = (q and q > 0 and finite(q)) and tostring(math.floor(q)) or ""
                            list[#list + 1] = { day = math.floor(dayNum), rec = (math.floor(dayNum) * 86400 + 43200) .. ":" .. math.floor(unitNum) .. ":" .. qtyPart }
                        end
                    end
                    if #list > 0 then
                        table.sort(list, function(a, b) return a.day < b.day end)
                        local parts = {}
                        for _, item in ipairs(list) do parts[#parts + 1] = item.rec end
                        local built = table.concat(parts, ";")
                        if ns.History and ns.History.MergeRecords then
                            hist[num] = ns.History.MergeRecords(hist[num], built)
                        elseif not hist[num] or hist[num] == "" then
                            hist[num] = built
                        end
                    end
                end
            end
            db.history[marketKey] = hist
        end
    end
    db.importedBagsV2Series = true
end

function ns.InitDB()
    local source = BayzUI_BagsV2
    if type(source) == "table" and source.schema == 2 then
        local db = type(BayzUI_BagsDB) == "table" and BayzUI_BagsDB or {}
        if not db.importedBagsV2 then
            db.settings = type(db.settings) == "table" and db.settings or {}
            local dst, src = db.settings, type(source.settings) == "table" and source.settings or {}
            for _, key in ipairs(DIRECT_KEYS) do
                local default = ns.defaults[key]
                local val = src[key]
                if default ~= nil and type(val) == type(default) and (type(val) ~= "number" or finite(val)) then
                    dst[key] = val
                end
            end
            if src.view == "all" then
                dst.view = "grid"
            elseif src.view == "sections" or src.view == "grid" or src.view == "list" then
                dst.view = src.view
            end
            if type(src.nativeBags) == "boolean" then
                dst.replace = not src.nativeBags
            end
            local winPlace = normalizePlace(source.windowPlace)
            if winPlace then dst.position = winPlace end
            local optPlace = normalizePlace(source.configPlace)
            if optPlace then dst.optionsPlace = optPlace end
            if type(source.locks) == "table" then
                db.locks = type(db.locks) == "table" and db.locks or {}
                for who, list in pairs(source.locks) do
                    if type(who) == "string" and type(list) == "table" then
                        db.locks[who] = type(db.locks[who]) == "table" and db.locks[who] or {}
                        for id, locked in pairs(list) do
                            local num = tonumber(id)
                            if locked == true and num and num > 0 and num == math.floor(num) then
                                db.locks[who][num] = true
                            end
                        end
                    end
                end
            end
            if type(source.itemNotes) == "table" then
                db.itemNotes = type(db.itemNotes) == "table" and db.itemNotes or {}
                for id, note in pairs(source.itemNotes) do
                    local num = tonumber(id)
                    if num and num > 0 and num == math.floor(num) and type(note) == "string" and note ~= "" and not db.itemNotes[num] then
                        db.itemNotes[num] = note
                    end
                end
            end
            if type(source.series) == "table" then
                db.markets = type(db.markets) == "table" and db.markets or {}
                for marketKey, entries in pairs(source.series) do
                    if type(marketKey) == "string" and marketKey ~= "" and type(entries) == "table" then
                        local market = type(db.markets[marketKey]) == "table" and db.markets[marketKey] or {}
                        market.items = type(market.items) == "table" and market.items or {}
                        local latest = tonumber(market.updatedTime) or 0
                        for id, rec in pairs(entries) do
                            local num = tonumber(id)
                            local unit = type(rec) == "table" and tonumber(rec.unit) or nil
                            local at = type(rec) == "table" and tonumber(rec.at) or nil
                            if num and num > 0 and unit and unit > 0 and finite(unit) and at and at > 0 and finite(at) then
                                local old = market.items[num]
                                if type(old) ~= "table" or at > (tonumber(old.time) or 0) then
                                    market.items[num] = { unit = math.floor(unit), time = math.floor(at), mode = "search" }
                                    if at > latest then latest = math.floor(at) end
                                end
                            end
                        end
                        if latest > 0 then market.updatedTime = latest end
                        db.markets[marketKey] = market
                    end
                end
            end
            db.importedBagsV2 = true
            mergeSeriesHistory(db, source)
            BayzUI_BagsDB = db
        elseif not db.importedBagsV2Series then
            mergeSeriesHistory(db, source)
            BayzUI_BagsDB = db
        end
    end
    initDB()
end
