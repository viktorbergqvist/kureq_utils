-- Character notes: a Chat block (N.BLOCKS) hides that player's chat lines through one chat message filter, and each
-- hidden line is saved once to KureqUtilsDB.notes.filtered (the newest 500) for the Filtered chat page.
local _, ns = ...
local tinsert = table.insert
local N = ns.notes

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) end

-- raid warnings stay: they also show mid-screen
N.CHAT_EVENTS = {"CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE",
    "CHAT_MSG_TEXT_EMOTE", "CHAT_MSG_WHISPER", "CHAT_MSG_CHANNEL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER"}
local LABELS = {GUILD = "Guild", OFFICER = "Officer", SAY = "Say", YELL = "Yell", EMOTE = "Emote", TEXT_EMOTE = "Emote",
    WHISPER = "Whisper", CHANNEL = "Channel", PARTY = "Party", PARTY_LEADER = "Party", RAID = "Raid", RAID_LEADER = "Raid",
    INSTANCE_CHAT = "Instance", INSTANCE_CHAT_LEADER = "Instance"}
local MAX = 500

function N.filtered() return ns.db.notes.filtered end
-- deletes name's saved lines (everyone's with no name); returns how many
function N.clearFiltered(name)
    local list, kept = ns.db.notes.filtered, {}
    for _, row in ipairs(list) do
        if name ~= nil and row.name ~= name then kept[#kept + 1] = row end
    end
    ns.db.notes.filtered = kept
    return #list - #kept
end
function N.filteredChanged() end -- the Filtered chat page redraws here

local lastLine -- the filter runs once per chat tab for the same line: the line saved last, to save it once
function N.chatFilter(_, event, msg, sender, ...)
    if not ns.db or not ns.IsOn("notes") or secret(sender) or secret(msg) or not N.blocked(sender, "chat") then
        return false
    end
    local base, lineID = (select(7, ...)), (select(9, ...))
    local id = lineID or event .. sender .. tostring(msg) .. GetTime()
    if id == lastLine then return true end
    lastLine = id
    local kind = event:gsub("^CHAT_MSG_", "")
    local channel = kind == "CHANNEL" and base ~= nil and base ~= "" and base or LABELS[kind]
    local list = ns.db.notes.filtered
    list[#list + 1] = {at = time(), name = N.get(sender).name, kind = kind, channel = channel, text = msg}
    while #list > MAX do table.remove(list, 1) end
    N.filteredChanged()
    return true
end
ns.watch("Notes chat filter", N, "chatFilter")

-- through N.chatFilter each time, so the Debug page's timing wrap takes effect
local function filter(...) return N.chatFilter(...) end
local add = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
for _, event in ipairs(N.CHAT_EVENTS) do add(event, filter) end

tinsert(ns.onLoad, function(root)
    local rows = {}
    for _, row in ipairs(type(root.notes.filtered) == "table" and root.notes.filtered or {}) do
        if type(row) == "table" then rows[#rows + 1] = row end
    end
    root.notes.filtered = rows
end)
