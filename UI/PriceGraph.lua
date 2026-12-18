local _, ns = ...

local G = {}; ns.PriceGraph = G
G.DAYS, G.HEIGHT = 30, 186
local PAD_L, PAD_R, TOP_Y, RANGE_H = 98, 14, 58, 98

local function dayLabel(day)
    return date("%m/%d", day * 86400 + 43200)
end

local function cashText(value)
    local n = tonumber(value)
    if not n or n <= 0 then
        return ns.Lang("시세 없음", "No quote")
    end
    n = math.floor(n + .5)
    if type(GetMoneyString) == "function" then
        local ok, s = pcall(GetMoneyString, n, true)
        if ok and type(s) == "string" and s ~= "" then return s end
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
    f.strip:SetColorTexture(.11, .15, .20, .92)
    f.strip:SetPoint("TOPLEFT", 1, -1)
    f.strip:SetPoint("TOPRIGHT", -1, -1)
    f.strip:SetHeight(29)

    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(20, 20)
    f.icon:SetPoint("TOPLEFT", 10, -5)
    f.icon:SetTexCoord(.07, .93, .07, .93)

    f.title = UI.Label(f, "", 12)
    f.title:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)
    f.title:SetTextColor(1, .84, .48)
    if f.title.SetWordWrap then f.title:SetWordWrap(false) end

    f.summary = UI.Label(f, "", 11)
    f.summary:SetPoint("TOPRIGHT", -34, -8)
    f.summary:SetJustifyH("RIGHT")
    if f.summary.SetWordWrap then f.summary:SetWordWrap(false) end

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

    f.legend = UI.Label(f, "", 10)
    f.legend:SetPoint("TOPLEFT", 12, -34)
    f.legend:SetPoint("TOPRIGHT", -14, -34)
    if f.legend.SetWordWrap then f.legend:SetWordWrap(false) end

    f.axis = chartTex(f, "BORDER", .30, .44, .54, .55)

    f.empty = UI.Label(f, "", 11)
    f.empty:SetPoint("CENTER", f, "TOPLEFT", 0, -(TOP_Y + RANGE_H * .5))
    f.empty:SetJustifyH("CENTER")
    f.empty:SetTextColor(unpack(UI.Theme.muted))

    f.guides, f.dates, f.zones = {}, {}, {}
    for i = 1, 3 do
        local gLabel = UI.Label(f, "", 10)
        gLabel:SetWidth(PAD_L - 10)
        gLabel:SetJustifyH("RIGHT")
        gLabel:SetTextColor(.82, .88, .94)
        if gLabel.SetWordWrap then gLabel:SetWordWrap(false) end
        f.guides[i] = {
            bar = chartTex(f, "ARTWORK", .30, .44, .54, .40),
            text = gLabel,
        }
        local dLabel = UI.Label(f, "", 10)
        dLabel:SetWidth(58)
        dLabel:SetTextColor(unpack(UI.Theme.muted))
        if dLabel.SetWordWrap then dLabel:SetWordWrap(false) end
        f.dates[i] = dLabel
    end

    for i = 1, G.DAYS do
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

    f:Hide()
    return f
end

