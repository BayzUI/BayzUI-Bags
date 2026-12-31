local _, ns = ...
local ipairs, pairs, pcall, tonumber, type = ipairs, pairs, pcall, tonumber, type
local floor, min, max, sort = math.floor, math.min, math.max, table.sort

local QuickJunk = {}
ns.QuickJunk = QuickJunk

local MAX_CELLS = 5
local PROTECTED_IDS = { [6948] = true }
local ACCENT = { 0.827, 0.580, 0.325 }
local barFrame
local dismissedAtFree
local lastFreeSlots

local function styleOutline(fs, size)
    if not fs then return end
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.Text) == "function" then
        pcall(look.Text, fs, "outline", size and { height = size } or nil)
    elseif ns.UI and type(ns.UI.ApplyFont) == "function" then
        ns.UI.ApplyFont(fs, "outline", size)
    end
end

local function tr(ko, en)
    if type(ns.Lang) == "function" then return ns.Lang(ko, en) end
    return (GetLocale and GetLocale() == "koKR") and ko or en
end

local function shortCoin(copper)
    copper = floor(tonumber(copper) or 0)
    if copper <= 0 then return "0c" end
    local g = floor(copper / 10000)
    local s = floor(copper / 100) % 100
    local c = copper % 100
    if g > 0 then
        return s > 0 and string.format("%dg %ds", g, s) or string.format("%dg", g)
    elseif s > 0 then
        return string.format("%ds", s)
    end
    return string.format("%dc", c)
end
QuickJunk.ShortCoin = shortCoin

function QuickJunk.IsExcluded(itemID)
    itemID = tonumber(itemID)
    if not itemID then return true end
    if PROTECTED_IDS[itemID] then return true end
    if ns.Locks and ns.Locks.IsLocked and ns.Locks.IsLocked(itemID) then return true end
    local ex = ns.db and ns.db.quickJunkExcluded
    return type(ex) == "table" and ex[itemID] == true
end

function QuickJunk.Exclude(itemID)
    itemID = tonumber(itemID)
    if not itemID or not ns.db then return end
    ns.db.quickJunkExcluded = type(ns.db.quickJunkExcluded) == "table" and ns.db.quickJunkExcluded or {}
    ns.db.quickJunkExcluded[itemID] = true
    local name = (ns.API and ns.API.Info and ns.API.Info(itemID)) or ("#" .. itemID)
    if ns.Print then
        ns.Print(tr(
            string.format("빠른 삭제 목록에서 영구 제외: %s", tostring(name)),
            string.format("Excluded from quick-delete list: %s", tostring(name))))
    end
    QuickJunk.Refresh()
end

function QuickJunk.ClearExclusions()
    if ns.db then ns.db.quickJunkExcluded = {} end
    QuickJunk.Refresh()
end

function QuickJunk.FreeRegularSlots()
    if not (C_Container and C_Container.GetContainerNumFreeSlots) then return 99 end
    local free = 0
    for bag = 0, 4 do
        local ok, n, bagType = pcall(C_Container.GetContainerNumFreeSlots, bag)
        if ok and type(n) == "number" and (bagType == 0 or bagType == nil) then
            free = free + n
        end
    end
    return free
end

function QuickJunk.Scan(limit, maxQuality)
    limit = limit or MAX_CELLS
    maxQuality = min(1, max(0, tonumber(maxQuality) or 0))
    local freeRegular = QuickJunk.FreeRegularSlots()
    local list = {}
    if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then
        return list, freeRegular
    end
    local getInfo = (C_Item and C_Item.GetItemInfo) or (type(_G.GetItemInfo) == "function" and _G.GetItemInfo)
    for bag = 0, 4 do
        local okN, slots = pcall(C_Container.GetContainerNumSlots, bag)
        if okN and type(slots) == "number" then
            for slot = 1, slots do
                local okI, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
                if okI and type(info) == "table" and info.itemID and not info.isLocked and not info.isBound then
                    local id = tonumber(info.itemID)
                    local q = tonumber(info.quality)
                    if id and q and q <= maxQuality and not QuickJunk.IsExcluded(id) then
                        local sell, classID
                        if ns.API and ns.API.Info then
                            local _, _, _, _, _, _, _, _, _, _, vnd, cid = ns.API.Info(info.hyperlink or id)
                            sell, classID = tonumber(vnd), tonumber(cid)
                        end
                        if (sell == nil or classID == nil) and getInfo then
                            local okG, _, _, _, _, _, _, _, _, _, _, vnd, cid = pcall(getInfo, info.hyperlink or id)
                            if okG then
                                sell = sell or tonumber(vnd)
                                classID = classID or tonumber(cid)
                            end
                        end
                        -- no price or kind yet: the item is not loaded and may be worth keeping
                        if sell and classID and classID ~= 12 then
                            local count = tonumber(info.stackCount) or 1
                            list[#list + 1] = {
                                bag = bag,
                                slot = slot,
                                id = id,
                                link = info.hyperlink,
                                icon = info.iconFileID,
                                quality = q,
                                count = count,
                                value = sell * count,
                            }
                        end
                    end
                end
            end
        end
    end
    sort(list, function(a, b)
        if a.value ~= b.value then return a.value < b.value end
        if a.quality ~= b.quality then return a.quality < b.quality end
        return a.id < b.id
    end)
    while #list > limit do list[#list] = nil end
    return list, freeRegular
