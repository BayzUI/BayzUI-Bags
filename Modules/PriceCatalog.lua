local _, ns = ...
local Catalog = {}
ns.PriceCatalog = Catalog

Catalog.sortKey = "price"
Catalog.sortAsc = true
Catalog.filters = {
    minLevel = nil,
    maxLevel = nil,
    uncollectedOnly = false,
    usableOnly = false,
    qualities = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true },
}

local function isKo()
    return ns.cfg and (ns.cfg.language == "koKR" or (ns.cfg.language == "auto" and GetLocale and GetLocale() == "koKR"))
end

local function L(ko, en)
    return isKo() and ko or en
end

local EQUIP_LOC_TO_INVTYPE = {
    INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_BODY = 4,
    INVTYPE_CHEST = 5, INVTYPE_ROBE = 5, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7,
    INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_FINGER = 11,
    INVTYPE_TRINKET = 12, INVTYPE_WEAPON = 13, INVTYPE_SHIELD = 14, INVTYPE_RANGED = 15,
    INVTYPE_CLOAK = 16, INVTYPE_2HWEAPON = 17, INVTYPE_BAG = 18, INVTYPE_TABARD = 19,
    INVTYPE_WEAPONMAINHAND = 21, INVTYPE_WEAPONOFFHAND = 22, INVTYPE_HOLDABLE = 23,
    INVTYPE_AMMO = 24, INVTYPE_THROWN = 25, INVTYPE_RANGEDRIGHT = 26, INVTYPE_QUIVER = 27,
    INVTYPE_RELIC = 28,
}

local TOP_ICONS = {
    [2]  = "Interface\\Icons\\INV_Sword_04",
    [4]  = "Interface\\Icons\\INV_Chest_Plate04",
    [1]  = "Interface\\Buttons\\Button-Backpack-Up",
    [11] = "Interface\\Icons\\INV_Misc_Quiver_03",
    [0]  = "Interface\\Icons\\INV_Potion_51",
    [7]  = "Interface\\Icons\\INV_Fabric_Linen_01",
    [6]  = "Interface\\Icons\\INV_Ammo_Arrow_02",
    [9]  = "Interface\\Icons\\INV_Scroll_03",
    [12] = "Interface\\Icons\\INV_Misc_Book_09",
    [15] = "Interface\\Icons\\INV_Misc_Bag_10",
    [5]  = "Interface\\Icons\\INV_Misc_Dust_02",
}

local SUB_ICONS = {

    ["2:0"]  = "Interface\\Icons\\INV_Axe_01",
    ["2:1"]  = "Interface\\Icons\\INV_Axe_09",
    ["2:2"]  = "Interface\\Icons\\INV_Weapon_Bow_07",
    ["2:3"]  = "Interface\\Icons\\INV_Weapon_Rifle_01",
    ["2:4"]  = "Interface\\Icons\\INV_Mace_01",
    ["2:5"]  = "Interface\\Icons\\INV_Hammer_05",
    ["2:6"]  = "Interface\\Icons\\INV_Spear_06",
    ["2:7"]  = "Interface\\Icons\\INV_Sword_04",
    ["2:8"]  = "Interface\\Icons\\INV_Sword_25",
    ["2:10"] = "Interface\\Icons\\INV_Staff_08",
    ["2:13"] = "Interface\\Icons\\INV_Gauntlets_04",
    ["2:14"] = "Interface\\Icons\\INV_Hammer_20",
    ["2:15"] = "Interface\\Icons\\INV_Weapon_ShortBlade_01",
    ["2:16"] = "Interface\\Icons\\INV_ThrowingKnife_02",
    ["2:17"] = "Interface\\Icons\\INV_Spear_05",
    ["2:18"] = "Interface\\Icons\\INV_Weapon_Crossbow_02",
    ["2:19"] = "Interface\\Icons\\INV_Wand_07",
    ["2:20"] = "Interface\\Icons\\INV_Fishingpole_02",

    ["4:0"]  = "Interface\\Icons\\INV_Jewelry_Ring_03",
    ["4:1"]  = "Interface\\Icons\\INV_Chest_Cloth_21",
    ["4:2"]  = "Interface\\Icons\\INV_Chest_Leather_09",
    ["4:3"]  = "Interface\\Icons\\INV_Chest_Chain_05",
    ["4:4"]  = "Interface\\Icons\\INV_Chest_Plate04",
    ["4:5"]  = "Interface\\Icons\\INV_Shirt_GuildTabard_01",
    ["4:6"]  = "Interface\\Icons\\INV_Shield_06",
    ["4:7"]  = "Interface\\Icons\\INV_Relics_LibramofHope",
    ["4:8"]  = "Interface\\Icons\\INV_Relics_IdolofHealth",
    ["4:9"]  = "Interface\\Icons\\INV_Relics_TotemofRage",

    ["1:0"]  = "Interface\\Icons\\INV_Misc_Bag_08",
    ["1:1"]  = "Interface\\Icons\\INV_Misc_Bag_CoreFelclothBag",
    ["1:2"]  = "Interface\\Icons\\INV_Misc_Bag_HerbPouch",
    ["1:3"]  = "Interface\\Icons\\INV_Misc_Bag_EnchantedMageweave",
    ["1:4"]  = "Interface\\Icons\\INV_Misc_Bag_17",
    ["1:6"]  = "Interface\\Icons\\INV_Misc_Bag_18",
    ["1:7"]  = "Interface\\Icons\\INV_Misc_Bag_21",
    ["1:11"] = "Interface\\Icons\\INV_Misc_Bag_10_Green",
    ["11:2"] = "Interface\\Icons\\INV_Misc_Quiver_03",
    ["11:3"] = "Interface\\Icons\\INV_Misc_Ammo_Bullet_01",

    ["0:0"]  = "Interface\\Icons\\INV_Misc_Bomb_05",
    ["0:1"]  = "Interface\\Icons\\INV_Potion_54",
    ["0:2"]  = "Interface\\Icons\\INV_Potion_27",
    ["0:3"]  = "Interface\\Icons\\INV_Potion_97",
    ["0:4"]  = "Interface\\Icons\\INV_Scroll_02",
    ["0:5"]  = "Interface\\Icons\\INV_Misc_Food_15",
    ["0:6"]  = "Interface\\Icons\\INV_Enchant_EssenceMagicLarge",
    ["0:7"]  = "Interface\\Icons\\INV_Misc_Bandage_12",
    ["0:8"]  = "Interface\\Icons\\INV_Misc_Herb_09",
    ["0:14"] = "Interface\\Icons\\INV_Gizmo_02",
    ["0:15"] = "Interface\\Icons\\INV_Stone_SharpeningStone_05",

    ["7:1"]  = "Interface\\Icons\\INV_Gizmo_01",
    ["7:2"]  = "Interface\\Icons\\INV_Misc_Bomb_04",
    ["7:5"]  = "Interface\\Icons\\INV_Fabric_Silk_02",
    ["7:6"]  = "Interface\\Icons\\INV_Misc_LeatherScrap_02",
    ["7:7"]  = "Interface\\Icons\\INV_Ore_Thorium_02",
    ["7:8"]  = "Interface\\Icons\\INV_Misc_Food_64",
    ["7:9"]  = "Interface\\Icons\\INV_Misc_Herb_16",
    ["7:10"] = "Interface\\Icons\\Spell_Fire_Elemental_Totem",
    ["7:11"] = "Interface\\Icons\\INV_Misc_Gear_02",
    ["7:12"] = "Interface\\Icons\\INV_Enchant_ShardBrilliantLarge",

    ["6:2"]  = "Interface\\Icons\\INV_Ammo_Arrow_02",
    ["6:3"]  = "Interface\\Icons\\INV_Ammo_Bullet_02",

    ["9:0"]  = "Interface\\Icons\\INV_Misc_Book_08",
    ["9:1"]  = "Interface\\Icons\\Trade_LeatherWorking",
    ["9:2"]  = "Interface\\Icons\\Trade_Tailoring",
    ["9:3"]  = "Interface\\Icons\\Trade_Engineering",
    ["9:4"]  = "Interface\\Icons\\Trade_BlackSmithing",
    ["9:5"]  = "Interface\\Icons\\INV_Misc_Food_15",
    ["9:6"]  = "Interface\\Icons\\Trade_Alchemy",
    ["9:7"]  = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    ["9:8"]  = "Interface\\Icons\\Trade_Engraving",
    ["9:9"]  = "Interface\\Icons\\Trade_Fishing",

    ["12:0"] = "Interface\\Icons\\INV_Misc_Book_09",
    ["15:0"] = "Interface\\Icons\\INV_Misc_Bone_01",
    ["15:1"] = "Interface\\Icons\\INV_Misc_Dust_02",
    ["15:2"] = "Interface\\Icons\\INV_Box_PetCarrier_01",
    ["15:3"] = "Interface\\Icons\\INV_Misc_Gift_01",
    ["15:4"] = "Interface\\Icons\\INV_Misc_Bag_10",
    ["15:5"] = "Interface\\Icons\\Ability_Mount_RidingHorse",
}

