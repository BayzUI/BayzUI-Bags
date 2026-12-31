local _, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall, rawget =
    type, pairs, ipairs, tonumber, tostring, pcall, rawget
local floor, min, max, format, sort = math.floor, math.min, math.max, string.format, table.sort

local Restock = {}
ns.AutoRestock = Restock

local DEFAULT_MAX_GOLD = 50
local restockBtn, restockMenu = nil, nil

local function isSecret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function safeNum(v)
    if isSecret(v) then return nil end
    local n = tonumber(v)
    if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
    return n
end

local function safeStr(v)
    if type(v) ~= "string" or isSecret(v) or v == "" then return nil end
    return v
end

local function isEnabled()
    return not ns.cfg or ns.cfg.autoRestock ~= false
end

local function charStore(create)
    if not (ns.db and ns.player) then return nil end
    if type(ns.db.restock) ~= "table" then
        if not create then return nil end
        ns.db.restock = {}
    end
    local rec = ns.db.restock[ns.player]
    if type(rec) ~= "table" then
        if not create then return nil end
        rec = {}
        ns.db.restock[ns.player] = rec
    end
    return rec
end

function Restock.SetTarget(itemID, targetCount, name)
    local id = safeNum(itemID)
    local qty = safeNum(targetCount)
    if not id or id < 1 then return false end
    local st = charStore(true)
    if not st then return false end
    qty = floor(qty or 0)
    if qty <= 0 then
        st[id] = nil
        return true
    end
    st[id] = {
        id = floor(id),
        target = min(4000, qty),
        name = safeStr(name) or (st[id] and st[id].name) or ("#" .. floor(id)),
    }
    return true
end

function Restock.RemoveTarget(itemID)
    local id = safeNum(itemID)
    local st = id and charStore(false) or nil
    if not st then return false end
    local had = st[floor(id)] ~= nil
    st[floor(id)] = nil
    return had
end

