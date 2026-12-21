local _, ns = ...
local UI = {}; ns.UI = UI
local white = "Interface\\Buttons\\WHITE8X8"
UI.Theme = {
    bg = { .071, .094, .122, .97 }, panel = { .114, .157, .192, .96 }, input = { .047, .067, .086, .96 }, border = { .204, .298, .357, 1 },
    text = { .929, .957, .969, 1 }, muted = { .655, .725, .773, 1 }, accent = { .94, .72, .42, 1 },
    hover = { .18, .27, .31, 1 }, warn = { .906, .486, .439, 1 },
}

UI.HEADER = 57
UI.Sizes = { titleIcon = 28, buttonIcon = 16, close = 24, button = 24, bagButton = 36 }
UI.icons = {
    bags = "Interface\\Buttons\\Button-Backpack-Up", bank = "Interface\\Icons\\INV_Misc_Bag_10_Blue",
    prices = "Interface\\Icons\\INV_Misc_Coin_01", settings = "Interface\\AddOns\\BayzUI-Bags\\Media\\gear",
    characters = "Interface\\Icons\\INV_Helmet_03", keys = "Interface\\Icons\\INV_Misc_Key_03",
    equipment = "Interface\\Icons\\INV_Chest_Plate04", consumable = "Interface\\Icons\\INV_Potion_51",
    materials = "Interface\\Icons\\INV_Fabric_Linen_01", recipe = "Interface\\Icons\\INV_Scroll_03",
    quest = "Interface\\Icons\\INV_Misc_Book_09", other = "Interface\\Icons\\INV_Misc_Bag_10",
    junk = "Interface\\Icons\\INV_Misc_Bone_01", new = "Interface\\Icons\\INV_Misc_EngGizmos_17",
    reagentBag = "Interface\\Icons\\INV_Misc_Bag_10_Green",
    emptyBags = "Interface\\Icons\\INV_Misc_Bag_08",
    custom = "Interface\\Icons\\INV_Misc_Note_01", stop = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
}
function UI.CategoryIcon(id) return UI.icons[id or "bags"] or UI.icons.custom end
local classCoords = {
    WARRIOR={0,.25,0,.25}, MAGE={.25,.5,0,.25}, ROGUE={.5,.75,0,.25}, DRUID={.75,1,0,.25},
    HUNTER={0,.25,.25,.5}, SHAMAN={.25,.5,.25,.5}, PRIEST={.5,.75,.25,.5}, WARLOCK={.75,1,.25,.5}, PALADIN={0,.25,.5,.75},
}
local raceCoords = { Human={0,.125,0,.25}, Dwarf={.125,.25,0,.25}, Gnome={.25,.375,0,.25}, NightElf={.375,.5,0,.25},
    Tauren={0,.125,.25,.5}, Scourge={.125,.25,.25,.5}, Troll={.25,.375,.25,.5}, Orc={.375,.5,.25,.5} }
function UI.CharacterIcons(button, character)
    character = character or {}
    UI.SetIcon(button, nil)
    if not button.raceIcon then button.raceIcon = button:CreateTexture(nil, "ARTWORK"); button.raceIcon:SetSize(UI.Sizes.buttonIcon, UI.Sizes.buttonIcon); button.raceIcon:SetPoint("LEFT", 27, 0) end
    button.icon:SetTexCoord(0,1,0,1); button.raceIcon:SetTexCoord(0,1,0,1)
    local class, race = character.class, character.race
    if class then
        button.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        button.icon:SetTexCoord(unpack((CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]) or classCoords[class] or {0,1,0,1}))
    end
    if race then
        local atlasRace = race == "Scourge" and "undead" or race:lower()
        local atlas = "raceicon128-" .. atlasRace .. "-" .. (character.sex == 3 and "female" or "male")
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then button.raceIcon:SetAtlas(atlas)
        else
            local coords = raceCoords[race] or {0,.125,0,.25}
            local offset = character.sex == 3 and .5 or 0
            button.raceIcon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Races")
            button.raceIcon:SetTexCoord(coords[1], coords[2], coords[3] + offset, coords[4] + offset)
        end
    end
    button.icon:SetShown(class ~= nil); button.raceIcon:SetShown(race ~= nil)
    button.text:ClearAllPoints(); button.text:SetPoint("LEFT", 49, 0); button.text:SetWidth(button:GetWidth() - 57); button.text:SetJustifyH("LEFT")