end

function QuickJunk.DestroyCandidate(entry)
    if type(entry) ~= "table" then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    if entry.quality and entry.quality > 1 then return false end
    if QuickJunk.IsExcluded(entry.id) then return false end
    if not (C_Container and C_Container.GetContainerItemInfo and C_Container.PickupContainerItem and DeleteCursorItem) then
        return false
    end
    local ok, live = pcall(C_Container.GetContainerItemInfo, entry.bag, entry.slot)
    if not (ok and type(live) == "table" and tonumber(live.itemID) == entry.id and not live.isLocked) then
        QuickJunk.Refresh()
        return false
    end
    if CursorHasItem and CursorHasItem() then return false end
    pcall(C_Container.PickupContainerItem, entry.bag, entry.slot)
    if CursorHasItem and CursorHasItem() then
        pcall(DeleteCursorItem)
        return true
    end
    return false
end

local function buildBar()
    if barFrame then return barFrame end
    local UI = ns.UI
    local look = rawget(_G, "BayzUILook")
    local f = CreateFrame("Frame", "BayzUIBagsQuickJunkBar", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(256, 82)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not (InCombatLockdown and InCombatLockdown()) then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint(1)
        if ns.cfg then ns.cfg.quickJunkPoint = { p, rp, x, y } end
    end)

    if UI and UI.Surface then UI.Surface(f, 0.071, 0.094, 0.122, 0.96) end
    if ns.Skin and ns.Skin.Window then
        pcall(ns.Skin.Window, f)
    elseif type(look) == "table" and type(look.Panel) == "function" then
        pcall(look.Panel, f, "window")
        if type(look.WindowRim) == "function" then pcall(look.WindowRim, f, ACCENT) end
    else
        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.06, 0.08, 0.13, 0.94)
    end

    local headBg = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    headBg:SetPoint("TOPLEFT", 1, -1)
    headBg:SetPoint("TOPRIGHT", -1, -1)
    headBg:SetHeight(22)
    headBg:SetColorTexture(0.114, 0.157, 0.192, 0.92)
    local topRule = f:CreateTexture(nil, "ARTWORK")
    topRule:SetPoint("TOPLEFT", 1, -22)
    topRule:SetPoint("TOPRIGHT", -1, -22)
    topRule:SetHeight(2)
    topRule:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.95)
    if ns.Skin and ns.Skin.Header then pcall(ns.Skin.Header, f, topRule, headBg) end

    local closeBtn
    if UI and UI.CloseButton then
        closeBtn = UI.CloseButton(f, function()
            dismissedAtFree = lastFreeSlots or 0
            f:Hide()
        end)
        closeBtn:ClearAllPoints()
        closeBtn:SetPoint("TOPRIGHT", -4, -3)
        closeBtn:SetSize(16, 16)
    else
        closeBtn = CreateFrame("Button", nil, f)
        closeBtn:SetSize(16, 16)
        closeBtn:SetPoint("TOPRIGHT", -4, -3)
        closeBtn.text = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        closeBtn.text:SetPoint("CENTER")
        closeBtn.text:SetText("X")
        closeBtn.text:SetTextColor(0.95, 0.72, 0.68)
        closeBtn:SetScript("OnClick", function()
            dismissedAtFree = lastFreeSlots or 0
            f:Hide()
        end)
    end
    closeBtn:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tr("잠시 숨기기", "Hide for now"), 1, 1, 1)
        GameTooltip:AddLine(tr("가방 빈 칸이 더 줄어들면 다시 나타납니다.", "Reappears automatically if free slots drop further."), 0.72, 0.80, 0.86, true)
        GameTooltip:Show()
    end)
    closeBtn:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f.closeBtn = closeBtn

    f.header = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.header:SetPoint("TOPLEFT", 8, -5)
    f.header:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    f.header:SetJustifyH("LEFT")
    if f.header.SetWordWrap then f.header:SetWordWrap(false) end
    f.header:SetTextColor(0.96, 0.82, 0.48)
    styleOutline(f.header, 11)

    f.cells = {}
    for i = 1, MAX_CELLS do
        local btn = CreateFrame("Button", nil, f)
        btn:SetSize(42, 52)
        btn:SetPoint("TOPLEFT", 8 + (i - 1) * 48, -26)
        btn:RegisterForClicks("LeftButtonUp", "MiddleButtonUp")

        btn.border = btn:CreateTexture(nil, "BACKGROUND")
        btn.border:SetSize(36, 36)
        btn.border:SetPoint("TOP", 0, 0)
        btn.border:SetColorTexture(0.24, 0.34, 0.42, 0.95)

        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        btn.icon:SetSize(34, 34)
        btn.icon:SetPoint("CENTER", btn.border, "CENTER", 0, 0)
        btn.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

        btn.hover = btn:CreateTexture(nil, "OVERLAY")
        btn.hover:SetAllPoints(btn.icon)
        btn.hover:SetColorTexture(1, 0.86, 0.52, 0.24)
        btn.hover:Hide()

        btn.count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        btn.count:SetPoint("BOTTOMRIGHT", btn.icon, "BOTTOMRIGHT", -1, 1)
        btn.count:SetTextColor(1, 1, 1)
        styleOutline(btn.count, 11)

        btn.price = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        btn.price:SetPoint("TOP", btn.border, "BOTTOM", 0, -2)
        btn.price:SetTextColor(0.95, 0.86, 0.58)
        styleOutline(btn.price, 10)

        btn:SetScript("OnEnter", function(self)
            if self.hover then self.hover:Show() end
            if self.border then self.border:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1) end
            local e = self._entry
            if not e then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            if e.bag and e.slot and GameTooltip.SetBagItem then
                pcall(GameTooltip.SetBagItem, GameTooltip, e.bag, e.slot)
            elseif e.id and GameTooltip.SetItemByID then
                pcall(GameTooltip.SetItemByID, GameTooltip, e.id)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(tr("Ctrl+좌클릭: 즉시 파괴", "Ctrl+Left-Click: Destroy stack"), 1, 0.45, 0.35)
            GameTooltip:AddLine(tr("휠클릭: 목록에서 영구 제외", "Middle-Click: Permanently exclude"), 0.72, 0.84, 0.95)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function(self)
            if self.hover then self.hover:Hide() end
            local e = self._entry
            local q = e and e.quality
            if self.border then
                if q == 0 then self.border:SetColorTexture(0.48, 0.50, 0.54, 0.95)
                else self.border:SetColorTexture(0.28, 0.38, 0.46, 0.95) end
            end
            GameTooltip:Hide()
        end)
        btn:SetScript("OnClick", function(self, mouseBtn)
            local e = self._entry
            if not e then return end
            if mouseBtn == "MiddleButton" then
                QuickJunk.Exclude(e.id)
            elseif mouseBtn == "LeftButton" and IsControlKeyDown and IsControlKeyDown() then
                QuickJunk.DestroyCandidate(e)
            end
        end)
        f.cells[i] = btn
    end

    local saved = ns.cfg and ns.cfg.quickJunkPoint
    if type(saved) == "table" and saved[1] and saved[2] and tonumber(saved[3]) and tonumber(saved[4]) then
        f:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 145)
    end
    f:Hide()
    barFrame = f
    return f
