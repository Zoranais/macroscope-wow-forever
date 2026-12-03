-- Pure Lua 5.1: macro storage and rendering. No WoW API here (tested with busted).
-- A macro's source is its text with every skill replaced by an ID token:
--   {spell:ID} bare name, casts the highest known rank (auto-upgrades)
--   {rank:ID}  "Name(<rank subtext>)", a rank the user locked on purpose
--   {item:ID}  rendered as item:ID
-- The real WoW macro is rendered from the source in the client's language.
local _, ns = ...

local Macro = {}
ns.Macro = Macro

Macro.MAX_CHARS = 255 -- EditMacro truncates silently past this (UTF-8 characters, not bytes)
Macro.TOKEN = "{(%a+):(%d+)}"

function Macro.token(kind, id)
    return "{" .. kind .. ":" .. id .. "}"
end

function Macro.new(name)
    return { name = name, perCharacter = true, source = "" }
end

-- Counts UTF-8 characters (same result as the client's strlenutf8): every byte that is not a continuation byte.
function Macro.charlen(s)
    return select(2, string.gsub(s, "[^\128-\191]", ""))
end

-- lookup = { name = function(spellID) -> localized name, subtext = function(spellID) -> "Уровень 4" }.
-- Returns text, charCount; or nil, error, charCount?.
function Macro.render(source, lookup)
    local missing
    local text = string.gsub(source, Macro.TOKEN, function(kind, id)
        id = tonumber(id)
        if kind == "item" then return "item:" .. id end
        local name = lookup.name(id)
        if not name then missing = missing or id return nil end
        local sub = kind == "rank" and lookup.subtext(id)
        if sub and sub ~= "" then name = name .. "(" .. sub .. ")" end
        return name
    end)
    if missing then return nil, "no name for spell " .. missing end
    local n = Macro.charlen(text)
    if n > Macro.MAX_CHARS then return nil, "too long", n end
    return text, n
end

-- First token in the source, for the sidebar icon. Returns kind, id or nil.
function Macro.firstRef(source)
    local kind, id = string.match(source, Macro.TOKEN)
    return kind, tonumber(id)
end

-- Persistence: db is the SavedVariables table; macros are kept by name.
function Macro.save(db, macro)
    db.macros = db.macros or {}
    db.macros[macro.name] = macro
end

function Macro.get(db, name)
    return db.macros and db.macros[name]
end

function Macro.delete(db, name)
    if db.macros then db.macros[name] = nil end
end

function Macro.rename(db, macro, newName)
    if newName == macro.name or Macro.get(db, newName) then return false end
    Macro.delete(db, macro.name)
    macro.name = newName
    Macro.save(db, macro)
    return true
end

function Macro.names(db)
    local list = {}
    for name in pairs(db.macros or {}) do list[#list + 1] = name end
    table.sort(list)
    return list
end

-- First free "<base> N" name.
function Macro.freeName(db, base)
    local i = 1
    while Macro.get(db, base .. " " .. i) do i = i + 1 end
    return base .. " " .. i
end
