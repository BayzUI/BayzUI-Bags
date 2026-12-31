local _, ns = ...

if not (_G.BayzUITooltipTagSizer and (tonumber(_G.BayzUITooltipTagSizer.version) or 0) >= 4) then
    local sizer = {}
    sizer.version = 4
    _G.BayzUITooltipTagSizer = sizer
    local smallFont
    local original = setmetatable({}, { __mode = "k" })
    local function tagFont()
        if not smallFont and CreateFont then
            smallFont = _G.BayzUITooltipTagFont or CreateFont("BayzUITooltipTagFont")
            smallFont:CopyFontObject(GameTooltipTextSmall or GameTooltipText)
            local path, _, flags = smallFont:GetFont()
            if path then smallFont:SetFont(path, 8, flags) end
        end
        return smallFont
    end
    local function isTag(text)
        if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return false end
        return text:find("^BayzUI %- ") ~= nil
    end

    local function setSize(fs, font)
        if not (font and font.GetFont and fs.SetFont) then return end
        local path, size, flags = font:GetFont()
        if path and size then fs:SetFont(path, size, flags or "") end
    end
    local function fit(fs, tag)
        if not fs then return end
        if tag then
            if not original[fs] then original[fs] = fs:GetFontObject() or GameTooltipText end
            if tagFont() then
                fs:SetFontObject(smallFont)
                setSize(fs, smallFont)
            end
            fs:SetTextColor(0.5, 0.5, 0.5)
        elseif original[fs] then
            fs:SetFontObject(original[fs])
            setSize(fs, original[fs])
            original[fs] = nil
        end
    end
    function sizer.Refit(tip)
        local name = tip and tip.GetName and tip:GetName()
        if type(name) ~= "string" then return end
        local ok, count = pcall(tip.NumLines, tip)
        if not ok or type(count) ~= "number" or (issecretvalue and issecretvalue(count)) then return end
        for i = 1, count do
            local right = _G[name .. "TextRight" .. i]
            if right then fit(right, isTag(right:GetText())) end

            local left = _G[name .. "TextLeft" .. i]
            if left then fit(left, i > 1 and isTag(left:GetText())) end
        end
    end
    local function restore(tip)
        local name = tip and tip.GetName and tip:GetName()
        if type(name) ~= "string" then return end
        local rightPrefix, leftPrefix = name .. "TextRight", name .. "TextLeft"
        for fs, font in pairs(original) do
            local fsName = fs.GetName and fs:GetName()
            if type(fsName) == "string" and (fsName:find(rightPrefix, 1, true) == 1 or fsName:find(leftPrefix, 1, true) == 1) then
                fs:SetFontObject(font)
                setSize(fs, font)
                original[fs] = nil
            end
        end
    end
    for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
        if tip then
            pcall(hooksecurefunc, tip, "Show", function(self) pcall(sizer.Refit, self) end)
            pcall(tip.HookScript, tip, "OnTooltipCleared", function(self) pcall(restore, self) end)
        end
    end
end
local UI, API = ns.UI, ns.API
local items, headers, sidebar, bagButtons = {}, {}, {}, {}; ns.itemButtons = items

local itemButton, buildItemButton, buildPass

local secureSlots, holders, secureCount = {}, {}, 0

local slotVisual = setmetatable({}, { __mode = "k" }); ns.slotVisual = slotVisual
local tooltipItem = setmetatable({}, { __mode = "k" })

local TAG_TITLE = "BayzUI - Bags"
local tagDone = setmetatable({}, { __mode = "k" })
local tagPending = setmetatable({}, { __mode = "k" })
local tagHooked = setmetatable({}, { __mode = "k" })
local tagHold, tagHoldTime
local function tooltipLineCount(tip)
    if type(tip) ~= "table" or type(tip.NumLines) ~= "function" then return nil end
    local ok, n = pcall(tip.NumLines, tip)
    if not ok or (issecretvalue and issecretvalue(n)) or type(n) ~= "number" then return nil end
    return n
end
function ns.NoteTooltipLines(tip)
    if type(tip) ~= "table" then return end
    if not tagHooked[tip] and type(tip.HookScript) == "function" then
        tagHooked[tip] = true
        pcall(tip.HookScript, tip, "OnTooltipCleared", function(t) tagDone[t] = nil; tagPending[t] = nil end)
    end
    tagPending[tip] = true
end
function ns.FlushTooltipTag(tip)
    if type(tip) ~= "table" or not tagPending[tip] or tagDone[tip] then return false end
    if tagHold == tip and tagHoldTime == GetTime() then return false end
    if type(tip.AddDoubleLine) ~= "function" then return false end
    tagPending[tip] = nil
    tagDone[tip] = true
    tip:AddDoubleLine(" ", TAG_TITLE, 0, 0, 0, 0.5, 0.5, 0.5)
    return true
end
function ns.HoldTooltipTag(tip) tagHold, tagHoldTime = tip, GetTime() end
function ns.ReleaseTooltipTag(tip)
    if tagHold == tip then tagHold, tagHoldTime = nil, nil end
    return ns.FlushTooltipTag(tip)
end
local function bagHolder(bag)
    local h = holders[bag]
    if not h then
        h = CreateFrame("Frame", nil, ns.content); h:SetID(bag); h:SetAllPoints(ns.content)
        holders[bag] = h
    end
    return h
end
local function hideRegion(region)
    if type(region) == "table" and region.SetAlpha then region:SetAlpha(0) end
end