end
function UI.Surface(frame, r, g, b, a)
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = white, edgeFile = white, edgeSize = 1 })
        frame:SetBackdropColor(r or UI.Theme.bg[1], g or UI.Theme.bg[2], b or UI.Theme.bg[3], a or UI.Theme.bg[4])
        frame:SetBackdropBorderColor(unpack(UI.Theme.border))
    else
        local bg = frame:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(r or UI.Theme.bg[1], g or UI.Theme.bg[2], b or UI.Theme.bg[3], a or UI.Theme.bg[4])
    end
end
function UI.Frame(kind, name, parent)
    return CreateFrame(kind or "Frame", name, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
end
local function addSpecialFrame(name)
    if type(UISpecialFrames) ~= "table" or type(name) ~= "string" or name == "" then return end
    for i = 1, #UISpecialFrames do
        if UISpecialFrames[i] == name then return end
    end
    UISpecialFrames[#UISpecialFrames + 1] = name
end
UI.AddSpecialFrame = addSpecialFrame
function UI.ApplyFont(fs, kind, size)
    if not fs then return end
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.Text) == "function" then
        pcall(look.Text, fs, kind or "none", size and { height = size } or nil)
        return
    end
    if fs.GetFont and fs.SetFont then
        local font, curSize, flags = fs:GetFont()
        if font then
            local outFlags = kind == "outline" and "OUTLINE" or (kind == "heavy" and "THICKOUTLINE" or (flags or ""))
            fs:SetFont(font, size or curSize or 11, outFlags)
        end
    end
end
function UI.Label(parent, text, size, kind)
    local f = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f:SetText(text or ""); f:SetJustifyH("LEFT")
    f:SetTextColor(unpack(UI.Theme.text))
    if size or kind then UI.ApplyFont(f, kind or "none", size) end
    return f
end
function UI.SetIcon(button, texture)
    if not button.icon then
        button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetSize(UI.Sizes.buttonIcon, UI.Sizes.buttonIcon); button.icon:SetPoint("LEFT", 7, 0)
    end
    button.icon:SetTexture(texture); button.icon:SetShown(texture ~= nil)
    button.text:ClearAllPoints()
    button.text:SetPoint("LEFT", texture and 29 or 7, 0)
    button.text:SetWidth(button:GetWidth() - (texture and 36 or 14))
    button.text:SetJustifyH(texture and "LEFT" or "CENTER")
end
function UI.Selected(button, selected)
    button.selected = selected and true or false
    if ns.Skin then ns.Skin.Select(button, button.selected) end
    if not button.selectionLine then
        button.selectionLine = button:CreateTexture(nil, "OVERLAY")
        button.selectionLine:SetPoint("BOTTOMLEFT", 1, 1); button.selectionLine:SetPoint("BOTTOMRIGHT", -1, 1); button.selectionLine:SetHeight(3)
        button.selectionLine:SetColorTexture(unpack(UI.Theme.accent))
    end
    button.selectionLine:SetShown(button.selected)
    if button.selected then
        button:SetBackdropColor(.31, .225, .135, 1); button:SetBackdropBorderColor(unpack(UI.Theme.accent))
        button.text:SetTextColor(1, .88, .65, 1)
    else
        button:SetBackdropColor(unpack(UI.Theme.panel)); button:SetBackdropBorderColor(unpack(UI.Theme.border))
        button.text:SetTextColor(unpack(UI.Theme.muted))
    end
end

function UI.PaintRow(b, index, selected)
    b.rowIndex, b.rowSelected = index, selected and true or false
    if ns.Skin then ns.Skin.Row(b, b.rowSelected) end
    if b.selectionLine then b.selectionLine:Hide() end
    if b.rowSelected then
        b:SetBackdropColor(.31, .225, .135, .95); b:SetBackdropBorderColor(unpack(UI.Theme.accent))
    else
        local shade = (index % 2 == 0) and UI.Theme.panel or UI.Theme.bg
        b:SetBackdropColor(shade[1], shade[2], shade[3], .9); b:SetBackdropBorderColor(0, 0, 0, 0)
    end
end
function UI.FlatRow(b)
    b:HookScript("OnLeave", function(self) if self.rowIndex then UI.PaintRow(self, self.rowIndex, self.rowSelected) end end)
    if ns.Skin then ns.Skin.FlatRow(b) end
end

local function paintPrimary(b)
    if b.primaryOn then
        b:SetBackdropColor(.31, .225, .135, 1); b:SetBackdropBorderColor(unpack(UI.Theme.accent))
        if b.text then b.text:SetTextColor(1, .92, .72, 1) end
        b:SetAlpha(1)
    else
        b:SetBackdropColor(.12, .16, .20, 1); b:SetBackdropBorderColor(.24, .32, .38, 1)
        if b.text then b.text:SetTextColor(.68, .74, .80, 1) end
        b:SetAlpha(.78)
    end
end
function UI.Primary(b, on)
    b.primaryOn = on ~= false
    if ns.Skin then ns.Skin.Button(b, b.primaryOn and "gold" or "steel") end
    if not b.primaryHooked then
        b.primaryHooked = true
        b:HookScript("OnLeave", paintPrimary)
        b:HookScript("OnShow", paintPrimary)
    end
    if b.SetEnabled then b:SetEnabled(b.primaryOn) end
    paintPrimary(b)
end

function UI.Tick(parent, size)
    size = size or 14
    local f = UI.Frame("Frame", nil, parent); f:SetSize(size, size)
    f:SetBackdrop({ bgFile = white, edgeFile = white, edgeSize = 1 })
    if ns.Skin then ns.Skin.Input(f) end
    f.mark = f:CreateTexture(nil, "OVERLAY"); f.mark:SetPoint("CENTER", 1, 0); f.mark:SetSize(size + 8, size + 8)
    f.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check"); f.mark:SetVertexColor(unpack(UI.Theme.accent))
    function f:SetChecked(on)
        self:SetBackdropColor(unpack(UI.Theme.input))
        self:SetBackdropBorderColor(unpack(on and UI.Theme.accent or UI.Theme.border))
        self.mark:SetShown(on and true or false)
    end
    f:SetChecked(false)
    return f
end

function UI.HeadBand(parent, y)
    local band = parent:CreateTexture(nil, "BACKGROUND", nil, 2)
    band:SetPoint("TOPLEFT", 12, y); band:SetPoint("TOPRIGHT", -12, y); band:SetHeight(20)
    band:SetColorTexture(UI.Theme.panel[1], UI.Theme.panel[2], UI.Theme.panel[3], .9)
    local line = parent:CreateTexture(nil, "BORDER")
    line:SetPoint("TOPLEFT", band, "BOTTOMLEFT"); line:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT"); line:SetHeight(1)
    line:SetColorTexture(UI.Theme.accent[1], UI.Theme.accent[2], UI.Theme.accent[3], .45)
    band.line = line
    return band
end
function UI.Chrome(frame, title)
    UI.Surface(frame)
    if ns.Skin then ns.Skin.Window(frame) end
    frame.headerBg = frame:CreateTexture(nil, "BACKGROUND", nil, 1); frame.headerBg:SetPoint("TOPLEFT", 1, -1); frame.headerBg:SetPoint("TOPRIGHT", -1, -1)
    frame.headerBg:SetHeight(56); frame.headerBg:SetColorTexture(unpack(UI.Theme.panel))
    frame.brandIcon = frame:CreateTexture(nil, "ARTWORK"); frame.brandIcon:SetSize(UI.Sizes.titleIcon, UI.Sizes.titleIcon); frame.brandIcon:SetPoint("TOPLEFT", 14, -14)
    frame.brandIcon:SetTexture("Interface\\AddOns\\BayzUI-Bags\\Media\\Icon")
    title:ClearAllPoints(); title:SetPoint("TOPLEFT", 48, -11); title:SetFontObject("GameFontNormalLarge"); title:SetTextColor(unpack(UI.Theme.accent))
    frame.subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3); frame.subtitle:SetJustifyH("LEFT")
    frame.subtitle:SetPoint("RIGHT", frame, "RIGHT", -150, 0); frame.subtitle:SetTextColor(unpack(UI.Theme.muted))
    if frame.subtitle.SetWordWrap then frame.subtitle:SetWordWrap(false) end
    frame.brandLine = frame:CreateTexture(nil, "ARTWORK"); frame.brandLine:SetPoint("TOPLEFT", 1, -55)
    frame.brandLine:SetPoint("TOPRIGHT", -1, -55); frame.brandLine:SetHeight(2); frame.brandLine:SetColorTexture(unpack(UI.Theme.accent))
    if ns.Skin then ns.Skin.Header(frame, frame.brandLine, frame.headerBg) end
