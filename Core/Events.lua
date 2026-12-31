local _, ns = ...

local function bzTipsOn()
    local share = _G.BayzUI_Share
    if type(share) ~= "table" or type(share.TooltipLinesOn) ~= "function" then return true end
    local ok, on = pcall(share.TooltipLinesOn)
    return not ok or on ~= false
end
local frame = CreateFrame("Frame")
local events = { "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "BAG_UPDATE", "ITEM_LOCK_CHANGED",
    "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT", "PLAYER_MONEY", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "BAG_CONTAINER_UPDATE", "BANK_TABS_CHANGED",
    "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_ITEM_LIST_UPDATE", "REPLICATE_ITEM_LIST_UPDATE",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "MAIL_SHOW", "MAIL_CLOSED", "MAIL_INBOX_UPDATE", "TRADE_SHOW", "TRADE_CLOSED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_COOLDOWN",
    "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "CURRENCY_DISPLAY_UPDATE" }
for _, event in ipairs(events) do pcall(frame.RegisterEvent, frame, event) end

local function currenciesPicked()
    if not ns.ready then return end
    ns.SaveCurrencies()
    if ns.window and ns.window:IsShown() then ns.RenderCurrencies() end
end
if type(C_CurrencyInfo) == "table" then
    for _, name in ipairs({ "SetCurrencyBackpack", "SetCurrencyBackpackByID" }) do
        if type(C_CurrencyInfo[name]) == "function" then
            pcall(hooksecurefunc, C_CurrencyInfo, name, function()
                currenciesPicked()
                if C_Timer and C_Timer.After then C_Timer.After(.2, currenciesPicked) end
            end)
        end
    end
end

local function closedInteraction(kind)
    local types = Enum and Enum.PlayerInteractionType
    if type(types) ~= "table" or kind == nil then return nil end
    if kind == types.MailInfo then return "mail" end
    if kind == types.Merchant then return "merchant" end
    if kind == types.TradePartner then return "trade" end
    return nil
end

local bagHook = { pending = nil, openedBy = nil }
local function padUI() return ns.GamePad ~= nil and ns.GamePad.IsActive ~= nil and ns.GamePad.IsActive() == true end
local function inCombat() return InCombatLockdown and InCombatLockdown() end
local function locked(f) return inCombat() and type(f.IsProtected) == "function" and f:IsProtected() end
local function frameToken(f)
    if type(f) ~= "table" then return nil end
    local name = type(f.GetName) == "function" and f:GetName()
    return name or f
end

local parking = _G.ContainerFrameContainer
if type(parking) ~= "table" or type(parking.SetParent) ~= "function" then
    parking = CreateFrame("Frame"); parking:Hide()
end
local holderHidden = false
local parkedFrom = {}
local bagFrameNames = {}
local parkingPending = false
local wake
local function combinedBags()
    local f = _G.ContainerFrameCombinedBags
    return type(f) == "table" and type(f.SetParent) == "function" and f or nil
end
local function isParked(f) return f:GetParent() == parking end
local function parked()
    local f = combinedBags()
    return f ~= nil and isParked(f) and not parking:IsShown()
end
local function setParent(f, parent)
    local keep = FrameUtil and FrameUtil.SetParentMaintainRenderLayering
    if type(keep) == "function" then pcall(keep, f, parent) else pcall(f.SetParent, f, parent) end
end
local function unpark(f)
    setParent(f, parkedFrom[f] or UIParent)
    parkedFrom[f] = nil
end
local function syncBagFrame(f, want)
    if type(f) ~= "table" or type(f.SetParent) ~= "function" then return false end
    local already = isParked(f)
    if already == want or (not want and not parkedFrom[f]) then return false end
    if locked(f) or f:IsShown() then return true end
    if want then
        parkedFrom[f] = f:GetParent()
        setParent(f, parking)
    else
        unpark(f)
    end
    return false
end
local function openInParking(f)
    return type(f) == "table" and type(f.SetParent) == "function" and isParked(f) and f:IsShown()
end
local function syncHolder(want, anyOpen)
    if want then
        if not parking:IsShown() then return false end
    elseif not holderHidden then
        return false
    end
    if anyOpen or locked(parking) then return true end
    if want then parking:Hide() else parking:Show() end
    holderHidden = want
    return false
end
function ns.SyncBagParking()
    local want = (ns.cfg.replace and ns.window) and true or false
    local pending = syncBagFrame(combinedBags(), want)
    local anyOpen = openInParking(combinedBags())
    local total = math.max(tonumber(NUM_CONTAINER_FRAMES) or 0, 13)
    for i = 1, total do
        local name = bagFrameNames[i]
        if not name then
            name = "ContainerFrame" .. i
            bagFrameNames[i] = name
        end
        if syncBagFrame(_G[name], want) then pending = true end
        if openInParking(_G[name]) then anyOpen = true end
    end
    if syncHolder(want, anyOpen) then pending = true end
    parkingPending = pending
    if pending and wake then wake() end
end

local function clearNewItems()
    local items, getSlots = C_NewItems, C_Container and C_Container.GetContainerNumSlots
    if not (items and type(items.RemoveNewItem) == "function" and type(getSlots) == "function") then return end
    for bag = 0, math.max(tonumber(NUM_TOTAL_BAG_FRAMES) or 4, 4) do
        local ok, slots = pcall(getSlots, bag)
        for slot = 1, ok and tonumber(slots) or 0 do pcall(items.RemoveNewItem, bag, slot) end
    end
end

local function padLeavesBags() return padUI() and not parked() end

local function padOnWindow()
    local pad = ns.GamePad
    local nav = pad and pad.nav
    if type(nav) ~= "table" or type(nav.IsGamePadButtonEnabled) ~= "function" then return false end
    local ok, on = pcall(nav.IsGamePadButtonEnabled, nav)
    return (ok and on == true) or pad.boundSecure == true
end
local function resolveBagHook(self)
    self:SetScript("OnUpdate", nil)
    local p = bagHook.pending; bagHook.pending = nil
    local w = ns.window

    if not p or not ns.cfg.replace or not w or padLeavesBags() then return end
    if p.kind == "toggle" then
        bagHook.openedBy = nil

        local takePad = p.takePad and padUI() and not inCombat() and ns.GamePad.EnterHUD
        if p.wasShown and takePad and w:IsShown() and not padOnWindow() then
            pcall(ns.GamePad.EnterHUD, false)
            return
        end
        if p.wasShown then ns.Hide() else
            ns.Show("bags")
            if takePad and w:IsShown() and not padOnWindow() then pcall(ns.GamePad.EnterHUD, false) end
        end
    elseif p.kind == "open" then

        if not w:IsShown() then bagHook.openedBy = p.source; ns.Show("bags") end
    elseif p.kind == "close" then
        local owner = bagHook.openedBy
        if p.source and owner ~= true and owner ~= p.source then return end
        bagHook.openedBy = nil
        ns.Hide()
    end
end
local resolver = CreateFrame("Frame")
local function noteBagCall(kind, source, takePad)
    if not ns.cfg.replace or not ns.window or padLeavesBags() then return end
    local p = bagHook.pending
    if not p then
        p = { wasShown = ns.window:IsShown() }; bagHook.pending = p
        resolver:SetScript("OnUpdate", resolveBagHook)
    end
    p.kind, p.source, p.takePad = kind, source, takePad
end

local function playerBag(id)
    if type(id) ~= "number" then return false end
    if id >= 0 and id <= 4 then return true end
    return id == ns.API.ReagentBag() and ns.API.ModernBank() and true or false
end

function ns.ApplyBagReplacement()
    ns.SyncBagParking()
    if not ns.cfg.replace then
        bagHook.pending, bagHook.openedBy = nil, nil; resolver:SetScript("OnUpdate", nil)
    end
end
local function replaceBags()
    local function hook(name, handler)
        if type(_G[name]) == "function" then pcall(hooksecurefunc, name, handler) end
    end
    hook("ToggleBag", function(id) if playerBag(id) then noteBagCall("toggle") end end)
    hook("ToggleBackpack", function() noteBagCall("toggle") end)

    hook("ToggleAllBags", function() noteBagCall("toggle", nil, true) end)

    hook("ToggleBackpack_Combined", function() noteBagCall("toggle", nil, true) end)
    hook("OpenBackpack", function(f) noteBagCall("open", frameToken(f)) end)
    hook("OpenAllBags", function(f) noteBagCall("open", frameToken(f)) end)
    hook("CloseBackpack", function(f) noteBagCall("close", frameToken(f)) end)
    hook("CloseAllBags", function(f) noteBagCall("close", frameToken(f)) end)

    hook("ContainerFrame_SetFullScreenFrame", function() ns.SyncBagParking() end)
    hook("ContainerFrame_ClearFullScreenFrame", function() ns.SyncBagParking() end)
    if ns.window then
        pcall(ns.window.HookScript, ns.window, "OnHide", clearNewItems)
        pcall(ns.window.HookScript, ns.window, "OnShow", function()
            if ns.ready then
                ns.Auction.SyncPrices()
                if wake then wake() end
            end
        end)
    end

    local bags = combinedBags()
    if bags then
        pcall(hooksecurefunc, bags, "Show", function() if parked() then bagHook.parkedOpen = true end end)
        pcall(hooksecurefunc, bags, "Hide", function()
            local was = bagHook.parkedOpen; bagHook.parkedOpen = nil
            if was and parked() then noteBagCall("close") end
        end)
    end
    ns.ApplyBagReplacement()
end
local function tooltips()
    GameTooltip:HookScript("OnTooltipCleared", function(tip) ns.ClearTooltipItem(tip) end)
    local function secret(value) return issecretvalue and issecretvalue(value) end
    local function append(tip, data)
        if not bzTipsOn() then return end

        local id = type(data) == "table" and not secret(data.id) and tonumber(data.id) or nil
        if not id and type(tip.GetItem) == "function" then
            local ok, _, link = pcall(tip.GetItem, tip)
            if ok and type(link) == "string" and not secret(link) then id = tonumber(link:match("item:(%d+)")) end
        end
        if id then ns.AddTooltipInfo(tip, id) end
    end
    if TooltipDataProcessor and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data) if tip == GameTooltip then append(tip, data) end end)
    else pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", append) end
