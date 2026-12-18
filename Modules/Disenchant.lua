local _, ns = ...
local API = ns.API
local DISENCHANT = 13262

local overlay, targetVisual
local pending, scanning = {}, false
local driver = CreateFrame("Frame")

local function altOnly()
    return (IsAltKeyDown and IsAltKeyDown())
        and not (IsShiftKeyDown and IsShiftKeyDown())
        and not (IsControlKeyDown and IsControlKeyDown())
end

local function knowsDisenchant()
    local fn = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsPlayerSpell or IsSpellKnown
    if type(fn) ~= "function" then return false end
    local ok, known = pcall(fn, DISENCHANT)
    return ok and known == true
end

local function previewActive()
    local f = ns.window
    if not (f and f:IsShown()) then return false end
    if ns.mode ~= "bags" or ns.storage ~= "bags" or ns.selected ~= ns.player then return false end
    if not altOnly() or API.InCombat() or ns.HandoverOpen() then return false end
    if API.CursorBusy() or (SpellIsTargeting and SpellIsTargeting()) then return false end
    return knowsDisenchant()
end

local function cannotDisenchant(bag, slot)
    local text = ITEM_DISENCHANT_NOT_DISENCHANTABLE
    if type(text) ~= "string" or text == "" or not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then
        return false
    end
    local ok, info = pcall(C_TooltipInfo.GetBagItem, bag, slot)
    if not ok or type(info) ~= "table" then return false end
    for _, line in ipairs(info.lines or {}) do
        local value = type(line) == "table" and line.leftText or nil
        if issecretvalue and issecretvalue(value) then return true end
        if type(value) == "string" and value:find(text, 1, true) then return true end
    end
    return false
end

local function eligibleEntry(e)
    if type(e) ~= "table" or e.empty or e.locked then return nil end
    if (e.count or 0) ~= 1 or not e.id or ns.Locks.IsLocked(e.id, ns.player) then return nil end
    local cls, q = tonumber(e.classID), tonumber(e.quality)
    if (cls ~= 2 and cls ~= 4) or not q or q < 2 or q > 4 then return nil end
    local src = e.sources and e.sources[1] or e
    if not (src and type(src.bag) == "number" and type(src.slot) == "number" and API.IsPlayerBag(src.bag)) then
        return nil
    end
    return src
end

local function markExtract(b, on)
    on = on and true or false
    if (b.extractLit == true) == on then return end
    if on and not b.extractRim then
        local r, g, blue = 0.96, 0.45, 0.71
        local function side(start, finish, x, y, vertical)
            local t = b:CreateTexture(nil, "OVERLAY", nil, 4)
            t:SetColorTexture(r, g, blue, 1)
            t:SetPoint(start, b.icon, start, x, y)
            t:SetPoint(finish, b.icon, finish, vertical and x or -x, vertical and -y or y)
            if vertical then t:SetWidth(2) else t:SetHeight(2) end
            return t
        end
        b.extractRim = {
            side("TOPLEFT", "TOPRIGHT", -1, 1, false),
            side("BOTTOMLEFT", "BOTTOMRIGHT", -1, -1, false),
            side("TOPLEFT", "BOTTOMLEFT", -1, 1, true),
            side("TOPRIGHT", "BOTTOMRIGHT", 1, 1, true),
        }
    end
    b.extractLit = on
    if b.extractRim then
        for _, t in ipairs(b.extractRim) do t:SetShown(on) end
    end
end

local function clearOverlayAttributes(btn)
    if not btn or API.InCombat() then return end
    btn:SetAttribute("alt-type1", nil)
    btn:SetAttribute("alt-spell1", nil)
    btn:SetAttribute("alt-target-bag1", nil)
    btn:SetAttribute("alt-target-slot1", nil)
end

local function hideOverlay()
    targetVisual = nil
    if overlay then
        clearOverlayAttributes(overlay)
        if not API.InCombat() then overlay:Hide() end
    end
end

local function showDisenchantTooltip(btn, visual)
    local e = visual and visual.entry
    local src = e and eligibleEntry(e)
    if not src then return end
    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    ns.HoldTooltipTag(GameTooltip)
    GameTooltip:SetBagItem(src.bag, src.slot)
    ns.AddTooltipInfo(GameTooltip, e.id)
    GameTooltip:AddLine(
        ns.Lang("Alt + 왼쪽 클릭  ·  마력 추출 (장비 소멸)", "Alt + left click  ·  Disenchant (destroys item)"),
        1, .64, .26, true
    )
    ns.ReleaseTooltipTag(GameTooltip)
    GameTooltip:Show()
end

