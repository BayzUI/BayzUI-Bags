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
