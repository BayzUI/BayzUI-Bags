local _, ns = ...
local API = {}; ns.API = API
local function flag(value) return value == true or value == 1 end
function API.PlayerName()
    local first, second = UnitName("player")
    if NameUtil and type(NameUtil.FormatUnitNameForDisplay) == "function" then
        local ok, full = pcall(NameUtil.FormatUnitNameForDisplay, "player")
        if ok and type(full) == "string" and full ~= "" then return full end
    end

    local interface = tonumber(GetBuildInfo and select(4, GetBuildInfo()))
    if interface and interface >= 16000 and interface <= 19999 and second and second ~= "" and second ~= GetRealmName() then
        return first .. " " .. second
    end
    if UnitFullName then
        local full = UnitFullName("player")
        if full and full ~= "" then return full end
    end
    return first
end
function API.Container(name)
    return (C_Container and C_Container[name]) or _G[name]
end
function API.Slots(bag)
    local fn = API.Container("GetContainerNumSlots")
    return fn and fn(bag) or 0
end
local function resolveIdentity(bag, slot, id, link)
    if not link then
        local get = API.Container("GetContainerItemLink")
        if get then link = get(bag, slot) end
    end
    id = id or (link and tonumber(link:match("item:(%d+)")))
    if not id then
        local get = API.Container("GetContainerItemID")
        if get then id = get(bag, slot) end
    end
    return id, link or (id and ("item:" .. id))
end
function API.Item(bag, slot)
    local fn = API.Container("GetContainerItemInfo")
    if not fn then return end
    local a, count, locked, quality, readable, lootable, link = fn(bag, slot)
    if type(a) == "table" then
        local id, itemLink = resolveIdentity(bag, slot, a.itemID, a.hyperlink)
        return { icon = a.iconFileID, count = a.stackCount or 1, locked = flag(a.isLocked),
            quality = a.quality, link = itemLink, id = id, bound = flag(a.isBound) }
    end
    if not a then return end
    local id
    id, link = resolveIdentity(bag, slot, nil, link)
    return { icon = a, count = count or 1, locked = flag(locked), quality = quality,
        link = link, id = id }
end

function API.Sellable(bag, slot)
    local fn = API.Container("GetContainerItemInfo")
    if fn then
        local a, _, _, _, _, _, _, _, noValue = fn(bag, slot)
        if type(a) == "table" then noValue = a.hasNoValue end
        if noValue == true or noValue == 1 then return false end
    end
    local purchase = API.Container("GetContainerItemPurchaseInfo")
    if purchase then
        local ok, p, _, refund = pcall(purchase, bag, slot, false)
        if ok then
            if type(p) == "table" then refund = p.refundSeconds end
            if (tonumber(refund) or 0) > 0 then return false end
        end
    end
    return true
end
local function hasRandomSuffix(link)
    if type(link) ~= "string" then return false end
    local suffix = tonumber(link:match("item:%d+:%d*:%d*:%d*:%d*:%d*:([%-]?%d+)"))
    return suffix ~= nil and suffix ~= 0
