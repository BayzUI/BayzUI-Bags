local _, ns = ...
local type, pairs, ipairs, pcall, rawget, tonumber, tostring = type, pairs, ipairs, pcall, rawget, tonumber, tostring
local math_floor, math_min, math_max = math.floor, math.min, math.max

local MailHelper = {}
ns.MailHelper = MailHelper

local STEP_INTERVAL = 0.22
local MAX_STALLS = 6
local MAX_MAILS = 200
local MAX_ATTACH = 12
local MAX_ALT_ROWS = 12

local running = false
local session = nil
local openAllBtn = nil
local altBtn = nil
local altMenu = nil

local function isSecret(v)
    return type(issecretvalue) == "function" and issecretvalue(v) == true
end

local function safeNum(v)
    if v == nil or isSecret(v) then return nil end
    local n = tonumber(v)
    if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
    return n
end

local function safeStr(v)
    if isSecret(v) or type(v) ~= "string" or v == "" then return nil end
    return v
end

local function safeBool(v)
    if isSecret(v) then return false end
    return v == true
end

local function inCombat()
    if ns.API and type(ns.API.InCombat) == "function" then
        return ns.API.InCombat() == true
    end
    local fn = rawget(_G, "InCombatLockdown")
    return type(fn) == "function" and fn() == true
end

local function after(delay, fn)
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        timer.After(delay, fn)
    else
        fn()
    end
end

local function freeBagSlots()
    local cCont = rawget(_G, "C_Container")
    local fn = (type(cCont) == "table" and cCont.GetContainerNumFreeSlots) or rawget(_G, "GetContainerNumFreeSlots")
    if type(fn) ~= "function" then return 1 end
    local maxBag = safeNum(rawget(_G, "NUM_BAG_SLOTS")) or 4
    local total = 0
    for bag = 0, maxBag do
        local ok, free, family = pcall(fn, bag)
        local nFree = ok and safeNum(free) or 0
        local nFam = ok and safeNum(family) or 0
        if nFree > 0 and nFam == 0 then
            total = total + nFree
        end
    end
    return total
end

local function mailOpen()
    if ns.state and ns.state.mail then return true end
    local mf = rawget(_G, "MailFrame")
    if mf and type(mf.IsShown) == "function" then
        local ok, shown = pcall(mf.IsShown, mf)
        return ok and safeBool(shown)
    end
    return false
end

local function enabled()
    return not ns.cfg or ns.cfg.mailHelper ~= false
end

local function hasAttachFlag(v)
    if v == nil or isSecret(v) then return false end
    if type(v) == "number" then return v > 0 end
    return v == true
end

-- skip: how many item mails, counted from the oldest, the game would not hand over in this run
function MailHelper.CollectablePlan(skip)
    skip = skip or 0
    local plan = {
        totalMails = 0,
        codSkipped = 0,
        gmSkipped = 0,
        totalMoney = 0,
        itemMails = 0,
        nextAction = nil,
    }
    local numFn = rawget(_G, "GetInboxNumItems")
    local headFn = rawget(_G, "GetInboxHeaderInfo")
    if type(numFn) ~= "function" or type(headFn) ~= "function" then return plan end
    local okN, rawCount = pcall(numFn)
    local count = okN and safeNum(rawCount) or 0
    if count <= 0 then return plan end
    local limit = math_min(math_floor(count), MAX_MAILS)
    local free = freeBagSlots()
    local pendingMoneyAction, pendingItemAction

    for i = limit, 1, -1 do
        local okH, _, _, _, _, moneyRaw, codRaw, _, hasItemRaw, _, _, _, _, isGMRaw = pcall(headFn, i)
        if okH then
            local cod = safeNum(codRaw) or 0
            local isGM = safeBool(isGMRaw)
            if cod > 0 then
                plan.codSkipped = plan.codSkipped + 1
            elseif isGM then
                plan.gmSkipped = plan.gmSkipped + 1
            else
                local money = safeNum(moneyRaw) or 0
                local hasItem = hasAttachFlag(hasItemRaw)
                if money > 0 or hasItem then
                    plan.totalMails = plan.totalMails + 1
                    if money > 0 then
                        plan.totalMoney = plan.totalMoney + money
                        if not pendingMoneyAction then
                            pendingMoneyAction = { index = i, kind = "money", money = money }
                        end
                    end
                    if hasItem then
                        plan.itemMails = plan.itemMails + 1
                        if not pendingItemAction and plan.itemMails > skip then
                            pendingItemAction = { index = i, kind = "item" }
                        end
                    end
                end
            end
        end
    end

    if pendingMoneyAction then
        plan.nextAction = pendingMoneyAction
    elseif pendingItemAction and free > 0 then
        plan.nextAction = pendingItemAction
    end
    return plan
