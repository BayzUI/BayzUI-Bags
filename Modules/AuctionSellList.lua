local _, ns = ...

local T = ns.AuctionTrade
if not T then return end
local S = {}; ns.AuctionSellList = S
local API = ns.API
local ROW_H = 24
local F
local items = {}
local checked = {}
local function loadChecked()
    if ns.db and type(ns.db.ahSellChecked) ~= "table" then ns.db.ahSellChecked = {} end
    if ns.db then checked = ns.db.ahSellChecked end
end
local offset = 0
local run
local SCAN_AT = 0
local sortKey, sortAsc = "name", true
local pickedSellKey

local function secret(v) return issecretvalue and issecretvalue(v) end
local function num(v) if secret(v) then return nil end return tonumber(v) end
local function now() return GetTime() end
local function txt(key, ...) if select("#", ...) > 0 then return string.format(ns.Text(key), ...) end return ns.Text(key) end

local function itemGroupKey(it)
    local id = it and num(it.id)
    if not id then return nil end
    local link = it.link
    if type(link) == "string" and not secret(link) then
        local ench, g1, g2, g3, g4, suffix = link:match("item:%d+:(%d*):(%d*):(%d*):(%d*):(%d*):([%-]?%d*)")
        local e = tonumber(ench) or 0
        local a = tonumber(g1) or 0
        local b = tonumber(g2) or 0
        local c = tonumber(g3) or 0
        local d = tonumber(g4) or 0
        local s = tonumber(suffix) or 0
        if e ~= 0 or a ~= 0 or b ~= 0 or c ~= 0 or d ~= 0 or s ~= 0 then
            return id .. ":" .. e .. ":" .. a .. ":" .. b .. ":" .. c .. ":" .. d .. ":" .. s
        end
    end
    return id
end
S.ItemGroupKey = itemGroupKey

local function matchesEntry(it, id, key)
    if not it or it.id ~= id then return false end
    if key == nil then return true end
    return itemGroupKey(it) == key
end