local INVTYPE_ICONS = {
    [1]  = "Interface\\Icons\\INV_Helmet_03",
    [2]  = "Interface\\Icons\\INV_Jewelry_Necklace_07",
    [3]  = "Interface\\Icons\\INV_Shoulder_09",
    [4]  = "Interface\\Icons\\INV_Shirt_01",
    [5]  = "Interface\\Icons\\INV_Chest_Chain_05",
    [6]  = "Interface\\Icons\\INV_Belt_03",
    [7]  = "Interface\\Icons\\INV_Pants_03",
    [8]  = "Interface\\Icons\\INV_Boots_05",
    [9]  = "Interface\\Icons\\INV_Bracer_07",
    [10] = "Interface\\Icons\\INV_Gauntlets_05",
    [11] = "Interface\\Icons\\INV_Jewelry_Ring_03",
    [12] = "Interface\\Icons\\INV_Jewelry_Talisman_07",
    [14] = "Interface\\Icons\\INV_Shield_06",
    [16] = "Interface\\Icons\\INV_Misc_Cape_18",
    [19] = "Interface\\Icons\\INV_Shirt_GuildTabard_01",
    [23] = "Interface\\Icons\\INV_Misc_Book_06",
}

local function iconForFilters(filters, fallback)
    if type(filters) == "table" and filters[1] then
        local f0 = filters[1]
        if f0.inventoryType and INVTYPE_ICONS[f0.inventoryType] then
            return INVTYPE_ICONS[f0.inventoryType]
        end
        if f0.classID ~= nil and f0.subClassID ~= nil then
            local k = tostring(f0.classID) .. ":" .. tostring(f0.subClassID)
            if SUB_ICONS[k] then return SUB_ICONS[k] end
        end
        if f0.classID ~= nil and TOP_ICONS[f0.classID] then
            return TOP_ICONS[f0.classID]
        end
    end
    return fallback or "Interface\\Icons\\INV_Misc_Coin_01"
end

