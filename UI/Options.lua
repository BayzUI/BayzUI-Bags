local _, ns = ...
local ipairs, pairs, pcall, rawget, tonumber, tostring, type =
    ipairs, pairs, pcall, rawget, tonumber, tostring, type
local floor, max, min = math.floor, math.max, math.min

local UI = ns.UI
local ICON = "Interface\\AddOns\\BayzUI-Bags\\Media\\Icon"
local languageNames = {
    koKR = "한국어", enUS = "English", deDE = "Deutsch", frFR = "Français",
    esES = "Español", ruRU = "Русский", zhCN = "简体中文", zhTW = "繁體中文",
}

local function tr(ko, en)
    return ns.Lang(ko, en)
end

local function languageName(value)
    return languageNames[value] or tr("자동 (게임 언어)", "Auto (game language)")
end

local settingsWin
local draftCatName, draftCatQuery = "", ""

function ns.UpdateOptions()
    if settingsWin then settingsWin:Refresh() end
    if ns.RefreshBlizzardPanel then ns.RefreshBlizzardPanel() end
end

function ns.SetLanguage(value)
    local valid = false
    for _, language in ipairs(ns.languages) do
        if value == language then valid = true; break end
    end
    if not valid then return end
    ns.cfg.language = value
    ns.PriceCatalog.current = nil
    if ns.menu then ns.menu:Hide() end
    if ns.characterCombo then ns.characterCombo:Hide() end
    if ns.MailHelper then ns.MailHelper.RefreshUI() end
    ns.UpdateOptions()
    ns.Refresh()
end

function ns.ShowDonate()
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.OpenDonate) == "function" then
        lib.OpenDonate({ icon = ICON, text = tr })
    end
end

