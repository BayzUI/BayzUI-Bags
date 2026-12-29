local _, ns = ...
local API = ns.API
local scanTooltip
local tooltipCache, tooltipSize = {}, 0
local snapshotCounts = setmetatable({}, { __mode = "k" })
local tooltipCounts, countRevision = {}, {}
local countEpoch, countSize = 0, 0
local updateTooltipCounts, updateCountsDiff, countsForMail, countsForEquipped
ns.tooltipCountVersion = 0
ns.waitingInventory = {}

function ns.GetItemNote(id)
    local notes = ns.db and ns.db.itemNotes
    local note = type(notes) == "table" and notes[id]
    if type(note) == "string" and note ~= "" then return note end
end

function ns.SetItemNote(id, text)
    if not ns.db or type(id) ~= "number" or id < 1 or id ~= math.floor(id) or type(text) ~= "string" then return end
    text = text:gsub("[%z\1-\31\127]", " "):match("^%s*(.-)%s*$")
    local note = text ~= "" and text or nil
    if ns.GetItemNote(id) == note then return end
    if type(ns.db.itemNotes) ~= "table" then ns.db.itemNotes = {} end
    ns.db.itemNotes[id] = note
    ns.tooltipCountVersion = ns.tooltipCountVersion + 1
    ns.Refresh()
end

ns.professions = {
    [171] = { "연금", "Alchemy", "Alchemie", "Alchimie", "Alquimia", "Алхимия", "炼金", "鍊金" },
    [164] = { "대장", "Smithing", "Schmied", "Forge", "Herrería", "Кузнечное", "锻造", "鍛造" },
    [165] = { "가죽", "Leather", "Leder", "Cuir", "Peletería", "Кожевничество", "制皮", "製皮" },
    [197] = { "재봉", "Tailoring", "Schneiderei", "Couture", "Sastrería", "Портняжное", "裁缝", "裁縫" },
    [202] = { "기공", "Engineering", "Ingenieur", "Ingénierie", "Ingeniería", "Инженерия", "工程", "工程" },
    [333] = { "마부", "Enchanting", "Verzauberkunst", "Enchantement", "Encantamiento", "Наложение чар", "附魔", "附魔" },
    [185] = { "요리", "Cooking", "Kochkunst", "Cuisine", "Cocina", "Кулинария", "烹饪", "烹飪" },
    [129] = { "응급", "First Aid", "Erste Hilfe", "Secourisme", "Primeros auxilios", "Первая помощь", "急救", "急救" },
    [186] = { "채광", "Mining", "Bergbau", "Minage", "Minería", "Горное дело", "采矿", "採礦" },
    [755] = { "보석", "Jewels", "Juwelier", "Joaillerie", "Joyería", "Ювелирное", "珠宝", "珠寶" },
    [182] = { "약초", "Herbalism", "Kräuterkunde", "Herboristerie", "Herboristería", "Травничество", "草药", "草藥" },
    [356] = { "낚시", "Fishing", "Angeln", "Pêche", "Pesca", "Рыбная ловля", "钓鱼", "釣魚" },
    [393] = { "무두", "Skinning", "Kürschnerei", "Dépeçage", "Desuello", "Снятие шкур", "剥皮", "剝皮" },
}
function ns.ProfessionText(id)
    local row = ns.professions[id]
    if not row then return tostring(id) end
    return row[ns.LangIndex()] or row[2]
end

