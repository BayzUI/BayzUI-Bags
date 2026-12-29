local _, ns = ...
local type, pcall, ipairs, tonumber = type, pcall, ipairs, tonumber

local function secret(v) return type(issecretvalue) == "function" and issecretvalue(v) == true end

local function ask(name, ...)
    local fn = type(C_QuestLog) == "table" and C_QuestLog[name]
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if not ok or secret(value) then return nil end
    return value
end

-- true when a quest in the log names the item: a quest the list does not know may still need it
local function namedInLog(name)
    local count = tonumber(ask("GetNumQuestLogEntries"))
    if not count then return true end
    for i = 1, count do
        local info = ask("GetInfo", i)
        if type(info) == "table" and not info.isHeader and info.questID and not secret(info.questID) then
            local goals = ask("GetQuestObjectives", info.questID)
            for _, goal in ipairs(type(goals) == "table" and goals or {}) do
                local text = goal.text
                if secret(text) then return true end
                if type(text) == "string" and text:find(name, 1, true) then return true end
            end
        end
    end
    return false
end

-- Marked only when it is certain: a wrong mark makes the player throw away an item that is still needed.
function ns.QuestItemSpent(id, name)
    local quests = ns.QuestItems and ns.QuestItems[id]
    if not quests or type(name) ~= "string" or secret(name) or name == "" then return false end
    for _, quest in ipairs(quests) do
        if ask("IsQuestFlaggedCompleted", quest) ~= true or ask("IsOnQuest", quest) ~= false then return false end
    end
    return not namedInLog(name)
end