end
function API.Info(link)
    local cat = _G.BayzUICatalogV1
    local instantFn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if cat and cat.isSameBuild and not hasRandomSuffix(link) then
        local r = cat.item(link)
        if r and r.name then
            local itemType, subType, slot, icon, classID, subID = r.itemType, r.subType, r.slot, r.icon, r.classID, r.subID
            if (not icon or classID == nil or not slot or not itemType or not subType) and instantFn then
                local ok, _, iType, iSub, iLoc, iIcon, iClass, iSubID = pcall(instantFn, r.id or link)
                if ok then
                    itemType = itemType or (iType ~= "" and iType or nil)
                    subType = subType or (iSub ~= "" and iSub or nil)
                    slot = (slot and slot ~= "" and slot) or iLoc
                    icon = icon or iIcon
                    if classID == nil then classID = iClass end
                    if subID == nil then subID = iSubID end
                end
            end
            if (not itemType or not subType) and C_Item and C_Item.GetItemClassInfo and classID ~= nil then
                itemType = itemType or C_Item.GetItemClassInfo(classID)
                if C_Item.GetItemSubClassInfo and subID ~= nil then
                    subType = subType or C_Item.GetItemSubClassInfo(classID, subID)
                end
            end
            local fullLink
            if type(link) == "string"
                and (link:find("^|c%x%x%x%x%x%x%x%x|Hitem:%d+:") or link:find("^|cn[^:|]+:|Hitem:%d+:"))
                and link:find("|h%[.-%]|h|r", 1) then
                fullLink = link
            else
                local liveFn = (C_Item and C_Item.GetItemInfo) or (type(GetItemInfo) == "function" and GetItemInfo)
                if liveFn then
                    local okL, _, live = pcall(liveFn, r.id)
                    if okL and type(live) == "string" and live:find("|Hitem:", 1, true) then fullLink = live end
                end
                if not fullLink then
                    local safeName = (type(r.name) == "string" and r.name or ""):gsub("|", ""):gsub("[\1-\31\127]", "")
                    if safeName == "" then safeName = "#" .. tostring(r.id) end
                    local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[r.quality or 1]
                    local hex = (qc and qc.hex) or "|cffffffff"
                    local lvl = (type(UnitLevel) == "function" and tonumber(UnitLevel("player"))) or 0
                    fullLink = hex .. "|Hitem:" .. r.id .. "::::::::" .. lvl .. ":::::::::|h[" .. safeName .. "]|h|r"
                end
            end
            return r.name, fullLink, r.quality, r.level, r.required, itemType, subType, r.stack,
                slot or "", icon, r.vendor, classID, subID, r.bind
        end
    end
    local fn = GetItemInfo or (C_Item and C_Item.GetItemInfo)
    if fn then
        local name, fullLink, quality, level, required, itemType, subType, stack, equipLoc, icon, sellPrice, classID, subID, bindType = fn(link)
        if name and cat and cat.learn then
            cat.learn(link, name, quality, level, required, itemType, subType, stack, equipLoc, icon, sellPrice, classID, subID, bindType)
        end
        if name then
            return name, fullLink, quality, level, required, itemType, subType, stack, equipLoc, icon, sellPrice, classID, subID, bindType
        end
    end
    if cat then return cat.info(link) end
end
function API.Instant(link)
    local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local cat = _G.BayzUICatalogV1
    if cat then
        local r = cat.item(link)
        if r then
            local itemType, subType, slot, icon, classID, subID = r.itemType, r.subType, r.slot, r.icon, r.classID, r.subID
            if (not icon or classID == nil or not slot or not itemType or not subType) and fn then
                local ok, _, iType, iSub, iLoc, iIcon, iClass, iSubID = pcall(fn, r.id or link)
                if ok then
                    itemType = itemType or (iType ~= "" and iType or nil)
                    subType = subType or (iSub ~= "" and iSub or nil)
                    slot = (slot and slot ~= "" and slot) or iLoc
                    icon = icon or iIcon
                    if classID == nil then classID = iClass end
                    if subID == nil then subID = iSubID end
                end
            end
            if (not itemType or not subType) and C_Item and C_Item.GetItemClassInfo and classID ~= nil then
                itemType = itemType or C_Item.GetItemClassInfo(classID)
                if C_Item.GetItemSubClassInfo and subID ~= nil then
                    subType = subType or C_Item.GetItemSubClassInfo(classID, subID)
                end
            end
            return r.id, itemType, subType, slot or "", icon, classID, subID
        end
    end
    if fn then return fn(link) end
