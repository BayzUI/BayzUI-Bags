local _, ns = ...
local Search = {}; ns.Search = Search
local rarity = { poor = 0, common = 1, uncommon = 2, rare = 3, epic = 4, legendary = 5,
    ["일반"] = 1, ["고급"] = 2, ["희귀"] = 3, ["영웅"] = 4, ["전설"] = 5 }
local function tokens(text)
    if #text > 512 then error("512 characters maximum", 0) end
    local out, i = {}, 1
    while i <= #text do
        local ch = text:sub(i, i)
        if ch:match("%s") then i = i + 1
        elseif ch == "(" or ch == ")" then out[#out + 1] = ch; i = i + 1
        else
            local value, quote = "", nil
            while i <= #text do
                ch = text:sub(i, i)
                if quote then
                    if ch == quote then quote = nil else value = value .. ch end
                elseif ch == '"' or ch == "'" then quote = ch
                elseif ch:match("%s") or ch == "(" or ch == ")" then break
                else value = value .. ch end
                i = i + 1
            end
            if quote then error("unclosed quote", 0) end
            if value ~= "" then out[#out + 1] = value end
        end
        if #out > 128 then error("too many terms", 0) end
    end
    return out
end
local function compare(a, op, b)
    if op == "=" or op == "==" then return a == b
    elseif op == "!=" or op == "~=" then return a ~= b
    elseif op == ">" then return a > b
    elseif op == "<" then return a < b
    elseif op == ">=" then return a >= b
    elseif op == "<=" then return a <= b end
    return false
end
local function term(value, includeNotes)
    local field, op, rhs = value:match("^([%a]+)([!~=<>]+)(.+)$")
    if not field then
        local needle = value:lower()
        return function(e)
            if (e.searchText or e.name or ""):lower():find(needle, 1, true) then return true end
            local note = includeNotes and ns.GetItemNote(e.id)
            return note and note:lower():find(needle, 1, true) ~= nil or false
        end
    end
    field, rhs = field:lower(), rhs:lower()
    if op ~= "=" and op ~= "==" and op ~= "!=" and op ~= "~=" and op ~= ">" and op ~= "<" and op ~= ">=" and op ~= "<=" then error("invalid operator", 0) end
    if field == "name" or field == "type" then
        if op ~= "=" and op ~= "!=" and op ~= "~=" then error("text fields use = or !=", 0) end
        return function(e)
            local found = (e[field] or ""):lower():find(rhs, 1, true) ~= nil
            if op == "=" then return found end
            return not found
        end
    end
    if field == "loc" or field == "location" then
        if op ~= "=" and op ~= "!=" and op ~= "~=" then error("text fields use = or !=", 0) end
        return function(e)
            local hay = ((e.location or "") .. " " .. (e.locationText or "")):lower()
            local found = hay:find(rhs, 1, true) ~= nil
            if op == "=" then return found end
            return not found
        end
    end
    if field == "char" then
        if op ~= "=" and op ~= "!=" and op ~= "~=" then error("text fields use = or !=", 0) end
        return function(e)
            local hay = ((e.charName or "") .. " " .. (e.charKey or "")):lower()
            local found = hay:find(rhs, 1, true) ~= nil
            if op == "=" then return found end
            return not found
        end
    end
    local fields = { ilvl = "level", rarity = "quality", quality = "quality", count = "count", id = "id" }
    local key = fields[field]
    if not key then error("unknown field: " .. field, 0) end
    local number = tonumber(rhs) or (key == "quality" and rarity[rhs])
    if not number then error("invalid number or rarity: " .. rhs, 0) end
    return function(e) return compare(e[key] or -1, op, number) end
end
function Search.Compile(text, includeNotes)
    text = text or ""
    local ok, result = pcall(function()
        local ts, pos, depth = tokens(text), 1, 0
        local parseOr, parseAnd, parseAtom
        local function peek(word) return ts[pos] and ts[pos]:upper() == word end
        parseAtom = function()
            depth = depth + 1
            if depth > 24 then error("expression too deep", 0) end
            local node
            if peek("NOT") then
                pos = pos + 1; local child = parseAtom(); node = function(e) return not child(e) end
            elseif ts[pos] == "(" then
                pos = pos + 1; node = parseOr()
                if ts[pos] ~= ")" then error("missing )", 0) end
                pos = pos + 1
            else
                local word = ts[pos]
                if not word or word == ")" or peek("AND") or peek("OR") then error("missing search term", 0) end
                pos = pos + 1

                if ts[pos] and ts[pos]:match("^[!~=<>]+$") then
                    if not ts[pos + 1] then error("missing field value", 0) end
                    word = word .. ts[pos] .. ts[pos + 1]; pos = pos + 2
                end
                node = term(word, includeNotes)
            end
            depth = depth - 1
            return node
        end
        parseAnd = function()
            local node = parseAtom()
            while ts[pos] and ts[pos] ~= ")" and not peek("OR") do
                if peek("AND") then pos = pos + 1 end
                local left, right = node, parseAtom()
                node = function(e) return left(e) and right(e) end
            end
            return node
        end
        parseOr = function()
            local node = parseAnd()
            while peek("OR") do
                pos = pos + 1; local left, right = node, parseAnd()
                node = function(e) return left(e) or right(e) end
            end
            return node
        end
        if #ts == 0 then return function() return true end end
        local root = parseOr()
        if ts[pos] then error("unexpected " .. ts[pos], 0) end
        return root
    end)
    if ok then return result end
    return nil, ns.TranslateError and ns.TranslateError(result) or result
end

local LOC_ORDER = { bags = 1, bank = 2, mail = 3, equipped = 4 }

function Search.LocationLabel(loc)
    if loc == "bags" then return ns.T("bags")
    elseif loc == "bank" then return ns.T("bank")
    elseif loc == "mail" then return ns.Text("mail")
    elseif loc == "equipped" then return ns.Text("equipped") end
    return tostring(loc or "")
end

function Search.AllCharacters(query, filterChar, locFilter)
    local locTotals = { all = 0, bags = 0, bank = 0, mail = 0, equipped = 0 }
    local predicate, err = Search.Compile(query or "", true)
    if not predicate then return {}, err, 0, 0, locTotals end
    local chars = ns.db and ns.db.characters
    if type(chars) ~= "table" then return {}, nil, 0, 0, locTotals end

    local wantLoc = type(locFilter) == "string" and locFilter:lower() or nil
    if wantLoc == "" or wantLoc == "all" then wantLoc = nil end

    local keys = {}
    for key, char in pairs(chars) do
        if type(char) == "table" and char.realm == ns.realm then
            if not filterChar or filterChar == key then
                keys[#keys + 1] = key
            end
        end
    end
    table.sort(keys, function(a, b)
        if a == ns.player and b ~= ns.player then return true end
        if b == ns.player and a ~= ns.player then return false end
        return a < b
    end)

    local sections, totalHits, totalItems = {}, 0, 0
    local sortByQuality = ns.cfg and ns.cfg.itemSort == "quality"
    for _, charKey in ipairs(keys) do
        local char = chars[charKey]
        local shortName = charKey:match("^(.-)%s*%-%s*.*$") or charKey
        local hits, merged = {}, {}
        local countsByLoc = { bags = 0, bank = 0, mail = 0, equipped = 0 }
        local charCount, charValue = 0, 0

        local function collect(raw, loc)
            if type(raw) ~= "table" then return end
            local id = tonumber(raw.id or raw.itemID)
            if not id or id < 1 then return end
            local e = ns.Copy(raw)
            e.id = id
            e.count = math.max(1, tonumber(e.count) or 1)
            e = ns.Enrich(e)
            e.location = loc
            e.locationText = Search.LocationLabel(loc)
            e.charKey = charKey
            e.charName = shortName
            if not predicate(e) then return end

            locTotals[loc] = (locTotals[loc] or 0) + e.count
            locTotals.all = locTotals.all + e.count
            if wantLoc and loc ~= wantLoc then return end

            local mergeKey = loc .. ":" .. tostring(e.link or id)
            local existing = merged[mergeKey]
            if existing then
                existing.count = existing.count + e.count
                existing.sources[#existing.sources + 1] = raw
            else
                e.sources = { raw }
                merged[mergeKey] = e
                hits[#hits + 1] = e
            end
            countsByLoc[loc] = countsByLoc[loc] + e.count
            charCount = charCount + e.count
            local quote = ns.Price and ns.Price(id)
            if quote and tonumber(quote.unit) then
                charValue = charValue + tonumber(quote.unit) * e.count
            end
        end

        if type(char.bags) == "table" and type(char.bags.items) == "table" then
            for _, raw in ipairs(char.bags.items) do collect(raw, "bags") end
        end
        if type(char.bank) == "table" and type(char.bank.items) == "table" then
            for _, raw in ipairs(char.bank.items) do collect(raw, "bank") end
        end
        if type(char.mail) == "table" then
            for _, rec in ipairs(char.mail) do
                if type(rec) == "table" then
                    collect({ id = rec.itemID or rec.id, count = rec.count or 1, link = rec.link }, "mail")
                end
            end
        end
        if type(char.equipped) == "table" then
            local slots = {}
            for slotID in pairs(char.equipped) do
                if type(slotID) == "number" then slots[#slots + 1] = slotID end
            end
            table.sort(slots)
            for _, slotID in ipairs(slots) do
                local rec = char.equipped[slotID]
                if type(rec) == "table" then
                    collect({ id = rec.itemID or rec.id, count = 1, link = rec.link, equipSlot = slotID, bound = true }, "equipped")
                end
            end
        end

        if #hits > 0 then
            table.sort(hits, function(a, b)
                local la, lb = LOC_ORDER[a.location] or 9, LOC_ORDER[b.location] or 9
                if la ~= lb then return la < lb end
                if sortByQuality and (a.quality or 1) ~= (b.quality or 1) then return (a.quality or 1) > (b.quality or 1) end
                local na, nb = a.name or "", b.name or ""
                if na ~= nb then return na < nb end
                if (a.quality or 1) ~= (b.quality or 1) then return (a.quality or 1) > (b.quality or 1) end
                return (a.id or 0) < (b.id or 0)
            end)
            sections[#sections + 1] = {
                id = "char:" .. charKey,
                charKey = charKey,
                charName = shortName,
                name = shortName,
                class = char.class,
                race = char.race,
                sex = char.sex,
                items = hits,
                count = charCount,
                hits = #hits,
                value = charValue,
                countsByLoc = countsByLoc,
                fullWidth = true,
                isAllCharGroup = true,
            }
            totalHits = totalHits + #hits
            totalItems = totalItems + charCount
        end
    end
    return sections, nil, totalHits, totalItems, locTotals
end