function Restock.ListTargets()
    local st = charStore(false)
    if not st then return {} end
    local out = {}
    for id, rec in pairs(st) do
        if type(rec) == "table" and (safeNum(rec.target) or 0) > 0 then
            out[#out + 1] = {
                id = floor(safeNum(rec.id) or safeNum(id) or 0),
                target = floor(safeNum(rec.target) or 0),
                name = safeStr(rec.name) or ("#" .. tostring(id)),
            }
        end
    end
    sort(out, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return out
end

local function bagCount(itemID)
    if C_Item and type(C_Item.GetItemCount) == "function" then
        local ok, c = pcall(C_Item.GetItemCount, itemID, false)
        if ok and safeNum(c) then return floor(c) end
    end
    if type(GetItemCount) == "function" then
        local ok, c = pcall(GetItemCount, itemID, false)
        if ok and safeNum(c) then return floor(c) end
    end
    return 0
end

local function readMerchantItem(index)
    local cmf = rawget(_G, "C_MerchantFrame")
    if type(cmf) == "table" and type(cmf.GetItemInfo) == "function" then
        local ok, info = pcall(cmf.GetItemInfo, index)
        if ok and type(info) == "table" then
            return safeStr(info.name), safeNum(info.price) or 0,
                max(1, floor(safeNum(info.stackCount) or 1)),
                safeNum(info.numAvailable) or -1,
                (not isSecret(info.hasExtendedCost) and info.hasExtendedCost) and true or false
        end
    end
    local gmi = rawget(_G, "GetMerchantItemInfo")
    if type(gmi) == "function" then
        local ok, name, _, price, stackQty, numAvail, _, _, extendedCost = pcall(gmi, index)
        if ok then
            return safeStr(name), safeNum(price) or 0,
                max(1, floor(safeNum(stackQty) or 1)),
                safeNum(numAvail) or -1,
                (not isSecret(extendedCost) and extendedCost) and true or false
        end
    end
    return nil, 0, 1, -1, false
end

function Restock.PlanAtMerchant()
    local plan = { buys = {}, totalCost = 0, totalItems = 0, capped = false }
    if not isEnabled() then return plan end
    local st = charStore(false)
    if not st then return plan end
    local cmf = rawget(_G, "C_MerchantFrame")
    local hasInfo = type(GetMerchantItemInfo) == "function" or (type(cmf) == "table" and type(cmf.GetItemInfo) == "function")
    if type(GetMerchantNumItems) ~= "function" or not hasInfo then return plan end

    local money = (type(GetMoney) == "function" and safeNum(GetMoney())) or 0
    local maxGold = (ns.cfg and safeNum(ns.cfg.restockMaxGold)) or DEFAULT_MAX_GOLD
    local budget = min(money, max(1, floor(maxGold)) * 10000)
    local spent = 0

    local num = safeNum(GetMerchantNumItems()) or 0
    for i = 1, floor(num) do
        local link = type(GetMerchantItemLink) == "function" and safeStr(GetMerchantItemLink(i)) or nil
        local id = link and tonumber(link:match("item:(%d+)")) or nil
        local rule = id and st[id] or nil
        if rule and (safeNum(rule.target) or 0) > 0 then
            local name, price, stackQty, numAvail, extendedCost = readMerchantItem(i)
            if not extendedCost and price > 0 and (numAvail == -1 or numAvail > 0) then
                local have = bagCount(id)
                local need = floor(rule.target) - have
                if need > 0 then
                    local maxStack = (type(GetMerchantItemMaxStack) == "function" and safeNum(GetMerchantItemMaxStack(i))) or 20
                    maxStack = max(stackQty, floor(maxStack))
                    local packs = floor((need + stackQty - 1) / stackQty)
                    if numAvail > 0 then packs = min(packs, floor(numAvail)) end
                    local qty = packs * stackQty
                    local cost = packs * price
                    if spent + cost > budget then
                        local affordablePacks = floor((budget - spent) / price)
                        if affordablePacks > 0 then
                            packs = affordablePacks
                            qty = packs * stackQty
                            cost = packs * price
                            plan.capped = true
                        else
                            packs, qty, cost = 0, 0, 0
                            plan.capped = true
                        end
                    end
                    if qty > 0 then
                        spent = spent + cost
                        plan.totalCost = spent
                        plan.totalItems = plan.totalItems + qty
                        plan.buys[#plan.buys + 1] = {
                            index = i, id = id, name = safeStr(name) or rule.name,
                            qty = qty, maxStack = maxStack, cost = cost,
                        }
                    end
                end
            end
        end
    end
    return plan
end

-- The game does not say whether a purchase went through, so the bags are counted until everything arrived or it is late.
local CHECK_EVERY, CHECK_TIMES = 0.5, 6
local function report(orders, left)
    local got, cost, short = 0, 0, 0
    for _, o in ipairs(orders) do
        local came = min(o.qty, max(0, bagCount(o.id) - o.before))
        got, short = got + came, short + o.qty - came
        cost = cost + floor(o.cost * came / o.qty + 0.5)
    end
    if short > 0 and left > 0 and C_Timer and C_Timer.After then
        C_Timer.After(CHECK_EVERY, function() report(orders, left - 1) end)
        return
    end
    if type(ns.Print) ~= "function" then return end
    if got > 0 then
        ns.Print(format(ns.Text("restockDone"), got, (ns.Money and ns.Money(cost)) or tostring(cost)))
    end
    if short > 0 then ns.Print(format(ns.Text("restockShort"), short)) end
end

function Restock.RunAtMerchant()
    if not isEnabled() then return 0, 0 end
    if InCombatLockdown and InCombatLockdown() then return 0, 0 end
    if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then return 0, 0 end
    if type(BuyMerchantItem) ~= "function" then return 0, 0 end

    local plan = Restock.PlanAtMerchant()
    if #plan.buys == 0 then return 0, 0 end

    local boughtItems, boughtCost = 0, 0
    local orders, byID = {}, {}
    for _, b in ipairs(plan.buys) do
        local o = byID[b.id]
        if not o then
            o = { id = b.id, before = bagCount(b.id), qty = 0, cost = 0 }
            byID[b.id], orders[#orders + 1] = o, o
        end
        o.qty, o.cost = o.qty + b.qty, o.cost + b.cost
    end
    for _, b in ipairs(plan.buys) do
        local rem = b.qty
        while rem > 0 do
            local batch = min(rem, b.maxStack)
            pcall(BuyMerchantItem, b.index, batch)
            rem = rem - batch
        end
        boughtItems = boughtItems + b.qty
        boughtCost = boughtCost + b.cost
    end

    report(orders, CHECK_TIMES)
    return boughtItems, boughtCost
end

local function closeMenu()
    if restockMenu then restockMenu:Hide() end
end

local function toggleMenu()
    if restockMenu and restockMenu:IsShown() then restockMenu:Hide(); return end
    if not restockBtn or type(CreateFrame) ~= "function" then return end
    if not restockMenu then
        local m = CreateFrame("Frame", nil, restockBtn, "BackdropTemplate")
        m:SetWidth(236)
        m:SetPoint("TOPRIGHT", restockBtn.holder or restockBtn, "BOTTOMRIGHT", 0, -2)
        m:SetFrameStrata("DIALOG")
        if m.SetBackdrop then
            pcall(m.SetBackdrop, m, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
            pcall(m.SetBackdropColor, m, 0.07, 0.09, 0.12, 0.96)
            pcall(m.SetBackdropBorderColor, m, 0.25, 0.36, 0.46, 0.96)
        end
        m.rows = {}
        restockMenu = m
    end
    for _, r in ipairs(restockMenu.rows) do r:Hide() end
    local list = Restock.ListTargets()
    if #list == 0 then
        local row = restockMenu.rows[1]
        if not row then
            row = restockMenu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row:SetPoint("TOPLEFT", 10, -10)
            row:SetPoint("TOPRIGHT", -10, -10)
            restockMenu.rows[1] = row
        end
        row:SetText(ns.Text("restockEmpty"))
        row:SetTextColor(0.65, 0.72, 0.78)
        row:Show()
        restockMenu:SetHeight(48)
    else
        local shown = min(8, #list)
        for i = 1, shown do
            local item = list[i]
            local row = restockMenu.rows[i]
            if not row or type(row.SetScript) ~= "function" then
                row = CreateFrame("Button", nil, restockMenu)
                row:SetHeight(20)
                row:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 22)
                row:SetPoint("TOPRIGHT", -8, -8 - (i - 1) * 22)
                local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                fs:SetPoint("LEFT", 2, 0)
                fs:SetPoint("RIGHT", -2, 0)
                if fs.SetJustifyH then fs:SetJustifyH("LEFT") end
                row.fs = fs
                restockMenu.rows[i] = row
            end
            row.fs:SetText(format("%s × %d (%s)", item.name, item.target, ns.Text("restockClickDel")))
            row.fs:SetTextColor(0.92, 0.95, 0.97)
            row:SetScript("OnClick", function()
                Restock.RemoveTarget(item.id)
                restockMenu:Hide()
                toggleMenu()
            end)
            row:Show()
        end
        restockMenu:SetHeight(16 + shown * 22)
    end
    restockMenu:Show()
end

function Restock.RefreshUI()
    local mf = rawget(_G, "MerchantFrame")
    if not isEnabled() or not (mf and type(mf.IsShown) == "function" and mf:IsShown()) then
        if restockBtn then
            if restockBtn.SetDockedShown then restockBtn:SetDockedShown(false) else restockBtn:Hide() end
        end
        closeMenu()
        return
    end
    if not restockBtn and type(CreateFrame) == "function" then
        local b, holder
        if ns.UI and type(ns.UI.BlizzardButton) == "function" then
            b, holder = ns.UI.BlizzardButton(mf, ns.Text("restockBtn"), 102, toggleMenu, "Interface\\Icons\\INV_Potion_54")
            holder:ClearAllPoints()
            holder:SetPoint("BOTTOMRIGHT", mf, "TOPRIGHT", -2, 2)
            holder:SetFrameLevel(((mf.GetFrameLevel and mf:GetFrameLevel()) or 1) + 5)
        else
            b = (ns.UI and ns.UI.Button) and ns.UI.Button(mf, ns.Text("restockBtn"), 84, toggleMenu)
                or CreateFrame("Button", nil, mf)
            b:SetSize(84, 24)
            b:SetPoint("BOTTOMRIGHT", mf, "TOPRIGHT", -2, 2)
        end
        if b.SetMotionScriptsWhileDisabled then pcall(b.SetMotionScriptsWhileDisabled, b, true) end
        if b.HookScript then
            b:HookScript("OnEnter", function(self)
                if not GameTooltip then return end
                local list = Restock.ListTargets()
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                local accent = ns.UI and ns.UI.Theme and ns.UI.Theme.accent or { 0.94, 0.72, 0.42 }
                GameTooltip:SetText(ns.Text("restockBtn"), accent[1], accent[2], accent[3])
                GameTooltip:AddLine(ns.Text("restockTip"), 0.92, 0.95, 0.97, true)
                if #list == 0 then
                    GameTooltip:AddLine(ns.Text("restockEmpty"), 0.65, 0.72, 0.78, true)
                end
                if GameTooltip.AddDoubleLine then GameTooltip:AddDoubleLine(" ", "BayzUI - Bags", 0, 0, 0, 0.5, 0.5, 0.5) end
                GameTooltip:Show()
                if _G.BayzUITooltipTagSizer and _G.BayzUITooltipTagSizer.Refit then
                    pcall(_G.BayzUITooltipTagSizer.Refit, GameTooltip)
                end
            end)
            b:HookScript("OnLeave", function(self)
                if GameTooltip and (not GameTooltip.IsOwned or GameTooltip:IsOwned(self)) then GameTooltip:Hide() end
            end)
        end
        restockBtn = b
    end
    if restockBtn then
        if restockBtn.SetDockedShown then restockBtn:SetDockedShown(true) else restockBtn:Show() end
    end
end

function Restock.OnMerchantShow()
    Restock.RefreshUI()
    Restock.RunAtMerchant()
end

function Restock.OnMerchantClosed()
    closeMenu()
    if restockBtn then
        if restockBtn.SetDockedShown then restockBtn:SetDockedShown(false) else restockBtn:Hide() end
    end
end

if type(hooksecurefunc) == "function" and type(rawget(_G, "MerchantItemButton_OnModifiedClick")) == "function" then
    pcall(hooksecurefunc, "MerchantItemButton_OnModifiedClick", function(self, button)
        if not isEnabled() or button ~= "RightButton" then return end
        if not (type(IsAltKeyDown) == "function" and IsAltKeyDown()) then return end
        local mf = rawget(_G, "MerchantFrame")
        if mf and mf.selectedTab and mf.selectedTab ~= 1 then return end
        local idx = self and type(self.GetID) == "function" and safeNum(self:GetID()) or nil
        if not idx then return end
        local link = type(GetMerchantItemLink) == "function" and safeStr(GetMerchantItemLink(idx)) or nil
        local id = link and tonumber(link:match("item:(%d+)")) or nil
        local name = (readMerchantItem(idx)) or nil
        if not id then return end
        local st = charStore(false)
        local cur = st and st[id] and safeNum(st[id].target) or 0
        local nextQty = cur > 0 and (cur + 20) or 20
        Restock.SetTarget(id, nextQty, name)
        if type(ns.Print) == "function" then
            ns.Print(format("%s: %s × %d", ns.Text("restockBtn"), name or ("#" .. id), nextQty))
        end
    end)
end