end
function API.Keyring()
    return (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or KEYRING_CONTAINER or -2
end
function API.ReagentBag()
    return Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
end
function API.IsPlayerBag(bag)
    return type(bag) == "number" and ((bag >= 0 and bag <= 4) or bag == API.ReagentBag())
end
function API.ModernBank()
    return Enum and Enum.BagIndex and Enum.BagIndex.CharacterBankTab_1 ~= nil
end
function API.BankType() return Enum and Enum.BankType and Enum.BankType.Character or 0 end

function API.LastBankTab()
    local index, first = Enum.BagIndex, Enum.BagIndex.CharacterBankTab_1
    local last, n = first, 2
    while index["CharacterBankTab_" .. n] do last = index["CharacterBankTab_" .. n]; n = n + 1 end
    if last == first then last = first + 8 end
    if index.AccountBankTab_1 and index.AccountBankTab_1 > first and last >= index.AccountBankTab_1 then last = index.AccountBankTab_1 - 1 end
    return last
end
function API.BagInventory(bag)
    if API.ModernBank() and bag >= Enum.BagIndex.CharacterBankTab_1 then
        if bag > API.LastBankTab() then return end

        if C_Bank and C_Bank.BankBagTypeAndIDToInvSlot then
            local slot = C_Bank.BankBagTypeAndIDToInvSlot(API.BankType(), bag - Enum.BagIndex.CharacterBankTab_1 + 1)
            return slot and slot + 1
        end
        return
    end
    if bag > 0 then
        local fn = API.Container("ContainerIDToInventoryID")
        if fn then
            local inv = fn(bag)
            if inv then return inv end
        end
        if bag <= 4 and GetInventorySlotInfo then return GetInventorySlotInfo("Bag" .. (bag - 1) .. "Slot") end
    end
end
function API.BagIcon(bag)
    if bag == API.Keyring() then return "Interface\\Icons\\INV_Misc_Key_03" end
    if bag == 0 then return API.ModernBank() and "Interface\\Icons\\ui-hud-actionbar-bag" or "Interface\\Buttons\\Button-Backpack-Up" end
    local inv = API.BagInventory(bag)
    if not inv then return end
    local icon = GetInventoryItemTexture and GetInventoryItemTexture("player", inv)
    if icon then return icon end
    local link = GetInventoryItemLink and GetInventoryItemLink("player", inv)
    if link then
        local _, _, _, _, instantIcon = API.Instant(link)
        if instantIcon then return instantIcon end
        local _, _, _, _, _, _, _, _, _, itemIcon = API.Info(link)
        return itemIcon
    end
end
local equipLocations = {}
for word in ("INVTYPE_HEAD INVTYPE_NECK INVTYPE_SHOULDER INVTYPE_BODY INVTYPE_CHEST INVTYPE_WAIST INVTYPE_LEGS INVTYPE_FEET INVTYPE_WRIST INVTYPE_HAND INVTYPE_FINGER INVTYPE_TRINKET INVTYPE_CLOAK INVTYPE_WEAPON INVTYPE_SHIELD INVTYPE_2HWEAPON INVTYPE_WEAPONMAINHAND INVTYPE_WEAPONOFFHAND INVTYPE_HOLDABLE INVTYPE_RANGED INVTYPE_THROWN INVTYPE_RANGEDRIGHT INVTYPE_RELIC INVTYPE_TABARD INVTYPE_ROBE"):gmatch("%S+") do equipLocations[word] = true end
function API.IsEquipment(e)
    return equipLocations[e.equipLoc] == true or ((not e.equipLoc or e.equipLoc == "") and (e.classID == 2 or e.classID == 4))
end
function API.Free(bag)
    local fn = API.Container("GetContainerNumFreeSlots")
    if fn then return fn(bag) end
    return 0, 0
end
function API.Bags(storage)
    if storage == "bank" then
        if API.ModernBank() then
            local out = {}
            local first = Enum.BagIndex.CharacterBankTab_1
            local last = API.LastBankTab()
            for id = first, last do out[#out + 1] = id end
            return out
        end
        local out = { BANK_CONTAINER or -1 }
        for i = 5, 4 + (NUM_BANKBAGSLOTS or 7) do out[#out + 1] = i end
        return out
    end
    local out = { 0, 1, 2, 3, 4 }
    local reagent = API.ReagentBag()
    if reagent and reagent > 4 then out[#out + 1] = reagent end
    out[#out + 1] = API.Keyring()
    return out
end
function API.InCombat() return InCombatLockdown and InCombatLockdown() end
function API.CursorBusy() return GetCursorInfo and GetCursorInfo() ~= nil end
function API.UsableSnapshot()
    return ns.selected == ns.player and (ns.storage ~= "bank" or ns.state.bank)
end
function API.Matches(entry)
    local live = API.Item(entry.bag, entry.slot)
    return live and not live.locked and live.link == entry.link and live.count == entry.count
end
function API.CanAct(entry)
    if API.InCombat() then ns.Print(ns.Text("combat")); return false end
    if not API.UsableSnapshot() or not entry or entry.empty then return false end
    if not API.Matches(entry) then ns.Print(ns.Text("stale")); ns.Dirty(); return false end
    return true
end
function API.Use(entry)
    if not API.CanAct(entry) or API.CursorBusy() then return end
    local fn = API.Container("UseContainerItem")
    if fn then fn(entry.bag, entry.slot) end
end
function API.Pickup(entry)
    if not API.CanAct(entry) then return end
    local fn = API.Container("PickupContainerItem")
    if fn then fn(entry.bag, entry.slot) end
end

local BagsAPI = {}
ns.PublicAPI = BagsAPI
_G.BayzUI_BagsAPI = BagsAPI

local function apiFinite(value)
    if issecretvalue and issecretvalue(value) then return nil end
    local n = tonumber(value)
    if n and n == n and math.abs(n) < math.huge then return n end
    return nil
end

local function apiText(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return type(value) == "string" and value ~= "" and value or nil
end

local function fallbackCharCounts(char, id)
    if type(char) ~= "table" then return 0, 0, 0, 0 end
    local bags, bank, mail, equipped = 0, 0, 0, 0
    for _, item in ipairs(type(char.bags) == "table" and type(char.bags.items) == "table" and char.bags.items or {}) do
        if type(item) == "table" and tonumber(item.id) == id then bags = bags + (tonumber(item.count) or 1) end
    end
    for _, item in ipairs(type(char.bank) == "table" and type(char.bank.items) == "table" and char.bank.items or {}) do
        if type(item) == "table" and tonumber(item.id) == id then bank = bank + (tonumber(item.count) or 1) end
    end
    for _, item in ipairs(type(char.mail) == "table" and char.mail or {}) do
        if type(item) == "table" and tonumber(item.itemID or item.id) == id then mail = mail + (tonumber(item.count) or 1) end
    end
    if type(char.equipped) == "table" then
        for _, item in pairs(char.equipped) do
            if type(item) == "table" and tonumber(item.itemID or item.id) == id then equipped = equipped + 1 end
        end
    end
    return bags, bank, mail, equipped
end

function BagsAPI.AddToAuctionCart(items)
    if type(items) ~= "table" or not ns.AuctionCart or not ns.db then return 0 end
    local Cart = ns.AuctionCart
    local touched, updatedCount, addedTotal = {}, 0, 0
    local singleSource, multiSource = nil, false
    for _, row in ipairs(items) do
        if type(row) == "table" then
            local id = apiFinite(row.itemID)
            if id and id >= 1 and id == math.floor(id) then
                local rawCount = row.count == nil and 1 or apiFinite(row.count)
                if rawCount and rawCount > 0 then
                    local qty = math.max(1, math.floor(rawCount))
                    local itemKey = { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
                    local existing = Cart.Get and Cart.Get(itemKey) or nil
                    local prevQty = (existing and apiFinite(existing.quantity)) or 0
                    local mergedQty = prevQty + qty
                    local name = apiText(row.name) or (existing and apiText(existing.name)) or API.Info(id) or ("#" .. tostring(id))
                    local price = BagsAPI.GetItemMarketPrice(id)
                    local entry = Cart.Save(itemKey, name, mergedQty, price, nil, nil)
                    if entry then
                        local src = apiText(row.source)
                        if src then
                            entry.source = src
                            if singleSource == nil then singleSource = src
                            elseif singleSource ~= src then multiSource = true end
                        end
                        if not touched[id] then
                            touched[id] = true
                            updatedCount = updatedCount + 1
                        end
                        addedTotal = addedTotal + qty
                    end
                end
            end
        end
    end
    if updatedCount > 0 then
        if ns.AuctionTrade and type(ns.AuctionTrade.RenderPanel) == "function" then
            pcall(ns.AuctionTrade.RenderPanel)
        end
        if ns.Print and ns.Text then
            if singleSource and not multiSource then
                ns.Print(string.format(ns.Text("cartApiAddedSource"), updatedCount, addedTotal, singleSource))
            else
                ns.Print(string.format(ns.Text("cartApiAdded"), updatedCount, addedTotal))
            end
        end
    end
    return updatedCount
end

function BagsAPI.GetTotalItemCount(itemID)
    local breakdown = { bags = 0, bank = 0, mail = 0, equipped = 0, alts = {} }
    local id = apiFinite(itemID)
    if not id or id < 1 or id ~= math.floor(id) or not ns.db or type(ns.db.characters) ~= "table" then
        return 0, breakdown
    end
    local myFaction
    if type(UnitFactionGroup) == "function" then
        local okF, f = pcall(UnitFactionGroup, "player")
        if okF then myFaction = apiText(f) end
    end
    if not myFaction and type(ns.market) == "string" then
        myFaction = ns.market:match(":([^:]+)$")
    end
    local countFn = ns.CharacterItemCounts or fallbackCharCounts
    local total = 0
    for key, char in pairs(ns.db.characters) do
        if type(char) == "table" and char.realm == ns.realm then
            local cf = apiText(char.faction)
            if not myFaction or not cf or cf == myFaction then
                local bags, bank, mail, equipped = countFn(char, id)
                local sum = bags + bank + mail + equipped
                total = total + sum
                if key == ns.player then
                    breakdown.bags = bags
                    breakdown.bank = bank
                    breakdown.mail = mail
                    breakdown.equipped = equipped
                elseif sum > 0 then
                    local shortName = key:match("^(.-) %- ") or key
                    breakdown.alts[#breakdown.alts + 1] = {
                        char = shortName,
                        bags = bags,
                        bank = bank,
                        mail = mail,
                        equipped = equipped,
                    }
                end
            end
        end
    end
    table.sort(breakdown.alts, function(a, b) return a.char < b.char end)
    return total, breakdown
end

function BagsAPI.GetItemMarketPrice(itemID)
    local id = apiFinite(itemID)
    if not id or id < 1 or id ~= math.floor(id) then return nil end
    local quote = ns.Price and ns.Price(id)
    local unit = type(quote) == "table" and apiFinite(quote.unit) or nil
    if unit and unit > 0 then
        local rounded = math.floor(unit + 0.5)
        if quote.community == true then
            return rounded, { community = true, reporters = tonumber(quote.reporters) or 1, time = quote.time, unit = rounded }
        end
        return rounded
    end
    local ttdb = rawget(_G, "BayzUI_TooltipDB")
    if type(ttdb) == "table" and type(ttdb.auctionPrices) == "table" then
        local scope = type(ttdb.BayzUIBagsPriceScopes) == "table" and ttdb.BayzUIBagsPriceScopes[id]
        if not scope or not ns.market or scope.market == ns.market then
            local u = apiFinite(ttdb.auctionPrices[id] or ttdb.auctionPrices[tostring(id)])
            if u and u > 0 then return math.floor(u + 0.5) end
        end
    end
    return nil
end

function BagsAPI.GetBagFreeSlots()
    local freeSlots, totalSlots = 0, 0
    local getSlots = API.Container("GetContainerNumSlots")
    local getFree = API.Container("GetContainerNumFreeSlots")
    if type(getSlots) == "function" then
        local keyring = API.Keyring()
        for _, bag in ipairs(API.Bags("bags")) do
            if bag ~= keyring then
                local okS, s = pcall(getSlots, bag)
                local slots = okS and apiFinite(s) or 0
                if slots > 0 then
                    totalSlots = totalSlots + math.floor(slots)
                    if type(getFree) == "function" then
                        local okF, f = pcall(getFree, bag)
                        local free = okF and apiFinite(f) or 0
                        if free > 0 then freeSlots = freeSlots + math.floor(free) end
                    end
                end
            end
        end
        if totalSlots > 0 then return freeSlots, totalSlots end
    end
    local char = ns.db and ns.db.characters and ns.db.characters[ns.player]
    local snap = char and char.bags
    if type(snap) == "table" and type(snap.containers) == "table" then
        for _, c in ipairs(snap.containers) do
            if type(c) == "table" and (not ns.BagKind or ns.BagKind(c, "bags") ~= "keys") then
                totalSlots = totalSlots + (apiFinite(c.slots) or 0)
                freeSlots = freeSlots + (apiFinite(c.free) or 0)
            end
        end
    end
    return freeSlots, totalSlots
end