local builtFallbackTree
local function fallbackTree()
    if builtFallbackTree then return builtFallbackTree end
    local subInfo = (C_Item and C_Item.GetItemSubClassInfo) or GetItemSubClassInfo
    local function subName(cid, scid, ko, en)
        local n = subInfo and subInfo(cid, scid)
        if type(n) == "string" and n ~= "" and not n:find("OBSOLETE") then return n end
        return L(ko, en)
    end
    local function node(name, filters, detailKind, subs, icon)
        return { name = name, filters = filters, detailKind = detailKind, subCategories = subs, iconTex = icon or iconForFilters(filters) }
    end
    local function sub(cid, scid, ko, en, detailKind)
        local flt = { { classID = cid, subClassID = scid } }
        return node(subName(cid, scid, ko, en), flt, detailKind)
    end

    builtFallbackTree = {
        node(L("무기", "Weapons"), { { classID = 2 } }, "reqLevel", {
            sub(2, 0, "한손 도끼", "One-Handed Axes", "reqLevel"),
            sub(2, 1, "양손 도끼", "Two-Handed Axes", "reqLevel"),
            sub(2, 2, "활", "Bows", "reqLevel"),
            sub(2, 3, "총", "Guns", "reqLevel"),
            sub(2, 4, "한손 둔기", "One-Handed Maces", "reqLevel"),
            sub(2, 5, "양손 둔기", "Two-Handed Maces", "reqLevel"),
            sub(2, 6, "장창", "Polearms", "reqLevel"),
            sub(2, 7, "한손 도검", "One-Handed Swords", "reqLevel"),
            sub(2, 8, "양손 도검", "Two-Handed Swords", "reqLevel"),
            sub(2, 10, "지팡이", "Staves", "reqLevel"),
            sub(2, 13, "장착 무기", "Fist Weapons", "reqLevel"),
            sub(2, 14, "기타", "Miscellaneous", "reqLevel"),
            sub(2, 15, "단검", "Daggers", "reqLevel"),
            sub(2, 16, "투척 무기", "Thrown", "reqLevel"),
            sub(2, 18, "석궁", "Crossbows", "reqLevel"),
            sub(2, 19, "마법봉", "Wands", "reqLevel"),
            sub(2, 20, "낚싯대", "Fishing Poles", "reqLevel"),
        }, TOP_ICONS[2]),
        node(L("방어구", "Armor"), { { classID = 4 } }, "reqLevel", {
            sub(4, 4, "판금", "Plate", "reqLevel"),
            sub(4, 3, "사슬", "Mail", "reqLevel"),
            sub(4, 2, "가죽", "Leather", "reqLevel"),
            sub(4, 1, "천", "Cloth", "reqLevel"),
            sub(4, 6, "방패", "Shields", "reqLevel"),
            sub(4, 7, "성서", "Librams", "reqLevel"),
            sub(4, 8, "우상", "Idols", "reqLevel"),
            sub(4, 9, "토템", "Totems", "reqLevel"),
            node(L("기타", "Miscellaneous"), { { classID = 4, subClassID = 0 }, { classID = 4, subClassID = 5 } }, "reqLevel", {
                node(L("목", "Neck"), { { classID = 4, subClassID = 0, inventoryType = 2 } }, "reqLevel"),
                node(L("손가락", "Finger"), { { classID = 4, subClassID = 0, inventoryType = 11 } }, "reqLevel"),
                node(L("장신구", "Trinket"), { { classID = 4, subClassID = 0, inventoryType = 12 } }, "reqLevel"),
                node(L("보조장비", "Held In Off-hand"), { { classID = 4, subClassID = 0, inventoryType = 23 } }, "reqLevel"),
                node(L("속옷", "Shirt"), { { classID = 4, subClassID = 0, inventoryType = 4 } }, "reqLevel"),
                node(L("휘장", "Tabard"), { { classID = 4, subClassID = 5 }, { classID = 4, subClassID = 0, inventoryType = 19 } }, "reqLevel"),
            }, SUB_ICONS["4:0"]),
        }, TOP_ICONS[4]),
        node(L("가방류", "Containers"), { { classID = 1 }, { classID = 11 } }, "slots", {
            node(L("일반 가방", "General Bags"), { { classID = 1, subClassID = 0 }, { classID = 1, subClassID = 1 } }, "slots", {
                sub(1, 0, "가방", "Bag", "slots"),
                sub(1, 1, "영혼의 가방", "Soul Bag", "slots"),
            }, SUB_ICONS["1:0"]),
            node(L("탄약", "Ammo Pouches"), { { classID = 11, subClassID = 2 }, { classID = 11, subClassID = 3 } }, "slots", {
                sub(11, 2, "화살통", "Quiver", "slots"),
                sub(11, 3, "탄환 주머니", "Ammo Pouch", "slots"),
            }, SUB_ICONS["11:2"]),
            node(L("직업용품 가방", "Profession Bags"), {
                { classID = 1, subClassID = 2 }, { classID = 1, subClassID = 3 }, { classID = 1, subClassID = 4 },
                { classID = 1, subClassID = 6 }, { classID = 1, subClassID = 7 }, { classID = 1, subClassID = 11 },
            }, "slots", {
                sub(1, 11, "재료 가방", "Reagent Bag", "slots"),
                sub(1, 2, "약초 가방", "Herb Bag", "slots"),
                sub(1, 3, "마법부여 가방", "Enchanting Bag", "slots"),
                sub(1, 4, "기계공학 가방", "Engineering Bag", "slots"),
                sub(1, 6, "채광 가방", "Mining Bag", "slots"),
                sub(1, 7, "가죽세공 가방", "Leatherworking Bag", "slots"),
            }, SUB_ICONS["1:11"]),
        }, TOP_ICONS[1]),
        node(L("소비용품", "Consumables"), { { classID = 0 } }, "ilvl", {
            sub(0, 0, "폭발물", "Explosives", "ilvl"),
            sub(0, 1, "물약", "Potions", "ilvl"),
            sub(0, 2, "비약", "Elixirs", "ilvl"),
            sub(0, 3, "영약", "Flasks", "ilvl"),
            sub(0, 4, "두루마리", "Scrolls", "ilvl"),
            sub(0, 5, "음식과 음료", "Food & Drink", "ilvl"),
            sub(0, 7, "붕대", "Bandages", "ilvl"),
            node(L("아이템 강화", "Item Enhancements"), { { classID = 0, subClassID = 6 }, { classID = 0, subClassID = 15 } }, "ilvl", nil, SUB_ICONS["0:6"]),
            sub(0, 14, "장치", "Devices", "ilvl"),
            sub(0, 8, "기타", "Other", "ilvl"),
        }, TOP_ICONS[0]),
        node(L("직업용품", "Trade Goods"), { { classID = 7 } }, "ilvl", {
            sub(7, 10, "원소", "Elemental", "ilvl"),
            sub(7, 5, "천", "Cloth", "ilvl"),
            sub(7, 6, "가죽", "Leather", "ilvl"),
            sub(7, 7, "광물", "Metal & Stone", "ilvl"),
            sub(7, 8, "요리", "Cooking", "ilvl"),
            sub(7, 9, "약초", "Herb", "ilvl"),
            sub(7, 12, "마법부여", "Enchanting", "ilvl"),
            sub(7, 1, "부품", "Parts", "ilvl"),
            node(L("기타", "Other"), { { classID = 7, subClassID = 11 }, { classID = 7, subClassID = 0 } }, "ilvl", nil, SUB_ICONS["7:11"]),
        }, TOP_ICONS[7]),
        node(L("탄약", "Projectiles"), { { classID = 6 } }, "reqLevel", {
            sub(6, 2, "화살", "Arrow", "reqLevel"),
            sub(6, 3, "탄환", "Bullet", "reqLevel"),
        }, TOP_ICONS[6]),
        node(L("제조법", "Recipes"), { { classID = 9 } }, "skill", {
            sub(9, 0, "책", "Book", "skill"),
            sub(9, 1, "가죽세공", "Leatherworking", "skill"),
            sub(9, 2, "재봉술", "Tailoring", "skill"),
            sub(9, 3, "기계공학", "Engineering", "skill"),
            sub(9, 4, "대장기술", "Blacksmithing", "skill"),
            sub(9, 5, "요리", "Cooking", "skill"),
            sub(9, 6, "연금술", "Alchemy", "skill"),
            sub(9, 7, "응급치료", "First Aid", "skill"),
            sub(9, 8, "마법부여", "Enchanting", "skill"),
            sub(9, 9, "낚시", "Fishing", "skill"),
        }, TOP_ICONS[9]),
        node(L("퀘스트 아이템", "Quest Items"), { { classID = 12 } }, "reqLevel", nil, TOP_ICONS[12]),
        node(L("기타", "Miscellaneous"), { { classID = 15 }, { classID = 5 }, { classID = 13 } }, "ilvl", {
            sub(15, 0, "잡동사니", "Junk", "ilvl"),
            node(L("재료", "Reagent"), { { classID = 15, subClassID = 1 }, { classID = 5, subClassID = 0 } }, "ilvl", nil, SUB_ICONS["15:1"]),
            sub(15, 2, "애완동물", "Companion Pets", "ilvl"),
            sub(15, 3, "축제용품", "Holiday", "ilvl"),
            sub(15, 5, "탈것", "Mount", "reqLevel"),
            node(L("기타", "Other"), { { classID = 15, subClassID = 4 }, { classID = 13 } }, "ilvl", nil, SUB_ICONS["15:4"]),
        }, TOP_ICONS[15]),
    }
    return builtFallbackTree