end

local function trim(s)
    if type(s) ~= "string" then return "" end
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function serverIdOf(guid)
    local g = safeStr(guid)
    return g and g:match("^Player%-(%d+)%-") or nil
end

local function extractNameAndRealm(key, char)
    local rawKey = safeStr(key) or ""
    local head, tail = rawKey:match("^(.-)%s*%-%s*(.*)$")
    local name = trim(head or rawKey)
    local realm = (type(char) == "table" and safeStr(trim(char.realm or ""))) or safeStr(trim(tail or "")) or ""
    return name, realm
end

function MailHelper.AltRecipients()
    local out = {}
    local chars = ns.db and ns.db.characters
    if type(chars) ~= "table" then return out end
    local myRealm = safeStr(trim(ns.realm or "")) or ""
    local myKey = safeStr(ns.player) or ""
    local myName = extractNameAndRealm(myKey, chars[myKey])
    local myServer = (type(chars[myKey]) == "table" and serverIdOf(chars[myKey].guid)) or nil
    if not myServer then
        local guidFn = rawget(_G, "UnitGUID")
        if type(guidFn) == "function" then
            local okG, g = pcall(guidFn, "player")
            if okG then myServer = serverIdOf(g) end
        end
    end
    local factionFn = rawget(_G, "UnitFactionGroup")
    local myFaction
    if type(factionFn) == "function" then
        local okF, f = pcall(factionFn, "player")
        if okF then myFaction = safeStr(f) end
    end
    if not myFaction and type(chars[myKey]) == "table" then
        myFaction = safeStr(chars[myKey].faction)
    end

    local seenNames = {}
    for key, char in pairs(chars) do
        if type(key) == "string" and key ~= myKey and type(char) == "table" then
            local name, realm = extractNameAndRealm(key, char)
            local charFaction = safeStr(char.faction)
            local charServer = serverIdOf(char.guid)
            local realmOk = (myRealm == "" or realm == "" or realm == myRealm)
            local serverOk = (not myServer or not charServer or charServer == myServer)
            local factionOk = (not myFaction or not charFaction or charFaction == myFaction)
            if name ~= "" and name ~= myName and realmOk and serverOk and factionOk and not seenNames[name] then
                seenNames[name] = true
                out[#out + 1] = {
                    key = key,
                    name = name,
                    class = safeStr(char.class),
                    money = safeNum(char.money) or 0,
                    seen = safeNum(char.seen) or 0,
                }
            end
        end
    end

    table.sort(out, function(a, b)
        if a == b then return false end
        if a.name ~= b.name then return a.name < b.name end
        return a.key < b.key
    end)
    return out
end

local function takeOneItem(mailIndex)
    local autoLoot = rawget(_G, "AutoLootMailItem")
    if type(autoLoot) == "function" then
        local ok = pcall(autoLoot, mailIndex)
        if ok then return true end
    end
    local getItem = rawget(_G, "GetInboxItem")
    local takeItem = rawget(_G, "TakeInboxItem")
    if type(takeItem) ~= "function" then return false end
    local maxAtt = safeNum(rawget(_G, "ATTACHMENTS_MAX_RECEIVE")) or MAX_ATTACH
    if type(getItem) == "function" then
        for att = 1, maxAtt do
            local okI, name = pcall(getItem, mailIndex, att)
            if okI and name ~= nil and not isSecret(name) then
                return pcall(takeItem, mailIndex, att)
            end
        end
        return false
    end
    return pcall(takeItem, mailIndex, 1)