end
function UI.Button(parent, text, width, callback, icon)
    local b = UI.Frame("Button", nil, parent); b:SetSize(width or 80, UI.Sizes.button)
    UI.Surface(b, unpack(UI.Theme.panel))
    if ns.Skin then ns.Skin.Button(b) end
    b.text = UI.Label(b, text); b.text:SetPoint("CENTER"); b.text:SetWidth((width or 80) - 8); b.text:SetJustifyH("CENTER")
    b:SetScript("OnClick", callback)
    b:SetScript("OnMouseDown", function(self) if not self.IsEnabled or self:IsEnabled() then self.text:SetPoint("CENTER", 1, -1) end end)
    b:SetScript("OnMouseUp", function(self) self.text:SetPoint("CENTER", 0, 0) end)
    b:SetScript("OnEnter", function(self)
        if self.IsEnabled and not self:IsEnabled() then return end
        self:SetBackdropBorderColor(unpack(UI.Theme.accent)); self:SetBackdropColor(unpack(UI.Theme.hover))
    end)
    b:SetScript("OnLeave", function(self)
        self.text:SetPoint("CENTER", 0, 0)
        UI.Selected(self, self.selected)
    end)
    if icon then UI.SetIcon(b, icon) end
    return b
end
function UI.BlizzardButton(parent, text, width, callback, icon)
    local holder = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    local btnW = width or 108
    local btnH = 22
    holder:SetSize(btnW + 8, btnH + 8)
    if holder.SetBackdrop then
        holder:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 10,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        holder:SetBackdropColor(0.09, 0.07, 0.055, 0.94)
        holder:SetBackdropBorderColor(0.78, 0.65, 0.38, 0.96)
    end
    local okTpl, b = pcall(CreateFrame, "Button", nil, holder, "UIPanelButtonTemplate")
    if not okTpl or not b then
        b = CreateFrame("Button", nil, holder)
    end
    b:SetSize(btnW, btnH)
    b:SetPoint("CENTER", holder, "CENTER", 0, 0)
    if b.SetMotionScriptsWhileDisabled then pcall(b.SetMotionScriptsWhileDisabled, b, true) end
    if b.SetText then pcall(b.SetText, b, text or "") end
    local fs = b.GetFontString and b:GetFontString() or nil
    if not fs then
        fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("CENTER", 0, 0)
        fs:SetText(text or "")
    end
    b.text = fs
    b.holder = holder
    if icon then
        local ic = b:CreateTexture(nil, "ARTWORK")
        ic:SetSize(14, 14)
        ic:SetPoint("LEFT", b, "LEFT", 7, 0)
        ic:SetTexture(icon)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.icon = ic
        if fs and fs.ClearAllPoints then
            fs:ClearAllPoints()
            fs:SetPoint("LEFT", ic, "RIGHT", 4, 0)
            fs:SetPoint("RIGHT", b, "RIGHT", -6, 0)
            if fs.SetJustifyH then fs:SetJustifyH("CENTER") end
        end
    end
    if callback then b:SetScript("OnClick", callback) end
    function b:SetDockedShown(shown)
        local vis = shown and true or false
        if self.holder and self.holder.SetShown then self.holder:SetShown(vis) end
        if self.SetShown then self:SetShown(vis) end
    end
    function b:SetLabelText(label)
        if self.SetText then pcall(self.SetText, self, label or "") end
        if self.text and self.text.SetText then self.text:SetText(label or "") end
    end
    function b:SetActionEnabled(on)
        local active = on and true or false
        if self.SetEnabled then pcall(self.SetEnabled, self, active) end
        if self.icon and self.icon.SetDesaturated then pcall(self.icon.SetDesaturated, self.icon, not active) end
        if self.icon then self.icon:SetAlpha(active and 1 or 0.45) end
    end
    return b, holder