function G.Draw(f, id)
    local w = f:GetWidth() or 0
    if w <= PAD_L + PAD_R + 30 then
        f.empty:Hide()
        for i = 1, 3 do
            f.guides[i].bar:Hide(); f.guides[i].text:Hide(); f.dates[i]:Hide()
        end
        for i = 1, G.DAYS do
            local z = f.zones[i]
            z:Hide(); z.volume:Hide(); z.dot:Hide()
            if z.line then z.line:Hide() end
        end
        f.retries = (f.retries or 0) + 1
        if f.retries <= 5 then ns.viewDirty = true end
        return
    end
    f.retries = 0

    local name = ns.API.Info(id)
    local _, _, _, _, icon = ns.API.Instant(id)
    local displayName = name or ("#" .. tostring(id))
    f.itemName = displayName
    f.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.title:SetText(displayName)
    f.title:SetWidth(math.max(80, w - 280))

    f.legend:SetText(ns.Lang(
        "|cffffcf66● 일별 최저 단가|r      |cff78caff▎ 매물 수량|r      |cff8fa4b8마우스를 올려 날짜별 확인|r",
        "|cffffcf66● Daily low|r     |cff78caff▎ Listed qty|r     |cff8fa4b8Hover for details|r"
    ))

    local today = ns.History.Day()
    local first = today - G.DAYS + 1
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
    f.summary:SetWidth(math.min(220, math.max(110, w - 210)))
    f.summary:SetText(shownPrice and (ns.Lang("최근  ", "Last  ") .. cashText(shownPrice) .. (trend and ("  " .. trend) or "")) or "")

    local span = w - PAD_L - PAD_R
    local stride = span / G.DAYS

    f.axis:ClearAllPoints()
    f.axis:SetPoint("TOPLEFT", f, "TOPLEFT", PAD_L, -(TOP_Y + RANGE_H))
    f.axis:SetSize(span, 1)
    f.axis:Show()

    local lo, hi, maxQty = math.huge, 0, 1
    for day = first, today do
        local price = days[day]
        if price and price > 0 then
            lo = math.min(lo, price)
            hi = math.max(hi, price)
            maxQty = math.max(maxQty, counts[day] or 0)
        end
    end

    f.empty:ClearAllPoints()
    f.empty:SetPoint("CENTER", f, "TOPLEFT", PAD_L + span * .5, -(TOP_Y + RANGE_H * .5))
    f.empty:SetWidth(math.max(160, span - 20))
    f.empty:SetText(ns.Text("graphEmpty"))
    f.empty:SetShown(hi == 0)
    if hi == 0 then lo = 0 end

    local flat = hi == lo
    local diff = math.max(1, hi - lo)
    for i, guide in ipairs(f.guides) do
        local y = TOP_Y + (i - 1) * RANGE_H / 2
        local value = math.floor(hi - (i - 1) * (hi - lo) / 2 + .5)
        local show = hi > 0 and ((flat and i == 2) or (not flat and (i ~= 2 or diff > 1)))
        guide.bar:SetShown(show)
        guide.text:SetShown(show)
        if show then
            guide.bar:ClearAllPoints()
            guide.bar:SetPoint("TOPLEFT", f, "TOPLEFT", PAD_L, -y)
            guide.bar:SetSize(span, 1)
            guide.text:ClearAllPoints()
            guide.text:SetPoint("RIGHT", f, "TOPLEFT", PAD_L - 6, -y)
            guide.text:SetText(cashText(value))
        end

        local d = f.dates[i]
        d:ClearAllPoints()
        if i == 1 then
            d:SetPoint("TOPLEFT", f, "TOPLEFT", PAD_L, -164)
            d:SetJustifyH("LEFT")
            d:SetText(dayLabel(first))
        elseif i == 2 then
            d:SetPoint("TOP", f, "TOPLEFT", PAD_L + span * .5, -164)
            d:SetJustifyH("CENTER")
            d:SetText(dayLabel(first + math.floor(G.DAYS / 2)))
        else
            d:SetPoint("TOPRIGHT", f, "TOPLEFT", PAD_L + span, -164)
            d:SetJustifyH("RIGHT")
            d:SetText(dayLabel(today))
        end
        d:Show()
    end

    local px, py, previous
    for i, z in ipairs(f.zones) do
        local day = first + i - 1
        local price, qty = days[day], counts[day]
        if not price or price <= 0 then price = nil end
        local x = PAD_L + (i - .5) * stride

        z:ClearAllPoints()
        z:SetPoint("TOPLEFT", f, "TOPLEFT", x - stride * .5, -(TOP_Y - 6))
        z:SetSize(math.max(3, stride), RANGE_H + 12)
        z.day, z.price, z.qty = day, price, qty
        z:Show()

        local showVol = price ~= nil and qty ~= nil and qty > 0
        z.volume:SetShown(showVol)
        if showVol then
            local barH = math.max(1, 32 * qty / maxQty)
            local barW = math.max(2, stride * .34)
            z.volume:ClearAllPoints()
            z.volume:SetPoint("BOTTOM", f, "TOPLEFT", x, -(TOP_Y + RANGE_H))
            z.volume:SetSize(barW, barH)
        end

        z.dot:SetShown(price ~= nil)
        if z.line then z.line:Hide() end
        if price then
            local y = TOP_Y + (flat and .5 or (hi - price) / diff) * RANGE_H
            z.dot:ClearAllPoints()
            z.dot:SetPoint("CENTER", f, "TOPLEFT", x, -y)
            z.dot:SetSize(5, 5)
            if px and z.line then
                z.line:SetColorTexture(.98, .68, .28, previous == i - 1 and 1 or .40)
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