end

local function validCatNode(cat)
    if type(cat) ~= "table" or cat.implicit then return false end
    local name = cat.name
    if type(name) ~= "string" or name == "" or name:find("OBSOLETE") then return false end
    return true
end

local function rootTree()
    local ac = rawget(_G, "AuctionCategories")
    if type(ac) == "table" and #ac > 0 then
        return ac, true
    end
    return fallbackTree(), false
end

local function collectFilters(cat, out)
    out = out or {}
    if type(cat) ~= "table" then return out end
    if type(cat.filters) == "table" and #cat.filters > 0 then
        for _, f in ipairs(cat.filters) do out[#out + 1] = f end
    elseif type(cat.subCategories) == "table" then
        for _, sc in ipairs(cat.subCategories) do
            if validCatNode(sc) then collectFilters(sc, out) end
        end
    end
    return out
end

local function activeNode()
    local tree = rootTree()
    local c1 = Catalog.sel1 and tree[Catalog.sel1]
    if not c1 then return nil end
    local c2 = Catalog.sel2 and type(c1.subCategories) == "table" and c1.subCategories[Catalog.sel2]
    if not c2 then return c1 end
    local c3 = Catalog.sel3 and type(c2.subCategories) == "table" and c2.subCategories[Catalog.sel3]
    return c3 or c2
end

function Catalog.Categories()
    local out = { {
        name = ns.T("show") .. " · " .. ns.T("grid"),
        iconTex = "Interface\\Icons\\INV_Misc_Coin_01",
        depth = 0, sel1 = nil, sel2 = nil, sel3 = nil,
    } }
    local tree = rootTree()
    for i1, c1 in ipairs(tree) do
        if validCatNode(c1) then
            local flt1 = collectFilters(c1)
            local icon1 = c1.iconTex or iconForFilters(flt1)
            local hasSubs1 = false
            if type(c1.subCategories) == "table" then
                for _, sc in ipairs(c1.subCategories) do if validCatNode(sc) then hasSubs1 = true; break end end
            end
            out[#out + 1] = {
                name = c1.name, iconTex = icon1, depth = 0,
                sel1 = i1, sel2 = nil, sel3 = nil, hasSubs = hasSubs1,
            }
            if Catalog.sel1 == i1 and Catalog.exp1 ~= false and hasSubs1 then
                for i2, c2 in ipairs(c1.subCategories) do
                    if validCatNode(c2) then
                        local flt2 = collectFilters(c2)
                        local icon2 = c2.iconTex or iconForFilters(flt2, icon1)
                        local hasSubs2 = false
                        if type(c2.subCategories) == "table" then
                            for _, sc3 in ipairs(c2.subCategories) do if validCatNode(sc3) then hasSubs2 = true; break end end
                        end
                        out[#out + 1] = {
                            name = c2.name, iconTex = icon2, depth = 1,
                            sel1 = i1, sel2 = i2, sel3 = nil, hasSubs = hasSubs2,
                        }
                        if Catalog.sel2 == i2 and Catalog.exp2 ~= false and hasSubs2 then
                            for i3, c3 in ipairs(c2.subCategories) do
                                if validCatNode(c3) then
                                    local flt3 = collectFilters(c3)
                                    out[#out + 1] = {
                                        name = "└ " .. c3.name,
                                        iconTex = c3.iconTex or iconForFilters(flt3, icon2),
                                        depth = 2,
                                        sel1 = i1, sel2 = i2, sel3 = i3,
                                    }
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return out
end

function Catalog.IsSelected(section)
    if section.sel1 == nil then
        return Catalog.sel1 == nil
    end
    return Catalog.sel1 == section.sel1 and Catalog.sel2 == section.sel2 and Catalog.sel3 == section.sel3
end

function Catalog.SelectNode(s1, s2, s3)
    if s1 == nil then
        Catalog.sel1, Catalog.sel2, Catalog.sel3 = nil, nil, nil
        Catalog.exp1, Catalog.exp2 = true, true
    elseif s2 == nil then
        if Catalog.sel1 == s1 and Catalog.sel2 == nil then
            Catalog.exp1 = (Catalog.exp1 == false)
        else
            Catalog.sel1, Catalog.sel2, Catalog.sel3 = s1, nil, nil
            Catalog.exp1, Catalog.exp2 = true, true
        end
    elseif s3 == nil then
        if Catalog.sel1 == s1 and Catalog.sel2 == s2 and Catalog.sel3 == nil then
            Catalog.exp2 = (Catalog.exp2 == false)
        else
            Catalog.sel1, Catalog.sel2, Catalog.sel3 = s1, s2, nil
            Catalog.exp1, Catalog.exp2 = true, true
        end
    else
        Catalog.sel1, Catalog.sel2, Catalog.sel3 = s1, s2, s3
    end
    if ns.scroll then ns.scroll:SetVerticalScroll(0) end
    ns.Refresh()
end

function Catalog.Select(class, sub)
    if class == nil then Catalog.SelectNode(nil, nil, nil); return end
    local tree = rootTree()
    for i1, c1 in ipairs(tree) do
        local flt1 = collectFilters(c1)
        for _, f in ipairs(flt1) do
            if f.classID == class then
                if sub == nil then Catalog.SelectNode(i1, nil, nil); return end
                if type(c1.subCategories) == "table" then
                    for i2, c2 in ipairs(c1.subCategories) do
                        for _, f2 in ipairs(collectFilters(c2)) do
                            if f2.classID == class and f2.subClassID == sub then
                                Catalog.SelectNode(i1, i2, nil)
                                return
                            end
                        end
                    end
                end
                Catalog.SelectNode(i1, nil, nil)
                return
            end
        end
    end
end

function Catalog.DetailColumn()
    local node = activeNode()
    if node then
        if type(node.GetDetailColumnString) == "function" then
            local ok, header = pcall(node.GetDetailColumnString, node)
            if ok and type(header) == "string" and header ~= "" then
                if header == _G.AUCTION_HOUSE_BROWSE_HEADER_CONTAINER_SLOTS or header:find("칸") or header:lower():find("slot") then
                    return "slots", header
                elseif header == _G.AUCTION_HOUSE_BROWSE_HEADER_RECIPE_SKILL or header:find("숙련") or header:lower():find("skill") then
                    return "skill", header
                elseif header == _G.AUCTION_HOUSE_BROWSE_HEADER_ITEM_LEVEL then
                    return "ilvl", header
                else
                    return "reqLevel", header
                end
            end
        end
        if node.detailKind == "slots" then return "slots", L("칸", "Slots") end
        if node.detailKind == "skill" then return "skill", L("숙련도", "Skill") end
        if node.detailKind == "reqLevel" then return "reqLevel", L("요구 레벨", "Req Lv") end
        local flt = collectFilters(node)
        local cid = flt[1] and flt[1].classID
        if cid == 1 or cid == 11 then return "slots", L("칸", "Slots") end
        if cid == 9 then return "skill", L("숙련도", "Skill") end
        if cid == 2 or cid == 4 then return "reqLevel", L("요구 레벨", "Req Lv") end
    end
    return "ilvl", L("레벨", "Level")
end

local detailScanTip
local bagSlotsCache = {}
local recipeSkillCache = {}

local function ensureDetailTip()
    if detailScanTip then return detailScanTip end
    detailScanTip = CreateFrame("GameTooltip", "BayzUIBagsDetailScanTooltip", nil, "GameTooltipTemplate")
    detailScanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    return detailScanTip
end

local function scanTooltipLines(id)
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            local out = {}
            for _, ln in ipairs(data.lines) do
                if type(ln.leftText) == "string" then out[#out + 1] = ln.leftText end
            end
            if #out > 0 then return out end
        end
    end
    local tip = ensureDetailTip()
    tip:ClearLines()
    pcall(tip.SetItemByID, tip, id)
    local out = {}
    for i = 1, (tip:NumLines() or 0) do
        local fs = _G["BayzUIBagsDetailScanTooltipTextLeft" .. i]
        local t = fs and fs:GetText()
        if type(t) == "string" and not (issecretvalue and issecretvalue(t)) then out[#out + 1] = t end
    end
    return out
end

local isLoaded

function Catalog.BagSlots(id)
    if bagSlotsCache[id] ~= nil then return bagSlotsCache[id] or nil end
    local lines = scanTooltipLines(id)
    for _, line in ipairs(lines) do
        local n = tonumber(line:match("(%d+)%s*칸")) or tonumber(line:match("(%d+)%s*[Ss]lot"))
        if n and n > 0 and n <= 120 then
            bagSlotsCache[id] = n
            return n
        end
    end
    if isLoaded and isLoaded(id) then bagSlotsCache[id] = false end
    return nil
end

function Catalog.RecipeSkill(id)
    if recipeSkillCache[id] ~= nil then return recipeSkillCache[id] or nil end
    local lines = scanTooltipLines(id)
    for _, line in ipairs(lines) do
        local n = tonumber(line:match("%((%d+)%)"))
        if n and n >= 1 and n <= 450 then
            recipeSkillCache[id] = n
            return n
        end
    end
    if isLoaded and isLoaded(id) then recipeSkillCache[id] = false end
    return nil
end

function Catalog.DetailValue(entry, kind)
    if not entry then return 0, "" end
    if kind == "slots" then
        local s = Catalog.BagSlots(entry.id)
        return s or 0, s and tostring(s) or "—"
    elseif kind == "skill" then
        local sk = Catalog.RecipeSkill(entry.id)
        if sk then return sk, tostring(sk) end
        local rq = tonumber(entry.reqLevel) or 0
        return rq, rq > 0 and tostring(rq) or "—"
    elseif kind == "reqLevel" then
        local rq = tonumber(entry.reqLevel) or 0
        local il = tonumber(entry.level) or 0
        local v = rq > 0 and rq or il
        return v, v > 0 and tostring(v) or "—"
    else
        local rq = tonumber(entry.reqLevel) or 0
        local il = tonumber(entry.level) or 0
        local v = rq > 0 and rq or il
        return v, v > 0 and tostring(v) or "—"
    end
end

function Catalog.HasActiveFilters()
    local flt = Catalog.filters
    if flt.minLevel or flt.maxLevel or flt.uncollectedOnly or flt.usableOnly then return true end
    for q = 0, 5 do
        if not flt.qualities[q] then return true end
    end
    return false
end

function Catalog.ResetFilters()
    local flt = Catalog.filters
    flt.minLevel, flt.maxLevel = nil, nil
    flt.uncollectedOnly, flt.usableOnly = false, false
    for q = 0, 5 do flt.qualities[q] = true end
    Catalog.filterRev = (Catalog.filterRev or 0) + 1
    if ns.scroll then ns.scroll:SetVerticalScroll(0) end
    ns.Refresh()
end

function Catalog.TouchFilters()
    Catalog.filterRev = (Catalog.filterRev or 0) + 1
    if ns.scroll then ns.scroll:SetVerticalScroll(0) end
    ns.Refresh()
end

function Catalog.ToggleSort(key)
    if Catalog.sortKey == key then
        Catalog.sortAsc = not Catalog.sortAsc
    else
        Catalog.sortKey = key
        Catalog.sortAsc = (key == "price" or key == "name")
    end
    if Catalog.current then Catalog.SortCurrent(Catalog.current) end
    if ns.scroll then ns.scroll:SetVerticalScroll(0) end
    ns.Refresh()
end

local BUDGET, BUDGET_COMBAT = 2.5, 1.5
local ON_THE_WAY, ANSWER_WAIT, ASK_TRIES = 40, 8, 2
local FILL_DELAY, FILL_GAP, FILL_ASK, FILL_LOOK = 60, .5, 5, 300

local function nameStore()
    ns.db.names = type(ns.db.names) == "table" and ns.db.names or {}
    local locale = GetLocale and GetLocale() or "?"
    local names = ns.db.names[locale]
    if type(names) ~= "table" then
        names = {}
        ns.db.names[locale] = names
    end
    return names
end

local function remember(id, name)
    if type(name) ~= "string" or name == "" or name == "#" .. id then return end
    local names = nameStore()
    if names[id] ~= name then names[id] = name end
end

isLoaded = function(id)
    local cat = _G.BayzUICatalogV1
    if cat and cat.item(id) then return true end
    local fn = C_Item and C_Item.IsItemDataCachedByID
    if not fn then return true end
    local ok, loaded = pcall(fn, id)
    return not ok or loaded == true
end

local function request(id)
    local fn = C_Item and C_Item.RequestLoadItemDataByID
    if fn then pcall(fn, id) else ns.API.Info(id) end
end

local function lightEntry(id, name)
    local _, itemType, subType, equipLoc, icon, classID, subClassID = ns.API.Instant(id)
    local e = { id = id, count = 1, name = name, type = itemType or "", subType = subType or "", equipLoc = equipLoc,
        icon = icon, classID = classID, subClassID = subClassID, level = 0, reqLevel = 0, quality = 1 }
    ns.SetSearchText(e)
    return e
end

local function matchesCategoryFilters(classID, subClassID, equipLoc, filterList)
    if not filterList or #filterList == 0 then return true end
    local invType = equipLoc and EQUIP_LOC_TO_INVTYPE[equipLoc] or nil
    for _, f in ipairs(filterList) do
        local okClass = (f.classID == nil) or (classID == f.classID)
        local okSub = (f.subClassID == nil) or (subClassID == f.subClassID)
        local okInv = (f.inventoryType == nil) or (invType == f.inventoryType)
        if okClass and okSub and okInv then return true end
    end
    return false
end

local knownCollectedCache = {}
local function isItemCollected(id)
    if knownCollectedCache[id] ~= nil then return knownCollectedCache[id] end
    local knownStr = _G.ITEM_SPELL_KNOWN or "이미 배움"
    local lines = scanTooltipLines(id)
    for _, line in ipairs(lines) do
        if line == knownStr or line:find(knownStr, 1, true) or line:find("이미 배움", 1, true) or line:find("Already known", 1, true) then
            knownCollectedCache[id] = true
            return true
        end
    end
    if C_TransmogCollection and C_TransmogCollection.PlayerHasTransmog then
        local ok, has = pcall(C_TransmogCollection.PlayerHasTransmog, id)
        if ok and has == true then
            knownCollectedCache[id] = true
            return true
        end
    end
    knownCollectedCache[id] = false
    return false
end

local function matchesAHFilters(entry)
    local flt = Catalog.filters
    local q = tonumber(entry.quality) or 1
    if flt.qualities[q] == false then return false end
    local rq = tonumber(entry.reqLevel) or 0
    if flt.minLevel and rq < flt.minLevel then return false end
    if flt.maxLevel and rq > flt.maxLevel then return false end
    if flt.usableOnly then
        local pLv = tonumber(UnitLevel and UnitLevel("player")) or 60
        if rq > pLv then return false end
        if C_PlayerInfo and C_PlayerInfo.CanUseItem then
            local ok, can = pcall(C_PlayerInfo.CanUseItem, entry.id)
            if ok and can == false then return false end
        end
    end
    if flt.uncollectedOnly then
        if isItemCollected(entry.id) then return false end
    end
    return true
end

local function safeSortNum(v)
    if issecretvalue and issecretvalue(v) then return 0 end
    local n = tonumber(v)
    if not n or n ~= n or n == math.huge or n == -math.huge then return 0 end
    return n
end

local function safeSortStr(v)
    if issecretvalue and issecretvalue(v) then return "" end
    return type(v) == "string" and v or ""
end

function Catalog.SortCurrent(c)
    if not c or not c.rows or #c.rows <= 1 then return end
    local market = ns.db and ns.db.markets and ns.db.markets[c.market]
    local items = market and market.items or {}
    local sk = Catalog.sortKey or "price"
    local asc = Catalog.sortAsc ~= false
    local detailKind = (Catalog.DetailColumn())
    local keyCache = {}
    if sk == "price" then
        for i = 1, #c.rows do
            local id = c.rows[i]
            if id ~= nil then
                local p = items[id]
                keyCache[id] = safeSortNum(p and p.unit)
            end
        end
    elseif sk == "time" then
        for i = 1, #c.rows do
            local id = c.rows[i]
            if id ~= nil then
                local p = items[id]
                keyCache[id] = safeSortNum(p and p.time)
            end
        end
    elseif sk == "detail" then
        for i = 1, #c.rows do
            local id = c.rows[i]
            if id ~= nil then
                local e = ns.Enrich({ id = id, count = 1 })
                keyCache[id] = safeSortNum((Catalog.DetailValue(e, detailKind)))
            end
        end
    elseif sk == "name" then
        for i = 1, #c.rows do
            local id = c.rows[i]
            if id ~= nil then
                local e = ns.Enrich({ id = id, count = 1 })
                keyCache[id] = safeSortStr(e and e.name)
            end
        end
    end
    table.sort(c.rows, function(a, b)
        if a == b then return false end
        local ka, kb = keyCache[a], keyCache[b]
        if ka ~= kb then
            if ka == nil then return false end
            if kb == nil then return true end
            if asc then return ka < kb end
            return ka > kb
        end
        if type(a) ~= type(b) then return type(a) < type(b) end
        if type(a) == "number" or type(a) == "string" then return a < b end
        return tostring(a) < tostring(b)
    end)
end

local function plainList(c)
    c.ids = {}
    local market = ns.db.markets[ns.market]
    for id in pairs(market and market.items or {}) do
        if type(id) == "number" then c.ids[#c.ids + 1] = id end
    end
    table.sort(c.ids)
end

local function mergePrices(c, revision)
    if not c.predicate then return false end
    local market = ns.db.markets[ns.market]
    local items = market and market.items or {}
    for id in pairs(c.known) do if not items[id] then return false end end
    for id in pairs(items) do
        if not c.known[id] then
            c.known[id] = true; c.total = c.total + 1
            c.ids[#c.ids + 1] = id; c.done = false
        end
    end
    c.revision = revision
    return true
end

function Catalog.Get(query)
    query = query or ""
    local revision = ns.Auction.revision or 0
    local selKey = tostring(Catalog.sel1 or "-") .. ":" .. tostring(Catalog.sel2 or "-") .. ":" .. tostring(Catalog.sel3 or "-")
    local fltRev = Catalog.filterRev or 0
    local current = Catalog.current
    if current and current.market == ns.market and current.query == query and current.language == ns.cfg.language
        and current.selKey == selKey and current.fltRev == fltRev
        and (current.revision == revision or mergePrices(current, revision)) then
        return current
    end
    local node = activeNode()
    local catFilters = node and collectFilters(node) or nil
    local hasAHFlt = Catalog.HasActiveFilters()
    local c = {
        market = ns.market, revision = revision, query = query, language = ns.cfg.language,
        selKey = selKey, fltRev = fltRev, catFilters = catFilters, hasAHFlt = hasAHFlt,
        ids = {}, rows = {}, cursor = 1,
        waiting = {}, waitingCount = 0, seen = {}, known = {}, ask = {}, askAt = 1, sent = {}, sentCount = 0,
    }
    Catalog.current = c
    plainList(c)
    c.total = #c.ids
    if query:match("^%s*$") and not catFilters and not hasAHFlt then
        for i = 1, #c.ids do c.rows[i] = c.ids[i] end
        c.done = true
        Catalog.SortCurrent(c)
    else
        for _, id in ipairs(c.ids) do c.known[id] = true end
        c.predicate, c.error = ns.Search.Compile(query)
        c.needsData = hasAHFlt or (query:find("[<>=]") ~= nil)
        c.done = not c.predicate
        c.startAt = query:match("^%s*$") and 0 or (GetTime() + .15)
        if c.predicate and ns.WakeEvents then ns.WakeEvents() end
    end
    return c
end

local function unsend(c, id)
    if c.sent[id] then c.sent[id] = nil; c.sentCount = c.sentCount - 1 end
end

local function settle(c, id, again)
    if not c.waiting[id] then return end
    unsend(c, id)
    if c.waiting[id] ~= "left" then c.waitingCount = c.waitingCount - 1 end
    c.waiting[id] = nil
    if again then c.ids[#c.ids + 1] = id; c.done = false end
end

function Catalog.MetadataReady(id)
    local market = ns.db and ns.db.markets[ns.market]
    if market and market.items and market.items[id] and not nameStore()[id] then remember(id, (ns.API.Info(id))) end
    local c = Catalog.current
    if c and c.predicate then
        settle(c, id, true)
        if ns.WakeEvents then ns.WakeEvents() end
    end
end

function Catalog.MetadataFailed(id)
    local c = Catalog.current
    if c and c.predicate then
        settle(c, id, false)
        if ns.WakeEvents then ns.WakeEvents() end
    end
end

function Catalog.StatusText(c)
    if not c.predicate then return nil end
    local left = math.max(0, #c.ids - c.cursor + 1) + c.waitingCount
    if left <= 0 then return nil end
    return ns.T("search") .. " … " .. math.max(0, c.total - left) .. "/" .. c.total
end

local function pump(c)
    if c.waitingCount <= 0 then return end
    local clock = GetTime()
    if clock >= (c.lookAt or 0) then
        c.lookAt = clock + .5
        for id, at in pairs(c.sent) do
            if clock - at >= ANSWER_WAIT then
                c.sent[id] = nil; c.sentCount = c.sentCount - 1
                if isLoaded(id) then settle(c, id, true)
                elseif c.waiting[id] and c.waiting[id] ~= "left" then
                    if c.waiting[id] >= ASK_TRIES then
                        c.waiting[id] = "left"; c.waitingCount = c.waitingCount - 1
                    else c.ask[#c.ask + 1] = id end
                end
            end
        end
        if c.waitingCount <= 0 then ns.viewDirty = true end
    end
    while c.sentCount < ON_THE_WAY and c.askAt <= #c.ask do
        local id = c.ask[c.askAt]
        c.askAt = c.askAt + 1
        local tries = c.waiting[id]
        if tries and tries ~= "left" and not c.sent[id] then
            c.waiting[id] = tries + 1
            c.sent[id] = clock; c.sentCount = c.sentCount + 1
            request(id)
        end
    end
end

local function showProgress(c)
    if GetTime() < (c.textAt or 0) then return end
    c.textAt = GetTime() + .1
    local text = Catalog.StatusText(c)
    if text and ns.window.status then ns.window.status:SetText(text) end
end

local fill = { cursor = 0 }
local function scheduleFill(delay)
    if fill.timer or not (C_Timer and C_Timer.After) then return end
    fill.timer = true
    C_Timer.After(math.max(0.1, delay), function()
        fill.timer = nil
        if ns.ready and ns.db then Catalog.Fill() end
    end)
end
function Catalog.Fill()
    local clock = GetTime()
    fill.startAt = fill.startAt or clock + FILL_DELAY
    if fill.done == ns.market then return end
    if clock < fill.startAt then scheduleFill(fill.startAt - clock); return end
    if clock < (fill.nextAt or 0) then scheduleFill(fill.nextAt - clock); return end
    fill.nextAt = clock + FILL_GAP
    if InCombatLockdown and InCombatLockdown() then scheduleFill(FILL_GAP); return end
    if fill.market ~= ns.market or not fill.ids then
        local market = ns.db.markets[ns.market]
        fill.market, fill.ids, fill.cursor = ns.market, {}, 0
        local names = nameStore()
        for id in pairs(market and market.items or {}) do
            if not names[id] then fill.ids[#fill.ids + 1] = id end
        end
    end
    local names, looked, asked = nameStore(), 0, 0
    while fill.cursor < #fill.ids and looked < FILL_LOOK and asked < FILL_ASK do
        fill.cursor, looked = fill.cursor + 1, looked + 1
        local id = fill.ids[fill.cursor]
        if not names[id] then
            if isLoaded(id) then remember(id, (ns.API.Info(id)))
            else asked = asked + 1; request(id) end
        end
    end
    if fill.cursor >= #fill.ids then
        fill.done, fill.ids = ns.market, nil
    else
        scheduleFill(FILL_GAP)
    end
end

function Catalog.HasWork()
    local c = Catalog.current
    if c and c.predicate and ns.mode == "prices" and ns.window and ns.window:IsShown()
        and not (c.done and c.waitingCount <= 0) then
        return true
    end
    if fill.done ~= ns.market and not (C_Timer and C_Timer.After) then return true end
    return false
end

function Catalog.Tick()
    local c = Catalog.current
    local searching = c and c.predicate and ns.mode == "prices" and ns.window and ns.window:IsShown()
        and not (c.done and c.waitingCount <= 0)
    if not searching then Catalog.Fill(); return end
    if c.startAt and GetTime() < c.startAt then return end
    if c.done then pump(c); showProgress(c); return end
    local start = debugprofilestop and debugprofilestop()
    local budget = InCombatLockdown and InCombatLockdown() and BUDGET_COMBAT or BUDGET
    local names, processed, changed = nameStore(), 0, false
    while c.cursor <= #c.ids do
        local id = c.ids[c.cursor]
        c.cursor, processed = c.cursor + 1, processed + 1
        local wanted = not c.seen[id]
        if wanted and c.catFilters then
            local _, _, _, equipLoc, _, classID, subClassID = ns.API.Instant(id)
            if classID ~= nil and not matchesCategoryFilters(classID, subClassID, equipLoc, c.catFilters) then
                wanted = false
            end
        end
        if wanted then
            local entry
            if isLoaded(id) then
                entry = ns.Enrich({ id = id, count = 1 })
                if entry.name == "#" .. id then entry = nil else remember(id, entry.name) end
            elseif names[id] and not c.needsData then
                entry = lightEntry(id, names[id])
            end
            if not entry then
                if not c.waiting[id] then
                    c.waiting[id] = 0; c.waitingCount = c.waitingCount + 1
                    c.ask[#c.ask + 1] = id
                end
            elseif matchesCategoryFilters(entry.classID, entry.subClassID, entry.equipLoc, c.catFilters)
                and (not c.hasAHFlt or matchesAHFilters(entry))
                and c.predicate(entry) then
                c.rows[#c.rows + 1] = id
                c.seen[id] = true
                changed = true
            end
        end
        if start then
            if debugprofilestop() - start >= budget then break end
        elseif processed >= 80 then break end
    end
    c.done = c.cursor > #c.ids
    if changed or c.done then
        if c.done then Catalog.SortCurrent(c) end
        ns.viewDirty = true
    end
    pump(c)
    showProgress(c)
end

function Catalog.Click(id, mouse)
    if not id then return end
    if mouse == "RightButton" then ns.AuctionTrade.SearchItemID(id); return end
    Catalog.selected = Catalog.selected ~= id and id or nil
    ns.Refresh()
end