end
function UI.Edit(parent, width, height)
    local e = UI.Frame("EditBox", nil, parent); e:SetSize(width, height or 25)
    UI.Surface(e, unpack(UI.Theme.input)); e:SetFontObject("GameFontHighlightSmall")
    if ns.Skin then ns.Skin.Input(e) end
    e:SetTextInsets(8, 8, 2, 2); e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return e
end
function ns.CreateItemNoteButton(parent)
    local editor
    local function pickItem()
        local kind, id, link = GetCursorInfo()
        if kind ~= "item" or type(id) ~= "number" or id <= 0 or editor.itemID then return end
        if ns.API.InCombat() then ns.Print(ns.Text("combat")); return end
        ClearCursor()
        editor.itemID = id
        editor:SetHeight(142)
        editor.target.text:SetText(ns.API.Info(link or id) or ("#" .. id))
        editor.input:SetText(ns.GetItemNote(id) or "")
        editor.input:Show()
        editor.hint:Show()
        editor.save:Show()
        editor.input:SetFocus()
    end
    local function open(button)
        if not editor then
            editor = UI.Frame("Frame", "BayzUIBagsItemNoteEditor", parent)
            editor:Hide()
            editor:SetSize(300, 76)
            editor:SetFrameStrata("DIALOG")
            editor:SetClampedToScreen(true)
            editor:EnableMouse(true)
            editor:SetPoint("BOTTOMRIGHT", button, "TOPRIGHT", 0, 4)
            UI.Surface(editor)
            if ns.Skin then ns.Skin.Window(editor) end
            editor.headerBg = editor:CreateTexture(nil, "BACKGROUND", nil, 1)
            editor.headerBg:SetPoint("TOPLEFT", 1, -1); editor.headerBg:SetPoint("TOPRIGHT", -1, -1); editor.headerBg:SetHeight(31)
            editor.headerBg:SetColorTexture(unpack(UI.Theme.panel))
            editor.brandLine = editor:CreateTexture(nil, "ARTWORK")
            editor.brandLine:SetPoint("TOPLEFT", 1, -31); editor.brandLine:SetPoint("TOPRIGHT", -1, -31); editor.brandLine:SetHeight(2)
            editor.brandLine:SetColorTexture(unpack(UI.Theme.accent))
            editor.title = UI.Label(editor, "", 12, "outline")
            editor.title:SetPoint("TOPLEFT", 12, -10)
            editor.title:SetTextColor(unpack(UI.Theme.accent))
            if ns.Skin and ns.Skin.Header then ns.Skin.Header(editor, editor.brandLine, editor.headerBg) end
            editor.close = UI.CloseButton(editor, function() editor:Hide() end)
            editor.close:ClearAllPoints(); editor.close:SetPoint("TOPRIGHT", -6, -5); editor.close:SetSize(20, 20)
            editor.target = UI.Button(editor, "", 276, pickItem)
            editor.target:SetPoint("TOPLEFT", 12, -40)
            editor.target:SetScript("OnReceiveDrag", pickItem)
            editor.input = UI.Edit(editor, 276)
            editor.input:SetPoint("TOPLEFT", 12, -70)
            editor.input:SetMaxLetters(80)
            editor.hint = UI.Label(editor, "")
            editor.hint:SetPoint("LEFT", editor, "BOTTOMLEFT", 12, 22)
            editor.hint:SetWidth(197)
            local function save()
                if not editor.itemID then return end
                ns.SetItemNote(editor.itemID, editor.input:GetText())
                editor:Hide()
            end
            editor.save = UI.Button(editor, "", 70, save)
            editor.save:SetPoint("BOTTOMRIGHT", -12, 10)
            editor.input:SetScript("OnEnterPressed", save)
            editor.input:SetScript("OnEscapePressed", function() editor:Hide() end)
            editor:SetScript("OnHide", function()
                editor.input:ClearFocus()
                editor.itemID = nil
            end)
            pcall(editor.RegisterEvent, editor, "GLOBAL_MOUSE_DOWN")
            editor:SetScript("OnEvent", function(self)
                if not self:IsShown() or not MouseIsOver then return end
                if self.openedAt and GetTime and (GetTime() - self.openedAt) < 0.05 then return end
                if MouseIsOver(self) or MouseIsOver(button) then return end
                if not self.itemID and parent and MouseIsOver(parent) then return end
                self:Hide()
            end)
            addSpecialFrame("BayzUIBagsItemNoteEditor")
            parent:HookScript("OnHide", function() editor:Hide() end)
        end
        if not editor:IsShown() then
            editor:SetHeight(76)
            editor.title:SetText(ns.Text("itemNote"))
            editor.target.text:SetText(ns.Text("noteTarget"))
            editor.hint:SetText(ns.Text("noteHint"))
            editor.save.text:SetText(ns.Text("saveNote"))
            editor.input:Hide()
            editor.hint:Hide()
            editor.save:Hide()
            editor.openedAt = GetTime and GetTime() or 0
            editor:Show()
        end
        pickItem()
    end
    local button = UI.Button(parent, ns.Text("itemNote"), 110, open)
    button:SetScript("OnReceiveDrag", open)
    button:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.Text("itemNote"), UI.Theme.accent[1], UI.Theme.accent[2], UI.Theme.accent[3])
        GameTooltip:AddLine(ns.Text("itemNoteTip"), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function(self)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    return button
end
function UI.CloseButton(parent, callback)
    local button = UI.Frame("Button", nil, parent); button:SetSize(UI.Sizes.close, UI.Sizes.close)
    button:SetPoint("TOPRIGHT", -14, -16); button:SetFrameLevel(parent:GetFrameLevel() + 5)
    UI.Surface(button, .227, .110, .118, 1)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontNormal"); button.text:SetPoint("CENTER")
    button.text:SetText("X"); button.text:SetTextColor(1, .96, .95, 1)
    if ns.Skin then ns.Skin.Button(button, "red") end
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.ControlIcon) == "function" then
        pcall(look.ControlIcon, button, "close", 12, button.text, true)
    end
    button:HookScript("OnEnter", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(unpack(UI.Theme.warn)) end
        if self.text and not self.bzControlOnly then self.text:SetTextColor(1, 1, 1, 1) end
    end)
    button:HookScript("OnLeave", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(.878, .388, .361, 1) end
        if self.text and not self.bzControlOnly then self.text:SetTextColor(1, .96, .95, 1) end
        local lk = rawget(_G, "BayzUILook")
        if self.bzControlArt and type(lk) == "table" and type(lk.ControlState) == "function" then pcall(lk.ControlState, self, false) end
    end)
    button:HookScript("OnMouseDown", function(self)
        local lk = rawget(_G, "BayzUILook")
        if self.bzControlArt and type(lk) == "table" and type(lk.ControlState) == "function" then pcall(lk.ControlState, self, true) end
    end)
    button:HookScript("OnMouseUp", function(self)
        local lk = rawget(_G, "BayzUILook")
        if self.bzControlArt and type(lk) == "table" and type(lk.ControlState) == "function" then pcall(lk.ControlState, self, false) end
    end)
    button:SetScript("OnClick", callback)
    return button