local function secureSlotStacks(tip)
    if tip ~= GameTooltip or type(tip.GetOwner) ~= "function" then return end
    local ok, owner = pcall(tip.GetOwner, tip)
    local visual = ok and type(owner) == "table" and slotVisual[owner]
    local e = visual and visual.entry
    if e and e.sources and #e.sources > 1 then
        tip:AddLine("Σ " .. e.count .. " · " .. string.format(ns.Text("stacks"), #e.sources), .65, .72, .78)
    end
end

local function secureExtras(self)
    if tooltipItem[GameTooltip] or not GameTooltip:IsOwned(self) then return end
    local visual = slotVisual[self]
    local e = visual and visual.entry
    if e and e.sources and #e.sources > 1 then
        GameTooltip:AddLine("Σ " .. e.count .. " · " .. string.format(ns.Text("stacks"), #e.sources), .65, .72, .78)
        GameTooltip:Show()
    end
end

function ns.LayoutLocked()
    local f = ns.window
    if not f or not (InCombatLockdown and InCombatLockdown()) then return false end
    if type(f.IsProtected) == "function" and f:IsProtected() then return true end

    for _, button in pairs(secureSlots) do
        if button and type(button.IsProtected) == "function" and button:IsProtected() then return true end
    end
    return false
end
-- The game's bag button hands the bank's type to UseContainerItem even with the bank closed. Once that value is
-- tainted, every "use" from a bag is refused until a reload. While it is, a right click on a slot goes through the
-- game's own action button, which uses the item by bag and slot and never reads the bank.
-- (Its secure click works out of combat only, so in combat the slot keeps its normal click.)
do
    local guard, target
    local driver = CreateFrame("Frame")
    local function bankTypeTainted()
        local bank = _G.BankFrame
        local panel = type(bank) == "table" and bank.BankPanel
        if type(panel) ~= "table" or type(issecurevariable) ~= "function" then return false end
        local ok, secure = pcall(issecurevariable, panel, "bankType")
        return ok and secure == false
    end
    local function modified()
        return (IsAltKeyDown and IsAltKeyDown()) or (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown())
    end
    local function place(slot)
        local parent = slot:GetParent()
        return parent and parent:GetID(), slot:GetID()
    end
    local function wanted(slot)
        if API.InCombat() or modified() or API.CursorBusy() or not API.UsableSnapshot() or ns.HandoverOpen() then return false end
        local guild = _G.GuildBankFrame
        if type(guild) == "table" and guild:IsShown() then return false end
        if not bankTypeTainted() then return false end
        local bag, index = place(slot)
        if type(bag) ~= "number" or bag < 0 or not API.IsPlayerBag(bag) then return false end
        local item = API.Item(bag, index)
        if not item or not item.id then return false end
        local equippable = C_Item and C_Item.IsEquippableItem
        return not (type(equippable) == "function" and equippable(item.id))
    end
    local function release()
        target = nil
        if guard then guard:Hide() end
    end
    local function build()
        if guard ~= nil then return guard or nil end
        local ok, b = pcall(CreateFrame, "Button", "BayzUIBagsUseButton", ns.content, "InsecureActionButtonTemplate")
        if not ok or not b or type(b.SetPassThroughButtons) ~= "function" or type(b.SetPropagateMouseMotion) ~= "function" then
            guard = false
            return nil
        end
        b:Hide()
        b:RegisterForClicks("RightButtonUp")
        b:SetPassThroughButtons("LeftButton", "MiddleButton", "Button4", "Button5")
        b:SetPropagateMouseMotion(true)
        b:SetAttribute("useOnKeyDown", false)
        b:SetAttribute("type2", "item")
        b:HookScript("PreClick", function(self)
            local bag, index
            if target and wanted(target) then bag, index = place(target) end
            self:SetAttribute("item2", bag and (bag .. " " .. index) or nil)
        end)
        b:SetScript("OnLeave", function() if not (target and target:IsMouseOver()) then release() end end)
        guard = b
        return b
    end
    function ns.GuardUse(slot)
        if not wanted(slot) then
            if target == slot then release() end
            return
        end
        local b = build()
        if not b then return end
        target = slot
        b:ClearAllPoints(); b:SetAllPoints(slot)
        b:SetFrameLevel(slot:GetFrameLevel() + 1)
        b:Show()
    end
    function ns.HookUseGuard(slot)
        slot:HookScript("OnEnter", ns.GuardUse)
        slot:HookScript("OnLeave", function(self) if target == self and not self:IsMouseOver() then release() end end)
        slot:HookScript("OnHide", function(self) if target == self then release() end end)
    end
    for _, ev in ipairs({ "MODIFIER_STATE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "CURSOR_CHANGED",
        "MERCHANT_SHOW", "MERCHANT_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
        "MAIL_SHOW", "MAIL_CLOSED", "TRADE_SHOW", "TRADE_CLOSED" }) do
        pcall(driver.RegisterEvent, driver, ev)
    end
    driver:SetScript("OnEvent", function(_, ev)
        if ev == "PLAYER_REGEN_DISABLED" then return release() end
        if not (ns.window and ns.window:IsShown()) then return release() end
        for _, slot in pairs(secureSlots) do
            if slot and slot:IsShown() and slot:IsMouseOver() then return ns.GuardUse(slot) end
        end
        release()
    end)
end
local function secureSlot(bag, slot)
    local key = bag .. ":" .. slot
    local b = secureSlots[key]
    if b ~= nil then return b or nil end

    if API.InCombat() then ns.layoutPending = true; return nil end
    secureCount = secureCount + 1
    local name = "BayzUIBagsSlot" .. secureCount
    local ok, button = pcall(CreateFrame, "ItemButton", name, bagHolder(bag), "ContainerFrameItemButtonTemplate")
    if not ok or not button then ok, button = pcall(CreateFrame, "Button", name, bagHolder(bag), "ContainerFrameItemButtonTemplate") end
    if not ok or not button then secureSlots[key] = false; return nil end
    button:SetID(slot)
    for _, region in ipairs({ button.icon, button.IconBorder, button.IconOverlay, button.IconOverlay2, button.Count, button.Stock,
        button.searchOverlay, button.ItemContextOverlay, button.NewItemTexture, button.BattlepayItemTexture, button.JunkIcon,
        button.UpgradeIcon, button.IconQuestTexture, button.ExtendedSlot, button.ItemSlotBackground, button.BagIndicator,
        _G[name .. "IconTexture"], _G[name .. "Count"], _G[name .. "IconQuestTexture"] }) do hideRegion(region) end
    if button.GetNormalTexture then hideRegion(button:GetNormalTexture()) end

    if type(button.UpdateTooltip) == "function" then hooksecurefunc(button, "UpdateTooltip", secureExtras) end
    button:HookScript("OnEnter", secureExtras)

    button:HookScript("OnClick", function(self, mouse)
        local parent = self:GetParent()
        if parent and parent.GetID then ns.AuctionTrade.OnBagClick(parent:GetID(), self:GetID(), mouse) end
    end)
    ns.HookUseGuard(button)
    button:Hide()
    secureSlots[key] = button
    return button
end

local warmQueue, warmQueued, warmHead, warmTail, warmFrame = {}, {}, 1, 0, nil
local WARM_BUDGET_MS, WARM_FALLBACK_COUNT = 4, 8
local warmVisual = 0
local function warmStep(self)
    if API.InCombat() then self:SetScript("OnUpdate", nil); return end
    local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
    local start, made = clock and clock(), 0
    while warmQueue[warmHead] do
        local job = warmQueue[warmHead]
        warmQueue[warmHead] = nil; warmHead = warmHead + 1
        local key = job.bag .. ":" .. job.slot
        warmQueued[key] = nil
        if secureSlots[key] == nil then secureSlot(job.bag, job.slot); made = made + 1 end
        if clock then
            if clock() - start >= WARM_BUDGET_MS then return end
        elseif made >= WARM_FALLBACK_COUNT then return end
    end
    warmQueue, warmHead, warmTail = {}, 1, 0

    while #items < warmVisual do
        buildItemButton(); made = made + 1
        if clock then
            if clock() - start >= WARM_BUDGET_MS then return end
        elseif made >= WARM_FALLBACK_COUNT then return end
    end
    self:SetScript("OnUpdate", nil)
end
function ns.WarmSecureSlots(storage)
    if not ns.content then return end
    if storage == "bank" and not ns.state.bank then return end
    local total = 0
    for _, bag in ipairs(API.Bags(storage or "bags")) do
        total = total + API.Slots(bag)
        for slot = 1, API.Slots(bag) do
            local key = bag .. ":" .. slot
            if secureSlots[key] == nil and not warmQueued[key] then
                warmQueued[key] = true
                warmTail = warmTail + 1
                warmQueue[warmTail] = { bag = bag, slot = slot }
            end
        end
    end
    if total > warmVisual then warmVisual = total end
    if API.InCombat() or (not warmQueue[warmHead] and #items >= warmVisual) then return end
    warmFrame = warmFrame or CreateFrame("Frame")
    warmFrame:SetScript("OnUpdate", warmStep)
end
local function updateCooldown(b, source, empty)
    local cooldown = b.Cooldown or _G[b:GetName() .. "Cooldown"]
    if cooldown and not empty then
        local fn = API.Container("GetContainerItemCooldown")
        local start, duration, enable = 0, 0, 0
        if fn then start, duration, enable = fn(source.bag, source.slot) end
        local secret = issecretvalue and (issecretvalue(start) or issecretvalue(duration) or issecretvalue(enable))
        if secret then

            if cooldown.SetCooldown then pcall(cooldown.SetCooldown, cooldown, start, duration) end
        elseif CooldownFrame_Set then CooldownFrame_Set(cooldown, start or 0, duration or 0, enable)
        elseif cooldown.SetCooldown and (duration or 0) > 0 then cooldown:SetCooldown(start, duration) end
    elseif cooldown and cooldown.Clear then cooldown:Clear() end
end
function ns.RefreshCooldowns()
    for _, visual in ipairs(items) do
        local e, b = visual.entry, visual.secure
        if b and e and visual:IsShown() then
            updateCooldown(b, e.sources and e.sources[1] or e, e.empty or e.count == 0)
        end
    end
end
local function attachSecure(visual, e)
    local source = e and (e.sources and e.sources[1] or e)
    local b = source and source.bag and source.slot and API.UsableSnapshot() and secureSlot(source.bag, source.slot)
    if visual.secure and visual.secure ~= b then
        if slotVisual[visual.secure] == visual then slotVisual[visual.secure] = nil end
        visual.secure = nil
    end
    visual:EnableMouse(not b)
    if not b then return end
    local previous = slotVisual[b]
    if previous and previous ~= visual and previous.secure == b then previous.secure = nil; previous:EnableMouse(true) end
    slotVisual[b], visual.secure = visual, b

    b.bzEntry = e
    b:ClearAllPoints(); b:SetAllPoints(visual)
    b:SetFrameLevel(visual:GetFrameLevel() + 4)
    updateCooldown(b, source, e.empty)
    b:Show()
end

local function hideUnusedSecure()
    for _, b in pairs(secureSlots) do
        local visual = b and slotVisual[b]
        if b and b:IsShown() and not (visual and visual:IsShown() and visual.secure == b) then
            b:Hide()
            if visual and visual.secure == b then visual.secure = nil end
            slotVisual[b] = nil
        end
    end
end
local function stamp(value)
    return value and date("%m-%d %H:%M", value) or "—"
end
function ns.ResizeWindow(width, height, scale)
    local f = ns.window
    local left, top = f:GetLeft(), f:GetTop()
    local oldScale = f:GetEffectiveScale()
    if scale then f:SetScale(scale) end
    if left and top then

        local newScale, rootScale = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
        local x = (left * oldScale - (UIParent:GetLeft() or 0) * rootScale) / newScale
        local y = (top * oldScale - (UIParent:GetBottom() or 0) * rootScale) / newScale
        f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        ns.cfg.position = { "TOPLEFT", "BOTTOMLEFT", x, y }
    end
    if f:GetWidth() ~= width then f:SetWidth(width) end
    if f:GetHeight() ~= height then f:SetHeight(height) end
end

function ns.RecipeAddonShowsUses()
    local pr = _G.BayzUI_Professions
    if type(pr) ~= "table" then
        local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded
        if type(isLoaded) ~= "function" or not isLoaded("BayzUI-Professions") then return false end
        return true
    end
    return not (type(pr.DB) == "table" and pr.DB.reagentTooltip == false)
end
local STORAGE_SLOT = "bagstorage"

local function tooltipRendersStorage(tip)
    local addon = _G.BayzUI_Tooltip
    local provider = type(addon) == "table" and addon.Provider
    return tip == GameTooltip and type(provider) == "table" and type(provider.Draws) == "function"
        and provider.Draws(STORAGE_SLOT, "item")
end

function ns.RegisterTooltipRows()
    local addon = _G.BayzUI_Tooltip
    if type(addon) ~= "table" or type(addon.RegisterProvider) ~= "function" then return end
    addon.RegisterProvider({
        id = "BayzUI-Bags:storage", kinds = "item", slot = STORAGE_SLOT, builtin = true,
        enabled = function(ctx) return ns.db ~= nil and (not ctx.tip or ctx.tip == GameTooltip) end,
        version = function() return ns.tooltipCountVersion .. ":" .. math.floor(GetTime() * 2) end,
        contextVersion = function(ctx)
            local id = ctx.id
            local price = id and ns.Price(id)
            local epoch, counts = ns.TooltipCountsRevision(id)
            return table.concat({
                ns.market or "", ns.LangIndex(), epoch, counts, price and price.unit or "", price and price.time or "",
                ns.cfg.tooltipTrend and ns.History.TrendVersion(id) or "-", ns.Locks.Kind(id) or "",
                tostring(ns.RecipeAddonShowsUses()), tostring(ns.Auction.TooltipActive()), tostring(ns.TooltipShowsTrend()),
                ns.GetItemNote(id) or "",
            }, ":")
        end,
        rows = function(ctx)
            local rows = {}
            local writer = {}
            function writer:AddLine(text, r, g, b, wrap)
                rows[#rows + 1] = { text = text, r = r, g = g, b = b, wrap = wrap }
            end
            function writer:AddDoubleLine(text, right, r, g, b, rr, rg, rb)
                rows[#rows + 1] = { text = text, right = right, r = r, g = g, b = b, rr = rr, rg = rg, rb = rb }
            end
            ns.AddTooltipItemLines(writer, ctx.id)
            return rows[1] and rows or nil
        end,
    })
end

function ns.AddTooltipInfo(tip, id)
    if not id or not ns.db or tooltipItem[tip] == id then return end
    tooltipItem[tip] = id
    local linesBefore = tooltipLineCount(tip)
    if not tooltipRendersStorage(tip) then ns.AddTooltipItemLines(tip, id) end
    secureSlotStacks(tip)
    local linesAfter = tooltipLineCount(tip)
    if linesBefore and linesAfter and linesAfter > linesBefore then
        ns.NoteTooltipLines(tip)
        ns.FlushTooltipTag(tip)
    end
end
function ns.AddTooltipItemLines(tip, id)
    local note = ns.GetItemNote(id)
    if note then tip:AddLine(ns.Text("itemNote") .. ": " .. note:gsub("|", "||"), .55, .86, .94, true) end
    local uses, names = ns.ReagentUses[id], {}
    for _, skill in ipairs(uses or {}) do names[#names + 1] = ns.ProfessionText(skill) end
    if #names > 0 and not ns.RecipeAddonShowsUses() then tip:AddLine(ns.T("materials") .. ": " .. table.concat(names, ", "), .94, .72, .42, true) end
    local lock = ns.Locks.Kind(id)
    if lock then tip:AddLine("|TInterface\\PetBattles\\PetBattle-LockIcon:12:12:0:0|t " .. ns.Text(lock == "account" and "lockedAccount" or "locked"), 1, .82, .4) end
    local price = ns.Price(id)
    local trend = ns.cfg.tooltipTrend and ns.History.TrendText(id)
    if price and not ns.Auction.TooltipActive() then
        if price.community == true then
            local n = tonumber(price.reporters) or 1
            local cLabel = ns.Lang("커뮤니티 시세 (" .. n .. "명)", "Community (" .. n .. ")")
            tip:AddDoubleLine(cLabel, ns.Money(price.unit), .56, .84, .94, 1, .82, .4)
        else
            tip:AddDoubleLine(ns.T("prices") .. " / 1" .. (trend and ("  " .. trend) or ""), ns.Money(price.unit), .94, .72, .42, 1, .82, .4)
            tip:AddLine(ns.T("cached") .. ": " .. stamp(price.time), .65, .72, .78)
        end
    elseif trend and not ns.TooltipShowsTrend() then
        local line = ns.History.TrendLine(id)
        if line then tip:AddLine(line, .94, .72, .42) end
    end
    for _, row in ipairs(ns.CachedCounts(id)) do

        local bags, bank = tonumber(row.bags) or 0, tonumber(row.bank) or 0
        local mail, eq = tonumber(row.mail) or 0, tonumber(row.equipped) or 0
        local parts = {}
        if bags > 0 then parts[#parts + 1] = ns.T("bags") .. " " .. bags end
        if bank > 0 then parts[#parts + 1] = ns.T("bank") .. " " .. bank end
        if mail > 0 then parts[#parts + 1] = ns.Text("mail") .. " " .. mail end
        if eq > 0 then parts[#parts + 1] = ns.Text("equipped") .. " " .. eq end
        if #parts > 0 then

            tip:AddLine((row.key:match("^(.-) %- ") or row.key) .. "   |cffe6f0f5" .. table.concat(parts, " · ") .. "|r",
                .65, .72, .78)
            if bank > 0 and row.bankTime then tip:AddLine("  " .. ns.T("bank") .. ": " .. stamp(row.bankTime), .5, .58, .62, true) end
        end
    end
end
function ns.ClearTooltipItem(tip) tooltipItem[tip] = nil end

function ns.TooltipShowsTrend()
    if not ns.Auction.TooltipActive() then return false end
    local tooltip = _G.BayzUI_Tooltip
    if type(tooltip) ~= "table" or not tooltip.appendsBagsTrend then return false end
    local item = type(tooltip.db) == "table" and type(tooltip.db.item) == "table" and tooltip.db.item or ns.TooltipMerchantSettings()
    return not (item and item.showAuctionPrice == false)
end
local function spentShown(e)
    return e.questDone == true and ns.cfg ~= nil and ns.cfg.questDoneMark ~= false
end
local enterItem
-- The first time the client shows an item it does not know yet, it writes the tooltip anew when the data arrives and
-- the lines added here are gone: they are put back once.
local function againWhenLoaded(self, e)
    local cached = C_Item and C_Item.IsItemDataCachedByID
    if self.waitedFor == e.id or type(cached) ~= "function" or not (C_Timer and C_Timer.After) then return end
    local ok, known = pcall(cached, e.id)
    if not ok or known ~= false then return end
    self.waitedFor = e.id
    C_Timer.After(.4, function()
        if self.entry == e and GameTooltip:IsShown() and GameTooltip:IsOwned(self) then enterItem(self) end
    end)
end
function enterItem(self)
    local e = self.entry
    if not e or e.empty then return end
    if not API.UsableSnapshot() or e.location then againWhenLoaded(self, e) end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.HoldTooltipTag(GameTooltip)
    if API.UsableSnapshot() and not e.location then GameTooltip:SetBagItem(e.bag, e.slot)
    elseif e.link then GameTooltip:SetHyperlink(e.link) end
    ns.AddTooltipInfo(GameTooltip, e.id)
    if spentShown(e) then GameTooltip:AddLine(ns.Text("questDone"), .45, .95, .55, true) end
    if e.charName and e.locationText then
        GameTooltip:AddLine(e.charName .. " · " .. e.locationText, .72, .88, 1)
    end
    if not API.UsableSnapshot() then GameTooltip:AddLine(ns.Text("readonly"), 1, .75, .35) end
    if e.sources and #e.sources > 1 then GameTooltip:AddLine("Σ " .. e.count .. " · " .. string.format(ns.Text("stacks"), #e.sources), .65, .72, .78) end
    ns.ReleaseTooltipTag(GameTooltip)
    GameTooltip:Show()
end
local function clickItem(self, mouse)
    if ns.mode == "prices" and self.priceID then ns.PriceCatalog.Click(self.priceID, mouse); return end
    local e = self.entry
    if not e then return end
    if not e.empty and e.link and IsShiftKeyDown and IsShiftKeyDown() then
        if HandleModifiedItemClick then HandleModifiedItemClick(e.link) end
        return
    end
    if not API.UsableSnapshot() then return end
    if not e.empty and e.bag and IsAltKeyDown and IsAltKeyDown() then
        local source = e.sources and e.sources[1] or e
        if ns.AuctionTrade.OnBagClick(source.bag, source.slot, mouse) then return end
    end
    if e.empty then
        if API.CursorBusy() and not API.InCombat() and not API.Item(e.bag, e.slot) then
            local fn = API.Container("PickupContainerItem"); if fn then fn(e.bag, e.slot) end
        end
        return
    end
    local source = e.sources and e.sources[1] or e
    if mouse == "RightButton" then API.Use(source) else API.Pickup(source) end
end

local UPGRADE_COLORS = {
    main = { 0.25, 0.96, 0.38 },
    off  = { 0.35, 0.72, 1.00 },
    boe  = { 1.00, 0.72, 0.20 },
}

local LOC_BADGE_COLORS = {
    bags     = "|cff5ed68a",
    bank     = "|cff66b2ff",
    mail     = "|cffffc857",
    equipped = "|cffc58cff",
}

local LOC_CHIPS = {
    { key = "all",      color = UI.Theme.accent },
    { key = "bags",     color = { 0.37, 0.84, 0.54 } },
    { key = "bank",     color = { 0.40, 0.70, 1.00 } },
    { key = "mail",     color = { 1.00, 0.78, 0.34 } },
    { key = "equipped", color = { 0.77, 0.55, 1.00 } },
}

local function locChipLabel(key)
    if key == "all" then return ns.Text("locAll") end
    return ns.Search.LocationLabel(key)
end

local function measureTextWidth(fs, text)
    if not fs then return 0 end
    if fs.SetWidth then fs:SetWidth(0) end
    fs:SetText(text)
    local w = (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth())
        or (fs.GetStringWidth and fs:GetStringWidth()) or 0
    if issecretvalue and issecretvalue(w) then w = 0 end
    if type(w) ~= "number" or w ~= w or w <= 0 then
        local glyphs = 0
        for b in tostring(text or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            glyphs = glyphs + (#b >= 3 and 1.65 or 1)
        end
        w = math.ceil(glyphs * 6.5)
    end
    return w
end

local function renderLocBar(f, desiredWidth, locCounts)
    local bar = f.locBar
    if not bar then return end
    local activeLoc = ns.allCharLoc or "all"
    local barW = math.max(200, (desiredWidth or 560) - 164)
    local gap = 4
    local n = #bar.chips
    local availW = barW - gap * (n - 1)
    locCounts = locCounts or {}

    local withCounts, plain = {}, {}
    local sumWith, sumPlain = 0, 0
    for i, chip in ipairs(bar.chips) do
        local key = chip.locKey
        local cnt = tonumber(locCounts[key]) or 0
        chip.locCount = cnt
        local base = locChipLabel(key)
        local cntStr = cnt > 9999 and "9999+" or tostring(cnt)
        local fullTxt = base .. " " .. cntStr
        local wFull = math.max(46, math.ceil(measureTextWidth(chip.text, fullTxt)) + 16)
        local wPlain = math.max(40, math.ceil(measureTextWidth(chip.text, base)) + 14)
        withCounts[i] = { text = fullTxt, width = wFull }
        plain[i] = { text = base, width = wPlain }
        sumWith = sumWith + wFull
        sumPlain = sumPlain + wPlain
    end

    local useCounts = sumWith <= availW
    local chosen = useCounts and withCounts or plain
    local totalW = useCounts and sumWith or sumPlain
    local scale = (totalW > availW and totalW > 0) and (availW / totalW) or 1

    local x = 0
    for i, chip in ipairs(bar.chips) do
        local spec = chosen[i]
        local w = math.max(34, math.floor(spec.width * scale))
        if i == n and x + w > barW then w = math.max(34, barW - x) end
        local selected = (chip.locKey == activeLoc)
        chip:ClearAllPoints()
        chip:SetPoint("LEFT", bar, "LEFT", x, 0)
        chip:SetWidth(w)
        chip.text:SetWidth(math.max(16, w - 8))
        chip.text:SetText(spec.text)
        UI.Selected(chip, selected)
        if not selected and (chip.locCount or 0) == 0 and chip.locKey ~= "all" then
            chip.text:SetTextColor(UI.Theme.muted[1] * 0.7, UI.Theme.muted[2] * 0.7, UI.Theme.muted[3] * 0.7, 1)
        end
        if chip.stripe then
            local c = chip.locColor
            chip.stripe:SetColorTexture(c[1], c[2], c[3], selected and 1 or ((chip.locCount or 0) > 0 and 0.85 or 0.35))
        end
        chip:Show()
        x = x + w + gap
    end
    bar:Show()
end

function ns.EvaluateItemBadges(e)
    local out = { upgrade = nil, wish = false, ahProfit = false }
    if type(e) ~= "table" or e.empty then return out end
    local res
    if e.link and API.IsEquipment(e) and ns.selected == ns.player and (not e.location or e.location == "bags" or e.location == "bank") then
        local bgf = rawget(_G, "BayzUI_BestGear")
        if type(bgf) == "table" and type(bgf.PeekTooltipComparison) == "function" then
            local okU, r = pcall(bgf.PeekTooltipComparison, e.link)
            if okU and type(r) == "table" then
                res = r
                local mainDelta = tonumber(res.delta)
                if mainDelta == nil and type(res.current) == "table" and type(res.current.best) == "table" then
                    mainDelta = tonumber(res.current.best.delta)
                end
                if res.ready ~= false and (not mainDelta or mainDelta <= 0) and res.others == nil then
                    local okD, det = pcall(bgf.PeekTooltipComparison, e.link, nil, nil, nil, true)
                    if okD and type(det) == "table" then
                        res = det
                        mainDelta = tonumber(res.delta)
                        if mainDelta == nil and type(res.current) == "table" and type(res.current.best) == "table" then
                            mainDelta = tonumber(res.current.best.delta)
                        end
                    end
                end
                local offDelta = 0
                if type(res.others) == "table" then
                    for _, other in ipairs(res.others) do
                        local d = type(other) == "table" and type(other.best) == "table" and tonumber(other.best.delta) or 0
                        if d > offDelta then offDelta = d end
                    end
                end
                if res.ready ~= false and ((mainDelta and mainDelta > 0) or offDelta > 0) then
                    local isBoE = (e.bindType == 2 and not e.bound) or (e.bindType == nil and e.bound == false)
                    if isBoE then
                        out.upgrade = "boe"
                    elseif mainDelta and mainDelta > 0 then
                        out.upgrade = "main"
                    else
                        out.upgrade = "off"
                    end
                end
            end
        end
    end
    if e.id ~= nil then
        out.wish = (ns.IsWishlisted and ns.IsWishlisted(e.id, res)) and true or false
        if out.wish and ns.selected == ns.player and ns.storage == "bags" and ns.cfg
            and ns.cfg.itemLock and ns.cfg.autoLockWishlist and ns.Locks and ns.Locks.AutoLockWishlist
            and not ns.Locks.IsLocked(e.id) then
            ns.Locks.AutoLockWishlist(e.id, true)
        end
        if ns.cfg and ns.cfg.ahProfitBadge ~= false and not e.bound and e.bindType ~= 1 and e.bindType ~= 4
            and not e.quest and e.classID ~= 12 and e.classID ~= 13 then
            local sell = tonumber(e.sellPrice) or 0
            if sell > 0 then
                local quote = ns.Price and ns.Price(e.id)
                local ah = type(quote) == "table" and tonumber(quote.unit) or 0
                if ah >= sell * 2 then
                    out.ahProfit = true
                end
            end
        end
    end
    return out
end

local function applyItemBadges(b, e)
    if not b.upgradeArrow then
        b.upgradeArrow = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        if UI.ApplyFont then
            UI.ApplyFont(b.upgradeArrow, "outline", 11)
        else
            local font = b.upgradeArrow.GetFont and b.upgradeArrow:GetFont()
            if font and b.upgradeArrow.SetFont then b.upgradeArrow:SetFont(font, 11, "OUTLINE") end
        end
        b.upgradeArrow:SetPoint("TOPLEFT", b.icon, "TOPLEFT", 1, -1)
    end
    if not b.wishStar then
        b.wishStar = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        if UI.ApplyFont then
            UI.ApplyFont(b.wishStar, "outline", 11)
        else
            local font = b.wishStar.GetFont and b.wishStar:GetFont()
            if font and b.wishStar.SetFont then b.wishStar:SetFont(font, 11, "OUTLINE") end
        end
        b.wishStar:SetText("★")
        b.wishStar:SetTextColor(1.0, 0.84, 0.15)
    end
    if not b.ahCoin then
        b.ahCoin = b:CreateTexture(nil, "OVERLAY", nil, 3)
        b.ahCoin:SetSize(10, 10)
        b.ahCoin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
    end
    if ns.mode == "prices" or not e or e.empty then
        b.upgradeArrow:Hide()
        b.wishStar:Hide()
        b.ahCoin:Hide()
        b.tag:ClearAllPoints(); b.tag:SetPoint("TOPLEFT", 3, -3)
        return
    end
    local badges = ns.EvaluateItemBadges(e)
    if badges.upgrade and ns._renderUpgrades then
        local uKey = (e.bag and e.slot) and (e.bag .. ":" .. e.slot) or tostring(e.id or "")
        ns._renderUpgrades[uKey] = badges.upgrade
    end
    if badges.upgrade then
        local uc = UPGRADE_COLORS[badges.upgrade]
        b.upgradeArrow:SetText("▲")
        b.upgradeArrow:SetTextColor(uc[1], uc[2], uc[3])
        b.upgradeArrow:Show()
        b.tag:ClearAllPoints(); b.tag:SetPoint("TOPLEFT", b.icon, "TOPLEFT", 11, -1)
    else
        b.upgradeArrow:Hide()
        b.tag:ClearAllPoints(); b.tag:SetPoint("TOPLEFT", 3, -3)
    end
    if badges.wish then
        b.wishStar:ClearAllPoints()
        if (e.count or 0) > 1 then
            b.wishStar:SetPoint("TOP", b.icon, "TOP", 0, -1)
        else
            b.wishStar:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -1, 1)
        end
        b.wishStar:Show()
    else
        b.wishStar:Hide()
    end
    if badges.ahProfit then
        b.ahCoin:ClearAllPoints()
        local hasLevel = (b.level and b.level:GetText() or "") ~= ""
        if hasLevel then
            if badges.wish and (e.count or 0) <= 1 then
                b.ahCoin:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -12, 1)
            else
                b.ahCoin:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -1, 1)
            end
        else
            b.ahCoin:SetPoint("TOPRIGHT", b.icon, "TOPRIGHT", -1, -1)
        end
        b.ahCoin:Show()
    else
        b.ahCoin:Hide()
    end
    local lockChar = e.charKey or (ns.IsAllCharacters and ns.IsAllCharacters() and ns.player) or ns.selected
    b.lock:SetShown(e.id ~= nil and ns.Locks.IsLocked(e.id, lockChar))
end

local BUILD_MS, BUILD_MIN, BUILD_FALLBACK = 16, 8, 40
function buildItemButton()
    local b = UI.Frame("Button", nil, ns.content); b:Hide()
    UI.Surface(b, .08, .11, .14)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetTexCoord(.07, .93, .07, .93)
    b.tag = UI.Label(b, "", 10); b.tag:SetPoint("TOPLEFT", 3, -3)
    b.tag:SetTextColor(.3, 1, .65)
    b.count = UI.Label(b, "", 12); b.count:SetPoint("BOTTOMRIGHT", -3, 3)

    b.level = UI.Label(b, "", 10); b.level:SetPoint("TOPRIGHT", b.icon, "TOPRIGHT", -1, -1)
    b.name = UI.Label(b, ""); b.name:SetPoint("LEFT", b, "LEFT", 44, 0)
    b.money = UI.Label(b, "", 12); b.money:SetPoint("RIGHT", -10, 0); b.money:SetWidth(215); b.money:SetJustifyH("RIGHT")
    b.detailVal = UI.Label(b, "", 12); b.detailVal:SetWidth(70); b.detailVal:SetJustifyH("CENTER"); b.detailVal:Hide()
    b.priceAge = UI.Label(b, "", 10); b.priceAge:SetTextColor(unpack(UI.Theme.muted))
    b.locBadge = UI.Label(b, "", 11); b.locBadge:SetJustifyH("CENTER"); b.locBadge:Hide()
    b.fresh = UI.Label(b, "●", 10); b.fresh:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMLEFT", 1, 0); b.fresh:SetTextColor(.35, 1, .65)
    b.lock = b:CreateTexture(nil, "OVERLAY", nil, 2); b.lock:SetSize(12, 12); b.lock:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMLEFT", 0, 0)
    b.lock:SetTexture("Interface\\PetBattles\\PetBattle-LockIcon"); b.lock:Hide()

    b.questBang = b:CreateTexture(nil, "OVERLAY", nil, 1); b.questBang:SetAllPoints(b.icon)
    b.questBang:SetTexture(TEXTURE_ITEM_QUEST_BANG or "Interface\\ContainerFrame\\UI-Icon-QuestBang"); b.questBang:Hide()

    b.upgradeArrow = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    if UI.ApplyFont then
        UI.ApplyFont(b.upgradeArrow, "outline", 11)
    else
        local uFont = b.upgradeArrow.GetFont and b.upgradeArrow:GetFont()
        if uFont and b.upgradeArrow.SetFont then b.upgradeArrow:SetFont(uFont, 11, "OUTLINE") end
    end
    b.upgradeArrow:SetPoint("TOPLEFT", b.icon, "TOPLEFT", 1, -1); b.upgradeArrow:SetText("▲"); b.upgradeArrow:Hide()

    b.wishStar = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    if UI.ApplyFont then
        UI.ApplyFont(b.wishStar, "outline", 11)
    else
        local wFont = b.wishStar.GetFont and b.wishStar:GetFont()
        if wFont and b.wishStar.SetFont then b.wishStar:SetFont(wFont, 11, "OUTLINE") end
    end
    b.wishStar:SetText("★"); b.wishStar:SetTextColor(1.0, 0.84, 0.15); b.wishStar:Hide()

    b.questDone = b:CreateTexture(nil, "OVERLAY", nil, 3); b.questDone:SetSize(13, 13)
    b.questDone:SetPoint("TOPRIGHT", b.icon, "TOPRIGHT", 0, 0)
    b.questDone:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready"); b.questDone:Hide()

    b.ahCoin = b:CreateTexture(nil, "OVERLAY", nil, 3); b.ahCoin:SetSize(10, 10)
    b.ahCoin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon"); b.ahCoin:Hide()

    b.bagEdge = UI.Frame("Frame", nil, b)
    b.bagEdge:SetPoint("TOPLEFT", -2, 2); b.bagEdge:SetPoint("BOTTOMRIGHT", 2, -2)
    if b.bagEdge.SetBackdrop then
        b.bagEdge:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
        b.bagEdge:SetBackdropBorderColor(.35, .65, .3, 1)
    end
    b.bagEdge:Hide()
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", clickItem)
    b:SetScript("OnDragStart", function(self) clickItem(self, "LeftButton") end)
    b:SetScript("OnReceiveDrag", function(self) clickItem(self, "LeftButton") end)
    b:SetScript("OnEnter", enterItem)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    items[#items + 1] = b
    return b
end
function itemButton(index)
    while not items[index] do
        local pass = buildPass
        if pass then
            local over
            if pass.clock then over = pass.made >= BUILD_MIN and pass.clock() - pass.start >= BUILD_MS
            else over = pass.made >= BUILD_FALLBACK end
            if over then pass.short = true; return nil end
            pass.made = pass.made + 1
        end
        buildItemButton()
    end
    return items[index]
end

local EMPTY_INSET = .2
local function placeButton(b, x, y, width, height, small)
    local inset = small and math.floor(math.min(width, height) * EMPTY_INSET) or 0
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x + inset, -(y + inset)); b:SetSize(width - 2 * inset, height - 2 * inset)
    b.icon:ClearAllPoints(); b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetSize(height - 2 * inset - 4, height - 2 * inset - 4)
end
local function renderItem(e, index, x, y, width, height, list)
    local b = itemButton(index)
    if not b then return nil end
    b.entry, b.priceID = e, nil
    b.place = { x, y, width, height, list }
    placeButton(b, x, y, width, height, e.empty and not list)
    b.icon:SetTexture(e.icon or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
    b.icon:SetAlpha(e.empty and .18 or (e.locked and .45 or 1))
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality or 1]
    local bagInfo = e.bag and ns.bagInfo and ns.bagInfo[e.bag]
    local bagKind = (bagInfo and bagInfo.kind) or (e.bag and ns.bagKinds and ns.bagKinds[e.bag]) or e.bagKind
    local bagColor = bagInfo and bagInfo.color
    if e.empty then
        local bc = bagColor or { 0.52, 0.64, 0.74 }
        b:SetBackdropBorderColor(bc[1], bc[2], bc[3], 0.95)
    else
        b:SetBackdropBorderColor(c and c.r or .2, c and c.g or .3, c and c.b or .35, 1)
    end
    b.count:SetText((e.count or 0) > 1 and e.count or "")
    b.tag:SetWidth(list and 36 or width - 5); b.tag:SetText(ns.cfg.labels and not e.empty and ns.ItemTag(e) or "")
    b.level:SetText(ns.cfg.itemLevel and not e.empty and API.IsEquipment(e) and e.level or "")
    b.level:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
    b.fresh:SetShown(not e.empty and e.bag ~= nil and ns.storage == "bags" and ns.selected == ns.player and ns.newItems[e.id] == true)
    b.name:SetText(list and (e.name or ns.T("empty")) or ""); b.name:SetWidth(math.max(0, width - 95))
    b.name:SetTextColor(unpack(UI.Theme.text))
    b.name:ClearAllPoints(); b.name:SetPoint("LEFT", height + 6, 0)
    b.money:ClearAllPoints(); b.money:SetPoint("RIGHT", -10, 0); b.money:SetWidth(215); b.money:SetJustifyH("RIGHT")
    b.money:SetText(""); b.detailVal:Hide(); b.priceAge:SetJustifyH("LEFT"); b.priceAge:Hide()
    if b.locBadge then b.locBadge:Hide() end
    b.lock:SetShown(not e.empty and e.id ~= nil and ns.Locks.IsLocked(e.id, e.charKey or ns.selected))
    b.questBang:SetShown(not e.empty and e.questStart == true)
    b.questDone:SetShown(not e.empty and spentShown(e))
    applyItemBadges(b, e)
    local showEdge = (bagKind == "reagent" or bagKind == "special")
    if showEdge and b.bagEdge.SetBackdropBorderColor then
        local ec = bagColor or { .35, .65, .3 }
        b.bagEdge:SetBackdropBorderColor(ec[1], ec[2], ec[3], 1)
    end
    b.bagEdge:SetShown(showEdge)
    b:Show()
    attachSecure(b, e)
    return b
end

local function headerHeight(section, width)
    return (width < 260 and (section.value or 0) > 0) and 40 or 23
end

local function renderHeader(section, index, x, y, width, rowHeight)
    local b = headers[index]
    if not b then
        b = UI.Button(ns.content, "", width, function(self, mouse)
            if self.isAllCharGroup and self.charKey then
                ns.allCharCollapsed = ns.allCharCollapsed or {}
                ns.allCharCollapsed[self.charKey] = not ns.allCharCollapsed[self.charKey]
                ns.Refresh()
            elseif mouse == "RightButton" then ns.CategoryMenu(self.category)
            else local c = ns.CategoryConfig(self.category); c.collapsed = not c.collapsed; ns.Refresh() end
        end)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnReceiveDrag", function(self) if not self.isAllCharGroup then ns.AssignItem(self.category) end end)
        b.summary = UI.Label(b, "", 10); b.summary:SetPoint("BOTTOMLEFT", 29, 4); b.summary:SetTextColor(unpack(UI.Theme.accent))
        headers[index] = b
    end
    local compact = (not section.isAllCharGroup) and (headerHeight(section, width) > 23)
    local height = math.max(compact and 40 or 23, rowHeight or 0)
    b.category = section.id
    b.isAllCharGroup = section.isAllCharGroup and true or false
    b.charKey = section.charKey
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -y); b:SetSize(width, height)
    b.text:SetWidth(width - 12); b.text:SetJustifyH("LEFT")
    if section.isAllCharGroup then
        local collapsed = ns.allCharCollapsed and ns.allCharCollapsed[section.charKey]
        local locParts = {}
        local cb = section.countsByLoc or {}
        if (cb.bags or 0) > 0 then locParts[#locParts + 1] = ns.T("bags") .. " " .. cb.bags end
        if (cb.bank or 0) > 0 then locParts[#locParts + 1] = ns.T("bank") .. " " .. cb.bank end
        if (cb.mail or 0) > 0 then locParts[#locParts + 1] = ns.Text("mail") .. " " .. cb.mail end
        if (cb.equipped or 0) > 0 then locParts[#locParts + 1] = ns.Text("equipped") .. " " .. cb.equipped end
        local extra = #locParts > 0 and ("   |cff9cb4c2(" .. table.concat(locParts, " · ") .. ")|r") or ""
        if (section.value or 0) > 0 and width >= 420 then
            extra = extra .. "   ≈ " .. ns.Money(section.value)
        end
        b.text:SetText((collapsed and "+ " or "− ") .. section.name .. " · " .. tostring(section.count or 0) .. extra)
        if b.text.SetWordWrap then b.text:SetWordWrap(false) end
        UI.CharacterIcons(b, section)
        UI.Selected(b, ns.filterCategory == section.id)
        b.summary:Hide()
    else
        local cfg = ns.CategoryConfig(section.id)
        local extra = ""
        if section.isEmptyBags and #(section.emptyGroups or {}) > 1 and width >= 300 then
            local parts = {}
            for _, g in ipairs(section.emptyGroups) do parts[#parts + 1] = g.name .. " " .. tostring(g.count or 0) end
            extra = "   |cff9cb4c2(" .. table.concat(parts, " · ") .. ")|r"
        elseif not compact and (section.value or 0) > 0 then
            extra = "   ≈ " .. ns.Money(section.value)
        end
        b.text:SetText((cfg.collapsed and "+ " or "− ") .. (cfg.pinned and "★ " or "") .. section.name .. " · " .. section.count .. extra)
        if b.text.SetWordWrap then b.text:SetWordWrap(false) end
        if b.raceIcon then b.raceIcon:Hide() end
        UI.SetIcon(b, UI.CategoryIcon(section.id))
        if b.icon then b.icon:SetTexCoord(0, 1, 0, 1) end
        UI.Selected(b, ns.filterCategory == section.id)
        b.summary:SetShown(compact)
        if compact then
            b.text:ClearAllPoints(); b.text:SetPoint("TOPLEFT", 29, -4)
            b.summary:SetWidth(width - 36); b.summary:SetText("≈ " .. ns.Money(section.value))
        end
    end
    b:Show()
    return height
end
local function dropCursorToEmptyGroup(group)
    if not group or not API.UsableSnapshot() or API.InCombat() or not API.CursorBusy() then return end
    for _, bagMeta in ipairs(group.bags or {}) do
        if bagMeta.bag ~= nil then
            ns.DropCursorIntoBag(bagMeta.bag)
            return
        end
    end
    local first = group.slots and group.slots[1]
    if first and first.bag ~= nil then ns.DropCursorIntoBag(first.bag) end
end
local function renderEmptySubHeader(group, index, x, y, width)
    ns.content.emptySubHeaders = ns.content.emptySubHeaders or {}
    local row = ns.content.emptySubHeaders[index]
    if not row then
        row = UI.Frame("Button", nil, ns.content)
        row:SetHeight(20)
        UI.Surface(row, 0.09, 0.13, 0.17, 0.90)
        row.stripe = row:CreateTexture(nil, "ARTWORK")
        row.stripe:SetPoint("TOPLEFT", 1, -1)
        row.stripe:SetPoint("BOTTOMLEFT", 1, 1)
        row.stripe:SetWidth(3)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(14, 14)
        row.icon:SetPoint("LEFT", 8, 0)
        row.icon:SetTexCoord(.07, .93, .07, .93)
        row.text = UI.Label(row, "", 11)
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.text:SetPoint("RIGHT", -8, 0)
        row.text:SetJustifyH("LEFT")
        if row.text.SetWordWrap then row.text:SetWordWrap(false) end
        row:RegisterForClicks("LeftButtonUp")
        row:SetScript("OnClick", function(self) dropCursorToEmptyGroup(self.group) end)
        row:SetScript("OnReceiveDrag", function(self) dropCursorToEmptyGroup(self.group) end)
        row:SetScript("OnEnter", function(self)
            local g = self.group
            if not g then return end
            local gc = g.color or UI.Theme.accent
            self:SetBackdropColor(0.14, 0.20, 0.25, 0.96)
            self:SetBackdropBorderColor(gc[1], gc[2], gc[3], 0.9)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            ns.HoldTooltipTag(GameTooltip)
            GameTooltip:AddLine(g.name .. " · " .. ns.T("empty") .. " " .. tostring(g.count or 0), gc[1], gc[2], gc[3])
            for _, bm in ipairs(g.bags or {}) do
                local cap = (bm.slots or 0) > 0 and (tostring(bm.free) .. "/" .. tostring(bm.slots)) or tostring(bm.free)
                GameTooltip:AddDoubleLine(bm.name or ns.T("bags"), cap, 0.85, 0.90, 0.94, 0.94, 0.72, 0.42)
            end
            if API.UsableSnapshot() then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(ns.Text("emptyBagDropHint"), 0.65, 0.75, 0.82, true)
            end
            ns.ReleaseTooltipTag(GameTooltip)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self)
            local g = self.group
            local gc = g and g.color or UI.Theme.border
            self:SetBackdropColor(0.09, 0.13, 0.17, 0.90)
            self:SetBackdropBorderColor(gc[1] * 0.65, gc[2] * 0.65, gc[3] * 0.65, 0.85)
            GameTooltip:Hide()
        end)
        ns.content.emptySubHeaders[index] = row
    end
    local gc = group.color or UI.Theme.border
    row.group = group
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", x, -y)
    row:SetSize(width, 20)
    row:SetBackdropColor(0.09, 0.13, 0.17, 0.90)
    row:SetBackdropBorderColor(gc[1] * 0.65, gc[2] * 0.65, gc[3] * 0.65, 0.85)
    row.stripe:SetColorTexture(gc[1], gc[2], gc[3], 0.95)
    row.icon:SetTexture(group.icon or UI.icons.emptyBags)
    row.text:SetText(group.name .. " · " .. tostring(group.count or 0))
    row.text:SetTextColor(math.min(1, gc[1] * 0.45 + 0.58), math.min(1, gc[2] * 0.45 + 0.58), math.min(1, gc[3] * 0.45 + 0.58), 1)
    row:Show()
    return 20
end

local function syncScrollBar()
    local scroll, content = ns.scroll, ns.content
    if not scroll or not content then return end
    if ns.LayoutLocked() then ns.layoutPending = true; return end
    local range = math.max(0, content:GetHeight() - scroll:GetHeight())
    if range <= 1 then range = 0 end
    local bar = scroll.ScrollBar or _G.BayzUIBagsScrollScrollBar
    if bar then bar:SetShown(range > 0) end
    local offset = math.max(0, math.min(range, scroll:GetVerticalScroll()))
    if scroll:GetVerticalScroll() ~= offset then scroll:SetVerticalScroll(offset) end
end
function ns.CreateWindow()
    local f = UI.Frame("Frame", "BayzUIBagsWindow", UIParent); ns.window = f
    f:SetSize(850, 610); f:SetScale(ns.cfg.scale); f:SetPoint("CENTER"); f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(false); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    UI.Surface(f)
    f:SetScript("OnDragStart", function(self)
        local lk = rawget(_G, "BayzUILook")
        if type(lk) == "table" and type(lk.BringToFront) == "function" then lk.BringToFront(self) end
        if not ns.LayoutLocked() then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.LayoutLocked() then ns.layoutPending = true; return end
        ns.ResizeWindow(self:GetWidth(), self:GetHeight())
    end)
    f.title = UI.Label(f, "BayzUI - Bags", 15); UI.Chrome(f, f.title)
    local close = UI.CloseButton(f, function() ns.Hide() end)
    local function attachSimpleTip(btn, titleFn, descKey, anchor)
        btn:HookScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, anchor or "ANCHOR_TOP")
            local title = type(titleFn) == "function" and titleFn() or titleFn
            if title and title ~= "" then
                GameTooltip:SetText(title, UI.Theme.accent[1], UI.Theme.accent[2], UI.Theme.accent[3])
                GameTooltip:AddLine(ns.Text(descKey), 1, 1, 1, true)
            else
                GameTooltip:AddLine(ns.Text(descKey), 1, 1, 1, true)
            end
            GameTooltip:Show()
        end)
        btn:HookScript("OnLeave", function(self)
            if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
    end
    local opts = UI.Button(f, ns.T("settings"), 80, function() ns.ToggleOptions() end); opts:SetPoint("RIGHT", close, "LEFT", -6, 0)
    attachSimpleTip(opts, function() return ns.T("settings") end, "settingsBtnTip", "ANCHOR_TOP")
    f.optionsButton = opts
    f.noteButton = ns.CreateItemNoteButton(f)
    f.noteButton:SetPoint("RIGHT", opts, "LEFT", -6, 0)
    f.subtitle:SetPoint("RIGHT", f.noteButton, "LEFT", -8, 0)
    f.character = UI.Button(f, "", 210, function() ns.CharacterMenu() end); f.character:SetPoint("TOPLEFT", 16, -101)
    attachSimpleTip(f.character, function() return ns.Text("allAlts") end, "charSelectTip", "ANCHOR_BOTTOM")
    UI.SetIcon(opts, UI.icons.settings); UI.SetIcon(f.character, UI.icons.characters)
    f.tabs = {}
    for i, mode in ipairs({ "bags", "bank", "prices" }) do
        local key = mode
        local b = UI.Button(f, ns.T(mode), 104, function()
            ns.mode = key; if key ~= "prices" then ns.storage = key end
            ns.moveQueue, ns.filterCategory = nil, nil; ns.scroll:SetVerticalScroll(0); ns.Refresh()
        end)
        b:SetPoint("TOPLEFT", 16 + (i - 1) * 111, -65); b:SetHeight(28); UI.SetIcon(b, UI.icons[mode]); f.tabs[mode] = b
    end
    f.search = UI.Edit(f, 360); f.search:SetPoint("TOPRIGHT", -16, -66)
    f.search:SetTextInsets(8, 26, 2, 2)

    local function koText(ko, en)
        local loc = ns.cfg and ns.cfg.language or "auto"
        if loc == "auto" then loc = GetLocale and GetLocale() or "enUS" end
        return loc == "koKR" and ko or en
    end
    f.ahFilterBtn = UI.Button(f, "", 76, function(self)
        if f.ahFilterMenu and f.ahFilterMenu:IsShown() then
            f.ahFilterMenu:Hide()
            return
        end
        if not f.ahFilterMenu then
            local m = UI.Frame("Frame", "BayzUIBagsAHFilterMenu", f)
            m:SetSize(204, 304)
            m:SetFrameStrata("DIALOG")
            m:SetFrameLevel(f:GetFrameLevel() + 40)
            m:SetClampedToScreen(true)
            UI.Surface(m, 0.06, 0.08, 0.11, 0.98)
            if ns.Skin then ns.Skin.Window(m) end
            m:EnableMouse(true)

            m.headerBg = m:CreateTexture(nil, "BACKGROUND", nil, 1)
            m.headerBg:SetPoint("TOPLEFT", 1, -1); m.headerBg:SetPoint("TOPRIGHT", -1, -1); m.headerBg:SetHeight(30)
            m.headerBg:SetColorTexture(unpack(UI.Theme.panel))
            m.brandLine = m:CreateTexture(nil, "ARTWORK")
            m.brandLine:SetPoint("TOPLEFT", 1, -30); m.brandLine:SetPoint("TOPRIGHT", -1, -30); m.brandLine:SetHeight(2)
            m.brandLine:SetColorTexture(unpack(UI.Theme.accent))
            m.headerTitle = UI.Label(m, "", 12, "outline")
            m.headerTitle:SetPoint("TOPLEFT", 12, -9)
            m.headerTitle:SetTextColor(unpack(UI.Theme.accent))
            m.title = m.headerTitle
            if ns.Skin and ns.Skin.Header then ns.Skin.Header(m, m.brandLine, m.headerBg) end
            m.closeBtn = UI.CloseButton(m, function() m:Hide() end)
            m.closeBtn:ClearAllPoints(); m.closeBtn:SetPoint("TOPRIGHT", -5, -5); m.closeBtn:SetSize(20, 20)

            m.lvlTitle = UI.Label(m, "", 11)
            m.lvlTitle:SetPoint("TOPLEFT", 14, -40)
            m.lvlTitle:SetTextColor(unpack(UI.Theme.accent))

            local minBox = UI.Edit(m, 54, 22)
            minBox:SetPoint("TOPLEFT", 14, -58)
            minBox:SetNumeric(true); minBox:SetMaxLetters(2); minBox:SetJustifyH("CENTER")
            local dash = UI.Label(m, "-", 12)
            dash:SetPoint("LEFT", minBox, "RIGHT", 5, 0)
            local maxBox = UI.Edit(m, 54, 22)
            maxBox:SetPoint("LEFT", dash, "RIGHT", 5, 0)
            maxBox:SetNumeric(true); maxBox:SetMaxLetters(2); maxBox:SetJustifyH("CENTER")
            local function applyLv()
                local flt = ns.PriceCatalog.filters
                local lo = tonumber(minBox:GetText())
                local hi = tonumber(maxBox:GetText())
                flt.minLevel = (lo and lo > 0) and lo or nil
                flt.maxLevel = (hi and hi > 0) and hi or nil
                ns.PriceCatalog.TouchFilters()
            end
            minBox:SetScript("OnEnterPressed", function(s) s:ClearFocus(); applyLv() end)
            maxBox:SetScript("OnEnterPressed", function(s) s:ClearFocus(); applyLv() end)
            minBox:SetScript("OnEditFocusLost", applyLv)
            maxBox:SetScript("OnEditFocusLost", applyLv)
            m.minBox, m.maxBox = minBox, maxBox

            m.chkUncollected = UI.Check(m, "", false, function(on)
                ns.PriceCatalog.filters.uncollectedOnly = on and true or false
                ns.PriceCatalog.TouchFilters()
            end)
            m.chkUncollected:SetPoint("TOPLEFT", 12, -88)

            m.chkUsable = UI.Check(m, "", false, function(on)
                ns.PriceCatalog.filters.usableOnly = on and true or false
                ns.PriceCatalog.TouchFilters()
            end)
            m.chkUsable:SetPoint("TOPLEFT", 12, -112)

            m.qualTitle = UI.Label(m, "", 11)
            m.qualTitle:SetPoint("TOPLEFT", 14, -142)
            m.qualTitle:SetTextColor(unpack(UI.Theme.accent))

            m.qualChecks = {}
            local qNamesKo = { [0]="하급", [1]="일반", [2]="고급", [3]="희귀", [4]="영웅", [5]="전설" }
            local qNamesEn = { [0]="Poor", [1]="Common", [2]="Uncommon", [3]="Rare", [4]="Epic", [5]="Legendary" }
            for q = 0, 5 do
                local qIdx = q
                local cb = UI.Check(m, "", true, function(on)
                    ns.PriceCatalog.filters.qualities[qIdx] = on and true or false
                    ns.PriceCatalog.TouchFilters()
                end)
                cb:SetPoint("TOPLEFT", 12, -160 - q * 19)
                local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
                if qc and cb.label then cb.label:SetTextColor(qc.r, qc.g, qc.b, 1) end
                cb._ko, cb._en = qNamesKo[q], qNamesEn[q]
                m.qualChecks[q] = cb
            end

            m.resetBtn = UI.Button(m, "", 176, function()
                ns.PriceCatalog.ResetFilters()
                if m.Sync then m:Sync() end
            end)
            m.resetBtn:SetHeight(22)
            m.resetBtn:SetPoint("BOTTOM", 0, 8)

            m:SetScript("OnHide", function(self)
                if self.minBox then self.minBox:ClearFocus() end
                if self.maxBox then self.maxBox:ClearFocus() end
            end)
            pcall(m.RegisterEvent, m, "GLOBAL_MOUSE_DOWN")
            m:SetScript("OnEvent", function(self)
                if not self:IsShown() or not MouseIsOver then return end
                if self.openedAt and GetTime and (GetTime() - self.openedAt) < 0.05 then return end
                if not MouseIsOver(self) and not MouseIsOver(f.ahFilterBtn) then self:Hide() end
            end)
            if UI.AddSpecialFrame then UI.AddSpecialFrame("BayzUIBagsAHFilterMenu")
            elseif UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "BayzUIBagsAHFilterMenu" end

            function m:Sync()
                local flt = ns.PriceCatalog.filters
                self.headerTitle:SetText(koText("경매장 필터", "AH Filters"))
                self.lvlTitle:SetText(koText("레벨 범위", "Level Range"))
                if not self.minBox:HasFocus() then self.minBox:SetText(flt.minLevel and tostring(flt.minLevel) or "") end
                if not self.maxBox:HasFocus() then self.maxBox:SetText(flt.maxLevel and tostring(flt.maxLevel) or "") end
                self.chkUncollected.label:SetText(koText("미수집 아이템만", "Uncollected Only"))
                self.chkUncollected:SetChecked(flt.uncollectedOnly)
                self.chkUsable.label:SetText(koText("사용 가능 아이템만", "Usable Only"))
                self.chkUsable:SetChecked(flt.usableOnly)
                self.qualTitle:SetText(koText("품질", "Quality"))
                for q = 0, 5 do
                    local cb = self.qualChecks[q]
                    cb.label:SetText(_G["ITEM_QUALITY" .. q .. "_DESC"] or koText(cb._ko, cb._en))
                    cb:SetChecked(flt.qualities[q] ~= false)
                end
                self.resetBtn.text:SetText(koText("필터 초기화", "Reset Filters"))
            end
            f.ahFilterMenu = m
        end
        f.ahFilterMenu:ClearAllPoints()
        f.ahFilterMenu:SetPoint("TOPRIGHT", self, "BOTTOMRIGHT", 0, -3)
        f.ahFilterMenu:Sync()
        f.ahFilterMenu.openedAt = GetTime and GetTime() or 0
        f.ahFilterMenu:Show()
    end)
    f.ahFilterBtn:SetHeight(26)
    f.ahFilterBtn:SetPoint("TOPRIGHT", -16, -66)
    attachSimpleTip(f.ahFilterBtn, function() return koText("경매장 필터", "AH Filters") end, "ahFilterTip", "ANCHOR_BOTTOM")
    f.ahFilterBtn:Hide()

    local locBar = CreateFrame("Frame", nil, f)
    locBar:SetHeight(24)
    locBar:SetPoint("TOPLEFT", 148, -159)
    locBar:SetPoint("TOPRIGHT", -16, -159)
    locBar.chips = {}
    for i, def in ipairs(LOC_CHIPS) do
        local key, col = def.key, def.color
        local chip = UI.Button(locBar, "", 64, function()
            if ns.LayoutLocked and ns.LayoutLocked() then ns.Print(ns.Text("combat")); return end
            if key == "all" then ns.allCharLoc = nil else ns.allCharLoc = key end
            if ns.scroll then ns.scroll:SetVerticalScroll(0) end
            ns.Refresh()
        end)
        chip:SetHeight(22)
        chip.locKey = key
        chip.locColor = col
        chip.stripe = chip:CreateTexture(nil, "ARTWORK")
        chip.stripe:SetPoint("TOPLEFT", 1, -1)
        chip.stripe:SetPoint("BOTTOMLEFT", 1, 1)
        chip.stripe:SetWidth(2)
        chip.stripe:SetColorTexture(col[1], col[2], col[3], 0.9)
        if chip.text and chip.text.SetWordWrap then chip.text:SetWordWrap(false) end
        chip:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            local lbl = locChipLabel(self.locKey)
            local cnt = tonumber(self.locCount) or 0
            GameTooltip:AddLine(lbl .. " · " .. tostring(cnt), self.locColor[1], self.locColor[2], self.locColor[3])
            GameTooltip:AddLine(ns.Text("locChipTip"), 0.85, 0.90, 0.94, true)
            GameTooltip:Show()
        end)
        chip:HookScript("OnLeave", function(self)
            GameTooltip:Hide()
            if not self.selected and (self.locCount or 0) == 0 and self.locKey ~= "all" then
                self.text:SetTextColor(UI.Theme.muted[1] * 0.7, UI.Theme.muted[2] * 0.7, UI.Theme.muted[3] * 0.7, 1)
            end
        end)
        locBar.chips[i] = chip
    end
    locBar:Hide()
    f.locBar = locBar

    local colBar = UI.Frame("Frame", nil, f)
    colBar:SetHeight(24)
    UI.Surface(colBar, 0.10, 0.14, 0.18, 0.96)
    local function makeColBtn(key, w, align)
        local btn = UI.Frame("Button", nil, colBar)
        btn:SetHeight(22)
        if w then btn:SetWidth(w) end
        btn.label = UI.Label(btn, "", 11)
        btn.label:SetPoint("LEFT", 6, 0)
        btn.label:SetPoint("RIGHT", -6, 0)
        btn.label:SetJustifyH(align or "LEFT")
        btn:SetScript("OnEnter", function(s) s.label:SetTextColor(1, 0.88, 0.55, 1) end)
        btn:SetScript("OnLeave", function() if colBar.Sync then colBar:Sync() end end)
        btn:SetScript("OnClick", function() ns.PriceCatalog.ToggleSort(key) end)
        return btn
    end
    colBar.price = makeColBtn("price", 128, "RIGHT")
    colBar.price:SetPoint("LEFT", colBar, "LEFT", 2, 0)
    colBar.time = makeColBtn("time", 88, "RIGHT")
    colBar.time:SetPoint("RIGHT", colBar, "RIGHT", -16, 0)
    colBar.detail = makeColBtn("detail", 74, "CENTER")
    colBar.detail:SetPoint("RIGHT", colBar.time, "LEFT", -2, 0)
    colBar.name = makeColBtn("name", nil, "LEFT")
    colBar.name:SetPoint("LEFT", colBar.price, "RIGHT", 6, 0)
    colBar.name:SetPoint("RIGHT", colBar.detail, "LEFT", -2, 0)
    function colBar:Sync()
        local sk = ns.PriceCatalog.sortKey or "price"
        local arrow = (ns.PriceCatalog.sortAsc ~= false) and " |cffffd166▲|r" or " |cffffd166▼|r"
        local _, detailLabel = ns.PriceCatalog.DetailColumn()
        local defs = {
            { btn = self.price, key = "price", text = koText("가격", "Price") },
            { btn = self.name, key = "name", text = koText("이름", "Name") },
            { btn = self.detail, key = "detail", text = detailLabel },
            { btn = self.time, key = "time", text = koText("조회 시각", "Updated") },
        }
        for _, d in ipairs(defs) do
            local active = (sk == d.key)
            d.btn.label:SetText(d.text .. (active and arrow or ""))
            d.btn.label:SetTextColor(unpack(active and UI.Theme.accent or UI.Theme.muted))
        end
    end
    colBar:Hide()
    f.priceColBar = colBar

    f.searchClear = UI.Frame("Button", nil, f.search); f.searchClear:SetSize(20, 20)
    f.searchClear:SetPoint("RIGHT", -3, 0)
    f.searchClear.text = f.searchClear:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.searchClear.text:SetPoint("CENTER"); f.searchClear.text:SetText("\195\151")
    f.searchClear.text:SetTextColor(unpack(UI.Theme.muted))
    f.searchClear:SetScript("OnEnter", function(self) self.text:SetTextColor(unpack(UI.Theme.warn)) end)
    f.searchClear:SetScript("OnLeave", function(self) self.text:SetTextColor(unpack(UI.Theme.muted)) end)
    f.searchClear:SetScript("OnClick", function() f.search:SetText(""); f.search:ClearFocus() end)
    f.searchClear:Hide()
    local function searchLook()
        local active = (f.search:GetText() or "") ~= ""
        f.searchClear:SetShown(active)
        if f.search.SetBackdropBorderColor then
            f.search:SetBackdropBorderColor(unpack(active and UI.Theme.accent or UI.Theme.border))
        end
    end
    f.search:SetScript("OnTextChanged", function()
        searchLook()
        ns.filterCategory = nil; if ns.scroll then ns.scroll:SetVerticalScroll(0); ns.Refresh() end
    end)
    f.search:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(ns.Text("help"), 1, 1, 1, true); GameTooltip:Show()
    end)
    f.search:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.status = UI.Label(f, ""); f.status:SetPoint("TOPLEFT", 16, -137); f.status:SetWidth(810)

    f.sideScroll = CreateFrame("ScrollFrame", nil, f)
    f.sideScroll:SetPoint("TOPLEFT", 12, -158); f.sideScroll:SetSize(130, 407)
    f.sidebar = UI.Frame("Frame", nil, f.sideScroll); f.sidebar:SetSize(130, 407); UI.Surface(f.sidebar, .07, .11, .14)
    if ns.Skin then ns.Skin.Card(f.sidebar) end
    f.sideScroll:SetScrollChild(f.sidebar); f.sideScroll:EnableMouseWheel(true)
    f.sideScroll:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 54)))
        if f.sideScrollBar then f.sideScrollBar:Sync() end
    end)
    if ns.GamePad and ns.GamePad.AttachScrollFrameBar then
        f.sideScrollBar = ns.GamePad.AttachScrollFrameBar(f.sideScroll, {
            parent = f, anchor = f.sideScroll, rightOffset = -1, topOffset = -2, bottomOffset = 2,
        })
    end
    ns.scroll = CreateFrame("ScrollFrame", "BayzUIBagsScroll", f, "UIPanelScrollFrameTemplate")
    ns.scroll:SetPoint("TOPLEFT", 148, -159); ns.scroll:SetPoint("BOTTOMRIGHT", -28, 100)

    f.__bzHasResizeGrip = true
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16); grip:SetPoint("BOTTOMRIGHT", -2, 2); grip:SetFrameLevel(f:GetFrameLevel() + 20)
    if ns.GamePad and ns.GamePad.StyleResizeGrip then ns.GamePad.StyleResizeGrip(grip, f, -2, 2) end
    if ns.GamePad and ns.GamePad.AttachResize then
        ns.GamePad.AttachResize(f, f, {
            grip = false, min = 0.65, max = 1.4, step = 0.05, lockTopLeft = false,
            canResize = function() return not ns.LayoutLocked() end,
            get = function() return ns.cfg.scale or 1 end,
            set = function(s)
                ns.cfg.scale = s
                ns.ResizeWindow(f:GetWidth(), f:GetHeight(), s)
                if ns.UpdateOptions then pcall(ns.UpdateOptions) end
            end,
        })
    end
    local function stopResize(self)
        self.drag = nil; self:SetScript("OnUpdate", nil)
        if ns.UpdateOptions then pcall(ns.UpdateOptions) end
    end
    local function dragTick(self)
        local d = self.drag
        if not d then return end
        if ns.LayoutLocked() or (IsMouseButtonDown and not IsMouseButtonDown("LeftButton")) then
            stopResize(self); return
        end
        local x, y = GetCursorPosition()
        x, y = x / d.scale, y / d.scale
        local cols = math.max(6, math.min(20, d.cols + math.floor((x - d.x) / (ns.cfg.size + 4) + .5)))
        local height = math.max(399, math.min(1400, math.floor(d.height + (d.y - y) + .5)))
        if cols ~= ns.cfg.columns or height ~= ns.cfg.windowHeight then
            ns.cfg.columns, ns.cfg.windowHeight = cols, height
            ns.Refresh()
        end
    end
    grip:SetScript("OnMouseDown", function(self, mouse)
        if ns.LayoutLocked() then return end

        if mouse == "RightButton" then ns.cfg.windowHeight, ns.cfg.maxHeight = nil, nil; ns.Refresh(); return end
        if mouse ~= "LeftButton" then return end
        local scale = f:GetEffectiveScale()
        local x, y = GetCursorPosition()

        local graphHeight = f.graph and f.graph:IsShown() and (ns.PriceGraph.HEIGHT + 8) or 0
        self.drag = { x = x / scale, y = y / scale, scale = scale, cols = ns.cfg.columns,
            height = math.max(399, f:GetHeight() - graphHeight) }
        self:SetScript("OnUpdate", dragTick)
    end)
    grip:SetScript("OnMouseUp", stopResize)
    grip:SetScript("OnHide", stopResize)
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(ns.Lang and ns.Lang("끌어서 창 크기 조절", "Drag to resize") or "Drag to resize", 1, 1, 1)
        GameTooltip:AddLine(ns.Lang and ns.Lang("오른쪽 클릭: 높이 자동", "Right-click: automatic height") or "Right-click: automatic height", .7, .75, .8)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.resizeGrip = grip
    ns.scroll:HookScript("OnVerticalScroll", function() if ns.mode == "prices" then ns.priceScrollDirty = true end end)
    ns.content = CreateFrame("Frame", nil, ns.scroll); ns.content:SetSize(626, 1); ns.scroll:SetScrollChild(ns.content)
    ns.scroll:HookScript("OnScrollRangeChanged", syncScrollBar)
    ns.scroll:HookScript("OnSizeChanged", function()
        syncScrollBar()
    if ns.RefreshDisenchant then ns.RefreshDisenchant() end
        if ns.mode == "prices" then ns.priceScrollDirty = true end
    end)
    f.emptyMessage = UI.Label(ns.content, ""); f.emptyMessage:SetPoint("TOPLEFT", 12, -16); f.emptyMessage:SetWidth(580)
    f.footer = UI.Label(f, ""); f.footer:SetPoint("BOTTOMLEFT", 16, 73); f.footer:SetWidth(800)

    local footerHit = CreateFrame("Button", nil, f)
    footerHit:SetPoint("BOTTOMLEFT", 14, 68)
    footerHit:SetSize(220, 20)
    footerHit:SetScript("OnEnter", function(self)
        if not (ns.MoneyLog and ns.MoneyLog.LedgerSummary) then return end
        local sum = ns.MoneyLog.LedgerSummary()
        local isKo = (ns.Lang and ns.Lang("ko", "en") == "ko")
        local function signed(c)
            if c > 0 then return "|cff7fd07f+" .. ns.Money(c) .. "|r"
            elseif c < 0 then return "|cffe77070-" .. ns.Money(-c) .. "|r"
            else return ns.Money(0) end
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(isKo and "골드 원장 · 거래 내역" or "Gold Ledger & Trade History", 1, 0.82, 0.35)
        GameTooltip:AddDoubleLine(isKo and "오늘 수입" or "Today earned", "|cff7fd07f+" .. ns.Money(sum.todayGain) .. "|r", 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine(isKo and "오늘 지출" or "Today spent", "|cffe77070-" .. ns.Money(sum.todaySpend) .. "|r", 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine(isKo and "오늘 순수익" or "Today net", signed(sum.todayNet), 0.9, 0.9, 0.9, 1, 1, 1)
        GameTooltip:AddDoubleLine(isKo and "이번 세션" or "Session net", signed(sum.sessionNet), 0.8, 0.8, 0.8, 1, 1, 1)
        if sum.gph ~= 0 then
            GameTooltip:AddDoubleLine(isKo and "시간당 골드 (GPH)" or "Gold / hour", signed(sum.gph), 0.8, 0.8, 0.8, 1, 1, 1)
        end
        if sum.goalCopper and sum.goalCopper > 0 then
            GameTooltip:AddDoubleLine(isKo and "일일 목표" or "Daily goal",
                string.format("%s (%d%%)", ns.Money(sum.goalCopper), sum.goalPct or 0), 0.95, 0.82, 0.35, 1, 1, 1)
        end
        local trades = ns.MoneyLog.GetTradeHistory and ns.MoneyLog.GetTradeHistory() or {}
        if #trades > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(isKo and "최근 거래" or "Recent trades", 0.72, 0.85, 0.98)
            for i = 1, math.min(3, #trades) do
                local t = trades[i]
                GameTooltip:AddDoubleLine((t.stamp or "") .. " " .. (t.partner or "?"),
                    (t.getMoney > 0 and ("+" .. ns.Money(t.getMoney)) or "") .. (t.giveMoney > 0 and (" -" .. ns.Money(t.giveMoney)) or ""),
                    0.85, 0.85, 0.85, 1, 0.9, 0.6)
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(isKo and "클릭: 골드 원장 · 거래 내역 창 열기" or "Click: Open Gold Ledger & Trade Log", 0.65, 0.9, 0.7)
        GameTooltip:Show()
    end)
    footerHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    footerHit:SetScript("OnClick", function() if ns.OpenLedgerWindow then ns.OpenLedgerWindow() end end)
    f.footerHit = footerHit
    f.queue = UI.Label(f, ""); f.queue:SetPoint("BOTTOMLEFT", 16, 46); f.queue:SetWidth(610)
    f.next = UI.Button(f, ns.T("next"), 140, function() ns.NextMove() end); f.next:SetPoint("BOTTOMRIGHT", -16, 40)
    f.cancel = UI.Button(f, ns.T("stop"), 65, function() ns.moveQueue = nil; ns.Refresh() end); f.cancel:SetPoint("RIGHT", f.next, "LEFT", -5, 0)
    f.scan = UI.Button(f, ns.T("scan"), 155, function() ns.Auction.Start("full") end); f.scan:SetPoint("BOTTOMLEFT", 16, 40)
    attachSimpleTip(f.scan, function() return ns.T("scan") end, "scanFullTip", "ANCHOR_TOP")
    f.bagScan = UI.Button(f, ns.T("bagScan"), 155, function() ns.Auction.Start("bags") end); f.bagScan:SetPoint("LEFT", f.scan, "RIGHT", 6, 0)
    attachSimpleTip(f.bagScan, function() return ns.T("bagScan") end, "scanBagsTip", "ANCHOR_TOP")
    f.stopScan = UI.Button(f, ns.T("stop"), 70, function() ns.Auction.Stop() end); f.stopScan:SetPoint("LEFT", f.bagScan, "RIGHT", 6, 0)
    attachSimpleTip(f.stopScan, function() return ns.T("stop") end, "stopScanTip", "ANCHOR_TOP")

    f.clearNew = UI.Button(f, ns.T("new") .. " ✓", 110, function() ns.newItems = {}; ns.Refresh() end); f.clearNew:SetPoint("BOTTOMRIGHT", -16, 10)
    attachSimpleTip(f.clearNew, function() return ns.T("new") end, "clearNewTip", "ANCHOR_TOP")
    f.buyBank = UI.Button(f, "+ " .. ns.T("bank"), 110, function()
        if ns.state.bank and not API.InCombat() and BuyBankSlot then BuyBankSlot() end
    end); f.buyBank:SetPoint("BOTTOMRIGHT", -16, 10)
    attachSimpleTip(f.buyBank, function() return "+ " .. ns.T("bank") end, "buyBankTip", "ANCHOR_TOP")
    f.sort = UI.Button(f, ns.Text("sort"), 72, function() ns.SortStorage() end); f.sort:SetPoint("BOTTOMRIGHT", -130, 10)
    f.sort:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(ns.Text("sortHelp"), 1, 1, 1, true); GameTooltip:Show()
    end)
    f.sort:HookScript("OnLeave", function() GameTooltip:Hide() end)
    UI.SetIcon(f.scan, UI.icons.prices); UI.SetIcon(f.bagScan, UI.icons.bags); UI.SetIcon(f.stopScan, UI.icons.stop)
    UI.SetIcon(f.next, UI.icons.bags); UI.SetIcon(f.cancel, UI.icons.stop)
    UI.SetIcon(f.clearNew, UI.icons.new); UI.SetIcon(f.buyBank, UI.icons.bank); UI.SetIcon(f.sort, UI.icons.bags)
    f:SetScript("OnHide", function()
        ns.moveQueue = nil
        if ns.menu then ns.menu:Hide() end
        if f.ahFilterMenu then f.ahFilterMenu:Hide() end
        GameTooltip:Hide()
    end)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "BayzUIBagsWindow" end
    f:Hide()
end
local function renderSidebar(sections)
    local prices = ns.mode == "prices"
    local allAlts = (not prices) and ns.IsAllCharacters and ns.IsAllCharacters()
    local all = { { id = false, name = ns.T("show") .. " · " .. ns.T("grid"), depth = 0 } }
    for _, s in ipairs(sections) do all[#all + 1] = s end
    if prices then all = ns.PriceCatalog.Categories() end

    if not prices and not allAlts and ns.filterCategory then
        local selected = ns.filterCategory; ns.filterCategory = nil
        sections = ns.BuildModel(ns.Snapshot(), ns.window.search:GetText())
        ns.filterCategory = selected
        all = { all[1] }; for _, s in ipairs(sections) do all[#all + 1] = s end
    end
    local yCursor = 6
    for i, section in ipairs(all) do
        local b = sidebar[i]
        if not b then
            b = UI.Button(ns.window.sidebar, "", 118, function(self, mouse)
                if ns.mode == "prices" then
                    ns.PriceCatalog.SelectNode(self.sel1, self.sel2, self.sel3)
                elseif mouse == "RightButton" and self.category and not (ns.IsAllCharacters and ns.IsAllCharacters()) then
                    ns.CategoryMenu(self.category)
                else
                    ns.filterCategory = self.category; ns.scroll:SetVerticalScroll(0); ns.Refresh()
                end
            end)
            b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            b:SetScript("OnReceiveDrag", function(self) if ns.mode ~= "prices" and not (ns.IsAllCharacters and ns.IsAllCharacters()) and self.category then ns.AssignItem(self.category) end end)
            b.guideBar = ns.window.sidebar:CreateTexture(nil, "ARTWORK")
            b.guideBar:SetWidth(2)
            b.guideBar:SetColorTexture(UI.Theme.border[1], UI.Theme.border[2], UI.Theme.border[3], 0.85)
            b.guideBar:Hide()
            sidebar[i] = b
        end
        local depth = prices and (tonumber(section.depth) or 0) or 0
        local indent = (depth == 1 and 11) or (depth >= 2 and 20) or 0
        local rowH = (depth > 0) and 22 or 24
        local btnW = 118 - indent
        b.category = section.id
        b.sel1, b.sel2, b.sel3 = section.sel1, section.sel2, section.sel3
        b:SetSize(btnW, rowH)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 6 + indent, -yCursor)
        local tex = prices and (section.iconTex or UI.CategoryIcon(section.icon)) or (section.isAllCharGroup and UI.icons.characters or UI.CategoryIcon(section.id))
        UI.SetIcon(b, tex)
        if b.icon then
            local icSz = (depth > 0) and 14 or UI.Sizes.buttonIcon
            b.icon:SetSize(icSz, icSz)
            b.icon:SetPoint("LEFT", (depth > 0) and 5 or 7, 0)
            b.icon:SetTexCoord(0, 1, 0, 1)
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT", (depth > 0) and 23 or 29, 0)
            b.text:SetWidth(math.max(20, btnW - ((depth > 0) and 27 or 35)))
        end
        b.text:SetText(section.name .. (section.count and ("  " .. section.count) or ""))
        b.text:SetJustifyH("LEFT")
        local selected = ns.filterCategory == section.id
        if prices then selected = ns.PriceCatalog.IsSelected(section) end
        UI.Selected(b, selected)
        if depth > 0 and not selected then
            b:SetBackdropColor(0.085, 0.120, 0.150, 0.94)
        end
        if b.guideBar then
            if depth > 0 then
                b.guideBar:ClearAllPoints()
                b.guideBar:SetPoint("TOPLEFT", ns.window.sidebar, "TOPLEFT", (depth >= 2) and 19 or 10, -yCursor - 1)
                b.guideBar:SetHeight(rowH - 2)
                local gc = selected and UI.Theme.accent or UI.Theme.border
                b.guideBar:SetColorTexture(gc[1], gc[2], gc[3], selected and 0.95 or 0.65)
                b.guideBar:Show()
            else
                b.guideBar:Hide()
            end
        end
        b:Show()
        yCursor = yCursor + rowH + (depth > 0 and 2 or 3)
    end
    for i = #all + 1, #sidebar do
        sidebar[i]:Hide()
        if sidebar[i].guideBar then sidebar[i].guideBar:Hide() end
    end
    ns.window.sidebar:SetHeight(math.max(1, yCursor + 6))
    ns.sidebarHeight = yCursor + 6
    if ns.window.sideScrollBar then ns.window.sideScrollBar:Sync() end
end
local function renderBags(snapshot)
    local ordered = ns.BagBarContainers(snapshot, ns.storage)
    local summary = ns.FreeSpace(snapshot, ns.storage)
    for i, bag in ipairs(ordered) do
        local b = bagButtons[i]
        if not b then
            b = UI.Button(ns.window, "", UI.Sizes.bagButton, function(self)

                if API.CursorBusy() then ns.DropCursorIntoBag(self.bag) end
            end)
            b:SetHeight(UI.Sizes.bagButton); b.text:Hide()
            b.bagIcon = b:CreateTexture(nil, "ARTWORK"); b.bagIcon:SetPoint("TOPLEFT", 3, -3); b.bagIcon:SetPoint("BOTTOMRIGHT", -3, 3)
            b.freeText = UI.Label(b, "", 11); b.freeText:SetPoint("BOTTOMRIGHT", -3, 3)
            b.freeText:SetTextColor(1, 1, 1, 1)
            b:SetScript("OnReceiveDrag", b:GetScript("OnClick"))
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                ns.HoldTooltipTag(GameTooltip)
                local inv = API.BagInventory(self.bag)
                if inv and API.UsableSnapshot() then
                    GameTooltip:SetInventoryItem("player", inv)
                else GameTooltip:AddLine(ns.T("empty") .. ": " .. self.free) end
                local label = self.kind == "keys" and ns.Text("keyring") or (self.kind == "reagent" and ns.Text("reagentBag")) or (self.bag == 0 and ns.Text("backpack")) or ns.T(ns.storage)
                GameTooltip:AddLine(label .. " · " .. ns.T("empty") .. ": " .. self.free .. "/" .. self.slots, .94, .72, .42)
                if self.bag == 0 then GameTooltip:AddLine(ns.T("empty") .. " (" .. ns.T("bags") .. "): " .. self.totalFree, .94, .72, .42) end
                ns.ReleaseTooltipTag(GameTooltip)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            bagButtons[i] = b
        end
        b.bag, b.free, b.slots, b.kind, b.totalFree = bag.bag, bag.free, bag.slots, ns.BagKind(bag, ns.storage), summary.total
        b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 16 + (i - 1) * 41, 10)
        local liveIcon = API.UsableSnapshot() and API.BagIcon(bag.bag)
        b.bagIcon:ClearAllPoints(); b.bagIcon:SetPoint("TOPLEFT", 3, -3); b.bagIcon:SetPoint("BOTTOMRIGHT", -3, 3)
        b.bagIcon:SetTexCoord(0, 1, 0, 1)
        b.bagIcon:SetTexture(liveIcon or bag.icon or (bag.bag == API.Keyring() and UI.icons.keys) or (bag.bag == 0 and UI.icons.bags) or UI.icons.other)
        if b.kind == "keys" then
            b.bagIcon:SetTexture(UI.icons.keys)
        end
        b.freeText:SetText(b.kind == "keys" and "" or (bag.bag == 0 and ("(" .. summary.total .. ")")) or bag.free)
        b:SetBackdropBorderColor(unpack(UI.Theme.accent)); b:Show()
    end
    for i = #ordered + 1, #bagButtons do bagButtons[i]:Hide() end
    ns.bagBarCount = #ordered
end
function ns.BagLayout()
    local lanes = ns.cfg.view == "sections" and ns.cfg.sectionColumns or 1
    local columns, step = ns.cfg.columns, ns.cfg.size + 4
    local layout = { lanes = lanes, columns = {}, widths = {}, offsets = {} }
    local contentWidth = columns * step - lanes * 4 + (lanes - 1) * 10

    layout.width = math.max(560, 41 * (ns.bagBarCount or 7) + 270, contentWidth + 176)
    layout.contentWidth = layout.width - 176
    local spare = layout.contentWidth - contentWidth
    local x = 0
    for lane = 1, lanes do
        local count = math.floor(columns / lanes) + (lane <= columns % lanes and 1 or 0)
        local extra = math.floor(spare / lanes) + (lane <= spare % lanes and 1 or 0)
        layout.columns[lane] = count
        layout.widths[lane] = count * step - 4 + extra

        layout.columns[lane] = math.max(count, math.floor((layout.widths[lane] + 4) / step))
        layout.offsets[lane] = x
        x = x + layout.widths[lane] + 10
    end
    return layout
end

local function sorter()
    if not C_Container or ns.selected ~= ns.player or ns.mode == "prices" then return nil end
    if ns.storage == "bags" then return C_Container.SortBags end
    if ns.storage == "bank" and ns.state.bank then return C_Container.SortBankBags end
    return nil
end
function ns.SortStorage()
    local fn = sorter()
    if type(fn) ~= "function" then return end
    if API.InCombat() then ns.Print(ns.Text("combat")); return end
    ns.moveQueue = nil

    ns.NoHoldFor(3)
    pcall(fn)
end

local function currencyCount(n)
    if type(BreakUpLargeNumbers) == "function" then
        local ok, text = pcall(BreakUpLargeNumbers, n)
        if ok and type(text) == "string" then return text end
    end
    return tostring(n)
end
local function currencyButton(f, i)
    f.currencies = f.currencies or {}
    local b = f.currencies[i]
    if b then return b end
    b = CreateFrame("Frame", nil, f); b:SetSize(40, 16); b:EnableMouse(true)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(14, 14); b.icon:SetPoint("LEFT", 0, 0)
    b.text = UI.Label(b, ""); b.text:SetPoint("LEFT", b.icon, "RIGHT", 3, 0)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        ns.HoldTooltipTag(GameTooltip)
        local shown = false
        if self.live and self.id and type(GameTooltip.SetCurrencyByID) == "function" then
            shown = pcall(GameTooltip.SetCurrencyByID, GameTooltip, self.id) and (GameTooltip:NumLines() or 0) > 0
        end
        if not shown then
            GameTooltip:AddLine(self.name or "?", 1, 1, 1)
            GameTooltip:AddLine(self.countText or "", .94, .72, .42)
        end
        ns.ReleaseTooltipTag(GameTooltip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    f.currencies[i] = b
    return b
end
function ns.RenderCurrencies()
    local f = ns.window
    if not f then return end
    if ns.LayoutLocked() then ns.layoutPending = true; return end
    local list, live = nil, ns.selected == ns.player
    if ns.mode ~= "prices" and not ns.moveQueue then
        if live then ns.SaveCurrencies() end
        local char = ns.db.characters[ns.selected]
        list = char and char.currencies
        if live and type(list) ~= "table" then list = ns.ReadCurrencies() end
    end
    local x, room, shown = 16, (f:GetWidth() or 500) - 32, 0
    for i, c in ipairs(type(list) == "table" and list or {}) do
        local b = currencyButton(f, i)
        b.id, b.name, b.live = c.id, c.name, live
        b.countText = currencyCount(c.count or 0)
        b.icon:SetTexture(c.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        b.text:SetText(b.countText)
        local width = 17 + math.ceil(b.text:GetStringWidth() or 0)
        if x + width - 16 > room then break end
        b:SetWidth(width); b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, 52); b:Show()
        shown, x = i, x + width + 12
    end
    for i = shown + 1, #(f.currencies or {}) do f.currencies[i]:Hide() end
end
local function allCharsMoney()
    local total, count = 0, 0
    for _, char in pairs(ns.db and ns.db.characters or {}) do
        if type(char) == "table" and char.realm == ns.realm then
            count = count + 1
            total = total + (tonumber(char.money) or 0)
        end
    end
    return total, count
end
local function footerText(snapshot, allHits, allItems)
    if ns.IsAllCharacters and ns.IsAllCharacters() then
        local totalGold, charCount = allCharsMoney()
        return string.format(ns.Text("allAltsFooter"), charCount, ns.Money(totalGold), allHits or 0, allItems or 0)
    end
    local char = ns.db.characters[ns.selected] or {}
    local space = ns.FreeSpace(snapshot, ns.storage)

    local extra = {}
    if space.reagent > 0 then extra[#extra + 1] = ns.T("materials") .. " " .. space.reagent end
    if space.special > 0 then extra[#extra + 1] = ns.Text("special") .. " " .. space.special end
    local freeText = ns.T("empty") .. ": " .. space.total
    if #extra > 0 then
        if space.total == space.general + space.reagent + space.special then
            table.insert(extra, 1, ns.Text("general") .. " " .. space.general)
            freeText = freeText .. " (" .. table.concat(extra, " · ") .. ")"
        else
            freeText = freeText .. " · " .. table.concat(extra, " · ")
        end
    end
    if space.keys > 0 then freeText = freeText .. " · " .. ns.Text("keyring") .. " " .. space.keys end
    return ns.Money(char.money) .. "    " .. freeText
end

local function drawInPlace(b, e)
    b.entry = e
    b.icon:SetTexture(e.icon or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
    b.icon:SetAlpha(e.locked and .45 or 1)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality or 1]
    local bagInfo = e.bag and ns.bagInfo and ns.bagInfo[e.bag]
    local bagKind = (bagInfo and bagInfo.kind) or (e.bag and ns.bagKinds and ns.bagKinds[e.bag]) or e.bagKind
    local bagColor = bagInfo and bagInfo.color
    if e.empty then
        local bc = bagColor or { 0.52, 0.64, 0.74 }
        b:SetBackdropBorderColor(bc[1], bc[2], bc[3], 0.95)
    else
        b:SetBackdropBorderColor(c and c.r or .2, c and c.g or .3, c and c.b or .35, 1)
    end
    b.count:SetText((e.count or 0) > 1 and e.count or "")
    b.tag:SetText(ns.cfg.labels and ns.ItemTag(e) or "")
    b.level:SetText(ns.cfg.itemLevel and API.IsEquipment(e) and e.level or "")
    b.level:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
    b.fresh:SetShown(ns.storage == "bags" and ns.selected == ns.player and ns.newItems[e.id] == true)
    b.lock:SetShown(e.id ~= nil and ns.Locks.IsLocked(e.id, ns.selected))
    b.questBang:SetShown(e.questStart == true)
    b.questDone:SetShown(not e.empty and spentShown(e))
    applyItemBadges(b, e)
    if b.secure then b.secure.bzEntry = e end
end

local function renderCombat(f)
    ns.layoutPending = true
    if ns.mode == "prices" then return end
    f.footer:SetText(footerText(ns.Snapshot()))
    ns.RenderCurrencies()
    if not API.UsableSnapshot() then return end
    for _, b in ipairs(items) do
        local e = b.entry

        if b:IsShown() and e and e.bag and e.slot and (e.empty or not e.sources or #e.sources <= 1) then
            local live = API.Item(e.bag, e.slot)
            if live and live.id and (e.empty or live.id ~= e.id) then
                live.bag, live.slot = e.bag, e.slot
                local fresh = ns.Enrich(ns.Copy(live)); fresh.sources = { live }
                drawInPlace(b, fresh)
                e = fresh
            end
        end
        if b:IsShown() and e and not e.empty then
            local total, locked = 0, false
            for _, source in ipairs(e.sources or { e }) do
                local live = source.bag and source.slot and API.Item(source.bag, source.slot)
                if live and live.id == e.id then
                    total = total + (live.count or 0)
                    locked = locked or live.locked
                end
            end
            e.count = total
            b.count:SetText(total > 1 and total or "")
            b.icon:SetAlpha(total == 0 and .18 or (locked and .45 or 1))
            if b.secure then
                local source = e.sources and e.sources[1] or e
                updateCooldown(b.secure, source, total == 0)
            end
        end
    end
end

function ns.NoHoldFor(seconds)
    ns.noHoldUntil = math.max(ns.noHoldUntil or 0, GetTime() + seconds)
    if ns.WakeEvents then ns.WakeEvents() end
end

local HANDOVER_WINDOWS = { merchant = { "MerchantFrame" }, mail = { "MailFrame" }, trade = { "TradeFrame" },
    auction = { "AuctionHouseFrame", "AuctionFrame" } }
function ns.HandoverOpen()
    local st = ns.state or {}
    if st.bank then return true end
    for key, names in pairs(HANDOVER_WINDOWS) do
        if st[key] then
            local known, shown = false, false
            for _, name in ipairs(names) do
                local w = _G[name]
                if type(w) == "table" and type(w.IsShown) == "function" then
                    known = true
                    local ok, isShown = pcall(w.IsShown, w)
                    if ok and isShown then shown = true end
                end
            end

            if shown or not known then return true end
        end
    end
    return false
end
function ns.HoldPlaces()
    local f = ns.window
    if not f or not f:IsShown() or ns.mode == "prices" or not API.UsableSnapshot() then return false end
    if not ns.HandoverOpen() then return false end
    if ns.moveQueue or API.CursorBusy() or GetTime() < (ns.noHoldUntil or 0) then return false end
    return f:IsMouseOver() and true or false
end

local function renderHold(f)
    local boxed = {}
    for _, b in ipairs(items) do
        local e = b.entry
        if b:IsShown() and e then
            if e.bag and e.slot and b.place then
                local live = API.Item(e.bag, e.slot)
                if live and live.id and (e.empty or live.id ~= e.id) then return false end
            end
            for _, source in ipairs(e.sources or { e }) do
                if source.bag and source.slot then boxed[source.bag .. ":" .. source.slot] = true end
            end
            if e.bag and e.slot then boxed[e.bag .. ":" .. e.slot] = true end
        end
    end

    local snapshot = ns.Snapshot()
    for _, item in ipairs(snapshot and snapshot.items or {}) do
        if item.bag and item.slot and not boxed[item.bag .. ":" .. item.slot] then return false end
    end
    ns.holdPending = true
    f.footer:SetText(footerText(snapshot))
    ns.RenderCurrencies()
    for _, b in ipairs(items) do
        local e, place = b.entry, b.place
        if b:IsShown() and e and e.bag and e.slot and place and not e.empty then
            local live = API.Item(e.bag, e.slot)
            if not live then
                e.count, e.locked = 0, false
                if not place[5] then placeButton(b, place[1], place[2], place[3], place[4], true) end
                b.count:SetText(""); b.icon:SetAlpha(.18)
                b.lock:Hide(); b.questBang:Hide(); b.questDone:Hide(); b.fresh:Hide(); b.level:SetText(""); b.tag:SetText("")
                if b.upgradeArrow then b.upgradeArrow:Hide() end
                if b.wishStar then b.wishStar:Hide() end
                if b.ahCoin then b.ahCoin:Hide() end
                if b.secure then updateCooldown(b.secure, e, true) end
            else
                e.count, e.locked = live.count or 0, live.locked
                b.count:SetText(e.count > 1 and e.count or ""); b.icon:SetAlpha(live.locked and .45 or 1)
                if b.secure then updateCooldown(b.secure, e, false) end
            end
        end
    end
    return true
end

function ns.Render(bagChange)
    local f = ns.window
    if not f or not ns.cfg then return end
    if ns.LayoutLocked() then renderCombat(f); return end
    if bagChange and ns.laidOut and ns.HoldPlaces() and renderHold(f) then return end
    ns.layoutPending, ns.holdPending = false, false
    local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
    buildPass = { clock = clock, start = clock and clock() or 0, made = 0, short = false }
    local layout = ns.BagLayout()
    local desiredWidth = layout.width
    ns.ResizeWindow(desiredWidth, f:GetHeight(), ns.cfg.scale)
    local winOpacity = tonumber(ns.cfg.opacity) or 1
    f:SetAlpha(1)
    if ns.Skin and ns.Skin.WindowAlpha then ns.Skin.WindowAlpha(f, winOpacity) end
    if f.headerBg then f.headerBg:SetAlpha((UI.Theme.panel[4] or .96) * winOpacity) end
    local prices = ns.mode == "prices"
    local allAlts = (not prices) and ns.IsAllCharacters and ns.IsAllCharacters()
    f.character:SetWidth(desiredWidth - 32); f.character.text:SetWidth(desiredWidth - 88)
    if prices then
        f.ahFilterBtn:Show()
        local fltOn = ns.PriceCatalog.HasActiveFilters()
        local isKoLoc = ns.cfg.language == "koKR" or (ns.cfg.language == "auto" and GetLocale and GetLocale() == "koKR")
        f.ahFilterBtn.text:SetText((isKoLoc and "필터" or "Filter") .. " ▾")
        UI.Selected(f.ahFilterBtn, fltOn)
        f.search:ClearAllPoints()
        f.search:SetPoint("RIGHT", f.ahFilterBtn, "LEFT", -6, 0)
        f.search:SetWidth(math.max(80, desiredWidth - 450))
    else
        f.ahFilterBtn:Hide()
        if f.ahFilterMenu then f.ahFilterMenu:Hide() end
        f.search:ClearAllPoints()
        f.search:SetPoint("TOPRIGHT", -16, -66)
        f.search:SetWidth(math.max(80, desiredWidth - 368))
    end
    f.status:SetWidth(desiredWidth - 32)
    f.footer:SetWidth(desiredWidth - 32); f.queue:SetWidth(desiredWidth - 250); f.emptyMessage:SetWidth(desiredWidth - 64)
    f.title:SetText("BayzUI - Bags")
    f.subtitle:SetText(ns.Text("subtitle"))
    f.optionsButton.text:SetText(ns.T("settings"))
    f.noteButton.text:SetText(ns.Text("itemNote"))
    f.scan.text:SetText(ns.T("scan")); f.bagScan.text:SetText(ns.T("bagScan"))
    f.next.text:SetText(ns.T("next")); f.cancel.text:SetText(ns.T("stop"))
    f.clearNew.text:SetText(ns.T("new") .. " ✓")
    if ns.IsAllCharacters and ns.IsAllCharacters() then
        f.character.text:SetText(ns.Text("allAlts") .. " ▾")
        if f.character.raceIcon then f.character.raceIcon:Hide() end
        UI.SetIcon(f.character, UI.icons.characters)
        if f.character.icon then f.character.icon:SetTexCoord(0, 1, 0, 1) end
    else
        f.character.text:SetText((ns.FormatCharacterLabel and ns.FormatCharacterLabel(ns.selected) or ns.selected) .. " ▾")
        UI.CharacterIcons(f.character, ns.db.characters[ns.selected])
    end
    for key, button in pairs(f.tabs) do
        local selected = (ns.mode or "bags") == key
        button.text:SetText((selected and "✓ " or "") .. ns.T(key)); UI.Selected(button, selected)
    end
    for _, b in ipairs(items) do b:Hide() end
    for _, b in ipairs(headers) do b:Hide() end
    for _, row in ipairs(ns.content.emptySubHeaders or {}) do row:Hide() end
    local snapshot = ns.Snapshot()

    ns.bagKinds, ns.bagInfo = {}, {}
    for _, container in ipairs(snapshot and snapshot.containers or {}) do
        if container.bag ~= nil then
            local kind = ns.BagKind(container, ns.storage)
            ns.bagKinds[container.bag] = kind
            ns.bagInfo[container.bag] = ns.BagFamilyInfo(kind, container.family, ns.storage, container.name)
        end
    end
    local model, err, allSidebar, allHits, allItems, allLocCounts = {}, nil, nil, 0, 0, nil
    if not prices then
        if allAlts then
            local filterChar = type(ns.filterCategory) == "string" and ns.filterCategory:match("^char:(.+)$") or nil
            local locFilter = ns.allCharLoc
            allSidebar, err, allHits, allItems, allLocCounts = ns.Search.AllCharacters(f.search:GetText(), nil, locFilter)
            if filterChar and not err then
                model, err, allHits, allItems, allLocCounts = ns.Search.AllCharacters(f.search:GetText(), filterChar, locFilter)
            else
                model = allSidebar
            end
        else
            model, err = ns.BuildModel(snapshot, f.search:GetText())
        end
    end
    f.sideScroll:Show()
    local graphID = prices and ns.PriceCatalog.selected or nil
    local graphHeight = graphID and (ns.PriceGraph.HEIGHT + 8) or 0
    local colHeaderH = prices and 26 or 0
    local locBarH = allAlts and 28 or 0
    local layoutKey = prices and (graphID and "graph" or "prices") or (allAlts and "allAlts" or "bags")
    if f.priceLayout ~= layoutKey then
        f.priceLayout = layoutKey
        ns.scroll:ClearAllPoints(); ns.scroll:SetPoint("TOPLEFT", 148, -159 - graphHeight - colHeaderH - locBarH); ns.scroll:SetPoint("BOTTOMRIGHT", -28, 100)
    end
    if f.locBar then
        if allAlts then
            renderLocBar(f, desiredWidth, allLocCounts)
        else
            f.locBar:Hide()
        end
    end
    if f.priceColBar then
        if prices then
            f.priceColBar:ClearAllPoints()
            f.priceColBar:SetPoint("TOPLEFT", 148, -159 - graphHeight)
            f.priceColBar:SetPoint("TOPRIGHT", -16, -159 - graphHeight)
            f.priceColBar:Sync()
            f.priceColBar:Show()
        else
            f.priceColBar:Hide()
        end
    end
    if graphID and not f.graph then
        f.graph = ns.PriceGraph.Create(f)
        f.graph:SetPoint("TOPLEFT", 148, -159); f.graph:SetPoint("TOPRIGHT", -16, -159)
    end
    if f.graph then f.graph:SetShown(graphID ~= nil) end
    if prices then
        for _, b in ipairs(bagButtons) do b:Hide() end
        renderSidebar({})
    elseif allAlts then
        for _, b in ipairs(bagButtons) do b:Hide() end
        renderSidebar(allSidebar or {})
    else renderSidebar(model); renderBags(snapshot) end
    local readOnly = not API.UsableSnapshot()
    if allAlts then
        local locSuffix = ns.allCharLoc and (" · " .. ns.Search.LocationLabel(ns.allCharLoc)) or ""
        f.status:SetText(err and (ns.Text("queryError") .. err) or (ns.Text("allAltsStatus") .. locSuffix))
    else
        f.status:SetText(err and (ns.Text("queryError") .. err) or
            ((readOnly and ns.Text("readonly") .. " · " or "") .. ns.T(ns.storage) .. " · " .. stamp(snapshot and snapshot.time)))
        if not snapshot and ns.storage == "bank" then f.status:SetText(ns.Text("bankUnknown")) end
    end
    local free = #(snapshot and snapshot.free or {})
    f.footer:SetText(footerText(snapshot, allHits, allItems))
    f.scan:SetShown(prices); f.bagScan:SetShown(prices); f.stopScan:SetShown(prices)
    local job = ns.Auction.job
    local shared = ns.Auction.TooltipActive()
    f.scan:SetEnabled(not shared); f.bagScan:SetEnabled(not shared); f.stopScan:SetEnabled(not shared and job ~= nil)
    f.scan:SetAlpha(shared and .4 or 1); f.bagScan:SetAlpha(shared and .4 or 1)
    local progress = job and (job.reading and (" " .. job.index .. "/" .. job.count) or " …") or ""
    f.stopScan.text:SetText(ns.T("stop") .. progress)
    local q = ns.moveQueue
    f.next:SetShown(q ~= nil); f.cancel:SetShown(q ~= nil); f.queue:SetText("")
    ns.RenderCurrencies()
    if q then
        local e = q.items[q.index]
        f.queue:SetText(ns.T("move") .. " → " .. (q.target == "bank" and ns.T("bank") or ns.Text(q.target)) .. "  " .. q.index .. "/" .. #q.items .. "  " .. (e and e.name or ns.T("done")) .. (q.pending and " …" or ""))
    end
    f.clearNew:SetShown(ns.storage == "bags" and not prices and not allAlts)
    f.sort.text:SetText(ns.Text("sort"))
    local sortFn = sorter()
    f.sort:SetShown(type(sortFn) == "function" and not allAlts)
    local fullBank = GetNumBankSlots and select(2, GetNumBankSlots())
    local showBuyBank = not API.ModernBank() and ns.storage == "bank" and ns.selected == ns.player and ns.state.bank and not prices and not allAlts and not fullBank
    f.buyBank:SetShown(showBuyBank)
    if f.buyBank:IsShown() and GetBankSlotCost then f.buyBank.text:SetText("+ " .. ns.Money(GetBankSlotCost())) end
    f.sort:ClearAllPoints()
    if f.clearNew:IsShown() then
        f.sort:SetPoint("RIGHT", f.clearNew, "LEFT", -4, 0)
    elseif showBuyBank then
        f.sort:SetPoint("RIGHT", f.buyBank, "LEFT", -4, 0)
    else
        f.sort:SetPoint("BOTTOMRIGHT", -16, 10)
    end
    f.status:Show()
    local n, h, size, gap = 0, 0, ns.cfg.size, 4
    local width = layout.contentWidth
    if ns.content:GetWidth() ~= width then ns.content:SetWidth(width) end
    if prices then
        local market = ns.db.markets[ns.market]
        f.status:SetText(ns.realm .. " · " .. (shared and ns.Text("ahShared") or ns.Auction.status or (job and (ns.T("scan") .. " …") or (ns.T("cached") .. " · " .. stamp(market and (market.updatedTime or market.fullScan))))))
        f.footer:SetText(ns.T("prices") .. " · " .. ns.market)
        local catalog = ns.PriceCatalog.Get(f.search:GetText())
        local detailKind = (ns.PriceCatalog.DetailColumn())
        if f.priceColBar then f.priceColBar:Sync() end
        ns.visiblePriceWaiting = {}
        local rowPitch, rowH = 34, 31
        h = #catalog.rows * rowPitch
        local first = math.max(1, math.min(#catalog.rows, math.floor(ns.scroll:GetVerticalScroll() / rowPitch) + 1))
        local visible = math.max(1, math.ceil(ns.scroll:GetHeight() / rowPitch) + 2)
        for index = first, math.min(#catalog.rows, first + visible - 1) do
            local id = catalog.rows[index]
            local p = market.items[id]
            local e = ns.Enrich({ id = id, count = 1 })
            if e.name == "#" .. id then ns.visiblePriceWaiting[id] = true end
            n = n + 1
            local b = renderItem(e, n, 0, (index - 1) * rowPitch, width - 4, rowH, true)
            if b then
                b.entry = nil
                b:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.priceID)
                    ns.AddTooltipInfo(GameTooltip, self.priceID); GameTooltip:Show()
                end)
                b.priceID = e.id
                local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality or 1]
                UI.PaintRow(b, index, id == ns.PriceCatalog.selected)
                b.money:ClearAllPoints(); b.money:SetPoint("LEFT", b, "LEFT", 6, 0)
                b.money:SetWidth(118); b.money:SetJustifyH("RIGHT")
                b.money:SetText(ns.Money(p and p.unit or 0))

                b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", b, "LEFT", 132, 0)
                b.icon:SetSize(25, 25)

                b.name:ClearAllPoints(); b.name:SetPoint("LEFT", b, "LEFT", 163, 0)
                b.name:SetWidth(math.max(90, width - 338))
                b.name:SetText(e.name)
                if qc then b.name:SetTextColor(qc.r, qc.g, qc.b, 1) end

                local _, detailStr = ns.PriceCatalog.DetailValue(e, detailKind)
                b.detailVal:ClearAllPoints(); b.detailVal:SetPoint("RIGHT", b, "RIGHT", -90, 0)
                b.detailVal:SetWidth(72)
                b.detailVal:SetText(detailStr)
                b.detailVal:Show()

                b.priceAge:ClearAllPoints(); b.priceAge:SetPoint("RIGHT", b, "RIGHT", -6, 0)
                b.priceAge:SetWidth(80); b.priceAge:SetJustifyH("RIGHT")
                b.priceAge:SetText(stamp(p and p.time))
                b.priceAge:Show()
            end
        end
        if graphID and f.graph then ns.PriceGraph.Draw(f.graph, graphID) end
        if catalog.error then f.status:SetText(ns.Text("queryError") .. catalog.error)
        else
            local searching = ns.PriceCatalog.StatusText(catalog)
            if searching then f.status:SetText(searching) end
        end
        f.footer:SetText(ns.T("prices") .. " · " .. #catalog.rows .. " · " .. ns.market .. "   |cff8398a6" .. ns.Text("priceClickHint") .. "|r")
        for _, label in ipairs(ns.content.freeLabels or {}) do label:Hide() end
    elseif allAlts then
        ns.visiblePriceWaiting = nil
        local headerCount, rowTop = 0, 0
        local rowH, rowGap = 32, 3
        for _, section in ipairs(model) do
            headerCount = headerCount + 1
            rowTop = rowTop + renderHeader(section, headerCount, 0, rowTop, width, 25) + 5
            if not (ns.allCharCollapsed and ns.allCharCollapsed[section.charKey]) then
                for _, e in ipairs(section.items) do
                    n = n + 1
                    local b = renderItem(e, n, 0, rowTop, width - 4, rowH, true)
                    if b then
                        b:SetScript("OnEnter", enterItem)
                        b.count:SetText("")
                        b.tag:SetText("")
                        local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality or 1]
                        if qc then b.name:SetTextColor(qc.r, qc.g, qc.b, 1) end
                        b.name:SetWidth(math.max(80, width - 256))
                        if b.name.SetWordWrap then b.name:SetWordWrap(false) end
                        if b.locBadge then
                            local col = LOC_BADGE_COLORS[e.location] or "|cffcccccc"
                            b.locBadge:ClearAllPoints()
                            b.locBadge:SetPoint("RIGHT", b, "RIGHT", -138, 0)
                            b.locBadge:SetWidth(64)
                            b.locBadge:SetText(col .. "[" .. (e.locationText or e.location or "") .. "]|r")
                            b.locBadge:Show()
                        end
                        local quote = ns.Price and ns.Price(e.id)
                        local unit = type(quote) == "table" and tonumber(quote.unit) or nil
                        local qtyTxt = (e.count or 1) > 1 and ("×" .. tostring(e.count)) or "×1"
                        b.money:ClearAllPoints(); b.money:SetPoint("RIGHT", -8, 0); b.money:SetWidth(124); b.money:SetJustifyH("RIGHT")
                        if unit and unit > 0 then
                            b.money:SetText(qtyTxt .. "  " .. ns.MoneyShort(unit * (e.count or 1), 10))
                        else
                            b.money:SetText(qtyTxt)
                        end
                    end
                    rowTop = rowTop + rowH + rowGap
                end
            end
            rowTop = rowTop + 10
        end
        h = rowTop
        for _, label in ipairs(ns.content.freeLabels or {}) do label:Hide() end
        for i = 1, #(ns.content.emptySubHeaders or {}) do ns.content.emptySubHeaders[i]:Hide() end
    else
        ns.visiblePriceWaiting = nil
        if ns.cfg.view == "grid" or ns.cfg.view == "list" then
            local combined = { id = "all", name = ns.T(ns.storage), count = 0, items = {} }
            local emptySection
            for _, s in ipairs(model) do
                if s.isEmptyBags then
                    emptySection = s
                else
                    for _, e in ipairs(s.items) do combined.items[#combined.items + 1] = e; combined.count = combined.count + e.count end
                end
            end
            if ns.filterCategory == "emptyBags" and emptySection then
                model = { emptySection }
            elseif emptySection then
                model = { combined, emptySection }
            else
                model = { combined }
            end
        end

        local lanes = layout.lanes
        local headerCount, subHeaderCount, rowTop = 0, 0, 0
        for _, sections in ipairs(ns.SectionRows(model, lanes)) do
            local rowHeader, rowBottom = 0, rowTop
            for lane = 1, lanes do
                local section = sections[lane]
                if section then
                    local sw = section.fullWidth and width or layout.widths[lane]
                    rowHeader = math.max(rowHeader, headerHeight(section, sw))
                end
            end
            for lane = 1, lanes do
                local section = sections[lane]
                if section then
                    local x = section.fullWidth and 0 or layout.offsets[lane]
                    local y = rowTop
                    local laneWidth = section.fullWidth and width or layout.widths[lane]
                    headerCount = headerCount + 1
                    y = y + renderHeader(section, headerCount, x, y, laneWidth, rowHeader) + 5
                    if not ns.CategoryConfig(section.id).collapsed then
                        if section.isEmptyBags then
                            local cols = math.max(ns.cfg.columns, math.floor((laneWidth + gap) / (size + gap)))
                            local groups = section.emptyGroups or {}
                            for gi, group in ipairs(groups) do
                                subHeaderCount = subHeaderCount + 1
                                y = y + renderEmptySubHeader(group, subHeaderCount, x, y, laneWidth) + 5
                                for i, e in ipairs(group.slots) do
                                    n = n + 1
                                    local b = renderItem(e, n, x + ((i - 1) % cols) * (size + gap), y + math.floor((i - 1) / cols) * (size + gap), size, size, false)
                                    if b then b:SetScript("OnEnter", enterItem) end
                                end
                                y = y + math.ceil(#group.slots / cols) * (size + gap)
                                if gi < #groups then y = y + 6 end
                            end
                        else
                            local list = ns.cfg.view == "list"
                            local cols = list and 1 or layout.columns[lane]
                            local height = list and 38 or size
                            for i, e in ipairs(section.items) do
                                n = n + 1
                                local b = renderItem(e, n, x + ((i - 1) % cols) * (size + gap), y + math.floor((i - 1) / cols) * (height + gap), list and laneWidth or size, height, list)
                                if b then b:SetScript("OnEnter", enterItem) end
                            end
                            y = y + math.ceil(#section.items / cols) * (height + gap)
                        end
                    end
                    rowBottom = math.max(rowBottom, y)
                end
            end
            rowTop = rowBottom + 12
        end
        h = rowTop
        for _, label in ipairs(ns.content.freeLabels or {}) do label:Hide() end
        for i = subHeaderCount + 1, #(ns.content.emptySubHeaders or {}) do ns.content.emptySubHeaders[i]:Hide() end
    end
    if ns.content:GetHeight() ~= math.max(1, h + 12) then ns.content:SetHeight(math.max(1, h + 12)) end
    hideUnusedSecure()
    ns.laidOut = not prices
    f.emptyMessage:SetShown(n == 0 and (prices or #model == 0))
    if n == 0 then
        f.emptyMessage:SetText(prices and (ns.T("prices") .. ": 0\n\n" .. (shared and ns.Text("ahShared") or ns.Auction.status or (job and (ns.T("scan") .. " …") or ns.Text("ahClosed")))) or (err and ns.Text("queryError") .. err or (allAlts and ns.Text("buyNoResults") or ns.T("empty"))))
    end

    local desiredHeight = ns.cfg.windowHeight and (math.max(399, ns.cfg.windowHeight) + graphHeight)
        or math.max(399, math.min(669 + graphHeight, math.max(h + 272 + graphHeight + locBarH, (ns.sidebarHeight or 0) + 265)))
    ns.ResizeWindow(desiredWidth, desiredHeight)
    syncScrollBar()
    if ns.RefreshDisenchant then ns.RefreshDisenchant() end
    if f.sideScroll:GetHeight() ~= math.max(100, desiredHeight - 258) then f.sideScroll:SetHeight(math.max(100, desiredHeight - 258)) end; if f.sideScrollBar then f.sideScrollBar:Sync() end
    local short = buildPass and buildPass.short
    buildPass = nil
    if short and not ns.buildRedraw and C_Timer and type(C_Timer.After) == "function" then
        ns.buildRedraw = true
        C_Timer.After(0, function() ns.buildRedraw = false; ns.Refresh() end)
    end
end

function ns.Show(storage)
    if not ns.window then return end
    if ns.LayoutLocked() then
        if ns.window:IsShown() then ns.combatVisibility = nil
        else
            if storage then ns.storage, ns.mode = storage, storage end
            ns.combatVisibility = "show"
        end
        ns.layoutPending = true
        return
    end
    if storage then ns.storage, ns.mode = storage, storage end
    ns.combatVisibility = nil
    ns.window:Show(); ns.Refresh()
end
function ns.Hide()
    if not ns.window then return end
    if ns.LayoutLocked() then
        ns.combatVisibility = ns.window:IsShown() and "hide" or nil
        return
    end
    ns.combatVisibility = nil
    ns.window:Hide()
end
function ns.Toggle()
    if not ns.window then return end
    if ns.LayoutLocked() then
        local willShow = ns.window:IsShown()
        if ns.combatVisibility then willShow = ns.combatVisibility == "show" end
        if willShow then ns.Hide() else ns.Show("bags") end
        return
    end
    if ns.window:IsShown() then ns.Hide() else ns.Show("bags") end
end

function ns.AfterCombat()
    local want = ns.combatVisibility
    ns.combatVisibility = nil
    if not ns.window or ns.LayoutLocked() then return end
    if want == "hide" then ns.window:Hide()
    elseif want == "show" then ns.window:Show() end
    if ns.layoutPending or want == "show" then ns.layoutPending = false; ns.Refresh() end
end
