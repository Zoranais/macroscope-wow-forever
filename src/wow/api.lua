-- Thin WoW API layer: names, icons, name→ID resolution, cursor reading, protected macro writes out of combat.
local _, ns = ...

local Api = {}
ns.Api = Api

local SPELL_COLOR = "ff71d5ff" -- the client's own spell-link colour

Api.lookup = {
    name = function(id) return C_Spell.GetSpellName(id) end,
    subtext = function(id) return C_Spell.GetSpellSubtext(id) end,
}

local function spellID(name)
    local info = C_Spell.GetSpellInfo(name)
    return info and info.spellID
end

-- A specific spell rank → token kind/id: a lower rank that "Name(rank)" can cast stays locked to that rank;
-- anything else becomes the bare name (highest known rank, auto-upgrades).
local function spellRef(id)
    local name, sub = C_Spell.GetSpellName(id), C_Spell.GetSpellSubtext(id)
    local highest = name and spellID(name)
    if highest and highest ~= id and sub and sub ~= "" and spellID(name .. "(" .. sub .. ")") == id then
        return "rank", id
    end
    return "spell", highest or id
end

-- All-languages dictionary, filled by the MacroScope_Names load-on-demand addon on first use.
MacroScopeNames = ns.Names.new()
local namesLoaded
local function dictionary()
    if namesLoaded == nil then
        local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
        namesLoaded = load and load("MacroScope_Names") and true or false
    end
    return namesLoaded and MacroScopeNames
end

local isKnown = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsPlayerSpell or function() return false end

-- Typed or pasted text → "spell"|"rank"|"item", id; or nil.
-- Client language first; then the dictionary, so macros written on another client language resolve too.
function Api.resolve(text)
    local id = spellID(text)
    if id then
        local bare = string.match(text, "^(.-)%s*%(.*%)$")
        if bare and spellID(bare) ~= id then return "rank", id end
        return "spell", id
    end
    local itemID = C_Item.GetItemInfoInstant(text)
    if itemID then return "item", itemID end
    local dict = dictionary()
    local kind
    if dict then kind, id = ns.Names.pick(dict, text, function(s) return isKnown(s) and true or false end) end
    if kind == "spell" then return spellRef(id) end
    return kind, id
end

-- Object on the cursor → kind, id (clears the cursor), or nil.
function Api.takeCursor()
    local kind, a, _, id = GetCursorInfo()
    local refKind, refID
    if kind == "spell" and id then
        refKind, refID = spellRef(id)
    elseif kind == "item" and a then
        refKind, refID = "item", a
    end
    if refKind then ClearCursor() end
    return refKind, refID
end

function Api.icon(kind, id)
    if kind == "item" then return C_Item.GetItemIconByID(id) end
    return C_Spell.GetSpellTexture(id)
end

-- Display name and colour of a reference.
function Api.describe(kind, id)
    if kind == "item" then
        local quality = C_Item.GetItemQualityByID(id)
        local hex = quality and select(4, C_Item.GetItemQualityColor(quality))
        hex = hex and string.match(hex, "(%x%x%x%x%x%x%x%x)$") or "ffffffff"
        return C_Item.GetItemNameByID(id) or ("item:" .. id), hex
    end
    local name = C_Spell.GetSpellName(id) or ("spell:" .. id)
    local sub = kind == "rank" and C_Spell.GetSpellSubtext(id)
    if sub and sub ~= "" then name = name .. "(" .. sub .. ")" end
    return name, SPELL_COLOR
end

-- Raw EditBox link for a token: icon + name in the skill's colour, carrying the ID.
function Api.refLink(kind, id)
    local name, hex = Api.describe(kind, id)
    local icon = Api.icon(kind, id) or 134400
    return "|c" .. hex .. "|Hmsref:" .. kind .. ":" .. id .. "|h|T" .. icon .. ":0|t " .. name .. "|h|r"
end

-- Macros in the game's own list: { name, icon, body, perCharacter }. Character macros start at index 121.
function Api.gameMacros()
    local list = {}
    local nAccount, nChar = GetNumMacros()
    local function add(i, perCharacter)
        local name, icon, body = GetMacroInfo(i)
        if name then list[#list + 1] = { name = name, icon = icon, body = body or "", perCharacter = perCharacter } end
    end
    for i = 1, nAccount do add(i, false) end
    for i = 121, 120 + nChar do add(i, true) end
    return list
end

-- Puts the game macro on the cursor so it can be dropped on an action bar. False if it does not exist yet.
function Api.pickupMacro(name)
    local index = name and GetMacroIndexByName(name) or 0
    if index == 0 then return false end
    PickupMacro(index)
    return true
end

-- The standard macro window (Blizzard_MacroUI, load-on-demand).
function Api.showMacroFrame()
    if ShowMacroFrame then return ShowMacroFrame() end
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if load then load("Blizzard_MacroUI") end
    if MacroFrame then ShowUIPanel(MacroFrame) end
end

-- Name of the macro selected in the standard macro window, if any.
function Api.selectedGameMacro()
    local index = MacroFrame and MacroFrame.GetSelectedIndex and MacroFrame:GetSelectedIndex()
    if index and MacroFrame.GetMacroDataIndex then index = MacroFrame:GetMacroDataIndex(index) end -- tab offset
    return index and GetMacroInfo(index) or nil
end

function Api.macroBody(name)
    local index = GetMacroIndexByName(name)
    return index > 0 and GetMacroBody(index) or nil
end

local pending = {} -- name -> { oldName, body, perCharacter }, written on PLAYER_REGEN_ENABLED

local function write(oldName, name, body, perCharacter)
    local index = GetMacroIndexByName(oldName or name)
    if index > 0 then
        EditMacro(index, name, nil, body)
        return GetMacroIndexByName(name)
    end
    return CreateMacro(name, "INV_MISC_QUESTIONMARK", body, perCharacter)
end

-- Writes (or renames + writes) the game macro now, or queues it in combat. Returns "saved"|"queued" or nil, err.
function Api.writeMacro(oldName, name, body, perCharacter)
    if InCombatLockdown() then
        pending[name] = { oldName = oldName, body = body, perCharacter = perCharacter }
        return "queued"
    end
    local ok, index = pcall(write, oldName, name, body, perCharacter)
    if not ok then return nil, tostring(index) end
    if not index or index == 0 then return nil, "no free macro slot" end
    return "saved"
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function()
    for name, p in pairs(pending) do
        local ok, err = Api.writeMacro(p.oldName, name, p.body, p.perCharacter)
        print("|cff00ccffMacroScope:|r " .. name .. ": " .. (ok or ("error: " .. err)))
        pending[name] = nil
    end
end)