end
function UI.Check(parent, text, checked, callback)
    local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate"); b:SetSize(24, 24)
    if ns.Skin then ns.Skin.Check(b) end
    b:SetChecked(checked)
    b.label = UI.Label(b, text); b.label:SetPoint("LEFT", b, "RIGHT", 4, 0)
    b:SetScript("OnClick", function(self) callback(self:GetChecked() and true or false) end)
    return b
end
function ns.SelectCharacter(key)
    if key and key ~= ns.ALL_CHARACTERS then
        ns.lastSingleChar = key
    end
    ns.allCharLoc = nil
    ns.selected, ns.moveQueue, ns.filterCategory = key, nil, nil
    if ns.scroll then ns.scroll:SetVerticalScroll(0) end
    ns.Refresh()
end
function ns.ToggleAllCharacters()
    if ns.LayoutLocked and ns.LayoutLocked() then
        ns.Print(ns.Text("combat"))
        return
    end
    if ns.characterCombo and ns.characterCombo:IsShown() then
        ns.characterCombo:Hide()
    end
    if ns.IsAllCharacters and ns.IsAllCharacters() then
        local target = ns.lastSingleChar
        if not target or target == ns.ALL_CHARACTERS or not (ns.db and ns.db.characters and ns.db.characters[target]) then
            target = ns.player
        end
        ns.SelectCharacter(target)
    else
        if ns.selected and ns.selected ~= ns.ALL_CHARACTERS then
            ns.lastSingleChar = ns.selected
        end
        ns.SelectCharacter(ns.ALL_CHARACTERS)
    end