function ns.SetSearchText(e)
    local uses, text = ns.ReagentUses[e.id], {}
    if uses then for _, skill in ipairs(uses) do text[#text + 1] = ns.ProfessionText(skill) end end
    e.professionText = table.concat(text, "/")
    e.searchText = table.concat({ e.name, e.type, e.subType, e.professionText, e.quest and ns.T("quest") or "" }, " ")
end
function ns.Enrich(e)
    local name, link, quality, level, required, itemType, subType, _, equipLoc, icon, sellPrice, classID, subClassID, bindType = API.Info(e.link or e.id)
    if not classID or not equipLoc then
        local _, instantType, instantSub, instantLoc, instantIcon, instantClass, instantSubclass = API.Instant(e.link or e.id)
        itemType, subType, equipLoc = itemType or instantType, subType or instantSub, equipLoc or instantLoc
        icon, classID, subClassID = icon or instantIcon, classID or instantClass, subClassID or instantSubclass
    end
    if not classID then
        local classFn = (C_Item and C_Item.GetItemClassInfo) or GetItemClassInfo
        if classFn then
            for _, id in ipairs({ 0, 2, 4, 7, 9, 12, 13 }) do
                if classFn(id) == itemType then classID = id; break end
            end
        end
    end
    e.link = e.link or link or ("item:" .. tostring(e.id))
    e.name, e.quality, e.level = name or e.name or ("#" .. e.id), quality or e.quality or 1, level or e.level or 0
    e.reqLevel = tonumber(required) or e.reqLevel or 0
    e.type, e.subType, e.classID, e.subClassID = itemType or e.type or "", subType or e.subType or "", classID or e.classID, subClassID or e.subClassID
    e.icon, e.equipLoc, e.sellPrice = icon or e.icon, equipLoc or e.equipLoc, sellPrice or e.sellPrice
    e.bindType = bindType or e.bindType
    ns.SetSearchText(e)
    return e
end
local function readableText(v)
    if issecretvalue and issecretvalue(v) then return false end
    return (not canaccessvalue or canaccessvalue(v)) and type(v) == "string" and v ~= ""
end
local function applyFlagLine(dst, text)
    if not readableText(text) then return end
    if ITEM_BIND_ON_EQUIP and text == ITEM_BIND_ON_EQUIP then dst.bindType = 2 end
    if ITEM_SOULBOUND and text == ITEM_SOULBOUND then dst.bound = true end
    if ITEM_BIND_QUEST and text == ITEM_BIND_QUEST then dst.quest = true end
    if ITEM_STARTS_QUEST and text == ITEM_STARTS_QUEST then dst.startsQuest = true end
end
local function tooltipFlags(e)
    local key = e.link .. ":" .. tostring(e.bound)
    local cached = tooltipCache[key]
    if cached then
        e.quest, e.bound, e.bindType = e.quest or cached.quest, e.bound or cached.bound, cached.bindType or e.bindType
        e.startsQuest = cached.startsQuest
        return
    end
    local flags = {}
    local structuredOk = false
    local getBagTip = C_TooltipInfo and C_TooltipInfo.GetBagItem
    if getBagTip then
        local ok, data = pcall(getBagTip, e.bag, e.slot)
        if ok and type(data) == "table" and not (issecretvalue and issecretvalue(data)) then
            local lines = data.lines
            if type(lines) == "table" and not (issecretvalue and issecretvalue(lines)) and lines[1] then
                local title = lines[1].leftText
                if readableText(title) and title ~= RETRIEVING_ITEM_INFO then
                    for i = 2, #lines do applyFlagLine(flags, lines[i].leftText) end
                    structuredOk = true
                end
            end
        end
    end
    if not structuredOk then
        if not scanTooltip then
            scanTooltip = CreateFrame("GameTooltip", "BayzUIBagsScanner", UIParent, "GameTooltipTemplate")
        end
        scanTooltip:SetOwner(UIParent, "ANCHOR_NONE"); scanTooltip:ClearLines()
        scanTooltip:SetBagItem(e.bag, e.slot)
        for i = 2, scanTooltip:NumLines() do
            local fs = _G["BayzUIBagsScannerTextLeft" .. i]
            if fs then applyFlagLine(flags, fs:GetText()) end
        end
        scanTooltip:Hide()
    end
    e.quest, e.bound, e.bindType = e.quest or flags.quest, e.bound or flags.bound, flags.bindType or e.bindType
    e.startsQuest = flags.startsQuest
    if e.name ~= "#" .. e.id and e.name ~= RETRIEVING_ITEM_INFO then
        if tooltipSize >= 1024 then tooltipCache, tooltipSize = {}, 0 end
        tooltipCache[key], tooltipSize = flags, tooltipSize + 1
    end
end
-- On a full logout the client empties the bags, the gear and the money before PLAYER_LOGOUT (a reload keeps them).
-- The backpack always has slots, so none at all means "not known" and the last record stays.
local function bagsGone()
    local char = ns.db and ns.db.characters[ns.player]
    return char ~= nil and type(char.bags) == "table" and API.Slots(0) == 0
end
function ns.ScanStorage(storage)
    if storage == "bank" and not ns.state.bank then return end
    local bagIDs = API.Bags(storage)
    if storage == "bank" then
        local total = 0
        for _, bag in ipairs(bagIDs) do total = total + API.Slots(bag) end
        if total == 0 then ns.Dirty(); return end
    elseif bagsGone() then
        ns.Dirty(); return
    end
    local snapshot = { items = {}, free = {}, containers = {}, time = time(), layout = API.ModernBank() and "tabs" or "legacy" }
    local counts = {}
    local isBag = storage == "bags"
    for _, bag in ipairs(bagIDs) do
        local slots = API.Slots(bag)
        local free, family = API.Free(bag)
        if slots > 0 then
            local bagName
            local nameFn = API.Container("GetBagName")
            if nameFn then
                local okN, v = pcall(nameFn, bag)
                if okN and readableText(v) then bagName = v end
            end
            local container = { bag = bag, slots = slots, free = free or 0, family = family or 0, icon = API.BagIcon(bag), name = bagName }
            container.kind = ns.BagKind(container, storage)
            snapshot.containers[#snapshot.containers + 1] = container
        end
        for slot = 1, slots do
            local item = API.Item(bag, slot)
            if item and item.id and item.link then
                item.bag, item.slot = bag, slot
                local questFn = API.Container("GetContainerItemQuestInfo")
                if questFn then
                    local quest = questFn(bag, slot)
                    item.quest = type(quest) == "table" and (quest.isQuestItem == true or quest.isQuestItem == 1 or quest.questID ~= nil) or quest == true or quest == 1

                    item.questActive = type(quest) == "table" and quest.questID ~= nil and quest.isActive and true or nil
                    item.questStart = type(quest) == "table" and quest.questID ~= nil and not quest.isActive or nil
                end
                ns.Enrich(item)
                if item.name == "#" .. item.id then ns.waitingInventory[item.id] = true end
                tooltipFlags(item)

                if item.startsQuest and not item.questActive then item.questStart = true end
                if isBag or storage == "bank" then
                    item.questDone = not item.questStart and not item.questActive and ns.QuestItemSpent
                        and ns.QuestItemSpent(item.id, item.name) or nil
                end
                if isBag then
                    local isNew = ns.hasInitialScan and GetTime() >= (ns.baselineUntil or 0) and not ns.seen[item.id]
                    if isNew then ns.newItems[item.id] = true end
                    ns.seen[item.id] = true
                    if ns.cfg and ns.cfg.itemLock and ns.cfg.autoLockWishlist and ns.Locks and ns.Locks.AutoLockWishlist
                        and ns.IsWishlisted and ns.IsWishlisted(item.id) then
                        ns.Locks.AutoLockWishlist(item.id, not isNew)
                    end
                end
                snapshot.items[#snapshot.items + 1] = item
                counts[item.id] = (counts[item.id] or 0) + item.count
            elseif not item then
                snapshot.free[#snapshot.free + 1] = { bag = bag, slot = slot, empty = true, count = 0, family = family or 0 }
            end
        end
    end
    if isBag then
        local total = API.Container("CalculateTotalNumberOfFreeBagSlots")
        if total then
            local ok, count = pcall(total)
            if ok and type(count) == "number" and count >= 0 then snapshot.totalFree = count end
        end
    end
    local char = ns.db.characters[ns.player] or { realm = ns.realm }
    if ns.realm ~= "" then char.realm = ns.realm end
    char.guid = UnitGUID and UnitGUID("player") or char.guid
    if UnitFactionGroup then char.faction = UnitFactionGroup("player") or char.faction end
    if UnitClass then local _, class = UnitClass("player"); char.class = class end
    if UnitRace then local _, race = UnitRace("player"); char.race = race end
    if UnitSex then char.sex = UnitSex("player") end
    updateTooltipCounts(char[storage], counts, storage == "bank", snapshot.time)
    char[storage], char.money, char.seen = snapshot, GetMoney(), time()
    ns.db.characters[ns.player] = char
    snapshotCounts[snapshot] = counts
    ns.tooltipCountVersion = ns.tooltipCountVersion + 1
    if char.currencies == nil then ns.SaveCurrencies() end
    if isBag then ns.hasInitialScan = true end
    return snapshot
end

local function safeNum(v)
    if issecretvalue and issecretvalue(v) then return nil end
    local n = tonumber(v)
    if n and n == n and n >= 0 and n < math.huge then return n end
    return nil
end

local function safeStr(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return type(v) == "string" and v ~= "" and v or nil
end

local function ensurePlayerChar()
    if not ns.db or not ns.player then return nil end
    local char = ns.db.characters[ns.player] or { realm = ns.realm }
    if ns.realm and ns.realm ~= "" then char.realm = ns.realm end
    char.guid = (UnitGUID and UnitGUID("player")) or char.guid
    if UnitFactionGroup then char.faction = UnitFactionGroup("player") or char.faction end
    if UnitClass then local _, class = UnitClass("player"); char.class = class or char.class end
    if UnitRace then local _, race = UnitRace("player"); char.race = race or char.race end
    if UnitSex then char.sex = UnitSex("player") or char.sex end
    ns.db.characters[ns.player] = char
    return char
end

function ns.ScanMail()
    if not ns.db or not ns.player or type(GetInboxNumItems) ~= "function" then return nil end
    local mailFrame = rawget(_G, "MailFrame")
    if mailFrame and type(mailFrame.IsShown) == "function" and not ns.state.mail then
        local okShown, shown = pcall(mailFrame.IsShown, mailFrame)
        if okShown and not shown then return nil end
    end
    local okN, rawNum = pcall(GetInboxNumItems)
    local numItems = okN and safeNum(rawNum) or nil
    if not numItems then return nil end
    local maxAttach = safeNum(ATTACHMENTS_MAX_RECEIVE) or 12
    local byKey, mail, counts = {}, {}, {}
    for mailIdx = 1, math.min(math.floor(numItems), 200) do
        local skip = false
        if type(GetInboxHeaderInfo) == "function" then
            local okH, _, _, _, _, _, _, _, hasItem = pcall(GetInboxHeaderInfo, mailIdx)
            if okH and hasItem ~= nil and not (issecretvalue and issecretvalue(hasItem)) then
                if hasItem == false or hasItem == 0 then skip = true end
            end
        end
        if not skip then
            for attIdx = 1, maxAttach do
                local link
                if type(GetInboxItemLink) == "function" then
                    local okL, rawLink = pcall(GetInboxItemLink, mailIdx, attIdx)
                    if okL then link = safeStr(rawLink) end
                end
                local linkID = link and safeNum(link:match("item:(%d+)")) or nil
                local itemID, count = linkID, nil
                if type(GetInboxItem) == "function" then
                    local okI, r1, r2, r3, r4 = pcall(GetInboxItem, mailIdx, attIdx)
                    if okI and r1 ~= nil and not (issecretvalue and issecretvalue(r1)) then
                        local n2, n3, n4 = safeNum(r2), safeNum(r3), safeNum(r4)
                        if n2 and (not linkID or n2 == linkID) and n4 then
                            itemID = linkID or n2
                            count = n4
                        elseif type(r2) == "string" and not (issecretvalue and issecretvalue(r2)) then
                            count = n3
                        else
                            itemID = linkID or n2
                            count = n4 or n3
                        end
                    end
                end
                if itemID and itemID >= 1 and itemID == math.floor(itemID) then
                    local qty = math.max(1, math.floor(count or 1))
                    local fullLink = link or ("item:" .. tostring(itemID))
                    local aggKey = link or ("item:" .. tostring(itemID))
                    local rec = byKey[aggKey]
                    if rec then
                        rec.count = rec.count + qty
                    else
                        rec = { itemID = itemID, count = qty, link = fullLink }
                        byKey[aggKey] = rec
                        mail[#mail + 1] = rec
                    end
                    counts[itemID] = (counts[itemID] or 0) + qty
                end
            end
        end
    end
    local char = ensurePlayerChar()
    if not char then return nil end
    updateCountsDiff(countsForMail(char.mail), counts, false)
    char.mail = mail
    char.mailTime = time()
    char.seen = time()
    snapshotCounts[mail] = counts
    ns.tooltipCountVersion = ns.tooltipCountVersion + 1
    return mail
end

function ns.ScanEquipped()
    if not ns.db or not ns.player then return nil end
    local getLink = type(GetInventoryItemLink) == "function" and GetInventoryItemLink or nil
    local getID = type(GetInventoryItemID) == "function" and GetInventoryItemID or nil
    if not getLink and not getID then return nil end
    local equipped, counts = {}, {}
    local firstSlot = safeNum(INVSLOT_FIRST_EQUIPPED) or 1
    local lastSlot = safeNum(INVSLOT_LAST_EQUIPPED) or 19
    for slotID = firstSlot, lastSlot do
        local link
        if getLink then
            local okL, rawLink = pcall(getLink, "player", slotID)
            if okL then link = safeStr(rawLink) end
        end
        local itemID
        if getID then
            local okI, rawID = pcall(getID, "player", slotID)
            if okI then itemID = safeNum(rawID) end
        end
        if not itemID and link then
            itemID = safeNum(link:match("item:(%d+)"))
        end
        if itemID and itemID >= 1 and itemID == math.floor(itemID) then
            equipped[slotID] = { itemID = itemID, link = link or ("item:" .. tostring(itemID)) }
            counts[itemID] = (counts[itemID] or 0) + 1
        end
    end
    if next(equipped) == nil and bagsGone() then return nil end
    local char = ensurePlayerChar()
    if not char then return nil end
    updateCountsDiff(countsForEquipped(char.equipped), counts, false)
    char.equipped = equipped
    char.equippedTime = time()
    char.seen = time()
    snapshotCounts[equipped] = counts
    ns.tooltipCountVersion = ns.tooltipCountVersion + 1
    return equipped
end

function ns.ReadCurrencies()
    local list = {}
    local info = C_CurrencyInfo and C_CurrencyInfo.GetBackpackCurrencyInfo
    local old = _G.GetBackpackCurrencyInfo
    if type(info) ~= "function" and type(old) ~= "function" then return nil end
    for i = 1, 20 do
        local id, name, icon, count
        if type(info) == "function" then
            local ok, c = pcall(info, i)
            if not ok or type(c) ~= "table" then break end
            id, name, icon, count = c.currencyTypesID, c.name, c.iconFileID, c.quantity
        else
            local ok, n, q, ic, cid = pcall(old, i)
            if not ok or n == nil then break end
            id, name, icon, count = cid, n, ic, q
        end
        count = tonumber(count)
        if count and count == count then
            list[#list + 1] = { id = tonumber(id), name = type(name) == "string" and name or nil,
                icon = (type(icon) == "number" or type(icon) == "string") and icon or nil,
                count = math.max(0, math.min(2000000000, math.floor(count))) }
        end
    end
    return list
end

function ns.SaveCurrencies()
    local list = ns.ReadCurrencies()
    local char = list and ns.db and ns.db.characters[ns.player]
    if not char then return false end
    local function key(t)
        local parts = {}
        for i, c in ipairs(t or {}) do parts[i] = tostring(c.id) .. ":" .. tostring(c.count) .. ":" .. tostring(c.icon) end
        return table.concat(parts, ",")
    end
    local changed = type(char.currencies) ~= "table" or key(char.currencies) ~= key(list)
    char.currencies = list
    return changed
end
function ns.BagKind(container, storage)
    if container.kind then return container.kind end
    if storage == "bags" then
        if container.bag == API.Keyring() then return "keys" end
        if container.bag == API.ReagentBag() then return "reagent" end
    end
    return (container.family or 0) ~= 0 and "special" or "general"
end
local function hasBitFlag(mask, flag)
    return math.floor((tonumber(mask) or 0) / flag) % 2 == 1
end
local BAG_FAMILY_DEFS = {
    { flag = 1,    key = "quiver",      text = "bagQuiver",      rank = 10, color = { 0.86, 0.66, 0.28 }, icon = "Interface\\Icons\\INV_Misc_Quiver_04" },
    { flag = 2,    key = "ammo",        text = "bagAmmo",        rank = 11, color = { 0.86, 0.66, 0.28 }, icon = "Interface\\Icons\\INV_Misc_Bag_09" },
    { flag = 4,    key = "soul",        text = "bagSoul",        rank = 12, color = { 0.68, 0.45, 0.88 }, icon = "Interface\\Icons\\INV_Misc_Bag_10_Black" },
    { flag = 32,   key = "herb",        text = "bagHerb",        rank = 13, color = { 0.42, 0.78, 0.36 }, icon = "Interface\\Icons\\INV_Misc_Bag_HerbPouch" },
    { flag = 64,   key = "enchant",     text = "bagEnchant",     rank = 14, color = { 0.42, 0.66, 0.94 }, icon = "Interface\\Icons\\INV_Misc_Bag_EnchantedRunecloth" },
    { flag = 128,  key = "engineering", text = "bagEngineering", rank = 15, color = { 0.88, 0.56, 0.30 }, icon = "Interface\\Icons\\INV_Misc_EngGizmos_17" },
    { flag = 1024, key = "mining",      text = "bagMining",      rank = 16, color = { 0.74, 0.64, 0.50 }, icon = "Interface\\Icons\\INV_Misc_Bag_10_Red" },
    { flag = 8,    key = "leather",     text = "bagLeather",     rank = 17, color = { 0.78, 0.58, 0.38 }, icon = "Interface\\Icons\\INV_Misc_Bag_10" },
    { flag = 512,  key = "gem",         text = "bagGem",         rank = 18, color = { 0.36, 0.80, 0.82 }, icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue" },
    { flag = 16,   key = "inscription", text = "bagInscription", rank = 19, color = { 0.85, 0.76, 0.44 }, icon = "Interface\\Icons\\INV_Scroll_03" },
}
function ns.BagFamilyInfo(kind, family, storage, fallbackName)
    if kind == "reagent" then
        return {
            key = "reagent", kind = "reagent", family = family or 0, rank = 2,
            name = ns.Text("reagentBag"),
            color = { 0.35, 0.72, 0.38 },
            icon = "Interface\\Icons\\INV_Misc_Bag_10_Green",
        }
    end
    if kind == "special" then
        local fam = tonumber(family) or 0
        for _, def in ipairs(BAG_FAMILY_DEFS) do
            if hasBitFlag(fam, def.flag) then
                return {
                    key = def.key, kind = "special", family = fam, rank = def.rank,
                    name = ns.Text(def.text),
                    color = def.color,
                    icon = def.icon,
                }
            end
        end
        return {
            key = "special:" .. tostring(fam), kind = "special", family = fam, rank = 20,
            name = (readableText(fallbackName) and fallbackName) or ns.Text("specialBag"),
            color = { 0.38, 0.72, 0.78 },
            icon = "Interface\\Icons\\INV_Misc_Bag_10",
        }
    end
    return {
        key = "general", kind = "general", family = 0, rank = 1,
        name = storage == "bank" and ns.Text("generalBank") or ns.Text("generalBags"),
        color = { 0.52, 0.64, 0.74 },
        icon = storage == "bank" and "Interface\\Icons\\INV_Misc_Bag_10_Blue" or "Interface\\Buttons\\Button-Backpack-Up",
    }
end
local function resolveBagDisplayName(bag, container, info, storage)
    if container and readableText(container.name) then return container.name end
    if ns.selected == ns.player and bag ~= nil then
        local nameFn = API.Container("GetBagName")
        if nameFn then
            local ok, v = pcall(nameFn, bag)
            if ok and readableText(v) then return v end
        end
    end
    if bag == 0 then return ns.Text("backpack") end
    if storage == "bank" then return ns.T("bank") .. " " .. tostring(bag) end
    return info and info.name or ns.T("bags")
end
function ns.BuildEmptyBagGroups(snapshot, storage)
    local byBag = {}
    for _, container in ipairs(snapshot and snapshot.containers or {}) do
        if container.bag ~= nil then byBag[container.bag] = container end
    end
    local groups, byKey, total = {}, {}, 0
    for _, raw in ipairs(snapshot and snapshot.free or {}) do
        local container = byBag[raw.bag]
        local kind = container and ns.BagKind(container, storage) or ns.BagKind(raw, storage)
        if kind ~= "keys" then
            local family = (container and container.family) or raw.family or 0
            local fallbackName = container and container.name
            if not readableText(fallbackName) and ns.selected == ns.player and raw.bag ~= nil then
                local nameFn = API.Container("GetBagName")
                if nameFn then
                    local ok, v = pcall(nameFn, raw.bag)
                    if ok and readableText(v) then fallbackName = v end
                end
            end
            local info = ns.BagFamilyInfo(kind, family, storage, fallbackName)
            local g = byKey[info.key]
            if not g then
                g = {
                    key = info.key,
                    kind = info.kind,
                    family = info.family,
                    rank = info.rank,
                    name = info.name,
                    color = info.color,
                    icon = (container and container.icon) or info.icon,
                    slots = {},
                    bags = {},
                    _bagMap = {},
                    count = 0,
                }
                byKey[info.key] = g
                groups[#groups + 1] = g
            elseif not g.icon and container and container.icon then
                g.icon = container.icon
            end
            local copy = ns.Copy(raw)
            copy.empty = true
            copy.family = family
            copy.bagKind = kind
            copy.emptyGroupKey = info.key
            g.slots[#g.slots + 1] = copy
            g.count = g.count + 1
            total = total + 1
            if raw.bag ~= nil then
                local bm = g._bagMap[raw.bag]
                if not bm then
                    bm = {
                        bag = raw.bag,
                        name = resolveBagDisplayName(raw.bag, container, info, storage),
                        free = 0,
                        slots = (container and container.slots) or 0,
                    }
                    g._bagMap[raw.bag] = bm
                    g.bags[#g.bags + 1] = bm
                end
                bm.free = bm.free + 1
            end
        end
    end
    for _, g in ipairs(groups) do
        g._bagMap = nil
        table.sort(g.slots, function(a, b)
            if (a.bag or 0) ~= (b.bag or 0) then return (a.bag or 0) < (b.bag or 0) end
            return (a.slot or 0) < (b.slot or 0)
        end)
        table.sort(g.bags, function(a, b) return (a.bag or 0) < (b.bag or 0) end)
    end
    table.sort(groups, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.name ~= b.name then return a.name < b.name end
        return tostring(a.key) < tostring(b.key)
    end)
    return groups, total
end
function ns.FreeSpace(snapshot, storage)
    local summary = { general = 0, reagent = 0, special = 0, keys = 0 }
    local containers = snapshot and snapshot.containers or {}
    if #containers > 0 then
        for _, container in ipairs(containers) do
            local kind = ns.BagKind(container, storage)
            summary[kind] = summary[kind] + (container.free or 0)
        end
    else
        for _, slot in ipairs(snapshot and snapshot.free or {}) do
            local kind = ns.BagKind(slot, storage)
            summary[kind] = summary[kind] + 1
        end
    end
    summary.total = summary.general + summary.reagent + summary.special
    if storage == "bags" and snapshot and snapshot.totalFree ~= nil then summary.total = snapshot.totalFree end
    return summary
end
function ns.BagBarContainers(snapshot, storage)
    local out = {}
    for _, container in ipairs(snapshot and snapshot.containers or {}) do out[#out + 1] = container end
    local function rank(container)
        local kind = ns.BagKind(container, storage)
        if kind == "keys" then return -2 end
        if kind == "reagent" then return -1 end
        return 4 - container.bag
    end
    table.sort(out, function(a, b)
        if storage == "bank" then return a.bag < b.bag end
        return rank(a) < rank(b)
    end)
    return out
end
local repairedSnapshots = setmetatable({}, { __mode = "k" })
function ns.Snapshot()
    local char = ns.db.characters[ns.selected]
    local snap = char and char[ns.storage]
    if snap and not repairedSnapshots[snap] and type(snap.items) == "table" then
        repairedSnapshots[snap] = true
        for _, item in ipairs(snap.items) do
            if type(item) == "table" and item.id and (item.classID == nil or not item.icon or item.type == "" or not item.type) then
                ns.Enrich(item)
            end
        end
    end
    return snap
end
local function countsFor(snapshot)
    if not snapshot then return nil end
    local counts = snapshotCounts[snapshot]
    if not counts then
        counts = {}
        for _, item in ipairs(type(snapshot.items) == "table" and snapshot.items or {}) do
            local id = type(item) == "table" and tonumber(item.id)
            local count = id and tonumber(item.count)
            if count then counts[id] = (counts[id] or 0) + count end
        end
        snapshotCounts[snapshot] = counts
    end
    return counts
end

countsForMail = function(mail)
    if type(mail) ~= "table" then return nil end
    local counts = snapshotCounts[mail]
    if not counts then
        counts = {}
        for _, item in ipairs(mail) do
            if type(item) == "table" then
                local id = tonumber(item.itemID or item.id)
                local count = id and (tonumber(item.count) or 1)
                if count and count > 0 then counts[id] = (counts[id] or 0) + count end
            end
        end
        snapshotCounts[mail] = counts
    end
    return counts
end

countsForEquipped = function(equipped)
    if type(equipped) ~= "table" then return nil end
    local counts = snapshotCounts[equipped]
    if not counts then
        counts = {}
        for _, item in pairs(equipped) do
            if type(item) == "table" then
                local id = tonumber(item.itemID or item.id)
                if id then counts[id] = (counts[id] or 0) + 1 end
            end
        end
        snapshotCounts[equipped] = counts
    end
    return counts
end

function ns.CharacterItemCounts(char, id)
    if type(char) ~= "table" or not id then return 0, 0, 0, 0 end
    local bagC = countsFor(char.bags)
    local bankC = countsFor(char.bank)
    local mailC = countsForMail(char.mail)
    local eqC = countsForEquipped(char.equipped)
    return (bagC and bagC[id]) or 0,
        (bankC and bankC[id]) or 0,
        (mailC and mailC[id]) or 0,
        (eqC and eqC[id]) or 0
end

updateCountsDiff = function(old, counts, refreshBankTime)
    local function invalidate(id)
        if tooltipCounts[id] then
            tooltipCounts[id], countSize = nil, countSize - 1
        end
        countRevision[id] = (countRevision[id] or 0) + 1
    end
    for id, count in pairs(old or {}) do
        if counts[id] ~= count or refreshBankTime then invalidate(id) end
    end
    for id in pairs(counts) do
        if not old or old[id] == nil then invalidate(id) end
    end
end

updateTooltipCounts = function(previous, counts, bank, stamp)
    local old = countsFor(previous)
    local refreshBankTime = bank and previous and previous.time ~= stamp
    updateCountsDiff(old, counts, refreshBankTime)
end

function ns.PrepareTooltipCounts()
    for _, char in pairs(ns.db.characters) do
        if char.realm == ns.realm then
            countsFor(char.bags)
            countsFor(char.bank)
            countsForMail(char.mail)
            countsForEquipped(char.equipped)
        end
    end
    tooltipCounts, countRevision, countSize = {}, {}, 0
    countEpoch = countEpoch + 1
    ns.tooltipCountVersion = ns.tooltipCountVersion + 1
end

function ns.TooltipCountsRevision(id)
    return countEpoch, countRevision[id] or 0
end

function ns.CachedCounts(id)
    local cached = id and tooltipCounts[id]
    if cached then return cached end
    local out = {}
    for key, char in pairs(ns.db.characters) do
        if char.realm == ns.realm then
            local bags, bank, mail, equipped = ns.CharacterItemCounts(char, id)
            if bags + bank + mail + equipped > 0 then
                out[#out + 1] = {
                    key = key, bags = bags, bank = bank, mail = mail, equipped = equipped,
                    bankTime = char.bank and char.bank.time,
                }
            end
        end
    end
    table.sort(out, function(a, b) return a.key < b.key end)
    if id then
        if countSize >= 512 then tooltipCounts, countSize = {}, 0 end
        tooltipCounts[id], countSize = out, countSize + 1
    end
    return out
end

function ns.InReagentSection(e)
    local reagent = API.ReagentBag()
    return ns.storage == "bags" and reagent ~= nil and e.bag == reagent and not ns.CategoryConfig("reagentBag").disabled
end
function ns.Category(e)
    if ns.InReagentSection(e) then return "reagentBag" end
    local assigned = ns.cfg.assignments[e.id]
    if assigned then
        for _, c in ipairs(ns.cfg.custom) do if c.id == assigned then return assigned end end
    end
    for _, c in ipairs(ns.cfg.custom) do
        if c.query and c.query ~= "" then
            ns.customPredicates = ns.customPredicates or {}
            local cached = ns.customPredicates[c.id]
            if not cached or cached.query ~= c.query then
                cached = { query = c.query, match = ns.Search.Compile(c.query) }
                ns.customPredicates[c.id] = cached
            end
            local match = cached.match
            if match and match(e) then return c.id end
        end
    end
    if ns.cfg.newSection and ns.storage == "bags" and ns.selected == ns.player and ns.newItems[e.id] then return "new" end
    if e.quest or e.classID == 12 then return "quest" end
    if e.bag == API.Keyring() or e.classID == 13 then return "keys" end
    if e.quality == 0 then return "junk" end
    if e.classID == 9 then return "recipe" end
    if API.IsEquipment(e) then return "equipment" end
    if e.classID == 0 then return "consumable" end
    if ns.ReagentUses[e.id] or e.classID == 7 then return "materials" end
    return "other"
end
function ns.ItemTag(e)
    if e.quest or e.classID == 12 then return ns.T("questTag") end
    if e.bindType == 2 and not e.bound then return ns.T("boe") end
    if e.classID == 9 then return ns.T("recipeTag") end
    return e.professionText or ""
end