end

local function updateOpenAllButton()
    if not openAllBtn then return end
    if not enabled() or not mailOpen() then
        if openAllBtn.SetDockedShown then openAllBtn:SetDockedShown(false) else openAllBtn:Hide() end
        return
    end
    if openAllBtn.SetDockedShown then openAllBtn:SetDockedShown(true) else openAllBtn:Show() end
    local plan = MailHelper.CollectablePlan()
    openAllBtn._plan = plan
    if running then
        if openAllBtn.SetLabelText then openAllBtn:SetLabelText(ns.T("stop")) else openAllBtn.text:SetText(ns.T("stop")) end
        if openAllBtn.SetActionEnabled then openAllBtn:SetActionEnabled(true)
        elseif ns.UI and ns.UI.Primary then ns.UI.Primary(openAllBtn, true) end
    else
        local label = ns.Text("mailOpenAll")
        if plan.totalMails > 0 then
            label = label .. " (" .. tostring(plan.totalMails) .. ")"
        end
        if openAllBtn.SetLabelText then openAllBtn:SetLabelText(label) else openAllBtn.text:SetText(label) end
        if openAllBtn.SetActionEnabled then openAllBtn:SetActionEnabled(plan.totalMails > 0)
        elseif ns.UI and ns.UI.Primary then ns.UI.Primary(openAllBtn, plan.totalMails > 0) end
    end
end

local function printSummary(st, reason)
    if not st or not ns.Print then return end
    local moneyFn = rawget(_G, "GetMoney")
    local curMoney = (type(moneyFn) == "function" and safeNum(moneyFn())) or st.startMoney
    local gained = math_max(0, (curMoney or 0) - (st.startMoney or 0))
    if gained == 0 and st.moneyTaken > 0 then gained = st.moneyTaken end

    if reason == "combat" then
        ns.Print(ns.Text("combat"))
    elseif reason == "bagsFull" then
        ns.Print(ns.Text("mailBagsFull"))
    end

    if gained > 0 or st.itemsTaken > 0 then
        local moneyStr = ns.Money and ns.Money(gained) or tostring(gained)
        ns.Print(ns.Text("mailOpenDone"):format(st.itemsTaken, moneyStr))
    elseif reason == "done" and st.codSkipped > 0 then
        ns.Print(ns.Text("mailCodSkipped"):format(st.codSkipped))
    end
    if (gained > 0 or st.itemsTaken > 0) and st.codSkipped > 0 then
        ns.Print(ns.Text("mailCodSkipped"):format(st.codSkipped))
    end
    if st.stuck > 0 then ns.Print(ns.Text("mailStuck"):format(st.stuck)) end
end

function MailHelper.IsRunning()
    return running
end

function MailHelper.StopOpenAll(reason)
    if not running then
        updateOpenAllButton()
        return
    end
    local st = session
    running = false
    session = nil
    if reason and reason ~= "silent" then
        printSummary(st, reason)
    end
    if ns.ScanMail then pcall(ns.ScanMail) end
    updateOpenAllButton()
end