end
function UI.Menu(title, entries)
    local menu = ns.menu
    if not menu then
        menu = UI.Frame("Frame", "BayzUIBagsContextMenu", UIParent); ns.menu = menu
        menu.buttons = {}
        UI.Surface(menu)
        if ns.Skin then ns.Skin.Window(menu) end
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        menu.headerBg = menu:CreateTexture(nil, "BACKGROUND", nil, 1)
        menu.headerBg:SetPoint("TOPLEFT", 1, -1); menu.headerBg:SetPoint("TOPRIGHT", -1, -1); menu.headerBg:SetHeight(30)
        menu.headerBg:SetColorTexture(unpack(UI.Theme.panel))
        menu.brandLine = menu:CreateTexture(nil, "ARTWORK")
        menu.brandLine:SetPoint("TOPLEFT", 1, -30); menu.brandLine:SetPoint("TOPRIGHT", -1, -30); menu.brandLine:SetHeight(2)
        menu.brandLine:SetColorTexture(unpack(UI.Theme.accent))
        menu.label = UI.Label(menu, "", 12, "outline"); menu.label:SetPoint("TOPLEFT", 12, -9)
        menu.label:SetTextColor(unpack(UI.Theme.accent))
        menu.title = menu.label
        if ns.Skin and ns.Skin.Header then ns.Skin.Header(menu, menu.brandLine, menu.headerBg) end
        menu.close = UI.CloseButton(menu, function() menu:Hide() end)
        menu.close:ClearAllPoints(); menu.close:SetPoint("TOPRIGHT", -5, -5); menu.close:SetSize(20, 20)
        pcall(menu.RegisterEvent, menu, "GLOBAL_MOUSE_DOWN")
        menu:SetScript("OnEvent", function(self)
            if not self:IsShown() or not MouseIsOver then return end
            if self.openedAt and GetTime and (GetTime() - self.openedAt) < 0.05 then return end
            if not MouseIsOver(self) then self:Hide() end
        end)
        addSpecialFrame("BayzUIBagsContextMenu")
    end
    menu:SetFrameStrata("DIALOG"); menu:SetSize(380, 44 + #entries * 28)
    menu:ClearAllPoints(); menu:SetPoint("CENTER"); menu.label:SetText(title)
    for i, entry in ipairs(entries) do
        local b = menu.buttons[i]
        if not b then
            b = UI.Button(menu, "", 356, function(self) menu:Hide(); self.callback() end)
            b:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 28); menu.buttons[i] = b
        end
        b:SetWidth(356); b.text:SetText(entry[1]); b.callback = entry[2]
        if entry[3] then UI.CharacterIcons(b, entry[3])
        else UI.SetIcon(b, nil); if b.raceIcon then b.raceIcon:Hide() end end
        b:Show()
    end
    for i = #entries + 1, #menu.buttons do menu.buttons[i]:Hide() end
    menu.openedAt = GetTime and GetTime() or 0
    menu:Show()