local function ensureOverlay()
    if overlay ~= nil then return overlay or nil end
    if API.InCombat() or not ns.content then return nil end
    local ok, btn = pcall(CreateFrame, "Button", "BayzUIBagsDisenchantButton", ns.content, "InsecureActionButtonTemplate")
    if not ok or not btn then
        overlay = false
        return nil
    end
    btn:RegisterForClicks("LeftButtonUp")
    btn:SetAttribute("useOnKeyDown", false)
    btn:Hide()
    btn:HookScript("PreClick", function(self, mouse)
        if mouse ~= "LeftButton" or not previewActive() or not targetVisual or not targetVisual.extractLit then
            clearOverlayAttributes(self)
            return
        end
        local e = targetVisual.entry
        local src = e and eligibleEntry(e)
        local live = src and API.Item(src.bag, src.slot)
        if not (src and live and live.id == e.id and (live.count or 0) == 1 and not live.locked and not cannotDisenchant(src.bag, src.slot)) then
            clearOverlayAttributes(self)
            ns.Print(ns.Lang("마력 추출 불가 · 장비 종류와 잠금을 확인하세요.", "Cannot disenchant this slot. Check the item and lock."))
            return
        end
        self:SetAttribute("alt-type1", "spell")
        self:SetAttribute("alt-spell1", DISENCHANT)
        self:SetAttribute("alt-target-bag1", src.bag)
        self:SetAttribute("alt-target-slot1", src.slot)
    end)
    btn:HookScript("PostClick", function(self)
        clearOverlayAttributes(self)
    end)
    btn:SetScript("OnEnter", function(self)
        if targetVisual and targetVisual.extractLit and previewActive() then
            showDisenchantTooltip(self, targetVisual)
        else
            hideOverlay()
        end
    end)
    btn:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if not (targetVisual and targetVisual:IsMouseOver()) then
            hideOverlay()
        end
    end)
    overlay = btn
    return btn
end

local function attachOverlay(visual)
    if not (visual and visual:IsShown() and visual.extractLit and previewActive()) then
        if targetVisual == visual then hideOverlay() end
        return
    end
    local btn = ensureOverlay()
    if not btn then return end
    targetVisual = visual
    btn:ClearAllPoints()
    btn:SetAllPoints(visual)
    btn:SetFrameLevel(visual:GetFrameLevel() + 8)
    btn:Show()
    showDisenchantTooltip(btn, visual)
end

local function hookVisual(b)
    if b.disenchantHooked then return end
    b.disenchantHooked = true
    b:HookScript("OnEnter", function(self)
        if self.extractLit and previewActive() then attachOverlay(self) end
    end)
    if b.secure and not b.secure.disenchantHooked then
        b.secure.disenchantHooked = true
        b.secure:HookScript("OnEnter", function(self)
            local vis = ns.slotVisual and ns.slotVisual[self]
            if vis and vis.extractLit and previewActive() then attachOverlay(vis) end
        end)
    end
end

local function clearAllHighlights()
    pending = {}
    scanning = false
    driver:SetScript("OnUpdate", nil)
    hideOverlay()
    for _, b in ipairs(ns.itemButtons or {}) do
        if b.extractLit then markExtract(b, false) end
    end
end

local function stepScan()
    if not previewActive() then
        clearAllHighlights()
        return
    end
    for _ = 1, 4 do
        local b = next(pending)
        if not b then
            scanning = false
            driver:SetScript("OnUpdate", nil)
            return
        end
        pending[b] = nil
        if b:IsShown() and b.entry then
            hookVisual(b)
            local src = eligibleEntry(b.entry)
            local live = src and API.Item(src.bag, src.slot)
            local ok = src and live and live.id == b.entry.id and (live.count or 0) == 1
                and not live.locked and not cannotDisenchant(src.bag, src.slot)
            markExtract(b, ok)
            if ok and ((b.IsMouseOver and b:IsMouseOver()) or (b.secure and b.secure.IsMouseOver and b.secure:IsMouseOver())) then
                attachOverlay(b)
            elseif not ok and targetVisual == b then
                hideOverlay()
            end
        else
            markExtract(b, false)
        end
    end
end

local windowHooked = false
function ns.RefreshDisenchant()
    if ns.window and not windowHooked then
        windowHooked = true
        ns.window:HookScript("OnHide", clearAllHighlights)
    end
    if not previewActive() then
        clearAllHighlights()
        return
    end
    pending = {}
    for _, b in ipairs(ns.itemButtons or {}) do
        if b:IsShown() and b.entry and eligibleEntry(b.entry) then
            hookVisual(b)
            pending[b] = true
        else
            markExtract(b, false)
            if targetVisual == b then hideOverlay() end
        end
    end
    if next(pending) then
        scanning = true
        driver:SetScript("OnUpdate", stepScan)
        stepScan()
    else
        scanning = false
        driver:SetScript("OnUpdate", nil)
        hideOverlay()
    end
end

for _, ev in ipairs({
    "MODIFIER_STATE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
    "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MAIL_SHOW", "MAIL_CLOSED",
    "TRADE_SHOW", "TRADE_CLOSED", "CURRENT_SPELL_CAST_CHANGED",
}) do
    pcall(driver.RegisterEvent, driver, ev)
end
driver:SetScript("OnEvent", function(_, ev)
    if ev == "PLAYER_REGEN_DISABLED" then
        clearAllHighlights()
        return
    end
    if ns.window and ns.window:IsShown() then
        ns.RefreshDisenchant()
    elseif scanning or targetVisual then
        clearAllHighlights()
    end
end)