local function ensureWindow()
    if settingsWin then return settingsWin end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) ~= "table" or type(lib.New) ~= "function" then return nil end

    local function toggleRow(key, ko, en, tipKo, tipEn, after)
        return {
            kind = "toggle",
            key = key,
            text = { ko, en },
            tip = tipKo and { tipKo, tipEn or tipKo } or nil,
            get = function() return ns.cfg[key] and true or false end,
            set = function(on)
                ns.cfg[key] = on and true or false
                if after then after(on) end
                ns.Refresh()
                ns.UpdateOptions()
            end,
        }
    end

    local langOptions = function()
        local out = {}
        for i, code in ipairs(ns.languages or {}) do
            out[i] = { value = code, text = languageName(code) }
        end
        return out
    end

    settingsWin = lib.New({
        name = "BayzUIBagsOptions",
        title = "BayzUI - Bags",
        subtitle = function() return ns.T("settings") .. " · " .. ns.Text("subtitle") end,
        icon = ICON,
        accent = UI.Theme.accent,
        text = tr,
        place = function() return ns.cfg and ns.cfg.optionsPoint end,
        onMove = function(p, rp, x, y)
            if ns.cfg then ns.cfg.optionsPoint = { p, rp, x, y } end
        end,
        onShow = function(w)
            ns.options = w:Frame()
            if draftCatQuery == "" and ns.window and ns.window.search then
                draftCatQuery = ns.window.search:GetText() or ""
            end
        end,
        tabs = {
            {
                key = "general",
                text = { "일반·보기", "General & View" },
                sections = {
                    {
                        column = 1,
                        text = { "일반·상인", "General & Merchant" },
                        rows = {
                            { kind = "choice", key = "language", list = true, text = { "언어", "Language" },
                                options = langOptions,
                                get = function() return ns.cfg.language end,
                                set = function(v) ns.SetLanguage(v) end },
                            toggleRow("replace", "기본 가방 대체", "Replace default bags",
                                "B 키와 가방 버튼이 기본 가방 대신 이 창을 엽니다. 바로 적용됩니다.",
                                "B and the bag buttons open this window instead of the default bags. Applies immediately.",
                                function() if ns.ApplyBagReplacement then ns.ApplyBagReplacement() end end),
                            toggleRow("autoSellJunk", "회색 잡템 자동 판매", "Auto-sell grey junk",
                                "상점 창을 열면 가방의 회색(하급) 잡템을 모두 팔고 받은 금액을 알려 줍니다. Shift를 누른 채 상점을 열면 건너뜁니다.",
                                "Sells every grey item in your bags when a merchant opens and reports the gold. Hold Shift while opening the merchant to skip."),
                            toggleRow("autoRepair", "장비 자동 수리", "Auto-repair gear",
                                "수리할 수 있는 상인을 열면 착용·가방의 모든 장비를 수리합니다. Shift를 누른 채 상점을 열면 건너뜁니다.",
                                "Repairs all worn and carried gear at a merchant who can repair. Hold Shift while opening the merchant to skip."),
                            toggleRow("moneyLog", "돈 출입 채팅 알림", "Money changes in chat",
                                "돈이 들어오거나 나갈 때마다 금액과 이유를 채팅창에 씁니다.",
                                "Prints every money change with what it was for."),
                            toggleRow("tradeWhisper", "거래 내역 귓속말", "Whisper trade summary",
                                "다른 플레이어와 거래를 마치면 주고받은 물건과 금액을 상대에게 귓속말로 보냅니다.",
                                "After a trade with another player, whispers them what was given and received."),
                            toggleRow("mailHelper", "우편함 편의 (모두 받기 · 부캐 선택)", "Mailbox helper (Open all & alt list)",
                                "우편함에서 대금 청구(COD)를 제외한 모든 우편을 한 번에 받고, 보낼 때 같은 서버·진영 부캐를 클릭으로 선택할 수 있습니다.",
                                "Adds an Open All button (safely skipping COD mail) and a one-click alt recipient picker to the mailbox.",
                                function() if ns.MailHelper then ns.MailHelper.RefreshUI() end end),
                            toggleRow("autoRestock", "상인 소모품·재료 목표 수량 자동 보충", "Merchant auto-restock (consumables & reagents)",
                                "상인 창을 열면 지정한 목표 수량까지 부족한 소모품·재료를 자동 구매합니다. Shift를 누른 채 열면 건너뜁니다.",
                                "Automatically buys missing configured consumables and reagents up to target quantities when opening a vendor. Hold Shift to skip.",
                                function() if ns.AutoRestock then ns.AutoRestock.RefreshUI() end end),
                            toggleRow("quickJunkBar", "최저가 잡템 빠른 삭제 바", "Low-space quick-junk bar",
                                "가방 빈 칸이 기준 이하로 줄면 가장 싼 잡템을 띄워 Ctrl+클릭으로 바로 파괴할 수 있습니다. 휠클릭으로 영구 제외합니다.",
                                "Shows cheapest junk stacks when free bag slots run low. Ctrl+Click destroys; Middle-Click excludes.",
                                function() if ns.QuickJunk then ns.QuickJunk.Refresh() end end),
                            { kind = "number", key = "quickJunkThreshold",
                                text = { "빠른 삭제 표시 빈 칸 기준", "Quick-junk free-slot threshold" },
                                min = 1, max = 30, step = 1, bigStep = 5,
                                get = function() return ns.cfg.quickJunkThreshold or 5 end,
                                set = function(v)
                                    ns.cfg.quickJunkThreshold = v
                                    if ns.QuickJunk then ns.QuickJunk.Refresh() end
                                end },
                            { kind = "number", key = "goldDailyGoal",
                                text = { "일일 골드 목표 (골드)", "Daily gold target (g)" },
                                tip = { "0으로 두면 목표를 표시하지 않습니다.", "Set to 0 to hide the daily goal." },
                                min = 0, max = 5000, step = 10, bigStep = 100,
                                format = function(v) return v > 0 and (tostring(v) .. "g") or tr("끔", "Off") end,
                                get = function() return ns.cfg.goldDailyGoal or 0 end,
                                set = function(v) ns.cfg.goldDailyGoal = v end },
                            { kind = "action", key = "openLedger", tone = "steel",
                                text = { "골드 원장 · 거래 내역", "Gold Ledger & Trade Log" },
                                run = function() if ns.OpenLedgerWindow then ns.OpenLedgerWindow() end end },
                            { kind = "action", key = "clearQuickJunkEx", tone = "red",
                                text = { "빠른 삭제 제외 목록 초기화", "Reset quick-junk exclusions" },
                                run = function() if ns.QuickJunk then ns.QuickJunk.ClearExclusions() end end },
                        },
                    },
                    {
                        column = 2,
                        text = { "보기·아이콘 표시", "View & Item Icons" },
                        rows = {
                            { kind = "choice", key = "view", text = { "보기 방식", "View mode" },
                                options = function()
                                    return {
                                        { value = "sections", text = ns.T("sections") },
                                        { value = "grid", text = ns.T("grid") },
                                        { value = "list", text = ns.T("list") },
                                    }
                                end,
                                get = function() return ns.cfg.view end,
                                set = function(v) ns.cfg.view = v; ns.Refresh(); ns.UpdateOptions() end },
                            { kind = "choice", key = "itemSort", text = { "아이템 정렬", "Item sorting" },
                                options = function()
                                    return {
                                        { value = "quality", text = ns.T("quality") },
                                        { value = "name", text = ns.T("name") },
                                    }
                                end,
                                get = function() return ns.cfg.itemSort end,
                                set = function(v) ns.cfg.itemSort = v; ns.Refresh(); ns.UpdateOptions() end },
                            toggleRow("labels", "아이템 용도", "Purpose labels"),
                            toggleRow("itemLevel", "장비 레벨", "Equipment levels"),
                            toggleRow("ahProfitBadge", "경매장 고가 배지 (상점가 2배 이상)", "AH profit badge (≥ 2× vendor)",
                                "비귀속(BoE)·거래 가능 아이템의 저장된 경매장 시세가 상점 판매가의 2배 이상이면 작은 금화 배지를 표시합니다.",
                                "Shows a compact gold coin badge on unbound BoE and trade items whose cached auction price is at least twice the vendor sell price."),
                            toggleRow("questDoneMark", "다 쓴 퀘스트 아이템 표시", "Mark finished quest items",
                                "이 아이템이 필요한 퀘스트를 모두 끝냈으면 아이콘에 초록색 체크를 붙입니다. 확실한 것만 표시하며, 자동으로 버리거나 팔지 않습니다.",
                                "Puts a green check on a quest item once every quest that needs it is done. Only certain ones are marked; nothing is deleted or sold for you."),
                            toggleRow("emptySlots", "빈 가방 분류 표시", "Empty bags by type",
                                "비어 있는 칸을 일반·재료·전문 가방별로 분류해 '빈 가방' 섹션에 따로 표시합니다.",
                                "Shows free slots separately in a categorized Empty Bags section (general, reagent, and specialty bags)."),
                            toggleRow("newSection", "새 아이템 분류", "New item category"),
                        },
                    },
                },
            },
            {
                key = "layout",
                text = { "배치·분류", "Layout & Categories" },
                sections = {
                    {
                        column = 1,
                        text = { "창 크기와 배치", "Size & Layout" },
                        rows = {
                            { kind = "number", key = "columns", text = { "줄당 칸 수 (전체)", "Items per row (total)" },
                                min = 6, max = 20, step = 1, bigStep = 2,
                                get = function() return ns.cfg.columns end,
                                format = function(v)
                                    if ns.cfg.view == "sections" and ns.BagLayout then
                                        local counts = ns.BagLayout().columns
                                        if type(counts) == "table" then
                                            return tostring(v) .. " (" .. table.concat(counts, "+") .. ")"
                                        end
                                    end
                                    return tostring(v)
                                end,
                                set = function(v) ns.cfg.columns = v; ns.Refresh(); ns.UpdateOptions() end },
                            { kind = "number", key = "sectionColumns", text = { "분류 열 수", "Category columns" },
                                min = 1, max = 3, step = 1,
                                get = function() return ns.cfg.sectionColumns end,
                                set = function(v) ns.cfg.sectionColumns = v; ns.Refresh(); ns.UpdateOptions() end },
                            { kind = "number", key = "size", text = { "아이콘 크기", "Icon size" },
                                min = 28, max = 56, step = 2, bigStep = 4,
                                get = function() return ns.cfg.size end,
                                set = function(v) ns.cfg.size = v; ns.Refresh(); ns.UpdateOptions() end },
                            { kind = "number", key = "scale", text = { "창 크기", "Window scale" },
                                min = 0.65, max = 1.4, step = 0.05, bigStep = 0.1,
                                get = function() return ns.cfg.scale end,
                                format = function(v) return floor(v * 100 + 0.5) .. "%" end,
                                set = function(v) ns.cfg.scale = v; ns.Refresh(); ns.UpdateOptions() end },
                            { kind = "number", key = "opacity", text = { "불투명도", "Opacity" },
                                min = 0.4, max = 1.0, step = 0.05, bigStep = 0.1,
                                get = function() return ns.cfg.opacity end,
                                format = function(v) return floor(v * 100 + 0.5) .. "%" end,
                                set = function(v) ns.cfg.opacity = v; ns.Refresh(); ns.UpdateOptions() end },
                        },
                    },
                    {
                        column = 2,
                        text = { "사용자 분류 관리", "Custom Categories" },
                        rows = {
                            { kind = "edit", key = "catName", text = { "분류 이름", "Category name" },
                                placeholder = { "예: 화염 저항", "e.g. Fire Resist" }, maxLetters = 40,
                                get = function() return draftCatName end,
                                set = function(v) draftCatName = v end },
                            { kind = "edit", key = "catQuery", text = { "검색식", "Search expression" },
                                placeholder = { "비우면 드래그로 지정", "Empty = assign by drag" }, maxLetters = 120,
                                get = function() return draftCatQuery end,
                                set = function(v) draftCatQuery = v end },
                            { kind = "action", key = "addCat", tone = "green", text = { "사용자 분류 추가", "Add Custom Category" },
                                tip = { "검색식을 비우면 아이템을 끌어 놓아 지정합니다.", "Leave the query empty to assign items by dragging." },
                                run = function(w)
                                    local id, err = ns.AddCategory(draftCatName, draftCatQuery)
                                    if id then
                                        draftCatName, draftCatQuery = "", ""
                                        if w then w:Notice(tr("새 분류를 추가했습니다.", "Added custom category.")) end
                                    elseif err then
                                        ns.Print(err)
                                        if w then w:Notice(err) end
                                    end
                                end },
                            { kind = "action", key = "restoreCats", text = { "숨김·꺼진 분류 복원", "Restore Categories" },
                                run = function()
                                    for _, category in pairs(ns.cfg.categories) do
                                        category.hidden, category.disabled = nil, nil
                                    end
                                    ns.Refresh()
                                end },
                        },
                    },
                },
            },
            {
                key = "auction",
                text = { "경매장·관리", "Auction & Support" },
                sections = {
                    {
                        column = 1,
                        text = { "경매장·아이템 잠금", "Auction House & Item Lock" },
                        rows = {
                            toggleRow("ahSell", "판매 도우미 (Alt+클릭)", "Sell helper (Alt+click)",
                                "경매장이 열려 있을 때 가방 아이템을 Alt+클릭하면 경매장 판매 창에 올리고 현재 최저가보다 조금 낮은 가격을 채웁니다.",
                                "With the auction house open, Alt+click a bag item to place it in the sell frame just under the current lowest price."),
                            toggleRow("ahBuyPanel", "경매장 옆 구매 창", "Buy panel next to the auction house",
                                "경매장을 열면 옆에 검색·구매 창을 엽니다. 가방 아이템 Alt+오른쪽 클릭, 시세 탭 오른쪽 클릭으로 검색합니다.",
                                "Opens a search and buy panel beside the auction house.",
                                function() if ns.AuctionTrade and ns.AuctionTrade.ApplyOptions then ns.AuctionTrade.ApplyOptions() end end),
                            toggleRow("tooltipTrend", "툴팁에 시세 추세", "Price trend on tooltips",
                                "아이템 툴팁에 최근 시세와 7일 평균 대비 변화(▲/▼)를 한 줄로 보여 줍니다.",
                                "Shows the latest price and its change against the 7-day average (▲/▼) in one tooltip line."),
                            { kind = "choice", key = "ahUndercutMode", text = { "가격 낮추기 기준", "Undercut mode" },
                                options = {
                                    { value = "percent", text = "%" },
                                    { value = "copper", text = { "동 (Copper)", "Copper" } },
                                },
                                get = function() return ns.cfg.ahUndercutMode or "percent" end,
                                set = function(v) ns.cfg.ahUndercutMode = v; ns.UpdateOptions() end },
                            { kind = "edit", key = "ahUndercutAmount", text = { "가격 낮추기 값", "Undercut amount" },
                                get = function()
                                    return tostring(ns.cfg.ahUndercutMode == "percent" and ns.cfg.ahUndercutPercent or ns.cfg.ahUndercutCopper)
                                end,
                                set = function(raw)
                                    local v = tonumber(raw)
                                    if v and v == v then
                                        if ns.cfg.ahUndercutMode == "percent" then
                                            ns.cfg.ahUndercutPercent = max(0, min(50, floor(v * 10 + 0.5) / 10))
                                        else
                                            ns.cfg.ahUndercutCopper = max(0, min(10000000, floor(v)))
                                        end
                                    end
                                end },
                            { kind = "number", key = "historyDays", text = { "시세 기록 보관 (일)", "Keep price history (days)" },
                                min = 30, max = 120, step = 10, bigStep = 30,
                                get = function() return ns.cfg.historyDays or 60 end,
                                set = function(v) ns.cfg.historyDays = v; ns.UpdateOptions() end },
                            toggleRow("itemLock", "아이템 잠금 사용", "Use item lock",
                                "잠근 아이템은 회색 잡템 자동 판매, 분류 이동, 경매장 판매 도우미에서 빠집니다.",
                                "Locked items are skipped by auto-selling junk, category moves and the auction sell helper."),
                            toggleRow("autoLockWishlist", "위시리스트 아이템 자동 잠금", "Auto-lock wishlisted items",
                                "위시리스트에 등록된 장비를 획득하거나 보유하면 자동으로 잠가 실수로 판매·마력 추출되는 것을 막습니다.",
                                "Automatically locks newly looted or owned wishlisted gear so it cannot be accidentally vendored or disenchanted.",
                                function(on) if on and ns.Locks and ns.Locks.SyncWishlist then ns.Locks.SyncWishlist(true) end end),
                        },
                    },
                    {
                        column = 2,
                        text = { "잠금 해제·초기화·후원", "Locks, Reset & Support" },
                        rows = {
                            { kind = "note", key = "clickHelp", lines = 3, text = {
                                "• Ctrl+Alt+클릭: 캐릭터 잠금  |  우클릭: 계정 잠금\n• 경매장 Alt+클릭: 판매 등록  |  우클릭: 구매 검색\n• 시세 탭 클릭: 그래프  |  우클릭: 경매장 찾기",
                                "• Ctrl+Alt+Click: Lock (char)  |  Right-Click: Lock (account)\n• AH Alt+Click: Sell  |  Right-Click: Buy search\n• Price tab Click: Graph  |  Right-Click: Search AH",
                            } },
                            { kind = "action", key = "unlockAll",
                                text = function()
                                    return tr("모든 잠금 해제", "Unlock all") .. " (" .. tostring(ns.Locks and ns.Locks.Count() or 0) .. ")"
                                end,
                                run = function()
                                    if ns.Locks and ns.Locks.ClearAll then ns.Locks.ClearAll() end
                                    ns.Refresh()
                                end },
                            { kind = "action", key = "resetPos", tone = "steel", text = { "창 위치 초기화", "Reset Window Position" },
                                run = function(w)
                                    if ns.LayoutLocked and ns.LayoutLocked() then ns.Print(ns.Text("combat")); return end
                                    ns.cfg.growUp = false
                                    ns.cfg.optionsPoint = nil
                                    if ns.window then
                                        ns.window:ClearAllPoints()
                                        if ns.cfg.firstLayout then
                                            ns.FirstLayout(ns.cfg)
                                            local p = ns.cfg.position
                                            ns.window:SetPoint(p[1], UIParent, p[2], p[3], p[4])
                                        else
                                            ns.window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -100)
                                        end
                                        if ns.ResizeWindow then ns.ResizeWindow(ns.window:GetWidth(), ns.window:GetHeight()) end
                                    end
                                    if ns.AuctionTrade and ns.AuctionTrade.ResetPosition then ns.AuctionTrade.ResetPosition() end
                                    if w then w:ResetPlace() end
                                end },
                            { kind = "donate", key = "donate" },
                        },
                    },
                },
            },
        },
    })
    return settingsWin
end

function ns.OpenOptions()
    local w = ensureWindow()
    if w then
        local f = w:Open()
        ns.options = f
        return f
    end
end

function ns.ToggleOptions()
    local w = ensureWindow()
    if w then
        w:Toggle()
        ns.options = w:Frame()
    end
end
