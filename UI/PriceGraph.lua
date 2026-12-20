local _, ns = ...

local G = {}; ns.PriceGraph = G
G.DAYS, G.HEIGHT = 30, 226
local MAX_DAYS = 30
local PERIODS = { 7, 14, 30 }
local PAD_R, TOP_Y, RANGE_H = 12, 54, 92

local function secret(v) return issecretvalue and issecretvalue(v) end
local function num(v) if secret(v) then return nil end return tonumber(v) end

local function selectedDays()
    local d = ns.cfg and num(ns.cfg.ahGraphDays)
    if d == 7 or d == 14 or d == 30 then return d end
    return 14
end

local function dayLabel(day)
    return date("%m/%d", day * 86400 + 43200)
end

local function cashText(value)
    local n = num(value)
    if not n or n <= 0 then
        return ns.Lang("시세 없음", "No quote")
    end
    n = math.floor(n + .5)
    if type(GetMoneyString) == "function" then
        local ok, s = pcall(GetMoneyString, n, true)
        if ok and type(s) == "string" and not secret(s) and s ~= "" then return s end
    end
    return ns.MoneyShort(n, 11)
end

local function chartTex(host, layer, r, g, b, a)
    local t = host:CreateTexture(nil, layer)
    t:SetColorTexture(r, g, b, a)
    return t
end

local function graphLeave(z)
    if z.shade then z.shade:Hide() end
    if GameTooltip and (not GameTooltip.IsOwned or GameTooltip:IsOwned(z)) then
        GameTooltip:Hide()
    end
end

local function graphEnter(z)
    if not z.day or not z.graph then return end
    local f = z.graph
    if z.shade then z.shade:Show() end
    GameTooltip:SetOwner(z, "ANCHOR_TOP")
    local header = dayLabel(z.day) .. (f.itemName and ("   " .. f.itemName) or "")
    GameTooltip:SetText(header, 1, 1, 1, 1, true)
    if z.price and z.price > 0 then
        GameTooltip:AddLine(
            ns.Lang("최저 단가   ", "Lowest unit price   ") .. cashText(z.price),
            1, .83, .44, true
        )
        local qtyStr = z.qty and z.qty > 0 and tostring(z.qty) or ns.Lang("미확인", "Unknown")
        GameTooltip:AddLine(
            ns.Lang("매물 수량   ", "Listed quantity   ") .. qtyStr,
            .52, .81, 1, true
        )
    else
        GameTooltip:AddLine(
            ns.Lang("이날은 시세 조회 기록이 없습니다.", "No scan recorded on this day."),
            .78, .84, .9, true
        )
    end
    GameTooltip:Show()
end

