-- Main window (/ms, /macroscope): macro lists on the left (ours / the game's), a highlighted editor on the right.
local addonName, ns = ...
local Macro, Syntax, Editor, Api, L = ns.Macro, ns.Syntax, ns.Editor, ns.Api, ns.L

local TARGETS = { "@target", "@mouseover", "@focus", "@player", "@targettarget", "@cursor" }
local CONDITIONS = { "help", "harm", "nodead", "exists", "mod:shift", "mod:ctrl", "mod:alt", "combat", "nocombat" }
local W, H = 1120, 720
local SIDEBAR_W = 290
local ROW_H = 36
local BUTTON_H = 28
local LEFT = SIDEBAR_W + 26 -- x where the main column starts

-- Syntax colours, tuned for the dark inset.
local style = {
    color = {
        meta = "ff8fa6c4", command = "ffffd200", sep = "ff8c8c8c", target = "ff4fd1c5", cond = "ffc9a0ff",
        badcond = "ffff5a5a", pending = "ff71d5ff", unknown = "ffff5a5a",
    },
    ref = Api.refLink,
}

local db, macro
local tab = "tracked" -- or "game"

local f = CreateFrame("Frame", "MacroScopeFrame", UIParent, "ButtonFrameTemplate")
f:SetSize(W, H)
f:SetPoint("CENTER")
f:SetFrameStrata("HIGH")
f:SetToplevel(true)
f:SetMovable(true)
f:SetClampedToScreen(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", f.StopMovingOrSizing)
f:Hide()
ButtonFrameTemplate_HidePortrait(f)
if f.SetTitle then f:SetTitle("MacroScope") end
tinsert(UISpecialFrames, f:GetName()) -- Esc closes

local function tooltip(owner, title, text)
    owner:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        if text then GameTooltip:AddLine(text, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", GameTooltip_Hide)
end

local function button(parent, text, w, font)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetText(text)
    b:SetNormalFontObject(font or "GameFontNormal")
    b:SetHighlightFontObject("GameFontHighlight")
    b:SetDisabledFontObject("GameFontDisable")
    b:SetSize(w or (b:GetFontString():GetStringWidth() + 24), BUTTON_H)
    return b
end

---------------------------------------------------------------- sidebar: tabs + list

local tabTracked = button(f, L.tabTracked, SIDEBAR_W / 2 - 2)
tabTracked:SetPoint("TOPLEFT", 12, -32)
local tabGame = button(f, L.tabGame, SIDEBAR_W / 2 - 2)
tabGame:SetPoint("LEFT", tabTracked, "RIGHT", 4, 0)
tooltip(tabGame, L.tabGame, L.tabGameTip)

local sidebar = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
sidebar:SetPoint("TOPLEFT", 10, -32 - BUTTON_H - 6)
sidebar:SetPoint("BOTTOMLEFT", 10, 40)
sidebar:SetWidth(SIDEBAR_W)

local sideAction = button(f, L.newMacro, SIDEBAR_W)
sideAction:SetPoint("BOTTOMLEFT", 10, 8)

local emptyList = sidebar:CreateFontString(nil, "OVERLAY", "GameFontDisable")
emptyList:SetPoint("TOPLEFT", 16, -16)
emptyList:SetPoint("TOPRIGHT", -16, -16)
emptyList:SetJustifyH("LEFT")
emptyList:SetText(L.noGameMacros)

local rows = {}
local selectMacro, showTab, importMacro

-- Picks up the game macro behind a list entry (ours: by its game name) for dropping on an action bar.
local function pickupMacro(name, isGameName)
    local m = not isGameName and Macro.get(db, name)
    local wowName = isGameName and name or (m and m.wowName)
    if not Api.pickupMacro(wowName) then UIErrorsFrame:AddMessage(L.saveFirst, 1, 0.1, 0.1) end
end

local function getRow(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Button", nil, sidebar)
    r:SetSize(SIDEBAR_W - 8, ROW_H)
    r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * ROW_H)
    r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    r.selected = r:CreateTexture(nil, "BACKGROUND")
    r.selected:SetAllPoints()
    r.selected:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
    r.selected:SetBlendMode("ADD")
    r.selected:SetVertexColor(1, 0.82, 0, 0.6)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(28, 28)
    r.icon:SetPoint("LEFT", 6, 0)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightMedium")
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 10, 0)
    r.text:SetPoint("RIGHT", -24, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.note = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.note:SetPoint("RIGHT", -8, 0)
    r.dirty = r:CreateTexture(nil, "OVERLAY")
    r.dirty:SetSize(14, 14)
    r.dirty:SetPoint("RIGHT", -6, 0)
    r.dirty:SetTexture("Interface\\COMMON\\Indicator-Yellow")
    r:SetScript("OnClick", function(self)
        if self.game then importMacro(self.game) else selectMacro(self.name) end
    end)
    r:RegisterForDrag("LeftButton")
    r:SetScript("OnDragStart", function(self)
        if self.game then pickupMacro(self.game.name, true) else pickupMacro(self.name) end
    end)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.game then
            GameTooltip:SetText(self.game.name, 1, 1, 1)
            GameTooltip:AddLine(self.game.body, 0.8, 0.8, 0.8)
            GameTooltip:AddLine(self.tracked and L.alreadyTracked or L.clickImport, 1, 0.82, 0, true)
        else
            GameTooltip:SetText(self.name, 1, 1, 1)
            if self.dirty:IsShown() then GameTooltip:AddLine(L.unsaved, 1, 0.82, 0) end
        end
        GameTooltip:AddLine(L.dragTip, 0.6, 0.8, 1, true)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = r
    return r
end

local function trackedWowNames()
    local set = {}
    for _, name in ipairs(Macro.names(db)) do
        local m = Macro.get(db, name)
        set[m.wowName or name] = name
    end
    return set
end

-- shortcut: no scrolling; ~16 rows fit, enough for a first version
local function refreshSidebar()
    local entries = {}
    if tab == "tracked" then
        for _, name in ipairs(Macro.names(db)) do
            local m = Macro.get(db, name)
            local kind, id = Macro.firstRef(m.source)
            entries[#entries + 1] = { name = name, icon = kind and Api.icon(kind, id), selected = m == macro,
                dirty = m.source ~= m.written }
        end
    else
        local tracked = trackedWowNames()
        for _, g in ipairs(Api.gameMacros()) do
            entries[#entries + 1] = { game = g, name = g.name, icon = g.icon, tracked = tracked[g.name],
                note = tracked[g.name] and L.inList or (g.perCharacter and L.character or L.account) }
        end
    end
    for i = 1, math.max(#entries, #rows) do
        local e, r = entries[i], rows[i]
        if e then
            r = getRow(i)
            r.name, r.game, r.tracked = e.name, e.game, e.tracked
            r.icon:SetTexture(e.icon or 134400)
            r.icon:SetDesaturated(e.tracked and true or false)
            r.text:SetText(e.name)
            if e.tracked then r.text:SetTextColor(0.5, 0.5, 0.5) else r.text:SetTextColor(1, 1, 1) end
            r.note:SetText(e.note or "")
            r.selected:SetShown(e.selected or false)
            r.dirty:SetShown(e.dirty or false)
            r:Show()
        elseif r then
            r:Hide()
        end
    end
    emptyList:SetShown(tab == "game" and #entries == 0)
    if tab == "tracked" then tabTracked:LockHighlight() tabGame:UnlockHighlight()
    else tabGame:LockHighlight() tabTracked:UnlockHighlight() end
    sideAction:SetText(tab == "tracked" and L.newMacro or L.importAll)
end

---------------------------------------------------------------- header + modifier toolbar

-- The current macro's icon: drag it onto an action bar.
local macroIcon = CreateFrame("Button", nil, f)
macroIcon:SetSize(36, 36)
macroIcon:SetPoint("TOPLEFT", LEFT, -30)
macroIcon.icon = macroIcon:CreateTexture(nil, "ARTWORK")
macroIcon.icon:SetAllPoints()
macroIcon:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
macroIcon:RegisterForDrag("LeftButton")
macroIcon:SetScript("OnDragStart", function() pickupMacro(macro.name) end)
tooltip(macroIcon, L.dragTip, L.dragIconTip)

local nameLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
nameLabel:SetPoint("LEFT", macroIcon, "RIGHT", 14, 0)
nameLabel:SetText(L.name)

local macroPanel = button(f, L.macroPanel)
macroPanel:SetPoint("TOPRIGHT", -12, -34)
tooltip(macroPanel, L.macroPanel, L.macroPanelTip)
macroPanel:SetScript("OnClick", function()
    f:Hide()
    Api.showMacroFrame()
end)

local nameBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
nameBox:SetSize(240, BUTTON_H)
nameBox:SetPoint("LEFT", nameLabel, "RIGHT", 14, 0)
nameBox:SetFontObject("GameFontHighlightMedium")
nameBox:SetAutoFocus(false)
nameBox:SetMaxLetters(16) -- game macro name limit

local perChar = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
perChar:SetSize(30, 30)
perChar:SetPoint("LEFT", nameBox, "RIGHT", 20, 0)
perChar.label = perChar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
perChar.label:SetPoint("LEFT", perChar, "RIGHT", 2, 0)
perChar.label:SetText(L.perChar)
tooltip(perChar, L.perChar, L.perCharTip)

local inset = f.Inset
inset:ClearAllPoints()
inset:SetPoint("TOPLEFT", LEFT - 6, -150)
inset:SetPoint("BOTTOMRIGHT", -10, 40)

local edit = CreateFrame("EditBox", nil, inset)
local toolButtons = {}
local onToggle

local function toolbarRow(y, label, list)
    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("TOPLEFT", LEFT, y - 7)
    fs:SetWidth(90)
    fs:SetJustifyH("LEFT")
    fs:SetText(label)
    local prev
    for _, cond in ipairs(list) do
        local b = button(f, cond, nil, "GameFontHighlight")
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", LEFT + 94, y) end
        b:SetScript("OnClick", function() onToggle(cond) end)
        tooltip(b, cond, (L.desc[cond] or "") .. "\n" .. L.toggleTip)
        toolButtons[cond] = b
        prev = b
    end
end
toolbarRow(-78, L.target, TARGETS)
toolbarRow(-112, L.conditions, CONDITIONS)

---------------------------------------------------------------- editor

local font = CreateFont("MacroScopeEditorFont")
font:CopyFontObject(ChatFontNormal)
font:SetFont((ChatFontNormal:GetFont()), 18, "")

edit:SetMultiLine(true)
edit:SetAutoFocus(false)
edit:SetFontObject(font)
edit:SetSpacing(6)
edit:SetMaxLetters(0)
edit:SetTextInsets(16, 16, 16, 16)
edit:SetPoint("TOPLEFT", 2, -2)
edit:SetPoint("BOTTOMRIGHT", -2, 2)
edit:SetScript("OnEscapePressed", edit.ClearFocus)

local hint = inset:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
hint:SetPoint("CENTER", 0, -10)
hint:SetWidth(520)
hint:SetSpacing(6)
hint:SetText(L.hint)

-- Clicking empty space under the text focuses the editor at the end.
inset:EnableMouse(true)
inset:SetScript("OnMouseDown", function()
    edit:SetFocus()
    edit:SetCursorPosition(#edit:GetText())
end)

local counter = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightMedium")
counter:SetPoint("BOTTOMLEFT", LEFT, 14)
local counterHover = CreateFrame("Frame", nil, f)
counterHover:SetAllPoints(counter)

local status = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
status:SetPoint("LEFT", counter, "RIGHT", 20, 0)
status:SetPoint("RIGHT", f, "BOTTOMRIGHT", -410, 14)
status:SetJustifyH("LEFT")
status:SetWordWrap(false)

local save = button(f, L.save, 190)
save:SetPoint("BOTTOMRIGHT", -10, 8)

local untrack = button(f, L.untrack, 190)
untrack:SetPoint("RIGHT", save, "LEFT", -8, 0)
tooltip(untrack, L.untrack, L.untrackTip)

local rendered -- last successful render: what the game will get

local function firstUnknown(src)
    for _, sp in ipairs(Syntax.scan(src)) do
        local arg = string.sub(src, sp.s, sp.e)
        if sp.kind == "arg" and not string.find(arg, "^" .. Macro.TOKEN .. "$") and not string.find(arg, "^%d+$")
            and not Api.resolve(arg) then
            return arg
        end
    end
end

local function updateStatus()
    local text, a, b = Macro.render(macro.source, Api.lookup) -- text, count | nil, err, count?
    rendered = text
    local count = text and a or b
    counter:SetText(count and (count .. " / " .. Macro.MAX_CHARS) or "")
    if count and count > Macro.MAX_CHARS then counter:SetTextColor(1, 0.35, 0.35) else counter:SetTextColor(1, 1, 1) end
    local unknown = firstUnknown(macro.source)
    local msg, r, g, bl
    r, g, bl = 1, 0.82, 0
    if a == "too long" then
        msg, r, g, bl = L.tooLong, 1, 0.35, 0.35
    elseif not text then
        msg, r, g, bl = L.noSpell:format(tonumber(string.match(a, "%d+")) or 0), 1, 0.35, 0.35
    elseif unknown then
        msg, r, g, bl = L.unknown:format(unknown), 1, 0.35, 0.35
    elseif macro.source ~= macro.written then
        msg = L.unsaved
    else
        msg, r, g, bl = L.upToDate, 0.6, 0.6, 0.6
    end
    status:SetText(msg)
    status:SetTextColor(r, g, bl)
    save:SetEnabled(text ~= nil and string.find(macro.source, "%S") ~= nil)
    hint:SetShown(not string.find(macro.source, "%S"))
    local kind, id = Macro.firstRef(macro.source)
    macroIcon.icon:SetTexture(kind and Api.icon(kind, id) or 134400)
    macroIcon.icon:SetDesaturated(not macro.wowName) -- not in the game yet: nothing to drag
    refreshSidebar()
end

counterHover:SetScript("OnEnter", function(self)
    if not rendered then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L.gameText, 1, 0.82, 0)
    GameTooltip:AddLine(rendered, 1, 1, 1)
    GameTooltip:Show()
end)
counterHover:SetScript("OnLeave", GameTooltip_Hide)

local busy -- set while we rewrite the EditBox ourselves

local function sourceCursor()
    local raw = edit:GetText()
    return Editor.fromRaw(raw, edit:HasFocus() and edit:GetCursorPosition() or #raw)
end

local function updateToolbar()
    local src, c = sourceCursor()
    local set = edit:HasFocus() and Syntax.conditionsAt(src, c) or {}
    for cond, b in pairs(toolButtons) do
        if set[cond] then b:LockHighlight() else b:UnlockHighlight() end
    end
end

-- Show a source with the caret at source position c (nil: leave the caret alone).
local function setSource(src, c)
    macro.source = src
    local raw, rc = Editor.toRaw(src, c, style, Api.resolve)
    busy = true
    if raw ~= edit:GetText() then edit:SetText(raw) end
    if c then edit:SetCursorPosition(rc) end
    busy = false
    updateStatus()
    updateToolbar()
end

-- Re-read what the user typed or pasted: link resolved names (any language), recolour, keep the caret.
local function recolor(trackCaret)
    if busy or not macro then return end
    local raw = edit:GetText()
    local cur = trackCaret and edit:GetCursorPosition() or nil
    local src, out, rc = Editor.update(raw, cur, style, Api.resolve)
    macro.source = src
    if out ~= raw then
        busy = true
        edit:SetText(out)
        if cur then edit:SetCursorPosition(rc) end
        busy = false
    end
    updateStatus()
    updateToolbar()
end

-- Caret history: the EditBox may move the caret for Alt+arrows before OnArrowPressed runs.
local caretNow, caretPrev, caretTime

edit:SetScript("OnTextChanged", function(_, userInput) if userInput then recolor(true) end end)
edit:SetScript("OnCursorChanged", function(self)
    local pos = self:GetCursorPosition()
    if pos ~= caretNow then caretPrev, caretNow, caretTime = caretNow, pos, GetTime() end
    recolor(true)
end)
edit:SetScript("OnEditFocusLost", function() recolor(false) end)

-- Alt+Up / Alt+Down move the current line, as in an IDE.
edit:SetScript("OnArrowPressed", function(self, key)
    if not IsAltKeyDown() or (key ~= "UP" and key ~= "DOWN") then return end
    local caret = (caretTime == GetTime() and caretPrev) or self:GetCursorPosition()
    local src, c = Editor.fromRaw(self:GetText(), caret)
    local out, nc = Syntax.moveLine(src, c, key == "UP" and -1 or 1)
    if out == src then return end
    setSource(out, nc)
    local rc = self:GetCursorPosition()
    C_Timer.After(0, function() -- in case the EditBox moves the caret after this handler
        busy = true
        self:SetCursorPosition(rc)
        busy = false
    end)
end)

-- Mouse position → source position. Row from the line height, column by measuring the rendered prefix.
-- shortcut: assumes no wrapped lines (macro lines are short, the editor is wide); add wrap handling if it bites.
local INSET = 16
local measure = inset:CreateFontString(nil, "BACKGROUND")
measure:SetFontObject(font)
measure:SetSpacing(6)
measure:SetAlpha(0)
measure:SetPoint("TOPLEFT")

local function textWidth(raw)
    measure:SetText(raw)
    return (measure.GetUnboundedStringWidth or measure.GetStringWidth)(measure)
end

local function sourceAtMouse(src)
    local scale = edit:GetEffectiveScale()
    local mx, my = GetCursorPosition()
    local x = mx / scale - edit:GetLeft() - INSET
    local y = edit:GetTop() - my / scale - INSET
    measure:SetText("A")
    local h1 = measure:GetStringHeight()
    measure:SetText("A\nA")
    local row = math.max(0, math.floor(y / (measure:GetStringHeight() - h1)))
    local ls = 1
    for _ = 1, row do
        local nl = string.find(src, "\n", ls, true)
        if not nl then return nil end -- below the last line
        ls = nl + 1
    end
    local le = (string.find(src, "\n", ls, true) or #src + 1) - 1
    if ls > #src and row > 0 then return nil end
    local raw = Editor.toRaw(src, nil, style, Api.resolve)
    local _, rawStart = Editor.toRaw(src, ls - 1, style, Api.resolve)
    local best, bestD = le, math.huge
    for p = ls - 1, le do
        if not string.find(string.sub(src, p + 1, p + 1), "[\128-\191]") then -- UTF-8 character boundary
            local _, rc = Editor.toRaw(src, p, style, Api.resolve)
            local d = math.abs(textWidth(string.sub(raw, rawStart + 1, rc)) - x)
            if d < bestD then best, bestD = p, d end
        end
    end
    return best
end

-- Drop where the mouse is: on a command line only the skill is written; elsewhere a new /cast (/use) line.
local function dropRef()
    local kind, id = Api.takeCursor()
    if not kind then return end
    local src = macro.source
    local p = string.find(src, "%S") and sourceAtMouse(src) or nil
    src, p = Syntax.dropRef(src, p, Macro.token(kind, id), kind == "item")
    edit:SetFocus()
    setSource(src, p)
end
edit:SetScript("OnReceiveDrag", dropRef)
edit:HookScript("OnMouseUp", function() if GetCursorInfo() then dropRef() end end)
inset:SetScript("OnReceiveDrag", dropRef)

function onToggle(cond)
    local src, c = sourceCursor()
    src, c = Syntax.toggleCondition(src, c, cond)
    edit:SetFocus()
    setSource(src, c)
end

---------------------------------------------------------------- actions

function selectMacro(name)
    if macro then edit:ClearFocus() end
    macro = Macro.get(db, name)
    db.last = name
    nameBox:SetText(name)
    perChar:SetChecked(macro.perCharacter)
    busy = true
    edit:SetText("")
    busy = false
    setSource(macro.source, nil)
end

function showTab(which)
    tab = which
    refreshSidebar()
end

-- Takes a macro from the game's list under MacroScope: names (any language) become ID references.
-- It is marked unsaved; "Save to game" rewrites that same game macro in the rendered form.
local function track(g)
    local m = Macro.new(Macro.get(db, g.name) and Macro.freeName(db, g.name) or g.name)
    m.source = (Editor.linkify(g.body, nil, Api.resolve))
    m.wowName, m.perCharacter = g.name, g.perCharacter
    Macro.save(db, m)
    return m
end

function importMacro(g)
    local tracked = trackedWowNames()[g.name]
    local m = tracked and Macro.get(db, tracked) or track(g)
    tab = "tracked"
    selectMacro(m.name)
end

tabTracked:SetScript("OnClick", function() showTab("tracked") end)
tabGame:SetScript("OnClick", function() showTab("game") end)

sideAction:SetScript("OnClick", function()
    if tab == "game" then
        local tracked, last = trackedWowNames(), nil
        for _, g in ipairs(Api.gameMacros()) do
            if not tracked[g.name] then last = track(g) end
        end
        tab = "tracked"
        if last then selectMacro(last.name) else refreshSidebar() end
        return
    end
    local m = Macro.new(Macro.freeName(db, L.macroBase))
    Macro.save(db, m)
    selectMacro(m.name)
    edit:SetFocus() -- ready for typing or Ctrl+V of a macro in any language
end)

local function rename(self)
    local name = strtrim(self:GetText())
    if name ~= "" and name ~= macro.name and not Macro.rename(db, macro, name) then
        UIErrorsFrame:AddMessage(L.nameTaken, 1, 0.1, 0.1)
    end
    self:SetText(macro.name)
    db.last = macro.name
    refreshSidebar()
end
nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
nameBox:SetScript("OnEditFocusLost", rename)
nameBox:SetScript("OnEscapePressed", function(self) self:SetText(macro.name) self:ClearFocus() end)

perChar:SetScript("OnClick", function(self) macro.perCharacter = self:GetChecked() and true or false end)

save:SetScript("OnClick", function()
    recolor(false)
    if not rendered then return end
    local result, err = Api.writeMacro(macro.wowName, macro.name, rendered, macro.perCharacter)
    if result then
        macro.written, macro.wowName = macro.source, macro.name
        UIErrorsFrame:AddMessage(result == "queued" and L.queued or L.saved, 0.1, 1, 0.1)
    else
        UIErrorsFrame:AddMessage("MacroScope: " .. err, 1, 0.1, 0.1)
    end
    updateStatus()
end)

untrack:SetScript("OnClick", function()
    Macro.delete(db, macro.name)
    local first = Macro.names(db)[1]
    if not first then
        first = Macro.freeName(db, L.macroBase)
        Macro.save(db, Macro.new(first))
    end
    macro = nil
    selectMacro(first)
end)

---------------------------------------------------------------- lifecycle

-- Re-render saved macros in this client's language (spell names are looked up by ID).
local function resync()
    local n = 0
    for _, name in ipairs(Macro.names(db)) do
        local m = Macro.get(db, name)
        local text = m.written and m.wowName and Macro.render(m.written, Api.lookup)
        local body = text and Api.macroBody(m.wowName)
        if body and body ~= text and Api.writeMacro(m.wowName, m.wowName, text, m.perCharacter) then n = n + 1 end
    end
    if n > 0 then print("|cff00ccffMacroScope:|r " .. L.resynced:format(n)) end
end

-- Opens the window. gameName: a macro selected in the standard macro window, opened (imported if needed).
local function openWindow(gameName)
    local game
    for _, g in ipairs(gameName and Api.gameMacros() or {}) do
        if g.name == gameName then game = g end
    end
    f:Show()
    if game then return importMacro(game) end
    local name = db.last and Macro.get(db, db.last) and db.last or Macro.names(db)[1]
    if not name then
        name = Macro.freeName(db, L.macroBase)
        Macro.save(db, Macro.new(name))
    end
    selectMacro(name)
end

-- A "MacroScope" button in the standard macro window (Blizzard_MacroUI loads on demand).
local hooked
local function hookMacroFrame()
    if not MacroFrame or hooked then return end
    hooked = true
    local b = button(MacroFrame, "MacroScope")
    b:SetHeight(22)
    if MacroNewButton then b:SetPoint("RIGHT", MacroNewButton, "LEFT", -6, 0) else b:SetPoint("TOPRIGHT", -40, -28) end
    tooltip(b, "MacroScope", L.openFromPanelTip)
    b:SetScript("OnClick", function()
        local name = Api.selectedGameMacro()
        HideUIPanel(MacroFrame)
        openWindow(name)
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:RegisterEvent("UPDATE_MACROS")
events:SetScript("OnEvent", function(_, event, arg)
    if event == "ADDON_LOADED" and arg == addonName then
        MacroScopeDB = MacroScopeDB or {}
        db = MacroScopeDB
        for _, m in pairs(db.macros or {}) do m.source = m.source or "" end -- the first draft had no source
    elseif event == "ADDON_LOADED" and arg == "Blizzard_MacroUI" then
        hookMacroFrame()
    elseif event == "PLAYER_LOGIN" then
        hookMacroFrame() -- in case the macro window loaded before us
        resync()
    elseif not (f:IsShown() and macro) then
        return
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        setSource(macro.source, nil) -- item names arrive late on first sight
    elseif event == "UPDATE_MACROS" then
        refreshSidebar()
    end
end)

SLASH_MACROSCOPE1 = "/macroscope"
SLASH_MACROSCOPE2 = "/ms"
SlashCmdList.MACROSCOPE = function(msg)
    if strtrim(msg or "") == "minimap" then return ns.Minimap.toggle() end
    if f:IsShown() then f:Hide() else openWindow() end
end
