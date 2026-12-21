local _, ns = ...

local T = {}; ns.AuctionTrade = T
local API = ns.API
local Cart = ns.AuctionCart
local ROW_H = 24
local PANEL_W = 364
local INNER_W = PANEL_W - 24
local MAX_RECENT = 4
local state = { view = "browse", query = "", browse = {}, rows = {}, offset = 0 }
local sell, purchase, pendingQuery, P, D
local last = { key = nil, at = 0 }

local function api() return C_AuctionHouse end
local function ahFrame() return _G.AuctionHouseFrame end
local function now() return GetTime() end
local function secret(v) return issecretvalue and issecretvalue(v) end
local function num(v) if secret(v) then return nil end return tonumber(v) end
local function say(message) ns.Print(message) end
local function fmt(key, ...) return string.format(ns.Text(key), ...) end

function T.IsOpen()
    local f = ahFrame()
    return ns.ready and f ~= nil and f:IsShown() and true or false
end
local function itemName(id)
    local name = id and API.Info(id)
    return name or (id and ("#" .. id)) or "?"
end
local function itemIcon(id)
    if not id then return nil end
    local _, _, _, _, icon = API.Instant(id)
    return icon
end
local function vendorPrice(id)
    if not id then return 0 end
    return num((select(11, API.Info(id)))) or 0
end
local function priceSorts()
    local order = Enum and Enum.AuctionHouseSortOrder
    return { { sortOrder = order and order.Price or 0, reverseSort = false } }
end
local function plainName(v)
    if type(v) ~= "string" or secret(v) or v == "" then return nil end
    return v
end

local function throttleReady()
    local a = api()
    return not a.IsThrottledMessageSystemReady or a.IsThrottledMessageSystemReady()
end
function T.Send(fn)
    if not T.IsOpen() then return false end
    if not throttleReady() then pendingQuery = fn; T.SetStatus(ns.Text("ahThrottled")); return true end
    pendingQuery = nil
    local ok, err = pcall(fn)
    if not ok then T.SetStatus(tostring(err)) end
    return ok
end

function T.IsLocalSellQuote(quote)
    if type(quote) ~= "table" then return false end
    if quote.community == true then return false end
    local u = num(quote.unit or quote.price)
    return u ~= nil and u > 0
end

function T.Undercut(lowest, quote)
    if type(quote) == "table" and quote.community == true then return nil end
    if type(lowest) == "table" then
        if lowest.community == true then return nil end
        lowest = num(lowest.unit or lowest.price)
    end
    lowest = num(lowest)
    if not lowest or lowest <= 0 then return nil end
    if ns.cfg.ahUndercutMode == "percent" then
        return math.floor(lowest * (1 - (tonumber(ns.cfg.ahUndercutPercent) or 0) / 100))
    end
    return lowest - (tonumber(ns.cfg.ahUndercutCopper) or 0)
end
local function isCommodity(loc)
    local a = api()
    if a.GetItemCommodityStatus and Enum and Enum.ItemCommodityStatus then
        local ok, status = pcall(a.GetItemCommodityStatus, loc)
        if ok and status == Enum.ItemCommodityStatus.Commodity then return true end
        if ok and status == Enum.ItemCommodityStatus.Item then return false end
    end
    local ok, key = pcall(a.GetItemKeyFromItem, loc)
    local info = ok and key and a.GetItemKeyInfo and a.GetItemKeyInfo(key)
    return info and info.isCommodity and true or false
end
local function activeSellFrame()
    local f = ahFrame()
    local c, i = f and f.CommoditiesSellFrame, f and f.ItemSellFrame
    if c and c:IsShown() then return c, true end
    if i and i:IsShown() then return i, false end
end
local function sellValue(frame, key)
    local method = frame and frame[key]
    if type(method) ~= "function" then return nil end
    local ok, value = pcall(method, frame)
    if ok and not secret(value) then return value end
end
local function sellFrameItem(f)
    local loc = sellValue(f, "GetItem")
    if type(loc) ~= "table" or type(loc.GetBagAndSlot) ~= "function" then return nil end
    local ok, bag, slot = pcall(loc.GetBagAndSlot, loc)
    if ok then return bag, slot end
end

local function quantityHasDeposit(f, commodity, quantity)
    if not quantity or quantity < 1 then return false end
    local a = api()
    local loc = sellValue(f, "GetItem")
    local duration = num(sellValue(f, "GetDuration"))
    if not (a and loc and duration) then return false end

    local calculate, item = a.CalculateItemDeposit, loc
    if commodity then
        calculate = a.CalculateCommodityDeposit
        if not (C_Item and C_Item.GetItemID) then return false end
        local ok, itemID = pcall(C_Item.GetItemID, loc)
        item = ok and num(itemID)
    end
    if type(calculate) ~= "function" or not item then return false end
    local ok, deposit = pcall(calculate, item, duration, quantity)
    return ok and num(deposit) ~= nil
end

function T.SetMaxSellQuantity(f, commodity)
    local input = f.QuantityInput
    local button = input and input.MaxButton
    if not (button and type(button.Click) == "function" and (not button.IsShown or button:IsShown())) then return end
    local most = num(sellValue(f, "GetMaxQuantity"))
    if most == num(sellValue(input, "GetQuantity")) then return end
    if quantityHasDeposit(f, commodity, most) then pcall(button.Click, button) end
end

local function tidySellFrame()
    local f, commodity = activeSellFrame()
    if not f or type(f.GetItem) ~= "function" then return end
    local bag, slot = sellFrameItem(f)
    if not bag or not (C_Item and C_Item.DoesItemExist and ItemLocation) then return end
    local okExists, exists = pcall(C_Item.DoesItemExist, ItemLocation:CreateFromBagAndSlot(bag, slot))
    if not okExists then return end
    if exists == false then
        if type(f.ClearPost) == "function" then pcall(f.ClearPost, f) end
        local okItem, still = pcall(f.GetItem, f)
        if okItem and still ~= nil and type(f.SetItem) == "function" then pcall(f.SetItem, f, nil, nil, true) end
        return
    end
    local input = f.QuantityInput
    if not (input and type(input.SetQuantity) == "function") then return end
    local quantity = num(sellValue(input, "GetQuantity"))
    local most = num(sellValue(f, "GetMaxQuantity"))
    if quantity and most and quantity > most and quantityHasDeposit(f, commodity, most) then
        pcall(input.SetQuantity, input, most)
    end
end
T.TidySellFrame = tidySellFrame
local function priceAmount(f)
    local input = f and f.PriceInput
    if input and type(input.GetAmount) == "function" then
        local ok, v = pcall(input.GetAmount, input)
        if ok then return num(v) end
    end
end

local function setPrice(f, amount, vendor)
    local input = f and f.PriceInput
    if not input or type(input.SetAmount) ~= "function" then return nil end
    pcall(input.SetAmount, input, amount)
    local got = priceAmount(f)
    if got and got ~= amount then
        local silver = math.max(100, math.floor(amount / 100) * 100)
        if vendor and silver < vendor then silver = math.ceil(vendor / 100) * 100 end
        pcall(input.SetAmount, input, silver)
        amount = priceAmount(f) or silver
    end
    for _, method in ipairs({ "UpdateTotalPrice", "UpdatePostState" }) do
        if type(f[method]) == "function" then pcall(f[method], f) end
    end
    return amount
end