end

function QuickJunk.Refresh()
    if not (ns.cfg and ns.cfg.quickJunkBar) or (InCombatLockdown and InCombatLockdown()) then
        if barFrame then barFrame:Hide() end
        return false
    end
    local threshold = tonumber(ns.cfg.quickJunkThreshold) or 5
    local maxQ = tonumber(ns.cfg.quickJunkMaxQuality) or 0
    local list, free = QuickJunk.Scan(MAX_CELLS, maxQ)
    lastFreeSlots = free
    if free > threshold or #list == 0 then
        dismissedAtFree = nil
        if barFrame then barFrame:Hide() end
        return false
    end
    if dismissedAtFree ~= nil and free >= dismissedAtFree then
        if barFrame then barFrame:Hide() end
        return false
    end
    dismissedAtFree = nil
    local f = buildBar()
    f.header:SetText(tr(
        string.format("빈 칸 %d · 최저가 잡템 (Ctrl+클릭)", free),
        string.format("%d free · Cheapest junk (Ctrl+Click)", free)))
    local shown = #list
    f:SetWidth(max(216, 16 + shown * 48 - 6))
    for i = 1, MAX_CELLS do
        local btn = f.cells[i]
        local e = list[i]
        btn._entry = e
        if e then
            btn.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            if btn.border then
                if e.quality == 0 then btn.border:SetColorTexture(0.48, 0.50, 0.54, 0.95)
                else btn.border:SetColorTexture(0.28, 0.38, 0.46, 0.95) end
            end
            btn.count:SetText(e.count > 1 and tostring(e.count) or "")
            btn.price:SetText(shortCoin(e.value))
            btn:Show()
        else
            btn:Hide()
        end
    end
    f:Show()
    return true
end

local watcher = CreateFrame("Frame")
for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
    pcall(watcher.RegisterEvent, watcher, ev)
end
watcher:SetScript("OnEvent", function(_, ev)
    if ev == "PLAYER_REGEN_DISABLED" then
        if barFrame then barFrame:Hide() end
    else
        QuickJunk.Refresh()
    end
end)