function G.Create(parent)
    local UI = ns.UI
    local f = UI.Frame("Frame", nil, parent)
    UI.Surface(f, .06, .085, .11, .98)
    if ns.Skin then ns.Skin.Window(f) end
    f:SetHeight(G.HEIGHT)
    f.strip = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.strip:SetColorTexture(.10, .145, .19, .96)
    f.strip:SetPoint("TOPLEFT", 1, -1)
    f.strip:SetPoint("TOPRIGHT", -1, -1)
    f.strip:SetHeight(30)
    f.stripLine = chartTex(f, "BORDER", UI.Theme.accent[1], UI.Theme.accent[2], UI.Theme.accent[3], .55)
    f.stripLine:SetPoint("TOPLEFT", 1, -30)
    f.stripLine:SetPoint("TOPRIGHT", -1, -30)
    f.stripLine:SetHeight(1)

    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(20, 20)
    f.icon:SetPoint("TOPLEFT", 10, -5)
    f.icon:SetTexCoord(.07, .93, .07, .93)

    f.close = UI.CloseButton(f, function()
        ns.PriceCatalog.selected = nil
        ns.Refresh()
    end)
    f.close:ClearAllPoints()
    f.close:SetPoint("TOPRIGHT", -6, -5)
    f.close:SetSize(20, 20)
    f.close:HookScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_TOP")
        GameTooltip:SetText(ns.Lang("시세 그래프 닫기", "Close the price chart"), 1, 1, 1)
        GameTooltip:Show()
    end)
    f.close:HookScript("OnLeave", function(btn)
        if GameTooltip and (not GameTooltip.IsOwned or GameTooltip:IsOwned(btn)) then GameTooltip:Hide() end
    end)

    f.periodBtns = {}
    local rightAnchor = f.close
    for idx = #PERIODS, 1, -1 do
        local days = PERIODS[idx]
        local pb = UI.Button(f, "", 32, function()
            if ns.cfg then ns.cfg.ahGraphDays = days end
            if f.itemID then G.Draw(f, f.itemID) end
            if type(f.onPeriodChanged) == "function" then f.onPeriodChanged(days) end
        end)
        pb:SetHeight(18)
        pb:SetPoint("RIGHT", rightAnchor, "LEFT", idx == #PERIODS and -5 or -3, 0)
        if UI.ApplyFont then UI.ApplyFont(pb.text, "none", 10) end
        f.periodBtns[idx] = { days = days, btn = pb }
        rightAnchor = pb
    end

    f.title = UI.Label(f, "", 12)
    f.title:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)
    f.title:SetPoint("RIGHT", rightAnchor, "LEFT", -6, 0)
    f.title:SetTextColor(1, .84, .48)
    if f.title.SetWordWrap then f.title:SetWordWrap(false) end

    f.legend = UI.Label(f, "", 10)
    f.legend:SetPoint("TOPLEFT", 10, -35)
    if f.legend.SetWordWrap then f.legend:SetWordWrap(false) end

    f.summary = UI.Label(f, "", 10)
    f.summary:SetPoint("TOPRIGHT", -10, -35)
    f.summary:SetJustifyH("RIGHT")
    if f.summary.SetWordWrap then f.summary:SetWordWrap(false) end

    function f:SetEmbedded(embedded)
        local hideClose = embedded and true or false
        if self.close then self.close:SetShown(not hideClose) end
        local lastBtn = self.periodBtns and self.periodBtns[#PERIODS] and self.periodBtns[#PERIODS].btn
        if lastBtn then
            lastBtn:ClearAllPoints()
            if hideClose then
                lastBtn:SetPoint("TOPRIGHT", self, "TOPRIGHT", -8, -6)
            else
                lastBtn:SetPoint("RIGHT", self.close, "LEFT", -5, 0)
            end
        end
    end

    f.axis = chartTex(f, "BORDER", .30, .44, .54, .55)
    f.refLine = chartTex(f, "ARTWORK", .94, .72, .42, .32)
    f.refLine:Hide()
    f.singleHalo = chartTex(f, "ARTWORK", .96, .76, .36, .28)
    f.singleHalo:Hide()

    f.empty = UI.Label(f, "", 11)
    f.empty:SetPoint("CENTER", f, "TOPLEFT", 0, -(TOP_Y + RANGE_H * .5))
    f.empty:SetJustifyH("CENTER")
    f.empty:SetTextColor(unpack(UI.Theme.muted))

    f.sparseNote = UI.Label(f, "", 10)
    f.sparseNote:SetJustifyH("CENTER")
    f.sparseNote:SetTextColor(.74, .82, .88)
    f.sparseNote:Hide()

    f.guides, f.dates, f.zones = {}, {}, {}
    for i = 1, 3 do
        local gLabel = UI.Label(f, "", 10)
        gLabel:SetWidth(68)
        gLabel:SetJustifyH("RIGHT")
        gLabel:SetTextColor(.82, .88, .94)
        if gLabel.SetWordWrap then gLabel:SetWordWrap(false) end
        f.guides[i] = {
            bar = chartTex(f, "ARTWORK", .30, .44, .54, .34),
            text = gLabel,
        }
        local dLabel = UI.Label(f, "", 10)
        dLabel:SetWidth(58)
        dLabel:SetTextColor(unpack(UI.Theme.muted))
        if dLabel.SetWordWrap then dLabel:SetWordWrap(false) end
        f.dates[i] = dLabel
    end

    for i = 1, MAX_DAYS do
        local z = CreateFrame("Frame", nil, f)
        z.graph = f
        z:EnableMouse(true)
        z.shade = chartTex(z, "BACKGROUND", .96, .74, .38, .16)
        z.shade:SetAllPoints()
        z.shade:Hide()
        z.volume = chartTex(f, "ARTWORK", .29, .63, .90, .62)
        z.dot = chartTex(f, "OVERLAY", 1, .84, .45, 1)
        if i > 1 and f.CreateLine then
            z.line = f:CreateLine(nil, "ARTWORK")
            z.line:SetThickness(2)
        end
        z:SetScript("OnEnter", graphEnter)
        z:SetScript("OnLeave", graphLeave)
        z:SetScript("OnHide", graphLeave)
        f.zones[i] = z
    end

    f.kpiBg = chartTex(f, "BACKGROUND", .09, .13, .17, .92)
    f.kpiBg:SetPoint("TOPLEFT", 8, -170)
    f.kpiBg:SetPoint("BOTTOMRIGHT", -8, 6)
    f.kpiLine = chartTex(f, "BORDER", .24, .34, .42, .85)
    f.kpiLine:SetPoint("TOPLEFT", f.kpiBg, "TOPLEFT", 0, 0)
    f.kpiLine:SetPoint("TOPRIGHT", f.kpiBg, "TOPRIGHT", 0, 0)
    f.kpiLine:SetHeight(1)

    f.kpiLow = UI.Label(f, "", 10)
    f.kpiLow:SetPoint("TOPLEFT", f.kpiBg, "TOPLEFT", 8, -6)
    f.kpiLow:SetJustifyH("LEFT")
    if f.kpiLow.SetWordWrap then f.kpiLow:SetWordWrap(false) end

    f.kpiAvg = UI.Label(f, "", 10)
    f.kpiAvg:SetPoint("TOP", f.kpiBg, "TOP", 0, -6)
    f.kpiAvg:SetJustifyH("CENTER")
    if f.kpiAvg.SetWordWrap then f.kpiAvg:SetWordWrap(false) end

    f.kpiHigh = UI.Label(f, "", 10)
    f.kpiHigh:SetPoint("TOPRIGHT", f.kpiBg, "TOPRIGHT", -8, -6)
    f.kpiHigh:SetJustifyH("RIGHT")
    if f.kpiHigh.SetWordWrap then f.kpiHigh:SetWordWrap(false) end

    f.kpiMeta = UI.Label(f, "", 10)
    f.kpiMeta:SetPoint("BOTTOMLEFT", f.kpiBg, "BOTTOMLEFT", 8, 6)
    f.kpiMeta:SetJustifyH("LEFT")
    if f.kpiMeta.SetWordWrap then f.kpiMeta:SetWordWrap(false) end

    f.kpiComm = UI.Label(f, "", 10)
    f.kpiComm:SetPoint("BOTTOMRIGHT", f.kpiBg, "BOTTOMRIGHT", -8, 6)
    f.kpiComm:SetJustifyH("RIGHT")
    if f.kpiComm.SetWordWrap then f.kpiComm:SetWordWrap(false) end

    f:Hide()
    return f
end

function G.Draw(f, id)
    local w = num(f:GetWidth()) or 0
    local padL = w < 400 and 74 or 94
    if w <= padL + PAD_R + 30 then
        f.empty:Hide()
        f.refLine:Hide()
        f.singleHalo:Hide()
        f.sparseNote:Hide()
        for i = 1, 3 do
            f.guides[i].bar:Hide(); f.guides[i].text:Hide(); f.dates[i]:Hide()
        end
        for i = 1, MAX_DAYS do
            local z = f.zones[i]
            z:Hide(); z.volume:Hide(); z.dot:Hide()
            if z.line then z.line:Hide() end
        end
        f.retries = (f.retries or 0) + 1
        if f.retries <= 5 then ns.viewDirty = true end
        return
    end
    f.retries = 0
    f.itemID = num(id)

    local daysCount = selectedDays()
    for _, entry in ipairs(f.periodBtns or {}) do
        entry.btn.text:SetText(ns.Lang(entry.days .. "일", entry.days .. "d"))
        ns.UI.Selected(entry.btn, entry.days == daysCount)
    end

    local name = ns.API.Info(id)
    local _, _, _, _, icon = ns.API.Instant(id)
    local displayName = name or ("#" .. tostring(id))
    f.itemName = displayName
    f.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.title:SetText(displayName)

    f.legend:SetText(ns.Lang(
        "|cffffcf66● 최저가|r  |cff78caff▎ 수량|r",
        "|cffffcf66● Low|r  |cff78caff▎ Qty|r"
    ))

    local today = ns.History.Day()
    local first = today - daysCount + 1
    local days, counts = {}, {}
    local latestUnit
    for _, p in ipairs(ns.History.Points(id)) do
        if p.price and p.price > 0 then
            latestUnit = p.price
            if p.day >= first and p.day <= today then
                if not days[p.day] or p.price < days[p.day] then
                    days[p.day] = p.price
                end
                if p.qty and p.qty > 0 then
                    counts[p.day] = math.max(counts[p.day] or 0, p.qty)
                end
            end
        end
    end
    local liveQuote = ns.Price and ns.Price(id)
    if liveQuote and liveQuote.unit and liveQuote.unit > 0 then
        local qDay = ns.History.Day(liveQuote.time)
        if qDay >= first and qDay <= today and not days[qDay] then
            days[qDay] = liveQuote.unit
        end
        latestUnit = liveQuote.unit
    end

    local trendPrice = ns.History.Trend(id)
    local shownPrice = liveQuote and liveQuote.unit or trendPrice or latestUnit
    local trend = ns.History.TrendText(id)
    local narrow = w < 420
    local shownText = shownPrice and (narrow and ns.MoneyShort(shownPrice, 10) or cashText(shownPrice)) or nil
    f.summary:SetWidth(math.max(96, w - 130))
    f.summary:SetText(shownText and (shownText .. (trend and ("  " .. trend) or "")) or "")

    local span = w - padL - PAD_R
    local stride = span / daysCount

    f.axis:ClearAllPoints()
    f.axis:SetPoint("TOPLEFT", f, "TOPLEFT", padL, -(TOP_Y + RANGE_H))
    f.axis:SetSize(span, 1)
    f.axis:Show()

    local lo, hi, maxQty, sumPrice, validDays = math.huge, 0, 1, 0, 0
    for day = first, today do
        local price = days[day]
        if price and price > 0 then
            lo = math.min(lo, price)
            hi = math.max(hi, price)
            maxQty = math.max(maxQty, counts[day] or 0)
            sumPrice = sumPrice + price
            validDays = validDays + 1
        end
    end

    f.empty:ClearAllPoints()
    f.empty:SetPoint("CENTER", f, "TOPLEFT", padL + span * .5, -(TOP_Y + RANGE_H * .5))
    f.empty:SetWidth(math.max(140, span - 16))
    f.empty:SetText(ns.Text("graphEmpty"))
    f.empty:SetShown(validDays == 0)
    if hi == 0 then lo = 0 end

    local flat = hi == lo
    local diff = math.max(1, hi - lo)
    for i, guide in ipairs(f.guides) do
        local y = TOP_Y + (i - 1) * RANGE_H / 2
        local value = math.floor(hi - (i - 1) * (hi - lo) / 2 + .5)
        local show = hi > 0 and ((flat and i == 2) or (not flat and (i ~= 2 or diff > 1)))
        guide.bar:SetShown(show and validDays ~= 1)
        guide.text:SetShown(show)
        if show then
            guide.bar:ClearAllPoints()
            guide.bar:SetPoint("TOPLEFT", f, "TOPLEFT", padL, -y)
            guide.bar:SetSize(span, 1)
            guide.text:SetWidth(padL - 8)
            guide.text:ClearAllPoints()
            guide.text:SetPoint("RIGHT", f, "TOPLEFT", padL - 6, -y)
            guide.text:SetText(ns.MoneyShort(value, 10))
        end

        local d = f.dates[i]
        d:ClearAllPoints()
        if i == 1 then
            d:SetPoint("TOPLEFT", f, "TOPLEFT", padL, -(TOP_Y + RANGE_H + 5))
            d:SetJustifyH("LEFT")
            d:SetText(dayLabel(first))
        elseif i == 2 then
            d:SetPoint("TOP", f, "TOPLEFT", padL + span * .5, -(TOP_Y + RANGE_H + 5))
            d:SetJustifyH("CENTER")
            d:SetText(dayLabel(first + math.floor((daysCount - 1) / 2)))
        else
            d:SetPoint("TOPRIGHT", f, "TOPLEFT", padL + span, -(TOP_Y + RANGE_H + 5))
            d:SetJustifyH("RIGHT")
            d:SetText(dayLabel(today))
        end
        d:Show()
    end

    f.refLine:Hide()
    f.singleHalo:Hide()
    f.sparseNote:SetShown(validDays == 1)
    if validDays == 1 then
        f.sparseNote:ClearAllPoints()
        f.sparseNote:SetPoint("BOTTOM", f, "TOPLEFT", padL + span * .5, -(TOP_Y + RANGE_H - 4))
        f.sparseNote:SetWidth(math.max(140, span - 8))
        f.sparseNote:SetText(ns.Text("graphOneDay"))
    end

    local px, py, previous
    for i = 1, MAX_DAYS do
        local z = f.zones[i]
        if i > daysCount then
            z:Hide(); z.volume:Hide(); z.dot:Hide()
            if z.line then z.line:Hide() end
        else
            local day = first + i - 1
            local price, qty = days[day], counts[day]
            if not price or price <= 0 then price = nil end
            local x = padL + (i - .5) * stride

            z:ClearAllPoints()
            z:SetPoint("TOPLEFT", f, "TOPLEFT", x - stride * .5, -(TOP_Y - 6))
            z:SetSize(math.max(3, stride), RANGE_H + 12)
            z.day, z.price, z.qty = day, price, qty
            z:Show()

            local showVol = price ~= nil and qty ~= nil and qty > 0
            z.volume:SetShown(showVol)
            if showVol then
                local barH = math.max(2, 28 * qty / maxQty)
                local barW = math.max(2, math.min(10, stride * .34))
                z.volume:ClearAllPoints()
                z.volume:SetPoint("BOTTOM", f, "TOPLEFT", x, -(TOP_Y + RANGE_H))
                z.volume:SetSize(barW, barH)
            end

            z.dot:SetShown(price ~= nil)
            if z.line then z.line:Hide() end
            if price then
                local y = TOP_Y + (flat and .44 or (hi - price) / diff) * RANGE_H
                local dotSize = validDays == 1 and 7 or 5
                z.dot:ClearAllPoints()
                z.dot:SetPoint("CENTER", f, "TOPLEFT", x, -y)
                z.dot:SetSize(dotSize, dotSize)
                z.dot:SetColorTexture(1, validDays == 1 and .92 or .84, validDays == 1 and .58 or .45, 1)
                if validDays == 1 then
                    f.refLine:ClearAllPoints()
                    f.refLine:SetPoint("TOPLEFT", f, "TOPLEFT", padL, -y)
                    f.refLine:SetSize(span, 1)
                    f.refLine:Show()
                    f.singleHalo:ClearAllPoints()
                    f.singleHalo:SetPoint("CENTER", f, "TOPLEFT", x, -y)
                    f.singleHalo:SetSize(15, 15)
                    f.singleHalo:Show()
                elseif px and z.line then
                    z.line:SetColorTexture(.98, .68, .28, previous == i - 1 and 1 or .42)
                    z.line:SetStartPoint("TOPLEFT", f, px, -py)
                    z.line:SetEndPoint("TOPLEFT", f, x, -y)
                    z.line:Show()
                end
                px, py, previous = x, y, i
            end

            if z.shade:IsShown() then
                graphEnter(z)
            end
        end
    end

    local kpiW = math.max(70, math.floor((w - 32) / 3))
    f.kpiLow:SetWidth(kpiW); f.kpiAvg:SetWidth(kpiW); f.kpiHigh:SetWidth(kpiW)
    if validDays > 0 then
        local avgPrice = math.floor(sumPrice / validDays + .5)
        f.kpiLow:SetText("|cff8fa4b8" .. ns.Text("graphLow") .. "|r |cff7ddc8a" .. ns.MoneyShort(lo, 10) .. "|r")
        f.kpiAvg:SetText("|cff8fa4b8" .. ns.Text("graphAvg") .. "|r |cffeef4f8" .. ns.MoneyShort(avgPrice, 10) .. "|r")
        f.kpiHigh:SetText("|cff8fa4b8" .. ns.Text("graphHigh") .. "|r |cfff09a7e" .. ns.MoneyShort(hi, 10) .. "|r")
    else
        f.kpiLow:SetText("|cff8fa4b8" .. ns.Text("graphLow") .. "|r —")
        f.kpiAvg:SetText("|cff8fa4b8" .. ns.Text("graphAvg") .. "|r —")
        f.kpiHigh:SetText("|cff8fa4b8" .. ns.Text("graphHigh") .. "|r —")
    end

    local metaParts = {}
    local vendor = num((select(11, ns.API.Info(id)))) or 0
    local refUnit = shownPrice or (validDays > 0 and math.floor(sumPrice / validDays + .5)) or nil
    if vendor > 0 and refUnit and refUnit > 0 then
        local ratio = refUnit / vendor
        local col = ratio >= 2 and "|cff7ddc8a" or (ratio >= 1.15 and "|cffffcf66" or "|cffe87c70")
        metaParts[#metaParts + 1] = col .. string.format(ns.Text("graphVendorRatio"), ratio) .. "|r"
    end
    metaParts[#metaParts + 1] = "|cff8fa4b8" .. string.format(ns.Text("graphSamples"), validDays) .. "|r"
    f.kpiMeta:SetText(table.concat(metaParts, "  ·  "))

    local commPrice, commReporters
    if ns.Auction and type(ns.Auction.ReadCommunityPrice) == "function" then
        commPrice, commReporters = ns.Auction.ReadCommunityPrice(id)
    end
    if commPrice and commPrice > 0 then
        local rep = commReporters or 1
        local tag = ns.Lang("커뮤니티 " .. rep .. "명", "Comm (" .. rep .. ")")
        f.kpiComm:SetText("|cff7cd4f0" .. tag .. " · " .. ns.MoneyShort(commPrice, 10) .. "|r")
    else
        f.kpiComm:SetText("")
    end
end