local stepOpenAll
stepOpenAll = function()
    if not running or not session then return end
    local st = session
    if not mailOpen() then
        MailHelper.StopOpenAll("closed")
        return
    end
    if inCombat() then
        MailHelper.StopOpenAll("combat")
        return
    end

    local plan = MailHelper.CollectablePlan(st.stuck)
    if plan.codSkipped > st.codSkipped then
        st.codSkipped = plan.codSkipped
    end

    local act = plan.nextAction
    if not act then
        st.stuck = math_min(st.stuck, plan.itemMails) -- one that came late after all
        if plan.itemMails > st.stuck and freeBagSlots() <= 0 then
            MailHelper.StopOpenAll("bagsFull")
        else
            MailHelper.StopOpenAll("done")
        end
        return
    end

    local sig = tostring(plan.totalMails) .. ":" .. tostring(act.index) .. ":" .. act.kind .. ":"
        .. tostring(plan.totalMoney) .. ":" .. tostring(plan.itemMails)
    if sig == st.lastSig then
        st.stalls = st.stalls + 1
        if st.stalls >= MAX_STALLS then
            if act.kind ~= "item" then
                MailHelper.StopOpenAll("stalled")
                return
            end
            -- This one cannot be taken (a unique item already carried, for example): leave it and go on with the rest.
            st.stuck = st.stuck + 1
            st.itemsTaken = math_max(0, st.itemsTaken - st.sigTaken)
            st.lastSig = nil
            stepOpenAll()
            return
        end
    else
        st.lastSig = sig
        st.stalls = 0
        st.sigTaken = 0
    end

    if act.kind == "money" then
        local takeMoney = rawget(_G, "TakeInboxMoney")
        if type(takeMoney) == "function" then
            local ok = pcall(takeMoney, act.index)
            if ok and st.stalls == 0 then                   -- asked again while the server is slow: the same money
                st.moneyTaken = st.moneyTaken + (act.money or 0)
            end
        end
    else
        if takeOneItem(act.index) and st.sigTaken == 0 then -- asked again: still the same mail
            st.itemsTaken = st.itemsTaken + 1
            st.sigTaken = 1
        end
    end

    updateOpenAllButton()
    after(STEP_INTERVAL, function()
        if running and session == st then
            stepOpenAll()
        end
    end)
end

function MailHelper.StartOpenAll()
    if running then
        MailHelper.StopOpenAll("stopped")
        return false
    end
    if not enabled() then return false end
    if inCombat() then
        if ns.Print then ns.Print(ns.Text("combat")) end
        return false
    end
    if not mailOpen() then return false end

    local plan = MailHelper.CollectablePlan()
    if not plan.nextAction then
        if plan.itemMails > 0 and freeBagSlots() <= 0 then
            if ns.Print then ns.Print(ns.Text("mailBagsFull")) end
        elseif plan.codSkipped > 0 then
            if ns.Print then ns.Print(ns.Text("mailCodSkipped"):format(plan.codSkipped)) end
        elseif ns.Print then
            ns.Print(ns.Text("mailNothing"))
        end
        updateOpenAllButton()
        return false
    end

    local moneyFn = rawget(_G, "GetMoney")
    local startMoney = (type(moneyFn) == "function" and safeNum(moneyFn())) or 0
    running = true
    session = {
        startMoney = startMoney,
        moneyTaken = 0,
        itemsTaken = 0,
        codSkipped = plan.codSkipped,
        stalls = 0,
        lastSig = nil,
        sigTaken = 0,
        stuck = 0,
    }
    updateOpenAllButton()
    stepOpenAll()
    return true
end

local CLASS_FALLBACK = {
    WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, HUNTER = { 0.67, 0.83, 0.45 },
    ROGUE = { 1.00, 0.96, 0.41 }, PRIEST = { 1.00, 1.00, 1.00 }, SHAMAN = { 0.00, 0.44, 0.87 },
    MAGE = { 0.25, 0.78, 0.92 }, WARLOCK = { 0.53, 0.53, 0.93 }, DRUID = { 1.00, 0.49, 0.04 },
}