local function bagList()
    local bags = { 0, 1, 2, 3, 4 }
    local reagent = API.ReagentBag()
    if reagent then bags[#bags + 1] = reagent end
    return bags
end

local function knownName(id, link)
    local name = API.Info(link or id)
    if type(name) == "string" and name ~= "" and not (issecretvalue and issecretvalue(name)) then return name end
    if C_Item and C_Item.GetItemNameByID then
        local ok, byID = pcall(C_Item.GetItemNameByID, id)
        if ok and type(byID) == "string" and byID ~= "" and not (issecretvalue and issecretvalue(byID)) then return byID end
    end
    if C_Item and C_Item.RequestLoadItemDataByID and id then pcall(C_Item.RequestLoadItemDataByID, id) end
    return nil
end
local function itemName(id, link)
    return knownName(id, link) or ("#" .. tostring(id))
end

local function bagCount(id, key)
    local total = 0
    for _, bag in ipairs(bagList()) do
        for slot = 1, API.Slots(bag) do
            local it = API.Item(bag, slot)
            if matchesEntry(it, id, key) then total = total + (it.count or 1) end
        end
    end
    return total
end

local function frameItemID(f)
    local fb, fs = T.SellFrameItem(f)
    local it = fb and API.Item(fb, fs)
    if it and C_Item and C_Item.DoesItemExist and ItemLocation then
        local ok, exists = pcall(C_Item.DoesItemExist, ItemLocation:CreateFromBagAndSlot(fb, fs))
        if ok and not exists then return nil, fb, fs end
    end
    return it and it.id or nil, fb, fs
end
local function frameHolds(id)
    local f = T.ActiveSellFrame()
    return f ~= nil and frameItemID(f) == id
end

local function sellValid(bag, slot)
    local a = C_AuctionHouse
    if not (a and a.IsSellItemValid and ItemLocation) then return true end
    local ok, valid = pcall(a.IsSellItemValid, ItemLocation:CreateFromBagAndSlot(bag, slot), false)
    return ok and valid and true or false
end
local function inReagentBag(bag)
    local reagent = API.ReagentBag()
    return reagent ~= nil and bag == reagent
end

local refused = {}

local function pickStack(id, key)
    local plainStack, reagentStack, busy
    for _, b in ipairs(bagList()) do
        for s = 1, API.Slots(b) do
            local x = API.Item(b, s)
            if matchesEntry(x, id, key) then
                if x.locked then
                    busy = true
                elseif sellValid(b, s) then
                    return b, s, false, busy
                elseif x.bound then

                elseif inReagentBag(b) then
                    reagentStack = reagentStack or { b, s }
                else
                    plainStack = plainStack or { b, s }
                end
            end
        end
    end
    if refused[id] then return nil, nil, nil, busy end
    if plainStack then return plainStack[1], plainStack[2], false, busy end
    if reagentStack then return reagentStack[1], reagentStack[2], true, busy end
    return nil, nil, nil, busy
end

local function freePlainSlot()
    for bag = 0, 4 do
        local _, family = API.Free(bag)
        if (tonumber(family) or 0) == 0 then
            for slot = 1, API.Slots(bag) do
                if not API.Item(bag, slot) then return bag, slot end
            end
        end
    end
    return nil
end

local function moveOutOfReagentBag(bag, slot)
    if InCombatLockdown and InCombatLockdown() then return false end
    if GetCursorInfo and GetCursorInfo() then return false end
    local pickup = API.Container("PickupContainerItem")
    local tb, ts = freePlainSlot()
    if not (pickup and tb) then return false, "room" end
    pcall(pickup, bag, slot)
    if not (GetCursorInfo and GetCursorInfo()) then return false end
    pcall(pickup, tb, ts)

    if GetCursorInfo and GetCursorInfo() and ClearCursor then ClearCursor(); return false end
    return true
end

local function vendorPrice(id)
    return num((select(11, API.Info(id)))) or 0
end

local RECENT_SECONDS = 7 * 86400
local function recentAverage(id)
    local price = ns.Price and ns.Price(id, true)
    local unit = type(price) == "table" and price.community ~= true and tonumber(price.unit)
    if unit and unit > 0 and (not price.time or time() - price.time <= RECENT_SECONDS) then return unit end

    local H = ns.History
    local points = H and H.Points and H.Points(id) or {}
    local last = points[#points]
    if last and last.price and last.price > 0 and H.Day and last.day > H.Day() - 7 then return last.price end
    return nil
end

local function sortItems()
    table.sort(items, function(x, y)
        if sortKey == "count" then
            if x.count ~= y.count then
                if sortAsc then return x.count < y.count else return x.count > y.count end
            end
        elseif sortKey == "price" then
            local xp, yp = x.unitPrice or 0, y.unitPrice or 0
            local xHas, yHas = xp > 0, yp > 0
            if xHas ~= yHas then return xHas end
            if xp ~= yp then
                if sortAsc then return xp < yp else return xp > yp end
            end
        end
        if x.name ~= y.name then
            if sortKey == "name" and not sortAsc then return x.name > y.name end
            return x.name < y.name
        end
        return (x.bag * 100 + x.slot) < (y.bag * 100 + y.slot)
    end)
end

local function hideVendorOn()
    return ns.cfg and ns.cfg.ahSellHideVendor == true or false
end

local function visibleList()
    if not hideVendorOn() then return items end
    local out = {}
    for _, r in ipairs(items) do
        if not r.vendorBetter then out[#out + 1] = r end
    end
    return out
end

function S.Scan()
    loadChecked()
    wipe(items)
    local a = C_AuctionHouse
    if not (a and ItemLocation and C_Item and C_Item.DoesItemExist) then return end
    local byGroup = {}
    for _, bag in ipairs(bagList()) do
        for slot = 1, API.Slots(bag) do
            local it = API.Item(bag, slot)
            local quality = it and num(it.quality)

            if it and it.id and (quality == nil or quality > 0) and not ns.Locks.IsLocked(it.id) then
                local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
                local valid
                if a.IsSellItemValid then
                    local ok, v = pcall(a.IsSellItemValid, loc, false)
                    valid = ok and v and true or false

                    if not valid and not it.bound and not refused[it.id] then
                        valid = true

                        if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, it.id) end
                    end
                else
                    valid = not it.bound
                end
                if valid then
                    local commodity = T.IsCommodity(loc)
                    local gKey = itemGroupKey(it) or it.id
                    local row = byGroup[gKey]
                    if row then
                        row.count = row.count + (it.count or 1)
                        row.stacks = (row.stacks or 1) + 1
                    else
                        local name = knownName(it.id, it.link)
                        local vendor, avg = vendorPrice(it.id), recentAverage(it.id)
                        row = { id = it.id, key = gKey, bag = bag, slot = slot, link = it.link, icon = it.icon, quality = quality,
                            count = it.count or 1, stacks = 1, commodity = commodity, name = name or ("#" .. tostring(it.id)),
                            nameMissing = name == nil, unitPrice = avg or 0, vendor = vendor,
                            vendorBetter = vendor > 0 and avg ~= nil and avg < vendor * 1.15 }
                        byGroup[gKey] = row
                        items[#items + 1] = row
                    end
                end
            end
        end
    end
    sortItems()
    SCAN_AT = now()
end

function S.Items() return items end
function S.FillNames()
    local changed = false
    for _, r in ipairs(items) do
        if r.nameMissing then
            local name = knownName(r.id, r.link)
            if name then r.name, r.nameMissing, changed = name, nil, true end
        end
    end
    if changed and not run then sortItems() end
    return changed
end

local function checkedStats(list)
    local kinds, units, copper = 0, 0, 0
    for _, r in ipairs(list or items) do
        if checked[r.key] then
            kinds = kinds + 1
            units = units + (r.count or 1)
            local avg = recentAverage(r.id)
            if avg and avg > 0 then copper = copper + avg * (r.count or 1) end
        end
    end
    return kinds, units, copper
end

local function setStatus(text)
    if F then F.status:SetText(text or "") end
end

local function maxQuantity(id)
    local f, commodity = T.ActiveSellFrame()
    if f and frameItemID(f) == id then T.SetMaxSellQuantity(f, commodity) end
end

local function wholeQuantity(cur)
    if bagCount(cur.id, cur.key) <= 1 or not C_Timer then return end
    local function fill()
        if run and run.current == cur then maxQuantity(cur.id) end
    end
    C_Timer.After(.4, fill)
    C_Timer.After(1.2, fill)
end

local MOVE_WAIT_TRIES = 8
local loadNext
local function loadInto(cur)
    local bag, slot, move, busy = pickStack(cur.id, cur.key)
    if bag and not move then
        if T.Sell(bag, slot, true) and frameHolds(cur.id) then
            cur.moving, cur.loadedAt = nil, now()
            wholeQuantity(cur)
            return true
        end

        if not sellValid(bag, slot) then refused[cur.id] = true end
        return false
    end
    local function waitAndRetry()
        cur.moving, cur.waits = true, (cur.waits or 0) + 1
        if not C_Timer then return false end
        C_Timer.After(.5, function()
            if not (run and run.current == cur and cur.moving) then return end
            if not loadInto(cur) then run.current = nil; loadNext() end
            S.Render()
        end)
        return true
    end
    if (cur.waits or 0) >= MOVE_WAIT_TRIES then
        if cur.moving then refused[cur.id] = true end
        return false
    end
    if bag and move then
        local moved, why = moveOutOfReagentBag(bag, slot)
        if moved then return waitAndRetry() end
        if why == "room" then ns.Print(ns.Text("sellListNoRoom")) end
        return false
    end

    if busy and cur.moving then return waitAndRetry() end
    if cur.moving then refused[cur.id] = true end
    return false
end

local syncTick
local function finish(message)
    run = nil
    if syncTick then syncTick() end
    S.Scan()
    S.Render()
    setStatus(message)
end

loadNext = function()
    if not run then return end
    run.current = nil
    while run.index < #run.queue do
        run.index = run.index + 1
        local r = run.queue[run.index]
        local cur = { id = r.id, key = r.key, name = r.name, before = bagCount(r.id, r.key), loadedAt = now() }
        run.current = cur
        if loadInto(cur) then S.Render(); return end
        run.current = nil
    end
    finish(txt("sellListDone"))
end

local AGAIN_MAX, BAG_WAIT_TRIES = 20, 6
local function afterPost(cur, tries)
    if not run or run.current then return end
    local left = bagCount(cur.id, cur.key)

    if left >= cur.before and (tries or 0) < BAG_WAIT_TRIES and C_Timer then
        C_Timer.After(.5, function() afterPost(cur, (tries or 0) + 1) end)
        return
    end
    if left > 0 and left < cur.before and (cur.again or 0) < AGAIN_MAX then
        local nextCur = { id = cur.id, key = cur.key, name = cur.name, before = left, loadedAt = now(), again = (cur.again or 0) + 1 }
        run.current = nextCur
        if loadInto(nextCur) then S.Render(); return end
        run.current = nil
    end
    loadNext()
end
S.AfterPost = afterPost
local function posted()
    if not (run and run.current) then return end
    local cur = run.current
    run.current = nil
    S.Render()
    if C_Timer then C_Timer.After(.6, function() afterPost(cur) end) else afterPost(cur) end
end

function S.Start()
    if not T.IsOpen() then ns.Print(ns.Text("ahNeedOpen")); return end
    local queue = {}
    for _, r in ipairs(visibleList()) do if checked[r.key] then queue[#queue + 1] = r end end
    if #queue == 0 then return end
    run = { queue = queue, index = 0 }
    if syncTick then syncTick() end
    loadNext()
end

function S.Stop()
    if run then finish(nil) end
end

local function capturePost(f, commodity, bag, slot)
    local function call(method)
        if type(f[method]) ~= "function" then return nil end
        local ok, v = pcall(f[method], f)
        if ok and not secret(v) then return v end
        return nil
    end
    local amount
    local input = f.PriceInput
    if input and type(input.GetAmount) == "function" then
        local ok, v = pcall(input.GetAmount, input)
        if ok then amount = num(v) end
    end
    return { bag = bag, slot = slot, commodity = commodity, duration = num(call("GetDuration")),
        quantity = num(call("GetQuantity")) or 1, bid = num(call("GetBidPrice")),
        buyout = num(call("GetBuyoutPrice")) or amount, unit = num(call("GetUnitPrice")) or amount }
end

local function frameReady(f)
    if type(f.GetDepositAmount) == "function" then
        local ok, deposit = pcall(f.GetDepositAmount, f)
        if not ok or num(deposit) == nil then return false end
    end
    if type(f.GetQuantity) == "function" then
        local ok, quantity = pcall(f.GetQuantity, f)
        quantity = ok and num(quantity) or nil
        if not quantity or quantity < 1 then return false end
    end
    return true
end
S.FrameReady = frameReady

local function confirmPost(cur)
    local a, p = C_AuctionHouse, cur.pending
    if not (a and p and ItemLocation and p.duration) then return false end

    local f = T.ActiveSellFrame()
    if f and type(f.ConfirmPost) == "function" then
        local okFrame, done = pcall(f.ConfirmPost, f)
        if okFrame and done then return true end
    end
    local loc = ItemLocation:CreateFromBagAndSlot(p.bag, p.slot)
    local ok, result
    if p.commodity and a.ConfirmPostCommodity then
        ok, result = pcall(a.ConfirmPostCommodity, loc, p.duration, p.quantity, p.unit)
    elseif not p.commodity and a.ConfirmPostItem then
        local bid = p.bid and p.bid > 0 and p.bid or nil
        ok, result = pcall(a.ConfirmPostItem, loc, p.duration, p.quantity, bid, p.buyout)
    end
    return ok and result ~= false
end

local function prePost()
    if not (run and run.current) then return false end
    local cur = run.current
    if cur.moving then return false end
    if cur.warning then
        cur.warning = nil
        cur.postAt = now()
        if confirmPost(cur) then cur.note = nil; S.Render(); return false end
    end
    local f, commodity = T.ActiveSellFrame()
    if not f then setStatus(ns.Text("sellNoFrame")); return false end

    local inFrame, fb, fs = frameItemID(f)
    if inFrame ~= cur.id then
        if loadInto(cur) then
            cur.note = (cur.note and (cur.note .. "\n") or "") .. ns.Text("sellListReloaded")
            S.Render()
        else

            run.current = nil
            loadNext()
        end
        return false
    end

    if not frameReady(f) then
        maxQuantity(cur.id)
        cur.note = ns.Text("sellListNotReady")
        S.Render()
        return false
    end
    cur.postAt, cur.note = now(), nil
    cur.pending = capturePost(f, commodity, fb, fs)
    return true, f
end

function S.Post()
    local go, f = prePost()
    if not go then return end
    if type(f.PostItem) == "function" and pcall(f.PostItem, f) then return end
    local button = f.PostButton
    if button and type(button.Click) == "function" then pcall(button.Click, button) end
end

local function priceReady()
    local info = T.SellInfo()
    if info and info.announced then return true end
    return run and run.current and now() - run.current.loadedAt > 3 or false
end

local function rowButton(i)
    F.rows = F.rows or {}
    local b = F.rows[i]
    if b then return b end
    local UI = ns.UI
    b = UI.Button(F, "", 310, function(self, mouse)
        local r = self.rowData
        if not r then return end
        if mouse == "RightButton" then
            GameTooltip:Hide()
            if T.SearchItemID then T.SearchItemID(r.id) end
            return
        end
        local toggleCheck = self.tick:IsMouseOver(3, -3, -3, 3) or (IsShiftKeyDown and IsShiftKeyDown())
        if toggleCheck then
            if run then return end
            checked[r.key] = not checked[r.key] or nil
            S.Render()
            return
        end
        pickedSellKey = r.key
        if S.SelectPriceItem then S.SelectPriceItem(r.id) end
        S.Render()
    end)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetHeight(ROW_H - 2); b.text:Hide()
    b.tick = UI.Tick(b, 14); b.tick:SetPoint("LEFT", 6, 0)
    UI.FlatRow(b)
    b.icon2 = b:CreateTexture(nil, "ARTWORK"); b.icon2:SetSize(16, 16); b.icon2:SetPoint("LEFT", 24, 0); b.icon2:SetTexCoord(.07, .93, .07, .93)
    b.left = UI.Label(b, "", 11); b.left:SetPoint("LEFT", 44, 0); b.left:SetWidth(134); if b.left.SetWordWrap then b.left:SetWordWrap(false) end
    b.mid = UI.Label(b, "", 10); b.mid:SetPoint("LEFT", 180, 0); b.mid:SetWidth(46); b.mid:SetJustifyH("RIGHT")
    b.mid:SetTextColor(unpack(UI.Theme.muted))
    b.right = UI.Label(b, "", 10); b.right:SetPoint("RIGHT", -8, 0); b.right:SetWidth(76); b.right:SetJustifyH("RIGHT")
    b.right:SetTextColor(1, .88, .55, 1)
    b:HookScript("OnEnter", function(self)
        local r = self.rowData
        if not r then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if ns.HoldTooltipTag then ns.HoldTooltipTag(GameTooltip) end
        if r.link then GameTooltip:SetHyperlink(r.link) else GameTooltip:SetItemByID(r.id) end
        if (r.stacks or 1) > 1 then
            GameTooltip:AddLine(txt("sellListStacksTip", r.count, r.stacks), .72, .85, .94)
        end
        if r.vendorBetter then GameTooltip:AddLine(ns.Text("sellListVendorTip"), .91, .64, .29, true) end
        GameTooltip:AddLine(ns.Text("sellListRowHint"), .65, .72, .78, true)
        if ns.NoteTooltipLines then ns.NoteTooltipLines(GameTooltip) end
        if ns.ReleaseTooltipTag then ns.ReleaseTooltipTag(GameTooltip) end
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    F.rows[i] = b
    return b
end

local function visibleRows()
    local measured = (F.status.GetStringHeight and num(F.status:GetStringHeight())) or 0
    local footer = math.max(82, 56 + math.ceil(measured))
    if F.footer ~= footer then
        F.footer = footer
        F.footLine:ClearAllPoints()
        F.footLine:SetPoint("BOTTOMLEFT", 12, footer); F.footLine:SetPoint("BOTTOMRIGHT", -12, footer)
    end
    return math.max(1, math.floor((F:GetHeight() - footer - 66) / ROW_H))
end

local function recentPrice(r)
    local avg = recentAverage(r.id)
    r.unitPrice = avg or 0
    if r.vendorBetter then return "|cffe8a24a" .. ns.Text("sellListVendor") .. "|r" end
    return avg and ns.MoneyShort(avg) or "|cff6f7f8a-|r"
end

local function syncSortHeaders()
    if not F or not F.sortCols then return end
    local UI = ns.UI
    local arrow = sortAsc and " |cffffd166▲|r" or " |cffffd166▼|r"
    for _, col in ipairs(F.sortCols) do
        local label = col.key == "name" and ns.T("name") or (col.key == "count" and ns.Text("buyQty") or ns.Text("sellListPrice"))
        local active = sortKey == col.key
        col.label:SetText(label .. (active and arrow or ""))
        col.label:SetTextColor(unpack(active and UI.Theme.accent or UI.Theme.muted))
    end
end

function S.Render()
    if not (F and F:IsShown()) then return end
    local UI = ns.UI
    local list = visibleList()
    F.all.text:SetText(ns.Text("sellListAll"))
    F.none.text:SetText(ns.Text("sellListNone"))
    F.hideVendor.text:SetText(ns.Text("sellListHideVendor"))
    UI.Selected(F.hideVendor, hideVendorOn())
    if F.viewPrice then
        F.viewPrice.text:SetText(ns.T("prices"))
        local hasPicked = pickedSellKey ~= nil
        F.viewPrice:SetEnabled(hasPicked)
        F.viewPrice:SetAlpha(hasPicked and 1 or .5)
    end
    syncSortHeaders()
    local cur = run and run.current
    if cur then
        local step = string.format("%d/%d · %s", run.index, #run.queue, cur.name)
        local sale = T.SellInfo()
        local priceNote = sale and sale.itemID == cur.id and sale.summary
        local line = cur.moving and ns.Text("sellListMoving")
            or cur.note or priceNote or (priceReady() and ns.Text("sellListReady") or ns.Text("sellListWaitPrice"))
        F.status:SetTextColor(unpack(UI.Theme.muted))
        setStatus(step .. "\n" .. line)
    end
    local count = visibleRows()
    offset = math.max(0, math.min(offset, math.max(0, #list - count)))
    local hasBar = #list > count
    local rowW = (F:GetWidth() or 334) - (hasBar and 31 or 24)
    for i = 1, count do
        local b = rowButton(i)
        local index = offset + i
        local r = list[index]
        if r then
            b.index = index
            b.rowData = r
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", 12, -58 - (i - 1) * ROW_H); b:SetWidth(rowW)
            b.left:SetWidth(math.max(92, rowW - 178))
            b.mid:ClearAllPoints(); b.mid:SetPoint("LEFT", rowW - 132, 0); b.mid:SetWidth(48)
            b.right:SetWidth(76)
            b.tick:SetChecked(checked[r.key])
            b.icon2:SetTexture(r.icon)
            local color = r.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[r.quality]
            b.left:SetText(color and color.hex and (color.hex .. r.name .. "|r") or r.name)
            local qtyStr = "×" .. tostring(r.count)
            if (r.stacks or 1) > 1 then qtyStr = qtyStr .. " |cff7c93a3(" .. r.stacks .. ")|r" end
            b.mid:SetText(qtyStr)
            b.right:SetText(recentPrice(r))
            local current = run and run.current and run.current.key == r.key
            local picked = (not run) and pickedSellKey == r.key
            UI.PaintRow(b, index, current or picked)
            b:SetAlpha((run and not current and not checked[r.key]) and .45 or 1)
            b:Show()
        else
            b.rowData = nil
            b:Hide()
        end
    end
    for i = count + 1, #(F.rows or {}) do F.rows[i]:Hide() end
    if F.scrollBar then
        F.scrollBar:SetBounds(-58, (F.footer or 82) + 4, -3)
        F.scrollBar:Sync()
    end

    local selected, selUnits, selCopper = checkedStats(list)
    F.start:SetShown(not run)
    F.post:SetShown(run ~= nil)
    F.skip:SetShown(run ~= nil)
    F.stop:SetShown(run ~= nil)
    F.all:SetEnabled(not run); F.none:SetEnabled(not run); F.hideVendor:SetEnabled(not run)
    F.barBg:SetShown(run ~= nil); F.bar:SetShown(run ~= nil)
    if run then
        local width = (F.barBg:GetWidth() or 0)
        local done = math.max(0, run.index - (run.current and 1 or 0))
        F.bar:SetWidth(math.max(1, width * done / math.max(1, #run.queue)))
        UI.Primary(F.post, run.current ~= nil and not run.current.moving and priceReady())
        F.post.text:SetText(ns.Text("sellListPost"))
        F.skip.text:SetText(ns.Text("sellListSkip"))
        F.stop.text:SetText(ns.Text("sellListStop"))
    else
        F.start.text:SetText(txt("sellListStart", selected))
        UI.Primary(F.start, selected > 0)
        if #items == 0 then
            F.status:SetTextColor(unpack(UI.Theme.muted))
            setStatus(ns.Text("sellListEmpty"))
        elseif selected > 0 then
            F.status:SetTextColor(1, .88, .55, 1)
            setStatus(selCopper > 0
                and txt("sellListSummary", selected, selUnits, ns.MoneyShort(selCopper))
                or txt("sellListSummaryNoPrice", selected, selUnits))
        else
            F.status:SetTextColor(unpack(UI.Theme.muted))
            setStatus(ns.Text("sellListRowHint"))
        end
    end
end

function S.Create(P)
    local UI = ns.UI
    local innerW = (P:GetWidth() or 364) - 24
    F = UI.Frame("Frame", nil, P)
    F:SetPoint("TOPLEFT", 1, -96); F:SetPoint("BOTTOMRIGHT", -1, 1)
    F:SetFrameLevel(P:GetFrameLevel() + 5)
    F:EnableMouse(true)

    F.all = UI.Button(F, "", 74, function()
        for _, r in ipairs(visibleList()) do if not r.vendorBetter then checked[r.key] = true end end
        S.Render()
    end)
    F.all:SetPoint("TOPLEFT", 11, -6); F.all:SetHeight(22)
    F.none = UI.Button(F, "", 66, function()
        for _, r in ipairs(items) do checked[r.key] = nil end
        S.Render()
    end)
    F.none:SetPoint("LEFT", F.all, "RIGHT", 6, 0); F.none:SetHeight(22)
    F.hideVendor = UI.Button(F, "", math.max(96, innerW - 214), function()
        if ns.cfg then ns.cfg.ahSellHideVendor = not hideVendorOn() end
        offset = 0
        S.Render()
    end)
    F.hideVendor:SetPoint("LEFT", F.none, "RIGHT", 6, 0); F.hideVendor:SetHeight(22)
    F.hideVendor:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.Text("sellListHideVendor"), 1, .88, .55)
        GameTooltip:AddLine(ns.Text("sellListHideVendorTip"), .8, .85, .9, true)
        GameTooltip:Show()
    end)
    F.hideVendor:HookScript("OnLeave", function() GameTooltip:Hide() end)

    F.viewPrice = UI.Button(F, "", 56, function()
        local id
        for _, r in ipairs(items) do
            if r.key == pickedSellKey then id = r.id; break end
        end
        if id then S.ShowPricesFor(id) end
    end)
    F.viewPrice:SetPoint("LEFT", F.hideVendor, "RIGHT", 6, 0); F.viewPrice:SetHeight(22)
    F.viewPrice:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.T("prices"), 1, .88, .55)
        GameTooltip:AddLine(ns.Lang("선택한 아이템의 시세 그래프를 봅니다.", "Open the price graph for the selected item."), .8, .85, .9, true)
        GameTooltip:Show()
    end)
    F.viewPrice:HookScript("OnLeave", function() GameTooltip:Hide() end)

    UI.HeadBand(F, -35)
    local function makeSortCol(key, x, w, align, rightAnchor)
        local btn = CreateFrame("Button", nil, F)
        btn:SetHeight(20)
        btn:SetWidth(w)
        if rightAnchor then
            btn:SetPoint("TOPRIGHT", -14, -35)
        else
            btn:SetPoint("TOPLEFT", x, -35)
        end
        btn.label = UI.Label(btn, "", 10)
        btn.label:SetAllPoints()
        btn.label:SetJustifyH(align or "LEFT")
        btn.label:SetJustifyV("MIDDLE")
        btn.label:SetTextColor(unpack(UI.Theme.muted))
        btn:SetScript("OnEnter", function(self) self.label:SetTextColor(1, .90, .60, 1) end)
        btn:SetScript("OnLeave", syncSortHeaders)
        btn:SetScript("OnClick", function()
            if sortKey == key then sortAsc = not sortAsc
            else sortKey, sortAsc = key, key == "name" end
            sortItems()
            offset = 0
            S.Render()
        end)
        return { key = key, btn = btn, label = btn.label }
    end
    F.sortCols = {
        makeSortCol("name", 52, 126, "LEFT", false),
        makeSortCol("count", 180, 56, "RIGHT", false),
        makeSortCol("price", 0, 82, "RIGHT", true),
    }
    F.headLeft, F.headMid, F.headRight = F.sortCols[1].label, F.sortCols[2].label, F.sortCols[3].label

    F.footLine = F:CreateTexture(nil, "BORDER"); F.footLine:SetHeight(1)
    F.footLine:SetPoint("BOTTOMLEFT", 12, 82); F.footLine:SetPoint("BOTTOMRIGHT", -12, 82)
    F.footLine:SetColorTexture(UI.Theme.border[1], UI.Theme.border[2], UI.Theme.border[3], 1)
    F.barBg = F:CreateTexture(nil, "ARTWORK"); F.barBg:SetHeight(4)
    F.barBg:SetPoint("BOTTOMLEFT", 12, 42); F.barBg:SetPoint("BOTTOMRIGHT", -12, 42)
    F.barBg:SetColorTexture(UI.Theme.input[1], UI.Theme.input[2], UI.Theme.input[3], 1)
    F.bar = F:CreateTexture(nil, "OVERLAY"); F.bar:SetHeight(4); F.bar:SetPoint("LEFT", F.barBg, "LEFT")
    F.bar:SetColorTexture(unpack(UI.Theme.accent))
    F.status = UI.Label(F, "", 11); F.status:SetPoint("BOTTOMLEFT", 12, 48); F.status:SetWidth(innerW)
    F.status:SetJustifyV("BOTTOM"); F.status:SetTextColor(unpack(UI.Theme.muted))
    F.start = UI.Button(F, "", innerW, function() S.Start() end)
    F.start:SetPoint("BOTTOMLEFT", 12, 10); F.start:SetHeight(26)
    F.post = UI.Button(F, "", 136, function() S.Post() end)
    F.post:SetPoint("BOTTOMLEFT", 12, 10); F.post:SetHeight(26)
    F.skip = UI.Button(F, "", 82, function() loadNext() end)
    F.skip:SetPoint("LEFT", F.post, "RIGHT", 6, 0); F.skip:SetHeight(26)
    F.stop = UI.Button(F, "", innerW - 230, function() S.Stop() end)
    F.stop:SetPoint("LEFT", F.skip, "RIGHT", 6, 0); F.stop:SetHeight(26)
    if ns.Skin then ns.Skin.Button(F.stop, "red") end
    F:EnableMouseWheel(true)
    F:SetScript("OnMouseWheel", function(_, delta) offset = math.max(0, offset - delta * 3); S.Render() end)
    if ns.GamePad and ns.GamePad.AttachRowListBar then
        F.scrollBar = ns.GamePad.AttachRowListBar(F, {
            topOffset = -58, bottomOffset = 86, rightOffset = -3, color = UI.Theme.accent,
            getState = function() return offset, visibleRows(), #visibleList() end,
            setOffset = function(v) offset = v; S.Render() end,
        })
    end
    F:SetScript("OnShow", function() if not run then S.Scan() end; S.Render(); if syncTick then syncTick() end end)
    F:SetScript("OnHide", function() if syncTick then syncTick() end end)
    F:Hide()

    P.sellPane = F
    P.sellToggle = P.sellTab

    S.CreatePriceTab(P)
end

function S.ShowList()
    if not F then return end
    if not F:IsShown() then F:Show() else S.Render() end
end

function S.HideList()
    if not F or not F:IsShown() then return end
    if run then S.Stop() end
    F:Hide()
end

function S.CloseList()
    S.HideList()
end

function S.Toggle()
    if not F then return end
    if T.SetView and T.View then
        T.SetView(T.View() == "sell" and "browse" or "sell")
        return
    end
    if F:IsShown() then S.HideList() else S.ShowList() end
end

local PF
local pickedID
local lastBuyID
local recentPriceIDs = {}

local function pushRecentPriceID(id)
    id = num(id)
    if not id or id <= 0 then return end
    for i = #recentPriceIDs, 1, -1 do
        if recentPriceIDs[i] == id then table.remove(recentPriceIDs, i) end
    end
    table.insert(recentPriceIDs, 1, id)
    while #recentPriceIDs > 4 do table.remove(recentPriceIDs) end
end

local function positionPriceTab()
    -- Embedded inside BayzUIBagsAuctionPanel ([시세] tab); no external floating frame to position.
end
S.PositionPriceTab = positionPriceTab

local function activePriceID()
    return pickedID or (T.CurrentItemID and T.CurrentItemID()) or recentPriceIDs[1]
end

local function itemOwnedTotal(id)
    if not id then return 0 end
    if C_Item and C_Item.GetItemCount then
        local ok, n = pcall(C_Item.GetItemCount, id, true)
        if ok and num(n) then return num(n) end
    elseif GetItemCount then
        local ok, n = pcall(GetItemCount, id, true)
        if ok and num(n) then return num(n) end
    end
    return bagCount(id)
end

local function drawPriceTab()
    if not (PF and PF:IsShown()) then return end
    local UI = ns.UI
    local id = activePriceID()
    if id then pushRecentPriceID(id) end

    local chipCount = math.min(4, #recentPriceIDs)
    local innerW = (PF:GetWidth() or 362) - 22
    if PF.recentBtns then
        if chipCount > 0 then
            local gap = 4
            local chipW = math.floor((innerW - gap * (chipCount - 1)) / chipCount)
            for i = 1, 4 do
                local btn = PF.recentBtns[i]
                local rid = recentPriceIDs[i]
                if rid then
                    btn.itemID = rid
                    btn:ClearAllPoints()
                    btn:SetPoint("TOPLEFT", 11 + (i - 1) * (chipW + gap), -8)
                    btn:SetWidth(chipW)
                    btn.text:SetWidth(math.max(24, chipW - 8))
                    btn.text:SetText(itemName(rid))
                    UI.Selected(btn, rid == id)
                    btn:Show()
                else
                    btn.itemID = nil
                    btn:Hide()
                end
            end
        else
            for _, btn in ipairs(PF.recentBtns) do btn.itemID = nil; btn:Hide() end
        end
    end

    local graphTop = chipCount > 0 and -34 or -10
    PF.graph:ClearAllPoints()
    PF.graph:SetPoint("TOPLEFT", 11, graphTop)
    PF.graph:SetPoint("TOPRIGHT", -11, graphTop)
    PF.graph:SetShown(id ~= nil)
    PF.hint:SetShown(id == nil)
    if PF.infoCard then
        PF.infoCard:ClearAllPoints()
        PF.infoCard:SetPoint("TOPLEFT", PF.graph, "BOTTOMLEFT", 0, -6)
        PF.infoCard:SetPoint("TOPRIGHT", PF.graph, "BOTTOMRIGHT", 0, -6)
        PF.infoCard:SetShown(id ~= nil)
    end
    if PF.buySearchBtn then
        if UI.Primary then UI.Primary(PF.buySearchBtn, id ~= nil)
        else PF.buySearchBtn:SetEnabled(id ~= nil) end
        PF.buySearchBtn.text:SetText(ns.Text("graphSearchBuy"))
    end
    if PF.addCartBtn then
        PF.addCartBtn:SetEnabled(id ~= nil)
        PF.addCartBtn:SetAlpha(id ~= nil and 1 or .55)
        PF.addCartBtn.text:SetText(ns.Text("graphAddCart"))
    end
    if not id then
        PF.hint:SetText(ns.Lang("구매 창이나 판매 목록에서 아이템을 고르면 그 아이템의 시세 그래프가 나옵니다.",
            "Pick an item in the buy panel or the sell list to see its price graph here."))
        return
    end
    ns.PriceGraph.Draw(PF.graph, id)

    if PF.infoCard then
        local owned = itemOwnedTotal(id)
        local vendor = num((select(11, API.Info(id)))) or 0
        local quote = ns.Price and ns.Price(id)
        local curUnit = type(quote) == "table" and num(quote.unit) or nil
        local curQty = type(quote) == "table" and num(quote.qty) or nil
        local avg = recentAverage(id)
        local line1 = ns.Lang("내 보유: ", "Owned: ") .. "|cffffffff" .. tostring(owned) .. ns.Lang("개", "") .. "|r"
        if vendor > 0 then
            line1 = line1 .. "  ·  " .. ns.Lang("상점가: ", "Vendor: ") .. ns.MoneyShort(vendor)
        end
        PF.infoLine1:SetText(line1)
        local parts = {}
        if curUnit and curUnit > 0 then
            parts[#parts + 1] = ns.Lang("최근 ", "Last ") .. ns.MoneyShort(curUnit)
        end
        if avg and avg > 0 then
            parts[#parts + 1] = ns.Lang("7일 평균 ", "7d avg ") .. ns.MoneyShort(avg)
        end
        if curQty and curQty > 0 then
            parts[#parts + 1] = ns.Lang("매물 ", "Qty ") .. tostring(curQty)
        end
        PF.infoLine2:SetText(#parts > 0 and table.concat(parts, "  ·  ") or ns.Lang("저장된 경매 시세가 아직 없습니다.", "No saved auction price yet."))
    end

    if PF.graph.retries and PF.graph.retries > 0 and PF.graph.retries <= 5 then
        C_Timer.After(0, drawPriceTab)
    end
end
S.DrawPriceTab = drawPriceTab

function S.ShowPricePane()
    if not PF then return end
    if not PF:IsShown() then PF:Show() end
    drawPriceTab()
end

function S.HidePricePane()
    if PF and PF:IsShown() then PF:Hide() end
end

function S.SelectPriceItem(id)
    id = num(id)
    if not id then return end
    pickedID = id
    pushRecentPriceID(id)
    if PF and PF:IsShown() then drawPriceTab() end
end

function S.HidePriceTab()
    if T.View and T.View() == "prices" and T.SetView then
        T.SetView("browse")
        return
    end
    S.HidePricePane()
end

function S.TogglePriceTab()
    if T.View and T.SetView then
        T.SetView(T.View() == "prices" and "browse" or "prices")
        return
    end
    if PF and PF:IsShown() then S.HidePricePane() else S.ShowPricePane() end
end

function S.ShowPricesFor(id)
    pickedID = num(id)
    if pickedID then pushRecentPriceID(pickedID) end
    if T.SetView then
        T.SetView("prices")
        return
    end
    S.ShowPricePane()
end

function S.CreatePriceTab(P)
    local UI = ns.UI
    local innerW = (P:GetWidth() or 364) - 24
    PF = UI.Frame("Frame", "BayzUIBagsPricePanel", P)
    PF:SetPoint("TOPLEFT", 1, -96)
    PF:SetPoint("BOTTOMRIGHT", -1, 1)
    PF:EnableMouse(true)
    PF:SetFrameLevel(P:GetFrameLevel() + 5)

    PF.recentBtns = {}
    for i = 1, 4 do
        local rb = UI.Button(PF, "", 80, function(self)
            if not self.itemID then return end
            pickedID = self.itemID
            drawPriceTab()
        end)
        rb:SetHeight(20)
        if UI.ApplyFont then UI.ApplyFont(rb.text, "none", 10) end
        if rb.text.SetWordWrap then rb.text:SetWordWrap(false) end
        rb:HookScript("OnEnter", function(self)
            if not self.itemID then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end)
        rb:HookScript("OnLeave", function() GameTooltip:Hide() end)
        rb:Hide()
        PF.recentBtns[i] = rb
    end

    PF.graph = ns.PriceGraph.Create(PF)
    PF.graph:SetPoint("TOPLEFT", 11, -34); PF.graph:SetPoint("TOPRIGHT", -11, -34)
    if PF.graph.SetEmbedded then PF.graph:SetEmbedded(true)
    elseif PF.graph.close then PF.graph.close:Hide() end

    local card = UI.Frame("Frame", nil, PF)
    card:SetHeight(44)
    UI.Surface(card, .08, .115, .148, .92)
    PF.infoLine1 = UI.Label(card, "", 11)
    PF.infoLine1:SetPoint("TOPLEFT", 10, -7); PF.infoLine1:SetPoint("TOPRIGHT", -10, -7)
    PF.infoLine1:SetTextColor(.82, .88, .94)
    if PF.infoLine1.SetWordWrap then PF.infoLine1:SetWordWrap(false) end
    PF.infoLine2 = UI.Label(card, "", 10)
    PF.infoLine2:SetPoint("BOTTOMLEFT", 10, 7); PF.infoLine2:SetPoint("BOTTOMRIGHT", -10, 7)
    PF.infoLine2:SetTextColor(1, .88, .55)
    if PF.infoLine2.SetWordWrap then PF.infoLine2:SetWordWrap(false) end
    card:Hide()
    PF.infoCard = card

    PF.hint = UI.Label(PF, "", 11); PF.hint:SetPoint("TOPLEFT", 16, -42); PF.hint:SetWidth(innerW - 8)
    PF.hint:SetTextColor(unpack(UI.Theme.muted))

    PF.status = UI.Label(PF, "", 10); PF.status:SetPoint("BOTTOMLEFT", 12, 42); PF.status:SetWidth(innerW)
    PF.status:SetTextColor(1, .82, .4, 1)
    if PF.status.SetWordWrap then PF.status:SetWordWrap(false) end

    local btnW = math.floor((innerW - 8) / 2)
    PF.buySearchBtn = UI.Button(PF, "", btnW, function()
        local id = activePriceID()
        if id and T.SearchItemID then T.SearchItemID(id) end
    end)
    PF.buySearchBtn:SetPoint("BOTTOMLEFT", 11, 10); PF.buySearchBtn:SetHeight(26)

    PF.addCartBtn = UI.Button(PF, "", innerW - btnW - 8, function()
        local id = activePriceID()
        if not id or not ns.AuctionCart then return end
        local key = { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
        local price = recentAverage(id)
        local entry = ns.AuctionCart.Save(key, itemName(id), 1, price)
        if entry then
            PF.status:SetText(txt("cartSaved", entry.name or itemName(id), entry.quantity))
            if T.RenderPanel then T.RenderPanel() end
        end
    end)
    PF.addCartBtn:SetPoint("BOTTOMRIGHT", -11, 10); PF.addCartBtn:SetHeight(26)
    PF:Hide()

    P.pricePane = PF
    P.priceToggle = P.priceTab
end

local render = T.RenderPanel
T.RenderPanel = function(...)
    render(...)
    local buyID = T.CurrentItemID and T.CurrentItemID()
    if buyID then
        pushRecentPriceID(buyID)
        if buyID ~= lastBuyID then pickedID = nil end
    end
    lastBuyID = buyID
    if PF and PF:IsShown() then drawPriceTab() end
end

local create = T.CreatePanel
T.CreatePanel = function(...)
    create(...)
    local P = T.GetPanel()
    if P and not P.sellPane then S.Create(P) end
end

local events = CreateFrame("Frame")
events:Hide()

local POST_REPLIES = { "UI_ERROR_MESSAGE", "AUCTION_HOUSE_POST_WARNING", "AUCTION_HOUSE_POST_ERROR",
    "AUCTION_HOUSE_SHOW_ERROR", "AUCTION_HOUSE_SHOW_NOTIFICATION", "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }
local isReply = {}
local namesQueued = false
for _, event in ipairs(POST_REPLIES) do isReply[event] = true end
for _, event in ipairs({ "AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_HOUSE_CLOSED", "BAG_UPDATE_DELAYED",
    "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT", unpack(POST_REPLIES) }) do
    pcall(events.RegisterEvent, events, event)
end
local function plain(v)
    if v == nil or secret(v) then return nil end
    local s = tostring(v)
    if s == "" then return nil end
    return s
end
events:SetScript("OnEvent", function(_, event, a1, a2)
    if not ns.ready then return end
    if isReply[event] then

        local cur = run and run.current
        if not (cur and cur.postAt and now() - cur.postAt < 3) then return end
        if event == "AUCTION_HOUSE_POST_WARNING" then
            cur.warning = true
            cur.note = "|cffe8a24a" .. ns.Text("sellListConfirm") .. "|r"
        elseif event == "AUCTION_HOUSE_SHOW_ERROR" and num(a1) == 10 then

            local reason = type(ERR_AUCTION_DATABASE_ERROR) == "string" and ERR_AUCTION_DATABASE_ERROR or event
            cur.note = "|cffe87c70" .. reason .. "|r\n" .. ns.Text("sellListRefused")
        elseif event == "UI_ERROR_MESSAGE" then
            local text = plain(a2)
            if not text then return end
            cur.note = "|cffe87c70" .. text .. "|r"
        else
            local parts = { event }
            for _, v in ipairs({ plain(a1), plain(a2) }) do parts[#parts + 1] = v end
            cur.note = "|cffe87c70" .. table.concat(parts, " · ") .. "|r"
        end
        S.Render()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        run = nil
        if syncTick then syncTick() end
        if F then F:Hide() end
        if PF then PF:Hide() end
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then

        if F and F:IsShown() and not namesQueued and C_Timer then
            namesQueued = true
            C_Timer.After(.2, function()
                namesQueued = false
                if S.FillNames() then S.Render() end
            end)
        end
    elseif event == "AUCTION_HOUSE_AUCTION_CREATED" then
        posted()
    elseif event == "BAG_UPDATE_DELAYED" then

        if run and run.current and bagCount(run.current.id, run.current.key) < run.current.before then posted()
        elseif not run and F and F:IsShown() and now() - SCAN_AT > .5 then S.Scan(); S.Render() end
    end
end)
local tick = 0
syncTick = function()
    if run and F and F:IsShown() then
        if not events:IsShown() then events:Show() end
    else
        tick = 0
        if events:IsShown() then events:Hide() end
    end
end
events:SetScript("OnUpdate", function(_, elapsed)
    if not (run and F and F:IsShown()) then
        tick = 0
        events:Hide()
        return
    end
    tick = tick + (elapsed or 0)
    if tick < .25 then return end
    tick = 0
    if run.current then S.Render() end
end)