end
local function init()
    ns.InitDB()
    ns.History.Init()
    ns.Auction.SyncPrices()
    ns.ScanStorage("bags")
    ns.ScanEquipped()
    if ns.Locks then
        if ns.Locks.SubscribeWishlist then ns.Locks.SubscribeWishlist() end
        if ns.Locks.SyncWishlist then ns.Locks.SyncWishlist(true) end
    end
    ns.PrepareTooltipCounts()
    ns.RegisterTooltipRows()
    ns.CreateWindow()
    if ns.cfg.position and #ns.cfg.position == 4 then
        local p = ns.cfg.position
        ns.window:ClearAllPoints(); ns.window:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    elseif ns.cfg.growUp then
        ns.window:ClearAllPoints(); ns.window:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -40, 100)
    end
    replaceBags(); tooltips(); ns.Auction.InstallHook()
    SLASH_BAYZUIBAGS1, SLASH_BAYZUIBAGS2 = "/bzbags", "/bzb"
    SlashCmdList.BAYZUIBAGS = function(text)
        text = (text or ""):lower():match("^%s*(.-)%s*$")
        if text == "settings" then ns.ToggleOptions()
        elseif text == "bank" then ns.Show("bank")
        elseif text == "scan" then ns.Auction.Start("full")
        elseif text == "debug" then
            local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
            local ok, version = false, nil
            if type(getMeta) == "function" then ok, version = pcall(getMeta, ns.name, "Version") end
            ns.Print((ok and version or "?") .. " · bank=" .. (ns.API.ModernBank() and "tabs" or "legacy") .. " · keyring=" .. ns.API.Keyring()
                .. " · legacyAH=" .. tostring(type(QueryAuctionItems) == "function")
                .. " · replicate=" .. tostring(C_AuctionHouse and type(C_AuctionHouse.ReplicateItems) == "function" or false)
                .. " · nativeRows=" .. ns.Auction.NativeCount())
            ns.Print(ns.Auction.status or "—")
            local job = ns.Auction.job
            if job then ns.Print("waiting=" .. tostring(job.waiting) .. " · reading=" .. tostring(job.reading) .. " · index=" .. tostring(job.index) .. "/" .. tostring(job.count) .. " · retries=" .. tostring(job.retryPass)) end
        else ns.Toggle() end
    end
    ns.ready = true
    ns.WarmSecureSlots("bags")
    if wake then wake() end