local function classRGB(classToken)
    local cClass = rawget(_G, "C_ClassColor")
    if classToken and type(cClass) == "table" and type(cClass.GetClassColor) == "function" then
        local ok, c = pcall(cClass.GetClassColor, classToken)
        if ok and type(c) == "table" and safeNum(c.r) and safeNum(c.g) and safeNum(c.b) then
            return c.r, c.g, c.b
        end
    end
    local colors = rawget(_G, "RAID_CLASS_COLORS")
    local c = classToken and type(colors) == "table" and colors[classToken]
    if type(c) == "table" and safeNum(c.r) and safeNum(c.g) and safeNum(c.b) then
        return c.r, c.g, c.b
    end
    local fb = classToken and CLASS_FALLBACK[classToken]
    if fb then return fb[1], fb[2], fb[3] end
    return ns.UI.Theme.text[1], ns.UI.Theme.text[2], ns.UI.Theme.text[3]
end

local function hideAltMenu()
    if altMenu and altMenu.Hide then altMenu:Hide() end
end

local function fillRecipient(name)
    local box = rawget(_G, "SendMailNameEditBox")
    if box and type(box.SetText) == "function" then
        pcall(box.SetText, box, name)
        if type(box.ClearFocus) == "function" then pcall(box.ClearFocus, box) end
        local canSend = rawget(_G, "SendMailFrame_CanSend")
        if type(canSend) == "function" then pcall(canSend) end
    end
    hideAltMenu()
end

local function toggleAltMenu(anchor)
    local UI = ns.UI
    if not UI or not anchor then return end
    if altMenu and altMenu:IsShown() then
        altMenu:Hide()
        return
    end
    local alts = MailHelper.AltRecipients()
    if not altMenu then
        altMenu = UI.Frame("Frame", "BayzUIBagsMailAltMenu", UIParent)
        altMenu:SetFrameStrata("DIALOG")
        altMenu:SetClampedToScreen(true)
        altMenu:EnableMouse(true)
        UI.Surface(altMenu)
        if ns.Skin and ns.Skin.Window then ns.Skin.Window(altMenu) end
        altMenu.rows = {}
        altMenu.empty = UI.Label(altMenu, "", 11)
        altMenu.empty:SetPoint("CENTER", 0, 0)
        altMenu.empty:SetTextColor(unpack(UI.Theme.muted))
        pcall(altMenu.RegisterEvent, altMenu, "GLOBAL_MOUSE_DOWN")
        altMenu:SetScript("OnEvent", function(self)
            if not self:IsShown() or type(MouseIsOver) ~= "function" then return end
            if self.openedAt and type(GetTime) == "function" and (GetTime() - self.openedAt) < 0.05 then return end
            if MouseIsOver(self) or (altBtn and MouseIsOver(altBtn)) then return end
            self:Hide()
        end)
        if UI.AddSpecialFrame then UI.AddSpecialFrame("BayzUIBagsMailAltMenu") end
    end

    local shown = math_min(#alts, MAX_ALT_ROWS)
    local rowH = 22
    local width = 200
    local height = shown > 0 and (shown * rowH + 10) or 36
    altMenu:SetSize(width, height)
    altMenu:ClearAllPoints()
    altMenu:SetPoint("TOPRIGHT", anchor.holder or anchor, "BOTTOMRIGHT", 0, -2)

    for i = 1, shown do
        local alt = alts[i]
        local row = altMenu.rows[i]
        if not row then
            row = UI.Button(altMenu, "", width - 10, nil)
            row:SetHeight(rowH - 2)
            row.text:ClearAllPoints()
            row.text:SetPoint("LEFT", 8, 0)
            row.text:SetWidth(width - 76)
            row.text:SetJustifyH("LEFT")
            row.gold = UI.Label(row, "", 10)
            row.gold:SetPoint("RIGHT", -6, 0)
            row.gold:SetJustifyH("RIGHT")
            row.gold:SetTextColor(unpack(UI.Theme.muted))
            row:HookScript("OnLeave", function(self)
                if self._classRGB then
                    self.text:SetTextColor(self._classRGB[1], self._classRGB[2], self._classRGB[3], 1)
                end
            end)
            altMenu.rows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 5, -5 - (i - 1) * rowH)
        local r, g, b = classRGB(alt.class)
        row._classRGB = { r, g, b }
        local hasGold = alt.money > 0
        row.text:SetWidth(hasGold and (width - 78) or (width - 16))
        row.text:SetText(alt.name)
        row.text:SetTextColor(r, g, b, 1)
        row.gold:SetText(hasGold and (ns.Money and ns.Money(alt.money) or "") or "")
        row:SetScript("OnClick", function() fillRecipient(alt.name) end)
        row:Show()
    end
    for i = shown + 1, #altMenu.rows do
        altMenu.rows[i]:Hide()
    end
    if shown == 0 then
        altMenu.empty:SetText(ns.Text("mailNoAlts"))
        altMenu.empty:Show()
    else
        altMenu.empty:Hide()
    end
    altMenu.openedAt = type(GetTime) == "function" and GetTime() or 0
    altMenu:Show()
