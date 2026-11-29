-- The notes window's Filtered chat page (NotesWindow.lua's page tabs): the lines NotesChat.lua hid and saved, newest
-- first, everyone's or one person's (a dropdown of the names with lines), and Clear, which asks first.
local _, ns = ...
local N, St = ns.notes, ns.style
local Text = St.Text

local H = 600 -- the window's design height (NotesWindow.lua)
local PAD, GAP, TOP_H = 12, 8, 28
local frame = N.ui.frame
local function rowWidth(w) return St.bodySize(w, H) - 2 * PAD - 44 end -- the pane less the scroll's insets and bar

local page = CreateFrame("Frame", nil, N.ui.outer)
page:SetAllPoints()
page:Hide()
frame.chatPage = page

local chosen = false -- the name whose lines are shown, false for everyone's
local function isChosen(v) return v == chosen end
local function choose(v) chosen = v; page.refresh() end
-- the names with saved lines, A-Z: from the lines, so an unmuted player whose note is gone stays
local function names()
    local seen, list = {}, {}
    for _, row in ipairs(N.filtered()) do
        if type(row.name) == "string" and not seen[row.name] then seen[row.name], list[#list + 1] = true, row.name end
    end
    table.sort(list, function(a, b) return a:lower() < b:lower() end)
    return list, seen
end

-- Top bar: whose lines, how many, Clear
local who = St.Dropdown(page, 180, function() return chosen or "Everyone" end, function(root)
    root:CreateRadio("Everyone", isChosen, choose, false)
    for _, name in ipairs((names())) do root:CreateRadio(name, isChosen, choose, name) end
    if root.SetScrollMode then root:SetScrollMode(400) end
end)
who:SetPoint("TOPLEFT", PAD, -PAD - 3)
page.who = who
local count = Text(page, "GameFontDisableSmall")
count:SetPoint("LEFT", who, "RIGHT", 12, 0)
page.count = count
local clear = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
clear:SetPoint("TOPRIGHT", -PAD, -PAD - 3)
clear:SetSize(90, 22)
clear:SetText("Clear")
page.clear = clear

-- The lines
local pane = St.Pane(page)
pane:SetPoint("TOPLEFT", PAD, -(PAD + TOP_H + GAP))
pane:SetPoint("BOTTOMRIGHT", -PAD, PAD)
local scroll = CreateFrame("ScrollFrame", nil, pane, "ScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 12, -12)
scroll:SetPoint("BOTTOMRIGHT", -32, 12)
local ROW_W = rowWidth(frame:GetWidth())
local list = CreateFrame("Frame", nil, scroll)
list:SetSize(ROW_W, 1)
scroll:SetScrollChild(list)
local empty = Text(pane, "GameFontDisable")
empty:SetPoint("CENTER")
empty:SetWidth(360)
empty:SetWordWrap(true)
empty:SetJustifyH("CENTER")
empty:SetText("No filtered chat yet. Right-click a player's name and pick Block > Chat.")
page.empty = empty
local rows = {}
page.rows = rows

local function colorCode(kind)
    local c = ChatTypeInfo and ChatTypeInfo[kind]
    if not (c and c.r and c.g and c.b) then return "|cffffffff" end
    return ("|cff%02x%02x%02x"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
end
-- time · channel · Name: text, as chat shows it: an emote is "Name text", a text emote already names them
local function lineText(row)
    local name = tostring(row.name or "")
    local said = row.kind == "TEXT_EMOTE" and row.text or row.kind == "EMOTE" and name .. " " .. row.text
        or name .. ": " .. row.text
    local at = type(row.at) == "number" and date("%d %b %H:%M", row.at) or "-"
    return "|cff999999" .. at .. " ·|r " .. colorCode(row.kind) .. tostring(row.channel or "") .. "|r|cff999999 ·|r "
        .. said
end
local function rowAt(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, list)
    r:SetWidth(ROW_W)
    r.text = Text(r, "GameFontHighlightSmall")
    r.text:SetPoint("TOPLEFT", 0, 0)
    r.text:SetWidth(ROW_W)
    r.text:SetWordWrap(true)
    r.text:SetNonSpaceWrap(true) -- a long link or word breaks rather than runs past the pane
    rows[i] = r
    return r
end

local shown = 0 -- how many lines the list shows, for Clear's question
function page.refresh()
    local _, seen = names()
    if chosen and not seen[chosen] then chosen = false end -- their lines were cleared
    who:Refresh()
    local saved, y = N.filtered(), 0
    shown = 0
    for i = #saved, 1, -1 do
        local line = saved[i]
        if type(line.text) == "string" and (not chosen or line.name == chosen) then
            shown = shown + 1
            local r = rowAt(shown)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y)
            r.text:SetText(lineText(line))
            local h = math.ceil(r.text:GetStringHeight()) + 4
            r:SetHeight(h)
            r:Show()
            y = y + h + 2
        end
    end
    for i = shown + 1, #rows do rows[i]:Hide() end
    list:SetHeight(math.max(1, y))
    count:SetText(shown == 1 and "1 line" or shown .. " lines")
    clear:SetEnabled(shown > 0)
    empty:SetShown(shown == 0)
end
function N.filteredChanged() if frame:IsShown() and page:IsShown() then page.refresh() end end

local clearing -- whose lines the dialog asks about (false for everyone's), nil once answered
StaticPopupDialogs.KUREQUTILS_CLEAR_FILTERED = {
    text = "Delete %d filtered lines?", button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function()
        if clearing == nil or not ns.IsOn("notes") then return end
        N.clearFiltered(clearing or nil)
        clearing = nil
        if page:IsShown() then page.refresh() end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
clear:SetScript("OnClick", function()
    if shown == 0 then return end
    clearing = chosen
    StaticPopup_Show("KUREQUTILS_CLEAR_FILTERED", shown)
end)

-- Resizing: the rows follow the pane's width (NotesWindow.lua's St.Resizable calls frame.onResize)
local resize = frame.onResize
frame.onResize = function(w, h)
    resize(w, h)
    ROW_W = rowWidth(w)
    list:SetWidth(ROW_W)
    for _, r in ipairs(rows) do
        r:SetWidth(ROW_W)
        r.text:SetWidth(ROW_W)
    end
    if frame:IsShown() and page:IsShown() then page.refresh() end
end
