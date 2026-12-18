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

local function secret(v) return issecretvalue and issecretvalue(v) end
local function num(v) if secret(v) then return nil end return tonumber(v) end
local function now() return GetTime() end
local function txt(key, ...) if select("#", ...) > 0 then return string.format(ns.Text(key), ...) end return ns.Text(key) end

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

local function bagCount(id)
    local total = 0
    for _, bag in ipairs(bagList()) do
        for slot = 1, API.Slots(bag) do
            local it = API.Item(bag, slot)
            if it and it.id == id then total = total + (it.count or 1) end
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

local function pickStack(id)
    local plainStack, reagentStack, busy
    for _, b in ipairs(bagList()) do
        for s = 1, API.Slots(b) do
            local x = API.Item(b, s)
            if x and x.id == id then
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
    local price = ns.Price and ns.Price(id)
    local unit = type(price) == "table" and tonumber(price.unit)
    if unit and unit > 0 and (not price.time or time() - price.time <= RECENT_SECONDS) then return unit end

    local H = ns.History
    local points = H and H.Points and H.Points(id) or {}
    local last = points[#points]
    if last and last.price and last.price > 0 and H.Day and last.day > H.Day() - 7 then return last.price end
    return nil
end

function S.Scan()
    loadChecked()
    wipe(items)
    local a = C_AuctionHouse
    if not (a and ItemLocation and C_Item and C_Item.DoesItemExist) then return end
    local byCommodity = {}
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
                    local row = commodity and byCommodity[it.id]
                    if row then
                        row.count = row.count + (it.count or 1)
                    else
                        local name = knownName(it.id, it.link)
                        row = { id = it.id, bag = bag, slot = slot, link = it.link, icon = it.icon, quality = quality,
                            count = it.count or 1, commodity = commodity, name = name or ("#" .. tostring(it.id)),
                            nameMissing = name == nil }

                        local vendor, avg = vendorPrice(it.id), recentAverage(it.id)
                        row.vendorBetter = vendor > 0 and avg ~= nil and avg < vendor * 1.15
                        if commodity then byCommodity[it.id] = row end
                        items[#items + 1] = row
                    end
                end
            end
        end
    end
    table.sort(items, function(x, y)
        if x.name ~= y.name then return x.name < y.name end
        return (x.bag * 100 + x.slot) < (y.bag * 100 + y.slot)
    end)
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
    if changed and not run then
        table.sort(items, function(x, y)
            if x.name ~= y.name then return x.name < y.name end
            return (x.bag * 100 + x.slot) < (y.bag * 100 + y.slot)
        end)
    end
    return changed
end

local function checkedCount()
    local n = 0
    for _, r in ipairs(items) do if checked[r.id] then n = n + 1 end end
    return n
end

local function setStatus(text)
    if F then F.status:SetText(text or "") end
end

local function maxQuantity(id)
    local f, commodity = T.ActiveSellFrame()
    if f and frameItemID(f) == id then T.SetMaxSellQuantity(f, commodity) end
end

local function wholeQuantity(cur)
    if bagCount(cur.id) <= 1 or not C_Timer then return end
    local function fill()
        if run and run.current == cur then maxQuantity(cur.id) end
    end
    C_Timer.After(.4, fill)
    C_Timer.After(1.2, fill)
end

local MOVE_WAIT_TRIES = 8
local loadNext
local function loadInto(cur)
    local bag, slot, move, busy = pickStack(cur.id)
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

local function finish(message)
    run = nil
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
        local cur = { id = r.id, name = r.name, before = bagCount(r.id), loadedAt = now() }
        run.current = cur
        if loadInto(cur) then S.Render(); return end
        run.current = nil
    end
    finish(txt("sellListDone"))
end

local AGAIN_MAX, BAG_WAIT_TRIES = 20, 6
local function afterPost(cur, tries)
    if not run or run.current then return end
    local left = bagCount(cur.id)

    if left >= cur.before and (tries or 0) < BAG_WAIT_TRIES and C_Timer then
        C_Timer.After(.5, function() afterPost(cur, (tries or 0) + 1) end)
        return
    end
    if left > 0 and left < cur.before and (cur.again or 0) < AGAIN_MAX then
        local nextCur = { id = cur.id, name = cur.name, before = left, loadedAt = now(), again = (cur.again or 0) + 1 }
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
    for _, r in ipairs(items) do if checked[r.id] then queue[#queue + 1] = r end end
    if #queue == 0 then return end
    run = { queue = queue, index = 0 }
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
    b = UI.Button(F, "", 276, function(self)
        local r = items[self.index]
        if not r then return end

        if not self.tick:IsMouseOver(2, -2, -2, 2) then
            if S.ShowPricesFor then S.ShowPricesFor(r.id) end
            return
        end
        if run then return end
        checked[r.id] = not checked[r.id] or nil
        S.Render()
    end)
    b:SetHeight(ROW_H - 2); b.text:Hide()
    b.tick = UI.Tick(b, 14); b.tick:SetPoint("LEFT", 6, 0)
    UI.FlatRow(b)
    b.icon2 = b:CreateTexture(nil, "ARTWORK"); b.icon2:SetSize(16, 16); b.icon2:SetPoint("LEFT", 24, 0); b.icon2:SetTexCoord(.07, .93, .07, .93)
    b.left = UI.Label(b, "", 11); b.left:SetPoint("LEFT", 44, 0); b.left:SetWidth(120); if b.left.SetWordWrap then b.left:SetWordWrap(false) end
    b.mid = UI.Label(b, "", 10); b.mid:SetPoint("LEFT", 160, 0); b.mid:SetWidth(36); b.mid:SetJustifyH("RIGHT")
    b.mid:SetTextColor(unpack(UI.Theme.muted))
    b.right = UI.Label(b, "", 10); b.right:SetPoint("RIGHT", -8, 0); b.right:SetWidth(76); b.right:SetJustifyH("RIGHT")
    b.right:SetTextColor(1, .88, .55, 1)
    b:HookScript("OnEnter", function(self)
        local r = items[self.index]
        if not r then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if ns.HoldTooltipTag then ns.HoldTooltipTag(GameTooltip) end
        if r.link then GameTooltip:SetHyperlink(r.link) else GameTooltip:SetItemByID(r.id) end
        if r.vendorBetter then GameTooltip:AddLine(ns.Text("sellListVendorTip"), .91, .64, .29, true) end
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
    return math.max(1, math.floor((F:GetHeight() - footer - 70) / ROW_H))
end

local function recentPrice(r)
    local avg = recentAverage(r.id)
    if r.vendorBetter then return "|cffe8a24a" .. ns.Text("sellListVendor") .. "|r" end
    return avg and ns.MoneyShort(avg) or "|cff6f7f8a-|r"
end

function S.Render()
    if not (F and F:IsShown()) then return end
    local UI = ns.UI
    F.all.text:SetText(ns.Text("sellListAll"))
    F.none.text:SetText(ns.Text("sellListNone"))
    F.headLeft:SetText(ns.T("name"))
    F.headMid:SetText(ns.Text("buyQty"))
    F.headRight:SetText(ns.Text("sellListPrice"))
    local cur = run and run.current
    if cur then
        local step = string.format("%d/%d · %s", run.index, #run.queue, cur.name)
        local sale = T.SellInfo()
        local priceNote = sale and sale.itemID == cur.id and sale.summary
        local line = cur.moving and ns.Text("sellListMoving")
            or cur.note or priceNote or (priceReady() and ns.Text("sellListReady") or ns.Text("sellListWaitPrice"))
        setStatus(step .. "\n" .. line)
    end
    local count = visibleRows()
    offset = math.max(0, math.min(offset, math.max(0, #items - count)))
    for i = 1, count do
        local b = rowButton(i)
        local index = offset + i
        local r = items[index]
        if r then
            b.index = index
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", 12, -60 - (i - 1) * ROW_H); b:SetWidth(F:GetWidth() - (#items > count and 31 or 24))
            b.tick:SetChecked(checked[r.id])
            b.icon2:SetTexture(r.icon)
            local color = r.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[r.quality]
            b.left:SetText(color and color.hex and (color.hex .. r.name .. "|r") or r.name)
            b.mid:SetText("×" .. r.count)
            b.right:SetText(recentPrice(r))
            local current = run and run.current and run.current.id == r.id
            UI.PaintRow(b, index, current)
            b:SetAlpha((run and not current and not checked[r.id]) and .45 or 1)
            b:Show()
        else
            b:Hide()
        end
    end
    for i = count + 1, #(F.rows or {}) do F.rows[i]:Hide() end
    if F.scrollBar then
        F.scrollBar:SetBounds(-60, (F.footer or 82) + 4, -3)
        F.scrollBar:Sync()
    end

    local selected = checkedCount()
    F.start:SetShown(not run)
    F.post:SetShown(run ~= nil)
    F.skip:SetShown(run ~= nil)
    F.stop:SetShown(run ~= nil)
    F.all:SetEnabled(not run); F.none:SetEnabled(not run)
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
        if #items == 0 then setStatus(ns.Text("sellListEmpty"))
        elseif not F.status:GetText() or F.status:GetText() == "" then setStatus(ns.Text("sellListHint")) end
    end
end

function S.Create(P)
    local UI = ns.UI
    F = UI.Frame("Frame", nil, P)
    F:SetPoint("TOPLEFT", 1, -68); F:SetPoint("BOTTOMRIGHT", -1, 1)
    UI.Surface(F)
    if ns.Skin then ns.Skin.Window(F) end
    F:SetFrameLevel(P:GetFrameLevel() + 10)
    F:EnableMouse(true)

    F.all = UI.Button(F, "", 86, function()
        for _, r in ipairs(items) do if not r.vendorBetter then checked[r.id] = true end end
        S.Render()
    end)
    F.all:SetPoint("TOPLEFT", 11, -6); F.all:SetHeight(22)
    F.none = UI.Button(F, "", 86, function() for _, r in ipairs(items) do checked[r.id] = nil end; S.Render() end)
    F.none:SetPoint("LEFT", F.all, "RIGHT", 6, 0); F.none:SetHeight(22)
    UI.HeadBand(F, -37)
    F.headLeft = UI.Label(F, "", 10); F.headLeft:SetPoint("TOPLEFT", 56, -42); F.headLeft:SetTextColor(unpack(UI.Theme.muted))
    F.headMid = UI.Label(F, "", 10); F.headMid:SetPoint("TOPLEFT", 158, -42); F.headMid:SetWidth(50); F.headMid:SetJustifyH("RIGHT")
    F.headMid:SetTextColor(unpack(UI.Theme.muted))
    F.headRight = UI.Label(F, "", 10); F.headRight:SetPoint("TOPRIGHT", -18, -42); F.headRight:SetJustifyH("RIGHT")
    F.headRight:SetTextColor(unpack(UI.Theme.muted))
    F.footLine = F:CreateTexture(nil, "BORDER"); F.footLine:SetHeight(1)
    F.footLine:SetPoint("BOTTOMLEFT", 12, 82); F.footLine:SetPoint("BOTTOMRIGHT", -12, 82)
    F.footLine:SetColorTexture(UI.Theme.border[1], UI.Theme.border[2], UI.Theme.border[3], 1)
    F.barBg = F:CreateTexture(nil, "ARTWORK"); F.barBg:SetHeight(4)
    F.barBg:SetPoint("BOTTOMLEFT", 12, 40); F.barBg:SetPoint("BOTTOMRIGHT", -12, 40)
    F.barBg:SetColorTexture(UI.Theme.input[1], UI.Theme.input[2], UI.Theme.input[3], 1)
    F.bar = F:CreateTexture(nil, "OVERLAY"); F.bar:SetHeight(4); F.bar:SetPoint("LEFT", F.barBg, "LEFT")
    F.bar:SetColorTexture(unpack(UI.Theme.accent))
    F.status = UI.Label(F, "", 11); F.status:SetPoint("BOTTOMLEFT", 12, 48); F.status:SetWidth(284)
    F.status:SetJustifyV("BOTTOM"); F.status:SetTextColor(unpack(UI.Theme.muted))
    F.start = UI.Button(F, "", 284, function() S.Start() end)
    F.start:SetPoint("BOTTOMLEFT", 12, 10); F.start:SetHeight(24)
    F.post = UI.Button(F, "", 120, function() S.Post() end)
    F.post:SetPoint("BOTTOMLEFT", 12, 10); F.post:SetHeight(24)
    F.skip = UI.Button(F, "", 76, function() loadNext() end)
    F.skip:SetPoint("LEFT", F.post, "RIGHT", 6, 0); F.skip:SetHeight(24)
    F.stop = UI.Button(F, "", 76, function() S.Stop() end)
    F.stop:SetPoint("LEFT", F.skip, "RIGHT", 6, 0); F.stop:SetHeight(24)
    F:EnableMouseWheel(true)
    F:SetScript("OnMouseWheel", function(_, delta) offset = math.max(0, offset - delta * 3); S.Render() end)
    if ns.GamePad and ns.GamePad.AttachRowListBar then
        F.scrollBar = ns.GamePad.AttachRowListBar(F, {
            topOffset = -60, bottomOffset = 86, rightOffset = -3, color = UI.Theme.accent,
            getState = function() return offset, visibleRows(), #items end,
            setOffset = function(v) offset = v; S.Render() end,
        })
    end
    F:SetScript("OnShow", function() if not run then S.Scan() end; S.Render() end)
    F:Hide()

    P.sellToggle = UI.Button(P, "", 76, function() S.Toggle() end)
    P.sellToggle:SetPoint("TOPRIGHT", -32, -6); P.sellToggle:SetHeight(22)
    P.sellToggle.text:SetText(ns.Text("sellListButton"))

    S.CreatePriceTab(P)
end

function S.CloseList()
    if not F or not F:IsShown() then return end
    if run then S.Stop() end
    F:Hide()
    local P = T.GetPanel()
    if P and P.sellToggle then ns.UI.Selected(P.sellToggle, false) end
end

function S.Toggle()
    if not F then return end
    if F:IsShown() then S.CloseList(); return end
    F:Show()
    local P = T.GetPanel()
    if P and P.sellToggle then ns.UI.Selected(P.sellToggle, true) end
end

local PF
local pickedID
local lastBuyID

local function drawPriceTab()
    if not (PF and PF:IsShown()) then return end
    local id = pickedID or (T.CurrentItemID and T.CurrentItemID())
    PF.graph:SetShown(id ~= nil)
    PF.hint:SetShown(id == nil)
    if not id then
        PF.hint:SetText(ns.Lang("구매 창이나 판매 목록에서 아이템을 고르면 그 아이템의 시세 그래프가 나옵니다.",
            "Pick an item in the buy panel or the sell list to see its price graph here."))
        PF.recent:SetText("")
        return
    end
    ns.PriceGraph.Draw(PF.graph, id)

    if PF.graph.retries and PF.graph.retries > 0 and PF.graph.retries <= 5 then
        C_Timer.After(0, drawPriceTab)
    end
    local price = recentAverage(id)
    PF.recent:SetText(price and (ns.Text("sellListPrice") .. ": " .. ns.Money(price)) or "")
end
S.DrawPriceTab = drawPriceTab

local function openPriceTab()
    if not PF then return end
    PF:Show()
    local P = T.GetPanel()
    if P and P.priceToggle then ns.UI.Selected(P.priceToggle, true) end
    C_Timer.After(0, drawPriceTab)
end

function S.HidePriceTab()
    if not PF then return end
    PF:Hide()
    if ns.cfg then ns.cfg.ahPriceTab = false end
    local P = T.GetPanel()
    if P and P.priceToggle then ns.UI.Selected(P.priceToggle, false) end
end

function S.TogglePriceTab()
    if not PF then return end
    if PF:IsShown() then
        S.HidePriceTab()
        return
    end
    if ns.cfg then ns.cfg.ahPriceTab = true end
    openPriceTab()
end

function S.ShowPricesFor(id)
    if not PF then return end
    pickedID = tonumber(id)
    if not PF:IsShown() then
        PF:Show()
        local P = T.GetPanel()
        if P and P.priceToggle then ns.UI.Selected(P.priceToggle, true) end
    end
    C_Timer.After(0, drawPriceTab)
end

function S.CreatePriceTab(P)
    local UI = ns.UI
    PF = UI.Frame("Frame", nil, P)
    PF:SetSize(340, ns.PriceGraph.HEIGHT + 46)
    PF:SetPoint("TOPLEFT", P, "TOPRIGHT", 4, 0)
    UI.Surface(PF)
    if ns.Skin then ns.Skin.Window(PF) end
    PF:SetFrameLevel(P:GetFrameLevel() + 10)
    PF:EnableMouse(true)
    PF.graph = ns.PriceGraph.Create(PF)
    PF.graph:SetPoint("TOPLEFT", 6, -8); PF.graph:SetPoint("TOPRIGHT", -6, -8)

    PF.graph.close:SetScript("OnClick", function() S.HidePriceTab() end)
    PF.recent = UI.Label(PF, "", 12); PF.recent:SetPoint("TOPLEFT", PF.graph, "BOTTOMLEFT", 6, -10)
    PF.hint = UI.Label(PF, "", 11); PF.hint:SetPoint("TOPLEFT", 14, -16); PF.hint:SetWidth(280)
    PF.hint:SetTextColor(unpack(UI.Theme.muted))

    local RETRY = function() return ns.Lang("갱신되지 않았습니다. 잠시 후 다시 시도해 주세요.",
        "Prices were not refreshed. Please try again in a moment.") end
    PF:SetHeight(ns.PriceGraph.HEIGHT + 62)
    PF.status = UI.Label(PF, "", 11); PF.status:SetPoint("BOTTOMLEFT", 12, 36); PF.status:SetWidth(316)
    PF.status:SetTextColor(1, .82, .4, 1)
    PF.recent:ClearAllPoints(); PF.recent:SetPoint("BOTTOMLEFT", 12, 12)
    PF:Hide()

    P.sellToggle:SetWidth(64); P.sellToggle.text:SetWidth(56)
    P.priceToggle = UI.Button(P, "", 40, function() S.TogglePriceTab() end)
    P.priceToggle:SetPoint("RIGHT", P.sellToggle, "LEFT", -4, 0); P.priceToggle:SetHeight(22)
    P.priceToggle.text:SetText(ns.T("prices"))

    do
        local w = math.ceil((P.priceToggle.text:GetStringWidth() or 0) + 14)
        if w > 40 then P.priceToggle:SetWidth(w); P.priceToggle.text:SetWidth(w - 8) end
    end
    P.refreshPrices = UI.Button(P, "", 62, function()
        local AH = ns.Auction
        if not (AH and AH.Start) or AH.job then return end

        if not PF:IsShown() then openPriceTab() end
        PF.status:SetText("")
        local shared = AH.TooltipActive and AH.TooltipActive()
        AH.Start("full")
        if shared then

            PF.status:SetText(ns.Lang("공유된 시세를 다시 불러왔습니다.", "Shared prices reloaded."))
            drawPriceTab()
        elseif not AH.job then
            PF.status:SetText(RETRY())
        end
    end)
    P.refreshPrices:SetPoint("RIGHT", P.priceToggle, "LEFT", -4, 0); P.refreshPrices:SetHeight(22)

    local function sharedPrices() return ns.Auction and ns.Auction.TooltipActive and ns.Auction.TooltipActive() end
    P.refreshPrices:SetShown(not sharedPrices())
    P:HookScript("OnShow", function() P.refreshPrices:SetShown(not sharedPrices()) end)
    local REFRESH_TEXT = function() return ns.Lang("시세 갱신", "Refresh") end
    P.refreshPrices.text:SetText(REFRESH_TEXT())

    local wasScanning, elapsed = false, 0
    P.refreshPrices:SetScript("OnUpdate", function(self, dt)
        elapsed = elapsed + dt
        if elapsed < 1 then return end
        elapsed = 0
        local AH = ns.Auction
        local scanning = AH and AH.job ~= nil
        self.text:SetText(scanning and ns.Lang("수집 중…", "Scanning…") or REFRESH_TEXT())
        if scanning or wasScanning then drawPriceTab() end
        if wasScanning and not scanning then

            local timedOut = AH.status and AH.status == ns.Text("timeout")
            PF.status:SetText(timedOut and RETRY() or ns.Lang("시세를 갱신했습니다.", "Prices refreshed."))
        end
        wasScanning = scanning
    end)

    local function openWithPanel()
        if not (ns.cfg and ns.cfg.ahPriceTab == false) then openPriceTab() end
    end
    P:HookScript("OnShow", openWithPanel)
    if P:IsShown() then openWithPanel() end
end

local render = T.RenderPanel
T.RenderPanel = function(...)
    render(...)
    local buyID = T.CurrentItemID and T.CurrentItemID()
    if buyID and buyID ~= lastBuyID then pickedID = nil end
    lastBuyID = buyID
    if PF and PF:IsShown() then drawPriceTab() end
end

local create = T.CreatePanel
T.CreatePanel = function(...)
    create(...)
    local P = T.GetPanel()
    if P and not P.sellToggle then S.Create(P) end
end

local events = CreateFrame("Frame")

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
        if F then F:Hide() end
        local P = T.GetPanel()
        if P and P.sellToggle then ns.UI.Selected(P.sellToggle, false) end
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

        if run and run.current and bagCount(run.current.id) < run.current.before then posted()
        elseif not run and F and F:IsShown() and now() - SCAN_AT > .5 then S.Scan(); S.Render() end
    end
end)
local tick = 0
events:SetScript("OnUpdate", function(_, elapsed)
    tick = tick + (elapsed or 0)
    if tick < .25 then return end
    tick = 0
    if run and run.current and F and F:IsShown() then S.Render() end
end)