end
frame:SetScript("OnEvent", function(_, event, arg, success)
    if event == "PLAYER_LOGIN" then init(); return end
    if event == "ADDON_LOADED" then
        if ns.ready and ns.Locks and ns.Locks.SubscribeWishlist and ns.Locks.SubscribeWishlist() then
            if ns.Locks.SyncWishlist then ns.Locks.SyncWishlist(true) end
        end
        return
    end
    if not ns.ready then return end
    if event == "PLAYER_ENTERING_WORLD" then
        ns.ScanEquipped()
        if ns.Locks and ns.Locks.SubscribeWishlist then ns.Locks.SubscribeWishlist() end
    elseif event == "BAG_UPDATE_DELAYED" or event == "BAG_UPDATE" or event == "ITEM_LOCK_CHANGED"
        or event == "PLAYERBANKSLOTS_CHANGED" or event == "BAG_CONTAINER_UPDATE" or event == "BANK_TABS_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED"
        or event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" then
        if event == "PLAYER_EQUIPMENT_CHANGED" then ns.ScanEquipped() end
        ns.Dirty()

        if event == "BAG_CONTAINER_UPDATE" or event == "BANK_TABS_CHANGED" then
            ns.WarmSecureSlots("bags"); ns.WarmSecureSlots("bank")
        end
    elseif event == "QUEST_TURNED_IN" then
        ns.Dirty()
        -- the game may list the quest as done a moment after this event
        if C_Timer and C_Timer.After then C_Timer.After(1.5, function() ns.Dirty() end) end
    elseif event == "BAG_UPDATE_COOLDOWN" then
        -- every spell sends this: only the clocks turn, the bags stay as they are drawn
        if wake and ns.window and ns.window:IsShown() then ns.cooldownDirty = true; wake() end
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then

        if success ~= false then
            ns.PriceCatalog.MetadataReady(arg)
            if ns.waitingInventory[arg] then ns.waitingInventory[arg] = nil; ns.Dirty() end
            if ns.visiblePriceWaiting and ns.visiblePriceWaiting[arg] then ns.visiblePriceWaiting[arg] = nil; ns.viewDirty = true; if wake then wake() end end
        else ns.PriceCatalog.MetadataFailed(arg) end
    elseif event == "CURRENCY_DISPLAY_UPDATE" then

        if ns.SaveCurrencies() and ns.window and ns.window:IsShown() then ns.RenderCurrencies() end
    elseif event == "PLAYER_MONEY" then
        local char = ns.db.characters[ns.player]; if char then char.money = GetMoney() end; ns.Refresh(true)
    elseif event == "BANKFRAME_OPENED" then
        local wasShown = ns.window:IsShown()

        ns.state.bank = true; ns.ScanStorage("bank"); ns.WarmSecureSlots("bank")
        if wasShown then ns.Refresh() else ns.Show() end

        if ns.cfg.replace and not wasShown then bagHook.openedBy = true end
        if wake then wake() end
    elseif event == "BANKFRAME_CLOSED" then

        ns.state.bank = false; ns.moveQueue = nil; ns.Refresh()
    elseif event == "AUCTION_HOUSE_SHOW" then
        ns.state.auction = true
        ns.state.neutralAuction = ns.DetectNeutralAuction and ns.DetectNeutralAuction() or false
        if ns.state.neutralAuction then
            if ns.Auction.SyncNeutralPrices then ns.Auction.SyncNeutralPrices() end
        else
            ns.Auction.MarkSyncDirty()
        end
        ns.Refresh(); if wake then wake() end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        ns.state.auction = false
        ns.state.neutralAuction = false
        ns.Auction.replicaReady = nil
        ns.Auction.Stop()
        ns.Auction.MarkSyncDirty()
        if wake then wake() end
    elseif event == "AUCTION_ITEM_LIST_UPDATE" then ns.Auction.Results(false); if wake then wake() end
    elseif event == "REPLICATE_ITEM_LIST_UPDATE" then ns.Auction.Results(true); if wake then wake() end
    elseif event == "PLAYER_REGEN_DISABLED" then ns.moveQueue = nil; if ns.MailHelper then ns.MailHelper.StopOpenAll("combat") end; ns.Refresh()
    elseif event == "PLAYER_REGEN_ENABLED" then
        ns.AfterCombat()
        ns.SyncBagParking()
        ns.WarmSecureSlots("bags"); ns.WarmSecureSlots("bank")
        if wake then wake() end
    elseif event == "PLAYER_LOGOUT" then ns.ScanStorage("bags"); ns.ScanEquipped(); if ns.state.bank then ns.ScanStorage("bank") end
    elseif event == "MERCHANT_SHOW" then ns.state.merchant = true; ns.Merchant.OnShow(); if ns.AutoRestock then ns.AutoRestock.OnMerchantShow() end; if wake then wake() end
    elseif event == "MERCHANT_CLOSED" then ns.state.merchant = false; ns.Merchant.OnClosed(); if ns.AutoRestock then ns.AutoRestock.OnMerchantClosed() end; ns.moveQueue = nil; ns.Refresh()
    elseif event == "MAIL_SHOW" then ns.state.mail = true; ns.ScanMail(); if ns.MailHelper then ns.MailHelper.OnMailShow() end; if wake then wake() end
    elseif event == "MAIL_INBOX_UPDATE" then
        if ns.MailHelper then ns.MailHelper.OnInboxUpdate() end
        if ns.ScanMail() and ns.window and ns.window:IsShown() then ns.viewDirty = true; if wake then wake() end end
    elseif event == "MAIL_CLOSED" then ns.state.mail = false; ns.moveQueue = nil; if ns.MailHelper then ns.MailHelper.OnMailClosed() end; ns.Refresh()
    elseif event == "TRADE_SHOW" then ns.state.trade = true; if wake then wake() end
    elseif event == "TRADE_CLOSED" then ns.state.trade = false; ns.moveQueue = nil; ns.Refresh()
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        local key = closedInteraction(arg)
        if key and ns.state[key] then
            ns.state[key] = false; ns.moveQueue = nil
            if key == "merchant" then ns.Merchant.OnClosed(); if ns.AutoRestock then ns.AutoRestock.OnMerchantClosed() end
            elseif key == "mail" and ns.MailHelper then ns.MailHelper.OnMailClosed() end
            ns.Refresh()
        end
    end
end)
local elapsed, scanElapsed, shareElapsed = 0, 0, 0
local tickActive = false
local function hasActiveWork()
    if ns.dirty or ns.viewDirty or ns.cooldownDirty or ns.holdPending or ns.priceScrollDirty or ns.moveQueue or parkingPending then
        return true
    end
    if ns.window and ns.window:IsShown() then return true end
    local st = ns.state
    if st and (st.bank or st.auction or st.merchant or st.mail or st.trade) then return true end
    if ns.noHoldUntil and GetTime() < ns.noHoldUntil then return true end
    if ns.Auction and (ns.Auction.job or ns.Auction.syncWork or ns.Auction.syncDirty) then return true end
    if ns.History and ns.History.HasWork and ns.History.HasWork() then return true end
    if ns.PriceCatalog and ns.PriceCatalog.HasWork and ns.PriceCatalog.HasWork() then return true end
    return false