end

local function ensureUI()
    local UI = ns.UI
    if not UI or (type(UI.BlizzardButton) ~= "function" and type(UI.Button) ~= "function") then return end
    local mailFrame = rawget(_G, "MailFrame")
    local inbox = rawget(_G, "InboxFrame")
    if inbox and not openAllBtn then
        local holder
        if type(UI.BlizzardButton) == "function" then
            openAllBtn, holder = UI.BlizzardButton(inbox, ns.Text("mailOpenAll"), 114, function()
                MailHelper.StartOpenAll()
            end, "Interface\\Icons\\INV_Letter_15")
            holder:ClearAllPoints()
            holder:SetPoint("BOTTOMRIGHT", mailFrame or inbox, "TOPRIGHT", -2, 2)
            holder:SetFrameLevel(((inbox.GetFrameLevel and inbox:GetFrameLevel()) or 1) + 5)
        else
            openAllBtn = UI.Button(inbox, ns.Text("mailOpenAll"), 108, function()
                MailHelper.StartOpenAll()
            end)
            openAllBtn:SetHeight(24)
            openAllBtn:ClearAllPoints()
            openAllBtn:SetPoint("BOTTOMRIGHT", mailFrame or inbox, "TOPRIGHT", -2, 2)
            openAllBtn:SetFrameLevel(((inbox.GetFrameLevel and inbox:GetFrameLevel()) or 1) + 5)
        end
        if openAllBtn.SetMotionScriptsWhileDisabled then pcall(openAllBtn.SetMotionScriptsWhileDisabled, openAllBtn, true) end
        openAllBtn:HookScript("OnEnter", function(self)
            local tip = rawget(_G, "GameTooltip")
            if not tip then return end
            local plan = self._plan or MailHelper.CollectablePlan()
            tip:SetOwner(self, "ANCHOR_TOP")
            tip:SetText(ns.Text("mailOpenAll"), UI.Theme.accent[1], UI.Theme.accent[2], UI.Theme.accent[3])
            tip:AddLine(ns.Text("mailOpenAllTip"), 1, 1, 1, true)
            if plan.totalMoney > 0 and ns.Money then
                tip:AddLine(ns.Text("mailTotalGold"):format(ns.Money(plan.totalMoney)), 1, 0.88, 0.45, true)
            elseif plan.totalMails == 0 then
                tip:AddLine(ns.Text("mailNothing"), 0.65, 0.72, 0.78, true)
            end
            if plan.codSkipped > 0 then
                tip:AddLine(ns.Text("mailCodSkipped"):format(plan.codSkipped), 0.95, 0.55, 0.45, true)
            end
            if tip.AddDoubleLine then tip:AddDoubleLine(" ", "BayzUI - Bags", 0, 0, 0, 0.5, 0.5, 0.5) end
            tip:Show()
            if _G.BayzUITooltipTagSizer and _G.BayzUITooltipTagSizer.Refit then
                pcall(_G.BayzUITooltipTagSizer.Refit, tip)
            end
        end)
        openAllBtn:HookScript("OnLeave", function(self)
            local tip = rawget(_G, "GameTooltip")
            if tip and tip:IsOwned(self) then tip:Hide() end
        end)
    end

    local sendBox = rawget(_G, "SendMailNameEditBox")
    local sendFrame = rawget(_G, "SendMailFrame")
    if sendFrame and sendBox and not altBtn then
        local holder
        if type(UI.BlizzardButton) == "function" then
            altBtn, holder = UI.BlizzardButton(sendFrame, ns.Text("mailAlts"), 82, function(self)
                toggleAltMenu(self)
            end, "Interface\\Icons\\INV_Misc_Note_01")
            holder:ClearAllPoints()
            holder:SetPoint("BOTTOMRIGHT", mailFrame or sendFrame, "TOPRIGHT", -2, 2)
            holder:SetFrameLevel(((sendFrame.GetFrameLevel and sendFrame:GetFrameLevel()) or 1) + 5)
        else
            altBtn = UI.Button(sendFrame, ns.Text("mailAlts"), 68, function(self)
                toggleAltMenu(self)
            end)
            altBtn:SetHeight(24)
            altBtn:ClearAllPoints()
            altBtn:SetPoint("BOTTOMRIGHT", mailFrame or sendFrame, "TOPRIGHT", -2, 2)
            altBtn:SetFrameLevel(((sendFrame.GetFrameLevel and sendFrame:GetFrameLevel()) or 1) + 5)
            if UI.Primary then UI.Primary(altBtn, true) end
        end
        if altBtn.SetMotionScriptsWhileDisabled then pcall(altBtn.SetMotionScriptsWhileDisabled, altBtn, true) end
        altBtn:HookScript("OnEnter", function(self)
            local tip = rawget(_G, "GameTooltip")
            if not tip then return end
            tip:SetOwner(self, "ANCHOR_TOP")
            tip:SetText(ns.Text("mailAlts"), UI.Theme.accent[1], UI.Theme.accent[2], UI.Theme.accent[3])
            tip:AddLine(ns.Text("mailAltsTip"), 1, 1, 1, true)
            local alts = MailHelper.AltRecipients()
            if #alts == 0 then
                tip:AddLine(ns.Text("mailNoAlts"), 0.65, 0.72, 0.78, true)
            end
            if tip.AddDoubleLine then tip:AddDoubleLine(" ", "BayzUI - Bags", 0, 0, 0, 0.5, 0.5, 0.5) end
            tip:Show()
            if _G.BayzUITooltipTagSizer and _G.BayzUITooltipTagSizer.Refit then
                pcall(_G.BayzUITooltipTagSizer.Refit, tip)
            end
        end)
        altBtn:HookScript("OnLeave", function(self)
            local tip = rawget(_G, "GameTooltip")
            if tip and tip:IsOwned(self) then tip:Hide() end
        end)
        if type(sendFrame.HookScript) == "function" then
            sendFrame:HookScript("OnHide", hideAltMenu)
        end
    end
end

function MailHelper.RefreshUI()
    ensureUI()
    local show = enabled() and mailOpen()
    if openAllBtn then
        if show then
            updateOpenAllButton()
        else
            if openAllBtn.SetDockedShown then openAllBtn:SetDockedShown(false) else openAllBtn:Hide() end
        end
    end
    if altBtn then
        if altBtn.SetLabelText then altBtn:SetLabelText(ns.Text("mailAlts")) else altBtn.text:SetText(ns.Text("mailAlts")) end
        if altBtn.SetDockedShown then altBtn:SetDockedShown(enabled()) else altBtn:SetShown(enabled()) end
    end
    if not enabled() then
        hideAltMenu()
        if running then MailHelper.StopOpenAll("silent") end
    end
end

function MailHelper.OnMailShow()
    MailHelper.RefreshUI()
end

function MailHelper.OnInboxUpdate()
    updateOpenAllButton()
end

function MailHelper.OnMailClosed()
    hideAltMenu()
    if running then
        MailHelper.StopOpenAll("closed")
    else
        updateOpenAllButton()
    end
end