local function sellOffers(p)
    local a = api()
    local rows, total = {}, 0
    if p.commodity then
        if not p.itemID or not a.GetNumCommoditySearchResults then return nil end
        local n = num(a.GetNumCommoditySearchResults(p.itemID)) or 0
        local full = a.HasFullCommoditySearchResults and a.HasFullCommoditySearchResults(p.itemID)
        if n == 0 and not p.seenEvent and not full then return nil end
        for i = 1, math.min(n, 30) do
            local r = a.GetCommoditySearchResultInfo(p.itemID, i)
            local price, qty = r and num(r.unitPrice), r and num(r.quantity) or 0
            if price and price > 0 then
                local owned = num(r.numOwnerItems) or 0
                rows[#rows + 1] = { price = price, qty = qty, own = owned > 0 and owned >= qty }
                total = total + qty
            end
        end
        total = num(a.GetCommoditySearchResultsQuantity and a.GetCommoditySearchResultsQuantity(p.itemID)) or total
    else
        if not p.itemKey or not a.GetNumItemSearchResults then return nil end
        local n = num(a.GetNumItemSearchResults(p.itemKey)) or 0
        if n == 0 and not p.seenEvent then return nil end
        for i = 1, math.min(n, 60) do
            local r = a.GetItemSearchResultInfo(p.itemKey, i)
            local buyout, qty = r and num(r.buyoutAmount), math.max(1, r and num(r.quantity) or 1)
            if buyout and buyout > 0 then

                rows[#rows + 1] = { price = buyout, qty = qty, own = r.containsOwnerItem and true or false }
                total = total + qty
            end
        end
        table.sort(rows, function(x, y) return x.price < y.price end)
    end
    return rows, total
end
local function applySell(p)
    local rows, total = sellOffers(p)
    if not rows then return false end
    local f = p.frame
    local vendor = vendorPrice(p.itemID)
    local first, price, note = rows[1], nil, nil
    if first then

        if type(f.GetDepositAmount) == "function" and num(sellValue(f, "GetDepositAmount")) == nil then return false end
        ns.Auction.RecordQuote(p.itemID, first.price, total)
        if first.own then price, note = first.price, fmt("sellOwn", ns.MoneyShort(first.price))
        elseif ns.cfg.ahUndercutMode ~= "percent" and first.price % 100 == 0 then

            price, note = first.price, fmt("sellMatch", ns.MoneyShort(first.price))
        else price = math.max(1, T.Undercut(first.price)) end
    else note = ns.Text("sellNoListings") end
    if price then
        local floored = vendor > 0 and price < vendor
        if floored then price = vendor end
        price = setPrice(f, price, vendor) or price
        if not note then note = fmt("sellPrice", ns.MoneyShort(price), ns.MoneyShort(first.price)) end
        if floored then note = note .. " · " .. fmt("sellVendor", ns.MoneyShort(vendor)) end
    end
    local shown = price or priceAmount(f)
    local avg = ns.History.Average(p.itemID, ns.History.TREND_DAYS, ns.History.Day(), ns.ActiveMarket and ns.ActiveMarket() or ns.market)
    local warn = avg and shown and shown < avg * .7 and fmt("sellWarn", ns.MoneyShort(avg), math.floor((1 - shown / avg) * 100 + .5))
    if not p.announced and not p.fromSellList then
        say(itemName(p.itemID) .. ": " .. note)
        if warn then say("|cffe87c70" .. warn .. "|r") end
    end
    p.announced = true
    p.summary = note .. (warn and ("\n|cffe87c70" .. warn .. "|r") or "")
    T.SetStatus(p.summary)
    return true
end
function T.Sell(bag, slot, fromSellList)
    if not ns.cfg.ahSell or not T.IsOpen() then return false end
    local a = api()
    if not a or not ItemLocation or not C_Item or not C_Item.DoesItemExist then return false end
    local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
    if not loc or not C_Item.DoesItemExist(loc) then return false end
    local lockedID = C_Item.GetItemID and C_Item.GetItemID(loc)
    if ns.Locks.IsLocked(lockedID) then say(string.format(ns.Text("lockBlocked"), itemName(lockedID))); return true end
    if a.IsSellItemValid then
        local ok, valid = pcall(a.IsSellItemValid, loc, true)
        if ok and not valid then say(ns.Text("sellInvalid")); return true end
    end
    local f = ahFrame()
    local placed = false
    if type(f.SetPostItem) == "function" then
        local ok, result = pcall(f.SetPostItem, f, loc)
        placed = ok and result ~= false
    end
    if not placed then
        local commodity = isCommodity(loc)
        local target = commodity and f.CommoditiesSellFrame or f.ItemSellFrame
        local modes = _G.AuctionHouseFrameDisplayMode
        if target and modes and type(target.SetItem) == "function" and type(f.SetDisplayMode) == "function" then
            placed = pcall(f.SetDisplayMode, f, commodity and modes.CommoditiesSell or modes.ItemSell)
                and pcall(target.SetItem, target, loc)
        end
    end
    if not placed then say(ns.Text("sellNoFrame")); return true end
    local frame, commodity = activeSellFrame()
    if not frame then say(ns.Text("sellNoFrame")); return true end
    local okKey, itemKey = pcall(a.GetItemKeyFromItem, loc)
    sell = { bag = bag, slot = slot, itemID = C_Item.GetItemID and C_Item.GetItemID(loc), itemKey = okKey and itemKey or nil,
        commodity = commodity, frame = frame, fromSellList = fromSellList, started = now(), deadline = now() + 8 }
    if T._sellEvents and not T._sellEvents:IsShown() then T._sellEvents:Show() end
    return true
end
local function sellTick()
    local p = sell
    if not p then return end
    local t = now()
    if not T.IsOpen() or t > p.deadline or not p.frame:IsShown() then sell = nil; return end

    if type(p.frame.GetItem) == "function" then
        local bag, slot = sellFrameItem(p.frame)
        if bag ~= p.bag or slot ~= p.slot then sell = nil; return end
    end
    if p.applyAt and t >= p.applyAt then
        p.applyAt = nil
        if not applySell(p) then p.applyAt = t + .2 end
    elseif not p.announced and not p.seenEvent and t - p.started > 1.5 then

        p.applyAt = t
    end
end
local function sellResultsEvent(itemID, itemKey)
    local p = sell
    if not p then return end
    local id = itemID or (type(itemKey) == "table" and num(itemKey.itemID))
    if id and id == p.itemID then
        p.seenEvent = true
        p.applyAt = now() + .1
    end
end

function T.SetStatus(text)
    state.status = text
    if P and P:IsShown() then P.status:SetText(text or "") end
end
local function keyInfo(itemKey)
    local a = api()
    if not itemKey or not a.GetItemKeyInfo then return nil end
    local ok, info = pcall(a.GetItemKeyInfo, itemKey)
    return ok and type(info) == "table" and info or nil
end
local function recentSearches()
    if not ns.db then return {} end
    if type(ns.db.ahRecentSearches) ~= "table" then ns.db.ahRecentSearches = {} end
    return ns.db.ahRecentSearches
end
local function pushRecentSearch(text)
    if type(text) ~= "string" or text == "" then return end
    local list = recentSearches()
    local lower = text:lower()
    for i = #list, 1, -1 do
        if type(list[i]) ~= "string" or list[i]:lower() == lower then
            table.remove(list, i)
        end
    end
    table.insert(list, 1, text)
    while #list > MAX_RECENT do table.remove(list) end
end
local function removeRecentSearch(text)
    local list = recentSearches()
    for i = #list, 1, -1 do
        if list[i] == text then table.remove(list, i) end
    end
end
function T.Browse(text)
    text = (text or ""):match("^%s*(.-)%s*$")
    if text == "" then return end
    if not T.IsOpen() then say(ns.Text("ahNeedOpen")); return end
    if ns.AuctionSellList and ns.AuctionSellList.HideList then ns.AuctionSellList.HideList() end
    pushRecentSearch(text)
    T.ShowPanel(true)
    if P.search:GetText() ~= text then P.search:SetText(text) end
    state.view, state.query, state.browse, state.offset, state.waitBrowse = "browse", text, {}, 0, true
    state.returnToCart = nil
    T.SetStatus(ns.Text("buySearching"))
    T.Send(function()
        api().SendBrowseQuery({ searchString = text, sorts = priceSorts(), filters = {}, itemClassFilters = {} })
    end)
    T.RenderPanel()
end
function T.Detail(itemKey, itemID, cartEntry)
    if not itemKey or not T.IsOpen() then return end
    if ns.AuctionSellList and ns.AuctionSellList.HideList then ns.AuctionSellList.HideList() end
    T.ShowPanel(true)
    local info = keyInfo(itemKey)
    state.returnToCart = cartEntry ~= nil or
        (state.view == "detail" and state.returnToCart and Cart.Key(state.key) == Cart.Key(itemKey))
    state.view, state.key, state.itemID, state.rows, state.offset = "detail", itemKey, itemID or num(itemKey.itemID), {}, 0
    state.commodity, state.total = info and info.isCommodity, nil
    if cartEntry then P.qty:SetText(tostring(cartEntry.quantity)) end
    state.waitDetail = true
    T.SetStatus(ns.Text("buySearching"))
    T.Send(function() api().SendSearchQuery(itemKey, priceSorts(), true) end)
    T.RenderPanel()
end

function T.SearchBagItem(bag, slot)
    if not T.IsOpen() then say(ns.Text("ahNeedOpen")); return true end
    local loc = ItemLocation and ItemLocation:CreateFromBagAndSlot(bag, slot)
    if not loc or not C_Item.DoesItemExist(loc) then return false end
    local ok, itemKey = pcall(api().GetItemKeyFromItem, loc)
    if not ok or not itemKey then return false end
    T.Detail(itemKey, C_Item.GetItemID and C_Item.GetItemID(loc))
    return true
end

function T.SearchItemID(id)
    if not T.IsOpen() then say(ns.Text("ahNeedOpen")); return end
    local name = API.Info(id)
    if not name then say(ns.Text("buyNoName")); return end
    state.autoDetail = id
    T.Browse(name)
end
local function readBrowse()
    local a = api()
    local ok, results = pcall(a.GetBrowseResults)
    if not ok or type(results) ~= "table" then return end
    local rows = {}
    for _, r in ipairs(results) do
        local key = r.itemKey
        local id = key and num(key.itemID)
        local price = num(r.minPrice)
        if id and price and price > 0 then
            rows[#rows + 1] = { itemKey = key, itemID = id, price = price, qty = num(r.totalQuantity) or 0, own = r.containsOwnerItem and true or false }
        end
    end
    table.sort(rows, function(x, y) if x.price ~= y.price then return x.price < y.price end return x.itemID < y.itemID end)
    state.browse = rows
    if state.autoDetail then
        for _, row in ipairs(rows) do
            if row.itemID == state.autoDetail then state.autoDetail = nil; T.Detail(row.itemKey, row.itemID); return end
        end
        state.autoDetail = nil
    end
    T.SetStatus(#rows == 0 and ns.Text("buyNoResults") or nil)
    T.RenderPanel()
end
local function ownerOf(r)
    local owners = r and r.owners
    if type(owners) ~= "table" then return nil end
    local name = plainName(owners[1])
    if name and #owners > 1 then name = name .. " +" .. (#owners - 1) end
    return name
end
local function readCommodity(itemID)
    local a = api()
    local n = num(a.GetNumCommoditySearchResults(itemID)) or 0
    local rows, total = {}, 0
    for i = 1, n do
        local r = a.GetCommoditySearchResultInfo(itemID, i)
        local price, qty = r and num(r.unitPrice), r and num(r.quantity) or 0
        if price and price > 0 and qty > 0 then
            local owned = num(r.numOwnerItems) or 0
            rows[#rows + 1] = { price = price, qty = qty, owner = ownerOf(r), own = owned > 0 and owned >= qty, owned = owned, auctionID = r.auctionID }
            total = total + qty
        end
    end
    total = num(a.GetCommoditySearchResultsQuantity and a.GetCommoditySearchResultsQuantity(itemID)) or total
    state.commodity, state.rows, state.total = true, rows, total
    if rows[1] then ns.Auction.RecordQuote(itemID, rows[1].price, total) end
end
local function readItems(itemKey)
    local a = api()
    local n = num(a.GetNumItemSearchResults(itemKey)) or 0
    local rows, total = {}, 0
    for i = 1, n do
        local r = a.GetItemSearchResultInfo(itemKey, i)
        local buyout, qty = r and num(r.buyoutAmount), math.max(1, r and num(r.quantity) or 1)
        if buyout and buyout > 0 and r.auctionID then

            rows[#rows + 1] = { price = buyout, qty = qty, owner = ownerOf(r),
                own = r.containsOwnerItem and true or false, auctionID = r.auctionID, link = plainName(r.itemLink) }
            total = total + qty
        end
    end
    table.sort(rows, function(x, y) return x.price < y.price end)
    state.commodity, state.rows, state.total = false, rows, total
    if rows[1] then ns.Auction.RecordQuote(state.itemID, rows[1].price, total) end
end

local function availableOffer()
    for _, r in ipairs(state.rows) do
        if not r.own and r.qty > (r.owned or 0) then return r end
    end
end

local continueItemRun
local function detailEvent(itemID, itemKey)
    if state.view ~= "detail" or not P or not P:IsShown() then return end
    if itemID then
        if itemID ~= state.itemID then return end
        readCommodity(itemID)
    else
        local id = type(itemKey) == "table" and num(itemKey.itemID)
        if not id or id ~= state.itemID or Cart.Key(state.key) ~= Cart.Key(itemKey) then return end
        readItems(itemKey)
    end
    state.waitDetail = false
    local offer = availableOffer()
    if not (ns.IsNeutralAuction and ns.IsNeutralAuction()) then
        Cart.Observe(state.key, offer and offer.price)
    end
    T.SetStatus(#state.rows == 0 and ns.Text("buyNoResults") or nil)
    if #state.rows > 0 then T.UpdateEstimate() end
    T.RenderPanel()
    if continueItemRun then continueItemRun() end
end

local function closeDialog()
    if D and D:IsShown() then D:Hide() end
end
local function cancelPurchase()
    local p = purchase
    purchase = nil
    if p and p.kind == "commodity" and not p.sent and api().CancelCommoditiesPurchase then pcall(api().CancelCommoditiesPurchase) end
end
local function updateDialog()
    local p = purchase
    if not D or not p then return end
    local UI = ns.UI
    D.icon:SetTexture(itemIcon(p.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
    D.name:SetText(itemName(p.itemID))
    local qtyText = ns.Text("buyQty") .. ": |cffffffff" .. p.qty .. "|r"
    if p.want and p.want > 1 then
        qtyText = qtyText .. "  |cffa7b9c5" .. string.format(ns.Text("buyStep"), p.bought + 1, p.want, p.want,
            ns.MoneyShort(p.runTotal)) .. "|r"
    end
    D.qty:SetText(qtyText)
    local ready = p.total ~= nil
    if ready then

        D.unit:SetText(ns.Text("buyUnit") .. ": " .. ns.Money(p.unit or math.floor(p.total / math.max(1, p.qty) + .5)))
        D.total:SetText(ns.Text("buyTotal") .. ": " .. ns.Money(p.total))
    else
        D.unit:SetText(ns.Text("buyChecking")); D.total:SetText("")
    end
    local enough = ready and GetMoney() >= p.total
    local warn = ready and not enough and ns.Text("buyNoMoney") or ""
    if ready and enough then
        local H = ns.History
        local avg = H and H.Average and H.Average(p.itemID, H.TREND_DAYS, H.Day(), ns.ActiveMarket and ns.ActiveMarket() or ns.market)
        local unit = p.unit or p.total / math.max(1, p.qty)
        if avg and avg > 0 and unit > avg * 1.5 then
            warn = string.format(ns.Text("buyPricey"), ns.MoneyShort(avg), math.floor((unit / avg - 1) * 100 + .5))
        end
    end
    D.warn:SetText(warn)
    local canBuy = enough and not p.sent
    if UI.Primary then
        UI.Primary(D.buy, canBuy)
    else
        D.buy:SetEnabled(canBuy)
        D.buy:SetAlpha(canBuy and 1 or .4)
    end
    D.buy.text:SetText(ns.Text("buyConfirm")); D.cancel.text:SetText(ns.Text("buyCancel"))
    D.title:SetText(ns.Text("buyConfirmTitle"))
    D.title:SetTextColor(unpack(UI.Theme.accent))
end
local function createDialog()
    local UI = ns.UI
    D = UI.Frame("Frame", "BayzUIBagsBuyConfirm", UIParent)

    D:Hide()
    D:SetSize(344, 194); D:SetPoint("CENTER", 0, 120); D:SetFrameStrata("DIALOG"); D:SetToplevel(true)
    D:EnableMouse(true); D:SetClampedToScreen(true)
    UI.Surface(D)
    if ns.Skin then ns.Skin.Window(D) end
    D.headerBg = D:CreateTexture(nil, "BACKGROUND", nil, 1)
    D.headerBg:SetPoint("TOPLEFT", 1, -1); D.headerBg:SetPoint("TOPRIGHT", -1, -1); D.headerBg:SetHeight(32)
    if UI.Theme and UI.Theme.panel then D.headerBg:SetColorTexture(unpack(UI.Theme.panel))
    else D.headerBg:SetColorTexture(.11, .15, .19, .96) end
    D.line = D:CreateTexture(nil, "ARTWORK"); D.line:SetPoint("TOPLEFT", 1, -32); D.line:SetPoint("TOPRIGHT", -1, -32)
    D.line:SetHeight(2); D.line:SetColorTexture(unpack(UI.Theme.accent))
    D.title = UI.Label(D, "", 13, "outline"); D.title:SetPoint("TOPLEFT", 14, -10)
    if ns.Skin and ns.Skin.Header then ns.Skin.Header(D, D.line, D.headerBg) end
    if UI.CloseButton then
        D.close = UI.CloseButton(D, function() D:Hide() end)
        if D.close.ClearAllPoints then D.close:ClearAllPoints() end
        D.close:SetPoint("TOPRIGHT", -6, -5); D.close:SetSize(22, 22)
    end
    D.icon = D:CreateTexture(nil, "ARTWORK"); D.icon:SetSize(36, 36); D.icon:SetPoint("TOPLEFT", 14, -44)
    D.icon:SetTexCoord(.07, .93, .07, .93)
    D.name = UI.Label(D, "", 13); D.name:SetPoint("TOPLEFT", 58, -46); D.name:SetWidth(270)
    D.qty = UI.Label(D, "", 12); D.qty:SetPoint("TOPLEFT", 58, -66)
    D.unit = UI.Label(D, "", 12); D.unit:SetPoint("TOPLEFT", 14, -92); D.unit:SetWidth(316)
    D.total = UI.Label(D, "", 14); D.total:SetPoint("TOPLEFT", 14, -114); D.total:SetWidth(316)
    D.total:SetTextColor(1, .88, .55)
    D.warn = UI.Label(D, "", 11); D.warn:SetPoint("TOPLEFT", 14, -138); D.warn:SetWidth(316); D.warn:SetTextColor(unpack(UI.Theme.warn))
    D.buy = UI.Button(D, "", 152, function()
        local p = purchase
        if not p or p.sent or not p.total or GetMoney() < p.total then return end
        local a = api()
        local ok
        if p.kind == "commodity" then ok = pcall(a.ConfirmCommoditiesPurchase, p.itemID, p.qty)
        else ok = pcall(a.PlaceBid, p.auctionID, p.total) end
        p.sent = true
        if not ok then say(ns.Text("buyFailed")); purchase = nil end

        if not (ok and p.want and p.bought + 1 < p.want) then D:Hide() else updateDialog() end
    end)
    D.buy:SetPoint("BOTTOMLEFT", 14, 12)
    D.cancel = UI.Button(D, "", 152, function() D:Hide() end)
    D.cancel:SetPoint("BOTTOMRIGHT", -14, 12)
    D:SetScript("OnHide", function() if purchase and not purchase.sent then cancelPurchase() end end)
    if UI.AddSpecialFrame then UI.AddSpecialFrame("BayzUIBagsBuyConfirm")
    elseif UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "BayzUIBagsBuyConfirm" end
end
local function openDialog(p)
    if purchase and not purchase.sent then cancelPurchase() end
    purchase = p
    if not D then createDialog() end
    updateDialog(); D:Show(); D:Raise()
end
function T.Buy(index)
    local row = state.rows[index]
    if not row or not T.IsOpen() or state.view ~= "detail" then return end
    if row.own then say(ns.Text("buyOwn")); return end
    local qty
    if IsShiftKeyDown and IsShiftKeyDown() then
        qty = 0
        for i = 1, index do local r = state.rows[i]; if not r.own then qty = qty + r.qty - (r.owned or 0) end end
    else qty = tonumber(P.qty:GetText()) or 1 end
    qty = math.max(1, math.floor(qty))
    if state.total and state.total > 0 then qty = math.min(qty, state.total) end
    if state.commodity then
        local a = api()
        if not a.StartCommoditiesPurchase then return end
        local ok = pcall(a.StartCommoditiesPurchase, state.itemID, qty)
        if not ok then say(ns.Text("buyFailed")); return end
        openDialog({ kind = "commodity", itemID = state.itemID, qty = qty })
    else

        T.StartItemRun(qty, row.price)
    end
end

local function cheapestRows(qty, maxPrice)
    local picked, got, total = {}, 0, 0
    for _, r in ipairs(state.rows) do
        if got >= qty or (maxPrice and r.price > maxPrice) then break end
        local free = r.qty - (r.owned or 0)
        if not r.own and free > 0 then
            local take = math.min(free, qty - got)
            picked[#picked + 1] = r; got = got + take; total = total + take * r.price
        end
    end
    return picked, got, total
end

local function nextItemRow(maxPrice)
    for _, r in ipairs(state.rows) do
        if r.price > maxPrice then return nil end
        if not r.own and r.qty > 0 and r.auctionID then return r end
    end
    return nil
end
function T.StartItemRun(qty, maxPrice)
    if not api().PlaceBid then return end
    local r = nextItemRow(maxPrice)
    if not r then say(ns.Text("buyNoResults")); return end
    local _, got, total = cheapestRows(qty, maxPrice)
    openDialog({ kind = "item", itemID = state.itemID, qty = 1, total = r.price, unit = r.price, auctionID = r.auctionID,
        link = r.link, maxPrice = maxPrice, want = math.max(1, math.min(qty, got)), bought = 0, runTotal = total })
end
continueItemRun = function()
    local p = purchase
    if not p or not p.waitNext then return end
    p.waitNext = false
    local r = nextItemRow(p.maxPrice)
    if not r then
        say(string.format(ns.Text("buyRunEnd"), p.bought))
        purchase = nil; closeDialog()
        return
    end
    p.total, p.unit, p.auctionID, p.link = r.price, r.price, r.auctionID, r.link
    if D and D:IsShown() then updateDialog() end
end
function T.UpdateEstimate()
    if not P or state.view ~= "detail" then return end
    local qty = math.max(1, math.floor(tonumber(P.qty:GetText()) or 1))
    local _, got, total = cheapestRows(qty)
    if got == 0 then T.SetStatus(nil); return end
    local text = string.format(ns.Text("buyCheapestEst"), got, ns.MoneyShort(total))
    if got < qty then text = text .. "\n" .. string.format(ns.Text("buyCheapestShort"), got) end
    T.SetStatus(text)
end
function T.BuyCheapest()
    if not T.IsOpen() or state.view ~= "detail" then return end
    local qty = math.max(1, math.floor(tonumber(P.qty:GetText()) or 1))
    local _, got = cheapestRows(qty)
    if got == 0 then say(ns.Text("buyNoResults")); return end
    if state.commodity then
        local a = api()
        if not a.StartCommoditiesPurchase then return end
        qty = math.min(qty, got)

        local ok = pcall(a.StartCommoditiesPurchase, state.itemID, qty)
        if not ok then say(ns.Text("buyFailed")); return end
        openDialog({ kind = "commodity", itemID = state.itemID, qty = qty })
    else
        T.StartItemRun(qty, math.huge)
    end
end
local function purchaseDone(success)
    local p = purchase
    if success and p and p.want then
        p.bought = p.bought + 1
        if p.bought < p.want and state.view == "detail" and state.key and T.IsOpen() then

            p.sent, p.total, p.auctionID, p.waitNext = false, nil, nil, true
            if D then updateDialog(); D:Show(); D:Raise() end
            T.Detail(state.key, state.itemID)
            return
        end
    end
    say(ns.Text(success and "buyDone" or "buyFailed"))
    purchase = nil; closeDialog()
    if state.view == "detail" and state.key and T.IsOpen() then T.Detail(state.key, state.itemID) end
end

local function saveCart(key, id, quantity, price, commodity, link)
    local entry = Cart.Save(key, itemName(id), quantity, price, commodity, link)
    if entry then T.SetStatus(fmt("cartSaved", entry.name or itemName(entry.id), entry.quantity)) end
end

local function syncTooltipScanHost()
    local tip = rawget(_G, "BayzUI_Tooltip")
    if type(tip) == "table" and type(tip.SyncExternalScanHost) == "function" then
        pcall(tip.SyncExternalScanHost, tip)
    end
end

local function fmtScanCount(n)
    local v = math.floor(tonumber(n) or 0)
    local out = tostring(v)
    while true do
        local nextStr, k = out:gsub("^(%-?%d+)(%d%d%d)", "%1,%2")
        out = nextStr
        if k == 0 then break end
    end
    return out
end

local function fmtScanAge(ts)
    ts = num(ts)
    if not ts or ts <= 0 then return ns.Lang("기록 없음", "Never") end
    local age = math.max(0, (GetServerTime and GetServerTime() or time()) - ts)
    if age < 60 then return ns.Lang("방금", "just now") end
    if age < 3600 then return math.floor(age / 60) .. ns.Lang("분 전", "m ago") end
    if age < 86400 then return math.floor(age / 3600) .. ns.Lang("시간 전", "h ago") end
    return math.floor(age / 86400) .. ns.Lang("일 전", "d ago")
end

local function readScanBarState()
    local tip = rawget(_G, "BayzUI_Tooltip")
    if type(tip) == "table" and type(tip.AuctionScanProgress) == "function" then
        local ok, frac, label, st, cachedCount, lastScanAt, cdLeft, scanning = pcall(tip.AuctionScanProgress, tip)
        if ok and type(label) == "string" then
            return true, num(frac) or 0, label, st or "idle", num(cachedCount) or 0, num(lastScanAt), num(cdLeft) or 0, scanning and true or false
        end
    end
    local AH = ns.Auction
    local isNeutral = ns.IsNeutralAuction and ns.IsNeutralAuction() or false
    local activeMkt = (ns.ActiveMarket and ns.ActiveMarket()) or ns.market
    local market = ns.db and ns.db.markets and activeMkt and ns.db.markets[activeMkt]
    local cached = 0
    if market and type(market.items) == "table" then
        for _ in pairs(market.items) do cached = cached + 1 end
    end
    local lastAt = market and (market.updatedTime or market.fullScan) or nil
    local j = AH and AH.job
    if j then
        if j.reading and (j.count or 0) > 0 then
            local frac = math.max(0, math.min(1, ((j.index or 1) - 1) / math.max(1, j.count)))
            local pct = math.floor(frac * 100 + .5)
            local lbl = string.format(ns.Lang("시세 읽는 중 %d%% · %s / %s", "Reading prices %d%% · %s / %s"),
                pct, fmtScanCount((j.index or 1) - 1), fmtScanCount(j.count))
            return false, frac, lbl, "active", cached, lastAt, 0, true
        end
        return false, 0, ns.Lang("경매장 자료를 받는 중…", "Waiting for auction data…"), "active", cached, lastAt, 0, true
    end
    return false, 0, isNeutral and ns.Lang("중립 경매장 시세 갱신", "Refresh neutral AH prices")
        or ns.Lang("경매장 시세 갱신", "Refresh auction prices"), "idle", cached, lastAt, 0, false
end

local function paintScanBar()
    if not (P and P.scanBar) then return false end
    local sb = P.scanBar
    local _, frac, label, st, cached, lastAt, cdLeft, scanning = readScanBarState()
    sb._state, sb._cached, sb._lastAt, sb._cdLeft, sb._scanning, sb._label = st, cached, lastAt, cdLeft, scanning, label
    if sb._tone ~= st then
        sb._tone = st
        local fr, fg, fb, fa
        local sr, sg, sbCol
        local lr, lg, lb = .94, .97, .99
        if st == "active" then
            fr, fg, fb, fa = .18, .44, .34, .92
            sr, sg, sbCol = .46, .92, .66
        elseif st == "done" then
            fr, fg, fb, fa = .17, .45, .30, .88
            sr, sg, sbCol = .38, .86, .58
        elseif st == "cooldown" then
            fr, fg, fb, fa = .14, .22, .30, .82
            sr, sg, sbCol = .42, .56, .68
            lr, lg, lb = .78, .85, .90
        elseif st == "combat" then
            fr, fg, fb, fa = .40, .26, .09, .86
            sr, sg, sbCol = .98, .74, .32
            lr, lg, lb = 1, .86, .48
        else
            fr, fg, fb, fa = .16, .34, .28, .78
            sr, sg, sbCol = .56, .88, .50
        end
        sb.fill:SetColorTexture(fr, fg, fb, fa)
        sb.fillEdge:SetColorTexture(sr, sg, sbCol, st == "active" and .82 or .48)
        sb.stripe:SetColorTexture(sr, sg, sbCol, .95)
        sb.label:SetTextColor(lr, lg, lb, 1)
    end
    local trackW = sb.trackWidth or (INNER_W - 8)
    local w = st == "idle" and 0 or math.max(2, math.min(trackW, math.floor(trackW * frac + .5)))
    if sb._fillW ~= w then
        sb._fillW = w
        if w <= 0 then
            sb.fill:Hide(); sb.fillEdge:Hide()
        else
            sb.fill:SetWidth(w); sb.fill:Show()
            sb.fillEdge:SetWidth(w); sb.fillEdge:Show()
        end
    end
    if sb._lastText ~= label then
        sb._lastText = label
        sb.label:SetText(label)
    end
    return scanning or st == "cooldown" or st == "done"
end

local function changeBuyView(view)
    if view ~= "sell" and ns.AuctionSellList and ns.AuctionSellList.HideList then
        ns.AuctionSellList.HideList()
    end
    if view ~= "prices" and ns.AuctionSellList and ns.AuctionSellList.HidePricePane then
        ns.AuctionSellList.HidePricePane()
    end
    closeDialog()
    pendingQuery, state.autoDetail, state.waitBrowse, state.waitDetail = nil, nil, nil, nil
    state.view, state.offset, state.status = view, 0, nil
    T.RenderPanel()
end
function T.View() return state.view end
function T.SetView(view) changeBuyView(view) end

local function row(i)
    P.list = P.list or {}
    local b = P.list[i]
    if b then return b end
    local UI = ns.UI
    b = UI.Button(P, "", INNER_W, function(self, mouse)
        if state.view == "cart" then
            local entry = self.cartEntry
            if not entry then return end
            if mouse == "RightButton" then
                Cart.Remove(entry.key)
                GameTooltip:Hide()
                T.RenderPanel()
            else
                T.Detail(entry.itemKey, entry.id, entry)
            end
        elseif state.view == "browse" then
            local r = state.browse[self.index]
            if not r then return end
            if mouse == "RightButton" then
                local info = keyInfo(r.itemKey)
                saveCart(r.itemKey, r.itemID, 1, not r.own and r.price or nil, info and info.isCommodity)
                T.RenderPanel()
            else
                T.Detail(r.itemKey, r.itemID)
            end
        elseif mouse ~= "RightButton" then T.Buy(self.index) end
    end)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetHeight(ROW_H - 2); b.text:Hide()
    UI.FlatRow(b)
    b.icon2 = b:CreateTexture(nil, "ARTWORK"); b.icon2:SetSize(16, 16); b.icon2:SetPoint("LEFT", 4, 0); b.icon2:SetTexCoord(.07, .93, .07, .93)
    b.left = UI.Label(b, "", 11); b.left:SetPoint("LEFT", 24, 0); b.left:SetWidth(150); if b.left.SetWordWrap then b.left:SetWordWrap(false) end
    b.mid = UI.Label(b, "", 10); b.mid:SetPoint("LEFT", 176, 0); b.mid:SetWidth(44); b.mid:SetJustifyH("RIGHT")
    b.mid:SetTextColor(unpack(UI.Theme.muted))
    b.right = UI.Label(b, "", 11); b.right:SetPoint("RIGHT", -8, 0); b.right:SetWidth(84); b.right:SetJustifyH("RIGHT")
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local r = state.view == "cart" and self.cartEntry
            or (state.view == "browse" and state.browse[self.index]) or state.rows[self.index]
        local id = state.view == "detail" and state.itemID or (r and (r.id or r.itemID))
        if ns.HoldTooltipTag then ns.HoldTooltipTag(GameTooltip) end
        if r and r.link then GameTooltip:SetHyperlink(r.link) elseif id then GameTooltip:SetItemByID(id) end
        if state.view == "detail" and r then
            if r.owner then GameTooltip:AddLine(ns.Text("buySeller") .. ": " .. r.owner, .65, .72, .78) end
            GameTooltip:AddLine(state.commodity and ns.Text("buyHintCommodity") or ns.Text("buyHintItem"), .94, .72, .42, true)
        elseif state.view == "cart" and r then
            local unit, stamp = Cart.Recent(r)
            GameTooltip:AddLine(fmt("cartWanted", r.quantity), .94, .72, .42)
            if r.savedPrice then GameTooltip:AddDoubleLine(ns.Text("cartSavedUnit"), ns.Money(r.savedPrice), .65, .72, .78, 1, 1, 1) end
            if unit then GameTooltip:AddDoubleLine(ns.Text("cartRecentUnit"), ns.Money(unit), .65, .72, .78, 1, 1, 1) end
            if stamp and date and unit then GameTooltip:AddLine(fmt("cartCheckedAt", date("%m-%d %H:%M", stamp)), .65, .72, .78) end
            GameTooltip:AddLine(ns.Text("cartRowHint"), .65, .72, .78, true)
        elseif state.view == "browse" and r then
            GameTooltip:AddLine(ns.Text("cartBrowseHint"), .65, .72, .78, true)
        end
        if ns.NoteTooltipLines then ns.NoteTooltipLines(GameTooltip) end
        if ns.ReleaseTooltipTag then ns.ReleaseTooltipTag(GameTooltip) end
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    P.list[i] = b
    return b
end
function T.RenderPanel()
    if not P or not P:IsShown() then return end
    local UI = ns.UI
    local isNeutral = ns.IsNeutralAuction and ns.IsNeutralAuction() or false
    if isNeutral then
        P.title:SetText(ns.Text("ahHelperTitle") .. "  |cffffd166[" .. ns.Text("ahNeutralBadge") .. "]|r")
    else
        P.title:SetText(ns.Text("ahHelperTitle"))
    end
    P.go.text:SetText(ns.T("search"))
    P.back.text:SetText("← " .. ns.Text("buyBack"))
    P.qtyLabel:SetText(ns.Text("buyQty"))
    if P.showPriceBtn then P.showPriceBtn.text:SetText(ns.T("prices")) end
    paintScanBar()
    local sellView = state.view == "sell"
    local priceView = state.view == "prices"
    local detail = state.view == "detail"
    local cart = state.view == "cart"
    local cartEntries = Cart.Entries()
    P.buyTab.text:SetText(ns.Text("cartBuyTab")); UI.Selected(P.buyTab, not sellView and not cart and not priceView)
    P.sellTab.text:SetText(ns.Text("ahSellTab")); UI.Selected(P.sellTab, sellView)
    local cartTabLabel = ns.Text("ahCartTab")
    if #cartEntries > 0 then cartTabLabel = cartTabLabel .. " (" .. #cartEntries .. ")" end
    P.cartTab.text:SetText(cartTabLabel); UI.Selected(P.cartTab, cart)
    if P.priceTab then
        P.priceTab.text:SetText(ns.T("prices")); UI.Selected(P.priceTab, priceView)
    end

    if sellView or priceView then
        P.search:Hide(); P.go:Hide(); P.back:Hide(); P.addCart:Hide()
        if P.showPriceBtn then P.showPriceBtn:Hide() end
        P.qtyLabel:Hide(); P.qty:Hide(); P.cheapest:Hide(); P.shiftHint:Hide()
        P.itemLabel:Hide(); P.cartClear:Hide(); P.cartSummary:Hide(); P.footLine:Hide()
        P.columnBand:Hide()
        if P.columnBand.line then P.columnBand.line:Hide() end
        P.headLeft:Hide(); P.headMid:Hide(); P.headRight:Hide(); P.status:Hide()
        for _, rb in ipairs(P.recentBtns or {}) do rb:Hide() end
        for _, b in ipairs(P.list or {}) do b:Hide() end
        P.__scrollTotal = 0
        if P.scrollBar then P.scrollBar:Hide() end
        if sellView then
            if ns.AuctionSellList and ns.AuctionSellList.HidePricePane then ns.AuctionSellList.HidePricePane() end
            if ns.AuctionSellList and ns.AuctionSellList.ShowList then ns.AuctionSellList.ShowList() end
        else
            if ns.AuctionSellList and ns.AuctionSellList.HideList then ns.AuctionSellList.HideList() end
            if ns.AuctionSellList and ns.AuctionSellList.ShowPricePane then ns.AuctionSellList.ShowPricePane() end
        end
        return
    end
    if ns.AuctionSellList and ns.AuctionSellList.HideList then ns.AuctionSellList.HideList() end
    if ns.AuctionSellList and ns.AuctionSellList.HidePricePane then ns.AuctionSellList.HidePricePane() end

    local list = cart and cartEntries or (detail and state.rows or state.browse)
    local recent = (not cart and not detail) and recentSearches() or {}
    local showRecent = (not cart and not detail) and #recent > 0
    if showRecent then
        local chipCount = math.min(MAX_RECENT, #recent)
        local gap = 4
        local chipW = math.floor((INNER_W - gap * (chipCount - 1)) / chipCount)
        for i = 1, MAX_RECENT do
            local rb = P.recentBtns[i]
            local term = recent[i]
            if term then
                rb.term = term
                rb:ClearAllPoints()
                rb:SetPoint("TOPLEFT", 12 + (i - 1) * (chipW + gap), -129)
                rb:SetWidth(chipW)
                rb.text:SetWidth(chipW - 8)
                rb.text:SetText(term)
                rb:Show()
            else
                rb.term = nil
                rb:Hide()
            end
        end
    else
        for _, rb in ipairs(P.recentBtns or {}) do rb:Hide() end
    end

    P.addCart.text:SetText(ns.Text("cartAdd")); P.addCart:SetShown(detail)
    if P.showPriceBtn then P.showPriceBtn:SetShown(detail) end
    P.search:SetShown(not cart); P.go:SetShown(not cart)
    P.back:SetShown(detail)
    P.qtyLabel:SetShown(detail); P.qty:SetShown(detail)
    P.shiftHint:Hide()
    P.cheapest:SetShown(detail); P.cheapest.text:SetText(ns.Text("buyCheapestBtn"))
    if detail then UI.Primary(P.cheapest, #state.rows > 0) end
    P.cartClear.text:SetText(ns.Text("cartClear"))
    P.cartClear:SetShown(cart and #list > 0)

    P.itemLabel:Show()
    P.itemLabel:ClearAllPoints()
    if detail then
        P.itemLabel:SetPoint("LEFT", P.back, "RIGHT", 6, 0)
        P.itemLabel:SetPoint("RIGHT", P.showPriceBtn or P.addCart, "LEFT", -6, 0)
        P.itemLabel:SetText(itemName(state.itemID) .. (state.total and state.total > 0 and ("  |cffa7b9c5×" .. state.total .. "|r") or ""))
    elseif cart then
        P.itemLabel:SetPoint("TOPLEFT", 12, -103)
        P.itemLabel:SetWidth(#list > 0 and 220 or INNER_W)
        P.itemLabel:SetText(fmt("cartTotal", #list))
    else
        local infoY = showRecent and -155 or -131
        P.itemLabel:SetPoint("TOPLEFT", 12, infoY)
        P.itemLabel:SetWidth(INNER_W)
        P.itemLabel:SetText(state.query ~= "" and (state.query .. "  |cffa7b9c5" .. #state.browse .. "|r") or ns.Text("buyIntro"))
    end

    local head = cart and -126 or (detail and -184 or (showRecent and -174 or -150))
    P.columnBand:Show()
    if P.columnBand.line then P.columnBand.line:Show() end
    P.headLeft:Show(); P.headMid:Show(); P.headRight:Show(); P.status:Show()
    P.headLeft:SetText(detail and ns.Text("buyUnit") or ns.T("name"))
    P.headMid:SetText(ns.Text(cart and "cartSavedUnit" or "buyQty"))
    P.headRight:SetText(ns.Text(cart and "cartRecentUnit" or (detail and "buySeller" or "buyUnit")))
    P.columnBand:ClearAllPoints()
    P.columnBand:SetPoint("TOPLEFT", 12, head); P.columnBand:SetPoint("TOPRIGHT", -12, head)
    P.headLeft:ClearAllPoints(); P.headLeft:SetPoint("TOPLEFT", 18, head - 5)
    P.headMid:ClearAllPoints()
    P.headMid:SetPoint("TOPLEFT", cart and 188 or (detail and 144 or 202), head - 5)
    P.headMid:SetWidth(cart and 66 or 48)
    P.headRight:ClearAllPoints(); P.headRight:SetPoint("TOPRIGHT", -18, head - 5)

    local footerH = cart and 46 or 30
    P.footLine:SetShown(cart)
    local rowTop = head - 21
    local count = math.max(1, math.floor((P:GetHeight() + rowTop - footerH) / ROW_H))
    state.offset = math.max(0, math.min(state.offset, math.max(0, #list - count)))
    local hasBar = #list > count
    local rowW = P:GetWidth() - (hasBar and 31 or 24)
    for i = 1, count do
        local b = row(i)
        local index = state.offset + i
        local r = list[index]
        if r then
            b.index, b.cartEntry = index, cart and r or nil
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", 12, rowTop - (i - 1) * ROW_H); b:SetWidth(rowW)
            b.mid:ClearAllPoints()
            b.right:SetTextColor(unpack(UI.Theme.text))
            if cart then
                b.icon2:SetTexture(itemIcon(r.id)); b.icon2:Show()
                b.left:ClearAllPoints(); b.left:SetPoint("LEFT", 24, 0); b.left:SetWidth(math.max(90, rowW - 176))
                b.mid:SetPoint("LEFT", rowW - 150, 0); b.mid:SetWidth(64)
                b.right:SetWidth(78)
                b.left:SetText((r.name or itemName(r.id)) .. " ×" .. r.quantity)
                local recentUnit = Cart.Recent(r)
                b.mid:SetText(r.savedPrice and ns.MoneyShort(r.savedPrice, 10) or "—")
                local prefix = recentUnit and r.savedPrice and recentUnit ~= r.savedPrice
                    and (recentUnit < r.savedPrice and "|cff7ddc8a↓ " or "|cffffb56d↑ ") or ""
                b.right:SetText(recentUnit and (prefix .. ns.MoneyShort(recentUnit, 10) .. (prefix ~= "" and "|r" or "")) or "—")
            elseif detail then
                b.icon2:Hide()
                b.left:ClearAllPoints(); b.left:SetPoint("LEFT", 6, 0); b.left:SetWidth(124)
                b.mid:SetPoint("LEFT", 132, 0); b.mid:SetWidth(44)
                b.right:SetWidth(math.max(80, rowW - 186))
                b.left:SetText(ns.MoneyShort(r.price))
                b.mid:SetText(r.qty)
                b.right:SetText(r.own and ("|cff7ddc8a" .. ns.Text("buyOwnShort") .. "|r") or (r.owner or ""))
            else
                local info = keyInfo(r.itemKey)
                b.icon2:SetTexture((info and info.iconFileID) or itemIcon(r.itemID)); b.icon2:Show()
                b.left:ClearAllPoints(); b.left:SetPoint("LEFT", 24, 0); b.left:SetWidth(math.max(100, rowW - 160))
                b.mid:SetPoint("LEFT", rowW - 134, 0); b.mid:SetWidth(42)
                b.right:SetWidth(84)
                local q = info and num(info.quality)
                local color = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
                local name = (info and plainName(info.itemName)) or itemName(r.itemID)
                b.left:SetText(color and color.hex and (color.hex .. name .. "|r") or name)
                b.mid:SetText(r.qty)
                b.right:SetText(ns.MoneyShort(r.price))
            end
            UI.PaintRow(b, index, false); b:Show()
        else b:Hide() end
    end
    for i = count + 1, #(P.list or {}) do P.list[i]:Hide() end
    P.__scrollVisible, P.__scrollTotal = count, #list
    if P.scrollBar then
        P.scrollBar:SetBounds(rowTop, footerH, -3)
        P.scrollBar:Sync()
    end
    if cart then
        local totalEst = 0
        for _, entry in ipairs(list) do
            local unit = Cart.Recent(entry) or entry.savedPrice
            if unit and unit > 0 then totalEst = totalEst + unit * (entry.quantity or 1) end
        end
        P.cartSummary:SetShown(#list > 0)
        if #list > 0 then
            P.cartSummary:SetText(totalEst > 0 and fmt("cartEstFooter", #list, ns.MoneyShort(totalEst)) or fmt("cartEstNoPrice", #list))
        end
        P.status:SetText(#list == 0 and ns.Text("cartEmpty") or ns.Text("cartRowHint"))
    else
        P.cartSummary:Hide()
        P.status:SetText(state.status or (isNeutral and ("|cffffd166" .. ns.Text("ahNeutralNotice") .. "|r") or ""))
    end
end
function T.CreatePanel()
    local UI = ns.UI
    local ah = ahFrame()
    P = UI.Frame("Frame", "BayzUIBagsAuctionPanel", UIParent)
    P:SetSize(PANEL_W, 520); P:SetFrameStrata("HIGH"); P:EnableMouse(true); P:SetMovable(true); P:SetClampedToScreen(false)
    UI.Surface(P)
    if ns.Skin then ns.Skin.Window(P) end
    local lk = rawget(_G, "BayzUILook")
    if type(lk) == "table" and type(lk.ManageWindow) == "function" then lk.ManageWindow(P, { force = true }) end
    P.headerBg = P:CreateTexture(nil, "BACKGROUND", nil, 1)
    P.headerBg:SetPoint("TOPLEFT", 1, -1); P.headerBg:SetPoint("TOPRIGHT", -1, -1); P.headerBg:SetHeight(33)
    P.headerBg:SetColorTexture(unpack(UI.Theme.panel))
    P.dragBar = CreateFrame("Frame", nil, P)
    P.dragBar:SetPoint("TOPLEFT", 1, -1); P.dragBar:SetPoint("TOPRIGHT", -32, -1); P.dragBar:SetHeight(33)
    P.dragBar:EnableMouse(true); P.dragBar:RegisterForDrag("LeftButton")
    P.dragBar:SetScript("OnDragStart", function()
        local look = rawget(_G, "BayzUILook")
        if type(look) == "table" and type(look.BringToFront) == "function" then look.BringToFront(P) end
        if not (InCombatLockdown and InCombatLockdown()) then P:StartMoving() end
    end)
    P.dragBar:SetScript("OnDragStop", function()
        P:StopMovingOrSizing()
        if P.SetUserPlaced then pcall(P.SetUserPlaced, P, false) end
        P._userMoved = true
    end)
    P.brand = P:CreateTexture(nil, "ARTWORK"); P.brand:SetSize(20, 20); P.brand:SetPoint("TOPLEFT", 10, -7)
    P.brand:SetTexture("Interface\\AddOns\\BayzUI-Bags\\Media\\Icon")
    P.title = UI.Label(P, "", 13, "outline"); P.title:SetPoint("TOPLEFT", 35, -10)
    P.title:SetTextColor(unpack(UI.Theme.accent))
    if P.title.SetWordWrap then P.title:SetWordWrap(false) end
    P.line = P:CreateTexture(nil, "ARTWORK"); P.line:SetPoint("TOPLEFT", 1, -33); P.line:SetPoint("TOPRIGHT", -1, -33)
    P.line:SetHeight(2); P.line:SetColorTexture(unpack(UI.Theme.accent))
    if ns.Skin and ns.Skin.Header then ns.Skin.Header(P, P.line, P.headerBg) end
    P.close = UI.CloseButton(P, function() P.dismissed = true; P:Hide() end)
    P.close:ClearAllPoints(); P.close:SetPoint("TOPRIGHT", -6, -5); P.close:SetSize(22, 22)
    P.title:SetPoint("RIGHT", P.close, "LEFT", -6, 0)

    local sb = UI.Frame("Button", "BayzUIBagsAuctionScanBar", P)
    sb:SetSize(INNER_W, 24)
    sb:SetPoint("TOPLEFT", 12, -39)
    sb:EnableMouse(true)
    sb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    UI.Surface(sb, .062, .086, .112, .96)
    sb.stripe = sb:CreateTexture(nil, "ARTWORK")
    sb.stripe:SetPoint("TOPLEFT", 1, -1); sb.stripe:SetPoint("BOTTOMLEFT", 1, 1); sb.stripe:SetWidth(3)
    sb.stripe:SetColorTexture(.56, .88, .50, .95)
    sb.track = sb:CreateTexture(nil, "BORDER")
    sb.track:SetPoint("TOPLEFT", 5, -2); sb.track:SetPoint("BOTTOMRIGHT", -2, 2)
    sb.track:SetColorTexture(.043, .059, .078, .95)
    sb.trackWidth = INNER_W - 7
    sb.fill = sb:CreateTexture(nil, "ARTWORK")
    sb.fill:SetPoint("TOPLEFT", sb.track, "TOPLEFT", 0, 0)
    sb.fill:SetPoint("BOTTOMLEFT", sb.track, "BOTTOMLEFT", 0, 0)
    sb.fill:SetWidth(1); sb.fill:Hide()
    sb.fillEdge = sb:CreateTexture(nil, "ARTWORK", nil, 2)
    sb.fillEdge:SetPoint("TOPLEFT", sb.fill, "TOPLEFT", 0, 0)
    sb.fillEdge:SetHeight(1); sb.fillEdge:Hide()
    local sbGlow = sb:CreateTexture(nil, "HIGHLIGHT")
    sbGlow:SetAllPoints(sb.track); sbGlow:SetColorTexture(1, 1, 1, .09)
    sb.label = UI.Label(sb, "", 11, "outline")
    sb.label:SetPoint("LEFT", sb.track, "LEFT", 8, 0)
    sb.label:SetPoint("RIGHT", sb.track, "RIGHT", -8, 0)
    sb.label:SetJustifyH("CENTER"); sb.label:SetJustifyV("MIDDLE")
    if sb.label.SetWordWrap then sb.label:SetWordWrap(false) end
    sb:SetScript("OnClick", function(_, mouse)
        local tip = rawget(_G, "BayzUI_Tooltip")
        local useTip = type(tip) == "table" and type(tip.BeginAuctionHousePriceScan) == "function"
        if mouse == "RightButton" then
            if useTip and type(tip.StopAuctionHousePriceScan) == "function" then
                pcall(tip.StopAuctionHousePriceScan, tip, false)
            elseif ns.Auction and ns.Auction.job and ns.Auction.Stop then
                ns.Auction.Stop()
            end
            paintScanBar()
            return
        end
        if not T.IsOpen() then return end
        if useTip then
            if not sb._scanning then pcall(tip.BeginAuctionHousePriceScan, tip, false) end
        elseif ns.Auction and ns.Auction.Start and not ns.Auction.job then
            ns.Auction.Start("full")
        end
        paintScanBar()
    end)
    sb:SetScript("OnEnter", function(self)
        paintScanBar()
        local isNeutral = ns.IsNeutralAuction and ns.IsNeutralAuction() or false
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(isNeutral and ns.Lang("BayzUI 중립 경매장 시세 수집", "BayzUI Neutral AH Price Scanner")
            or ns.Lang("BayzUI 경매장 시세 수집", "BayzUI Auction Price Scanner"), .64, .88, .38)
        GameTooltip:AddLine(self._label or "", .94, .97, .99, true)
        if isNeutral then
            GameTooltip:AddLine(ns.Lang("무법항·가젯잔·눈망루 마을 시세는 진영 경매장과 분리 관리됩니다.",
                "Booty Bay / Gadgetzan / Everlook prices are stored separately from faction AH."), 1, .84, .42, true)
        end
        GameTooltip:AddDoubleLine(ns.Lang("저장된 품목", "Cached items"), fmtScanCount(self._cached or 0) .. ns.Lang("개", ""), .69, .78, .84, 1, 1, 1)
        GameTooltip:AddDoubleLine(ns.Lang("최근 전체 수집", "Last full scan"), fmtScanAge(self._lastAt), .69, .78, .84, .92, .95, .98)
        local left = self._cdLeft or 0
        if left > 0 then
            GameTooltip:AddDoubleLine(ns.Lang("재사용 대기", "Cooldown"), string.format("%d:%02d", math.floor(left / 60), left % 60), .69, .78, .84, 1, .82, .42)
        else
            GameTooltip:AddDoubleLine(ns.Lang("전체 수집 상태", "Full scan status"), ns.Lang("지금 가능 (15분 주기)", "Ready (15m cooldown)"), .69, .78, .84, .55, .92, .58)
        end
        if self._scanning then
            GameTooltip:AddLine(ns.Lang("우클릭: 진행 중인 시세 수집 중단", "Right-Click: Stop current scan"), 1, .72, .42, true)
        else
            GameTooltip:AddLine(ns.Lang("좌클릭: 경매장 전체 시세 갱신", "Left-Click: Refresh all auction prices"), .76, .84, .88, true)
        end
        GameTooltip:Show()
    end)
    sb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    P.scanBar = sb
    P.scanHost = true
    P.RefreshScanBar = paintScanBar

    P.buyTab = UI.Button(P, "", 76, function() changeBuyView("browse") end)
    P.buyTab:SetPoint("TOPLEFT", 12, -69); P.buyTab:SetHeight(24)
    P.sellTab = UI.Button(P, "", 76, function() changeBuyView("sell") end)
    P.sellTab:SetPoint("LEFT", P.buyTab, "RIGHT", 4, 0); P.sellTab:SetHeight(24)
    P.cartTab = UI.Button(P, "", 104, function() changeBuyView("cart") end)
    P.cartTab:SetPoint("LEFT", P.sellTab, "RIGHT", 4, 0); P.cartTab:SetHeight(24)
    P.priceTab = UI.Button(P, "", 72, function() changeBuyView("prices") end)
    P.priceTab:SetPoint("LEFT", P.cartTab, "RIGHT", 4, 0); P.priceTab:SetHeight(24)
    P.priceToggle = P.priceTab
    P.tabs = { buy = P.buyTab, sell = P.sellTab, cart = P.cartTab, prices = P.priceTab }

    P.search = UI.Edit(P, INNER_W - 82, 24); P.search:SetPoint("TOPLEFT", 12, -100)
    P.search:SetScript("OnEnterPressed", function(self) self:ClearFocus(); T.Browse(self:GetText()) end)
    P.go = UI.Button(P, "", 76, function() P.search:ClearFocus(); T.Browse(P.search:GetText()) end)
    P.go:SetPoint("LEFT", P.search, "RIGHT", 6, 0); P.go:SetHeight(24)

    P.recentBtns = {}
    for i = 1, MAX_RECENT do
        local rb = UI.Button(P, "", 74, function(self, mouse)
            if not self.term then return end
            if mouse == "RightButton" then
                removeRecentSearch(self.term)
                GameTooltip:Hide()
                T.RenderPanel()
            else
                P.search:ClearFocus()
                T.Browse(self.term)
            end
        end)
        rb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        rb:SetHeight(20)
        if UI.ApplyFont then UI.ApplyFont(rb.text, "none", 10) end
        if rb.text.SetWordWrap then rb.text:SetWordWrap(false) end
        rb:HookScript("OnEnter", function(self)
            if not self.term then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.term, 1, .88, .55)
            GameTooltip:AddLine(ns.Text("buyRecentRemoveHint"), .65, .72, .78, true)
            GameTooltip:Show()
        end)
        rb:HookScript("OnLeave", function() GameTooltip:Hide() end)
        rb:Hide()
        P.recentBtns[i] = rb
    end

    P.back = UI.Button(P, "", 60, function()
        changeBuyView(state.returnToCart and "cart" or "browse")
    end)
    P.back:SetPoint("TOPLEFT", 12, -130); P.back:SetHeight(22)
    P.addCart = UI.Button(P, "", 90, function()
        if state.view ~= "detail" then return end
        local offer = availableOffer()
        saveCart(state.key, state.itemID, P.qty:GetText(), offer and offer.price, state.commodity, offer and offer.link)
        T.RenderPanel()
    end)
    P.addCart:SetPoint("TOPRIGHT", -12, -130); P.addCart:SetHeight(22)
    P.showPriceBtn = UI.Button(P, "", 48, function()
        if state.view ~= "detail" or not state.itemID then return end
        if ns.AuctionSellList and ns.AuctionSellList.ShowPricesFor then
            ns.AuctionSellList.ShowPricesFor(state.itemID)
        else
            changeBuyView("prices")
        end
    end)
    P.showPriceBtn:SetPoint("RIGHT", P.addCart, "LEFT", -4, 0); P.showPriceBtn:SetHeight(22)
    P.showPriceBtn:Hide()
    P.itemLabel = UI.Label(P, "", 12); P.itemLabel:SetWidth(200); if P.itemLabel.SetWordWrap then P.itemLabel:SetWordWrap(false) end
    P.qtyLabel = UI.Label(P, "", 11); P.qtyLabel:SetPoint("TOPLEFT", 14, -161)
    P.qty = UI.Edit(P, 54, 22); P.qty:SetPoint("TOPLEFT", 60, -156); P.qty:SetNumeric(true); P.qty:SetText("1")
    P.qty:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    P.qty:SetScript("OnTextChanged", function(_, user) if user then T.UpdateEstimate() end end)
    P.cheapest = UI.Button(P, "", INNER_W - 110, function() P.qty:ClearFocus(); T.BuyCheapest() end)
    P.cheapest:SetPoint("LEFT", P.qty, "RIGHT", 8, 0); P.cheapest:SetHeight(22)
    P.shiftHint = UI.Label(P, "", 10); P.shiftHint:SetPoint("LEFT", P.qty, "RIGHT", 8, 0); P.shiftHint:SetWidth(170)
    P.shiftHint:SetTextColor(unpack(UI.Theme.muted))

    P.cartClear = UI.Button(P, "", 96, function()
        Cart.Clear()
        T.RenderPanel()
    end)
    P.cartClear:SetPoint("TOPRIGHT", -12, -100); P.cartClear:SetHeight(22)
    if ns.Skin then ns.Skin.Button(P.cartClear, "red") end
    P.cartClear:Hide()

    P.columnBand = UI.HeadBand(P, -150)
    P.headLeft = UI.Label(P, "", 10); P.headLeft:SetTextColor(unpack(UI.Theme.muted))
    P.headMid = UI.Label(P, "", 10); P.headMid:SetJustifyH("RIGHT")
    P.headMid:SetTextColor(unpack(UI.Theme.muted))
    P.headRight = UI.Label(P, "", 10); P.headRight:SetJustifyH("RIGHT")
    P.headRight:SetTextColor(unpack(UI.Theme.muted))

    P.footLine = P:CreateTexture(nil, "BORDER"); P.footLine:SetHeight(1)
    P.footLine:SetPoint("BOTTOMLEFT", 12, 42); P.footLine:SetPoint("BOTTOMRIGHT", -12, 42)
    P.footLine:SetColorTexture(UI.Theme.border[1], UI.Theme.border[2], UI.Theme.border[3], .9)
    P.footLine:Hide()
    P.cartSummary = UI.Label(P, "", 11); P.cartSummary:SetPoint("BOTTOMLEFT", 12, 24); P.cartSummary:SetWidth(INNER_W)
    P.cartSummary:SetTextColor(1, .88, .55, 1)
    if P.cartSummary.SetWordWrap then P.cartSummary:SetWordWrap(false) end
    P.cartSummary:Hide()

    P.status = UI.Label(P, "", 10); P.status:SetPoint("BOTTOMLEFT", 12, 8); P.status:SetWidth(INNER_W)
    P.status:SetJustifyV("BOTTOM"); P.status:SetTextColor(unpack(UI.Theme.muted))
    P:EnableMouseWheel(true)
    P:SetScript("OnMouseWheel", function(_, delta)
        if state.view == "sell" or state.view == "prices" then return end
        state.offset = math.max(0, state.offset - delta * 3); T.RenderPanel()
    end)
    if ns.GamePad and ns.GamePad.AttachRowListBar then
        P.scrollBar = ns.GamePad.AttachRowListBar(P, {
            topOffset = -176, bottomOffset = 30, rightOffset = -3, color = UI.Theme.accent,
            getState = function() return state.offset, P.__scrollVisible or 1, P.__scrollTotal or 0 end,
            setOffset = function(v) state.offset = v; T.RenderPanel() end,
        })
    end
    P:SetScript("OnShow", function()
        syncTooltipScanHost()
        T.RenderPanel()
    end)
    P:SetScript("OnHide", function()
        syncTooltipScanHost()
    end)
    local elapsed, revision = 0, nil
    P:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        local fast = P.scanBar and P.scanBar._scanning
        if elapsed < (fast and .15 or 1) then return end
        elapsed = 0
        paintScanBar()
        if ns.Auction and revision ~= ns.Auction.revision then
            revision = ns.Auction.revision
            if state.view == "cart" then T.RenderPanel()
            elseif state.view == "prices" and ns.AuctionSellList and ns.AuctionSellList.DrawPriceTab then
                ns.AuctionSellList.DrawPriceTab()
            end
        end
    end)
    P:Hide()
    if ah then T.Dock(ah) end
end

function T.GetPanel() return P end

function T.CurrentItemID() return state.view == "detail" and tonumber(state.itemID) or nil end
function T.SellInfo() return sell end
function T.ActiveSellFrame() return activeSellFrame() end
function T.SellFrameItem(f) return sellFrameItem(f) end
function T.IsCommodity(loc) return isCommodity(loc) end

function T.ResetPosition()
    if not P then return end
    P._userMoved = nil
    local ah = ahFrame()
    if ah and T.IsOpen() then T.Dock(ah) end
end

function T.Dock(ah)
    if not P or not ah then return end
    if not P._userMoved then
        P:ClearAllPoints(); P:SetPoint("TOPLEFT", ah, "TOPRIGHT", 4, 0)
        local h = ah:GetHeight()
        if h and h > 300 then P:SetHeight(h) end
    end

    P:SetFrameStrata("HIGH")
    if P.SetToplevel then P:SetToplevel(true) end
    local lk = rawget(_G, "BayzUILook")
    if type(lk) == "table" and type(lk.BringToFront) == "function" then
        lk.BringToFront(P)
    else
        P:Raise()
    end
    if ns.AuctionSellList and ns.AuctionSellList.PositionPriceTab then ns.AuctionSellList.PositionPriceTab() end
end

function T.ShowPanel(force)
    if not T.IsOpen() then return end
    if not P then T.CreatePanel() end
    if not force and (not ns.cfg.ahBuyPanel or P.dismissed) then return end
    P.dismissed = nil
    T.Dock(ahFrame())
    if not P:IsShown() then P:Show() end
end

local function searchResultsReady(itemKey, itemID, commodity)
    local a = api()
    if commodity then
        local ok, n = pcall(a.GetNumCommoditySearchResults, itemID)
        return ok and (num(n) or 0) > 0
    end
    local ok, n = pcall(a.GetNumItemSearchResults, itemKey)
    return ok and (num(n) or 0) > 0
end
function T.Follow(itemKey)
    if type(itemKey) ~= "table" or not T.IsOpen() then return end
    if ns.AuctionSellList and ns.AuctionSellList.HideList then ns.AuctionSellList.HideList() end
    T.ShowPanel()
    if not (P and P:IsShown()) then return end
    local itemID = num(itemKey.itemID)
    if not itemID then return end
    local info = keyInfo(itemKey)
    state.returnToCart = state.view == "detail" and state.returnToCart and Cart.Key(state.key) == Cart.Key(itemKey)
    state.view, state.key, state.itemID, state.rows, state.offset = "detail", itemKey, itemID, {}, 0
    state.commodity, state.total = info and info.isCommodity, nil
    state.waitDetail = true
    T.SetStatus(ns.Text("buySearching"))
    T.RenderPanel()

    C_Timer.After(0.5, function()
        if not (state.waitDetail and state.view == "detail" and Cart.Key(state.key) == Cart.Key(itemKey)) then return end
        if not searchResultsReady(itemKey, itemID, state.commodity) then return end
        if state.commodity then detailEvent(itemID, nil) else detailEvent(nil, itemKey) end
    end)
end

local function hookFrame()
    local ah = ahFrame()
    if not ah or T.hooked then return ah ~= nil end
    T.hooked = true
    if type(ah.SelectBrowseResult) == "function" then
        hooksecurefunc(ah, "SelectBrowseResult", function(_, browseResult)
            local key = type(browseResult) == "table" and browseResult.itemKey
            if key and ns.ready then pcall(T.Follow, key) end
        end)
    end
    ah:HookScript("OnShow", function() if ns.ready and ns.cfg.ahBuyPanel then T.ShowPanel() end end)
    ah:HookScript("OnHide", function() if P then P:Hide() end; closeDialog() end)
    return true
end
local function onShow(tries)
    if not ns.ready then return end
    if not hookFrame() then
        if (tries or 0) < 20 and C_Timer then C_Timer.After(.1, function() onShow((tries or 0) + 1) end) end
        return
    end
    if P then P.dismissed = nil end
    if ns.cfg.ahBuyPanel then T.ShowPanel() end
end
function T.ApplyOptions()
    if not P then return end
    if ns.cfg.ahBuyPanel then T.ShowPanel() elseif P:IsShown() and state.view == "browse" and state.query == "" then P:Hide() end
end

function T.OnBagClick(bag, slot, mouse)
    if not ns.ready or type(bag) ~= "number" or type(slot) ~= "number" or not API.IsPlayerBag(bag) then return false end
    local alt, ctrl, shift = IsAltKeyDown and IsAltKeyDown(), IsControlKeyDown and IsControlKeyDown(), IsShiftKeyDown and IsShiftKeyDown()
    if not alt or shift then return false end
    if ctrl and not ns.cfg.itemLock then return false end
    if not ctrl and not T.IsOpen() then return false end
    local key = bag .. ":" .. slot .. ":" .. tostring(mouse) .. (ctrl and ":lock" or "")

    if last.key == key and now() - last.at < .3 then return true end
    last.key, last.at = key, now()
    if ctrl then
        local item = API.Item(bag, slot)
        if item and item.id then ns.Locks.Toggle(item.id, mouse == "RightButton") end
        return true
    end
    if mouse == "RightButton" then return T.SearchBagItem(bag, slot) end
    return T.Sell(bag, slot)
end
if type(HandleModifiedItemClick) == "function" and hooksecurefunc then
    hooksecurefunc("HandleModifiedItemClick", function(_, itemLocation)
        if not ns.ready or type(itemLocation) ~= "table" or type(itemLocation.IsBagAndSlot) ~= "function" then return end
        local ok, isBag = pcall(itemLocation.IsBagAndSlot, itemLocation)
        if not ok or not isBag then return end
        local ok2, bag, slot = pcall(itemLocation.GetBagAndSlot, itemLocation)
        if not ok2 then return end
        local mouse = GetMouseButtonClicked and GetMouseButtonClicked() or "LeftButton"
        T.OnBagClick(bag, slot, mouse)
    end)
end

local function chatTyping()
    local box = (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
        or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow())
    return box ~= nil and box:IsShown()
end
local function linkToSearch(link)
    if not (P and P:IsShown() and P.search) or type(link) ~= "string" or secret(link) then return end
    if not P.search:HasFocus() and chatTyping() then return end
    local name = link:match("%[(.-)%]")
    if not name or name == "" then return end

    if P.lastLinkName == name and now() - (P.lastLinkAt or 0) < 0.3 then return end
    P.lastLinkName, P.lastLinkAt = name, now()
    P.search:SetText(name)
    P.search:ClearFocus()
    T.Browse(name)
end
for _, owner in ipairs({ _G, ChatFrameUtil or {} }) do
    local fnName = owner == _G and "ChatEdit_InsertLink" or "InsertLink"
    if type(owner[fnName]) == "function" then
        hooksecurefunc(owner, fnName, function(link) pcall(linkToSearch, link) end)
    end
end

local events = CreateFrame("Frame")
events:Hide()
T._sellEvents = events
for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
    "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
    "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "ITEM_KEY_ITEM_INFO_RECEIVED",
    "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED",
    "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_SHOW_ERROR", "PLAYER_MONEY" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, a1, a2)
    if not ns.ready then return end
    if event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" or event == "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT" then
        pcall(tidySellFrame)
    end
    if event == "AUCTION_HOUSE_SHOW" then
        ns.state.auction = true
        ns.state.neutralAuction = ns.DetectNeutralAuction and ns.DetectNeutralAuction() or false
        onShow(0)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        ns.state.neutralAuction = false
        sell, pendingQuery, state.autoDetail = nil, nil, nil
        events:Hide()
        closeDialog(); cancelPurchase()
        if P then P:Hide() end
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        if pendingQuery then local fn = pendingQuery; pendingQuery = nil; T.Send(fn) end
    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        if state.waitBrowse and P and P:IsShown() and state.view == "browse" then
            if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then state.status = nil end
            readBrowse()
        end
    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        local id = num(a1); sellResultsEvent(id, nil); detailEvent(id, nil)
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        sellResultsEvent(nil, a1); detailEvent(nil, a1)
    elseif event == "ITEM_KEY_ITEM_INFO_RECEIVED" then
        if P and P:IsShown() then T.RenderPanel() end
    elseif event == "COMMODITY_PRICE_UPDATED" then
        local p = purchase
        if p and p.kind == "commodity" and not p.sent then
            p.total = num(a2) or (num(a1) and num(a1) * p.qty)
            updateDialog()
        end
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" then
        if purchase and purchase.kind == "commodity" and not purchase.sent then
            say(ns.Text("buyUnavailable")); purchase = nil; closeDialog()
        end
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
        if purchase and purchase.kind == "commodity" then purchaseDone(true) end
    elseif event == "COMMODITY_PURCHASE_FAILED" then
        if purchase and purchase.kind == "commodity" then purchaseDone(false) end
    elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
        if purchase and purchase.kind == "item" then purchaseDone(true) end
    elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
        if purchase and purchase.sent then purchaseDone(false) end
    elseif event == "PLAYER_MONEY" then
        if purchase and not purchase.sent then updateDialog() end
    end
end)
events:SetScript("OnUpdate", function()
    if sell then sellTick() end
    if not sell then events:Hide() end
end)
