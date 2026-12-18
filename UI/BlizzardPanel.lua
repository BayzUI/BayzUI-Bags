local _, ns = ...
local pcall, rawget, type = pcall, rawget, type

local UI = ns.UI
local PANEL_TITLE = "BayzUI - Bags"
local canvasHandle

function ns.RefreshBlizzardPanel()
    if canvasHandle and canvasHandle.Refresh then canvasHandle.Refresh() end
end

local function register()
    if canvasHandle then return end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.RegisterCanvas) == "function" then
        canvasHandle = lib.RegisterCanvas({
            name = PANEL_TITLE,
            frameName = "BayzUIBagsOptionsPanel",
            icon = "Interface\\AddOns\\BayzUI-Bags\\Media\\Icon",
            accent = UI.Theme.accent,
            command = "/bzb settings",
            text = function(ko, en) return ns.Lang(ko, en) end,
            desc = function() return ns.Text("subtitle") end,
            openText = function() return ns.T("settings") .. " (/bzb settings)" end,
            mainText = { "가방 열기 (/bzb)", "Open Bags (/bzb)" },
            onOpen = function()
                if ns.OpenOptions then ns.OpenOptions() else ns.ToggleOptions() end
            end,
            onMain = function()
                if ns.window then ns.window:SetShown(not ns.window:IsShown()) end
            end,
            hint = {
                "채팅창에 /bzb (가방) 또는 /bzb settings (설정)를 입력해도 열립니다.",
                "Type /bzb (bags) or /bzb settings (settings) in chat.",
            },
        })
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    pcall(register)
end)