end
function ns.FormatCharacterLabel(key)
    if type(key) ~= "string" then return "" end
    return (key:gsub("%s*%-%s*$", ""))
end
function ns.CharacterMenu()
    local menu = ns.characterCombo
    if menu and menu:IsShown() then menu:Hide(); return end
    if not menu then
        menu = UI.Frame("Frame", "BayzUIBagsCharacterCombo", ns.window); ns.characterCombo = menu
        UI.Surface(menu); menu:SetFrameStrata("DIALOG"); menu:SetClampedToScreen(true); menu:EnableMouse(true)
        if ns.Skin then ns.Skin.Card(menu) end
        menu.accentTop = menu:CreateTexture(nil, "ARTWORK")
        menu.accentTop:SetPoint("TOPLEFT", 1, -1); menu.accentTop:SetPoint("TOPRIGHT", -1, -1); menu.accentTop:SetHeight(2)
        menu.accentTop:SetColorTexture(unpack(UI.Theme.accent))
        menu.buttons, menu.offset = {}, 0
        menu.renderRows = function(self)
            local keys = self.keys or {}
            self.offset = math.max(0, math.min(self.offset, math.max(0, #keys - 8)))
            local count, width = math.min(8, #keys), ns.window.character:GetWidth()
            local btnW = (#keys > 8) and (width - 16) or (width - 8)
            self:SetSize(width, count * 28 + 10)
            for i = 1, count do
                local b = self.buttons[i]
                if not b then
                    b = UI.Button(self, "", btnW, function(btn) self:Hide(); ns.SelectCharacter(btn.key) end)
                    b:SetPoint("TOPLEFT", 4, -6 - (i - 1) * 28); self.buttons[i] = b
                end
                b.key = keys[self.offset + i]; b:SetWidth(btnW)
                if b.key == ns.ALL_CHARACTERS then
                    b.text:SetText(ns.Text("allAlts"))
                    if b.raceIcon then b.raceIcon:Hide() end
                    UI.SetIcon(b, UI.icons.characters)
                    if b.icon then b.icon:SetTexCoord(0, 1, 0, 1) end
                else
                    b.text:SetText(ns.FormatCharacterLabel(b.key)); UI.CharacterIcons(b, ns.db.characters[b.key])
                end
                UI.Selected(b, b.key == ns.selected); b:Show()
            end
            for i = count + 1, #self.buttons do self.buttons[i]:Hide() end
            if self.scrollBar then self.scrollBar:Sync() end
        end
        menu:EnableMouseWheel(true)
        menu:SetScript("OnMouseWheel", function(self, delta)
            self.offset = math.max(0, math.min(math.max(0, #(self.keys or {}) - 8), self.offset - delta))
            self:renderRows()
        end)
        if ns.GamePad and ns.GamePad.AttachRowListBar then
            menu.scrollBar = ns.GamePad.AttachRowListBar(menu, {
                topOffset = -6, bottomOffset = 4, rightOffset = -3, wheelStep = 1, color = UI.Theme.accent,
                getState = function() return menu.offset or 0, 8, #(menu.keys or {}) end,
                setOffset = function(v) menu.offset = v; menu:renderRows() end,
            })
        end
        menu:SetScript("OnHide", function() UI.Selected(ns.window.character, false) end)
        pcall(menu.RegisterEvent, menu, "GLOBAL_MOUSE_DOWN")
        menu:SetScript("OnEvent", function(self)
            if self:IsShown() and MouseIsOver and not MouseIsOver(self) and not MouseIsOver(ns.window.character) then self:Hide() end
        end)
        addSpecialFrame("BayzUIBagsCharacterCombo")
        ns.window:HookScript("OnHide", function() menu:Hide() end)
    end
    local charKeys = {}
    for key, c in pairs(ns.db.characters) do if c.realm == ns.realm then charKeys[#charKeys + 1] = key end end
    table.sort(charKeys)
    local keys = { ns.ALL_CHARACTERS }
    for _, key in ipairs(charKeys) do keys[#keys + 1] = key end
    menu.keys = keys
    menu:ClearAllPoints(); menu:SetPoint("TOPLEFT", ns.window.character, "BOTTOMLEFT", 0, -2)
    menu:renderRows()
    UI.Selected(ns.window.character, true); menu:Show()
end
function ns.CategoryMenu(id)
    local cfg = ns.CategoryConfig(id)
    local entries = {
        { (cfg.pinned and "✓ " or "") .. ns.T("pin"), function() cfg.pinned = not cfg.pinned; ns.Refresh() end },
        { ns.T("hide"), function() cfg.hidden = true; ns.filterCategory = nil; ns.Refresh() end },
    }
    if id ~= "emptyBags" then
        entries[#entries + 1] = { ns.T("disable"), function() cfg.disabled = true; ns.filterCategory = nil; ns.Refresh() end }
    end
    for i, category in ipairs(ns.cfg.custom) do
        if category.id == id then
            local index = i
            entries[#entries + 1] = { "↑ " .. ns.T("custom"), function()
                if index > 1 then ns.cfg.custom[index], ns.cfg.custom[index - 1] = ns.cfg.custom[index - 1], ns.cfg.custom[index] end
                ns.Refresh()
            end }
            entries[#entries + 1] = { ns.T("search") .. " → " .. ns.T("custom"), function()
                local query = ns.window.search:GetText()
                local _, err = ns.Search.Compile(query)
                if err then ns.Print(err) else category.query = query; ns.Refresh() end
            end }
            entries[#entries + 1] = { "− " .. ns.T("custom"), function() ns.RemoveCategory(id) end }
            break
        end
    end
    if id ~= "emptyBags" and ns.API.UsableSnapshot() then
        for _, target in ipairs({ "bank", "mail", "trade", "merchant" }) do
            local key = target
            if ns.state[target] and (target == "bank" or ns.storage == "bags") then
                entries[#entries + 1] = { ns.T("move") .. " → " .. (target == "bank" and ns.T("bank") or ns.Text(target)), function() ns.BeginMove(id, key) end }
            end
        end
    end
    entries[#entries + 1] = { ns.T("close"), function() end }
    UI.Menu(ns.CategoryName(id), entries)
end