end
local function overFrameBudget(clock, frameStart)
    return frameStart ~= nil and (clock() - frameStart) >= 3.5
end
local function onUpdate(_, dt)
    if not ns.ready then return end
    local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
    local frameStart = clock and clock() or nil
    elapsed, scanElapsed, shareElapsed = elapsed + dt, scanElapsed + dt, shareElapsed + dt

    local winShown = ns.window and ns.window:IsShown()
    if winShown and ns.NoHoldFor and (ns.holdPending or (ns.HandoverOpen and ns.HandoverOpen())) and ns.API.CursorBusy() then
        ns.NoHoldFor(1)
    end
    ns.PriceCatalog.Tick()
    if not overFrameBudget(clock, frameStart) then ns.History.Tick() end
    if ns.priceScrollDirty and not overFrameBudget(clock, frameStart) then ns.priceScrollDirty = false; ns.Refresh() end
    if not overFrameBudget(clock, frameStart) then
        if ns.Auction.syncWork then
            ns.Auction.SyncPrices(); shareElapsed = 0
        elseif ns.Auction.syncDirty then
            shareElapsed = 0; ns.Auction.SyncPrices()
        elseif shareElapsed >= 1 then
            shareElapsed = 0
            if ns.state.auction or winShown then ns.Auction.SyncPrices() end
        end
    end
    if elapsed >= .15 and not overFrameBudget(clock, frameStart) then
        elapsed = 0
        if parkingPending then ns.SyncBagParking() end
        if ns.moveQueue then ns.TickMove() end
        if ns.dirty then
            if ns.noHoldUntil and GetTime() < ns.noHoldUntil then ns.NoHoldFor(1.5) end
            ns.dirty = false; ns.ScanStorage("bags")
            if ns.state.bank then ns.ScanStorage("bank") end
            ns.viewDirty = true
        end
        if ns.viewDirty and not overFrameBudget(clock, frameStart) then
            ns.viewDirty, ns.cooldownDirty = false, false; ns.Refresh(true)
        elseif ns.cooldownDirty and not ns.viewDirty then
            ns.cooldownDirty = false
            if winShown then ns.RefreshCooldowns() end
        elseif ns.holdPending and not ns.HoldPlaces() then
            ns.holdPending = false; ns.Refresh()
        end
    end
    if ns.Auction.job and not overFrameBudget(clock, frameStart) then
        if ns.Auction.job.reading then
            scanElapsed = 0
            ns.Auction.Tick()
        elseif scanElapsed >= .1 then
            scanElapsed = 0
            ns.Auction.Tick()
        end
    end
    if not hasActiveWork() then
        elapsed, scanElapsed, shareElapsed = 0, 0, 0
        tickActive = false
        frame:SetScript("OnUpdate", nil)
    end
end
wake = function()
    if not ns.ready or tickActive then return end
    tickActive = true
    frame:SetScript("OnUpdate", onUpdate)
end
ns.WakeEvents = wake
ns.eventFrame = frame
