-- Pure Lua 5.1: converts between the EditBox's raw text and the stored source, keeping the cursor in place.
-- Raw text = source with colour codes for syntax and every ID token shown as a hyperlink
-- ("|cff..|Hmsref:spell:ID|h|T<icon>:0|t Name|h|r"); the client treats links as one unit while editing.
-- Cursors are byte counts before the caret (EditBox:GetCursorPosition()).
local _, ns = ...
local Macro, Syntax = ns.Macro, ns.Syntax

local Editor = {}
ns.Editor = Editor

local TOKEN_ONLY = "^" .. Macro.TOKEN .. "$"

local function linkToken(data)
    local kind, id = string.match(data, "^msref:(%a+):(%d+)$")
    if kind then return Macro.token(kind, id) end
    kind, id = string.match(data, "^(%a+):(%d+)") -- links pasted from chat or tooltips
    if kind == "spell" or kind == "item" then return Macro.token(kind, id) end
end

-- Raw EditBox text → source. cursor may be nil (no caret to track). Returns source, cursor.
function Editor.fromRaw(raw, cursor)
    local out, n, oc, i = {}, 0, nil, 1
    while i <= #raw do
        local j, piece = i, nil
        if string.find(raw, "^|c%x%x%x%x%x%x%x%x", i) then
            j = i + 9
        elseif string.find(raw, "^|r", i) then
            j = i + 1
        elseif string.find(raw, "^|T", i) and string.find(raw, "|t", i + 2, true) then
            j = string.find(raw, "|t", i + 2, true) + 1
        elseif string.find(raw, "^|H.-|h.-|h", i) then
            local data, text, after = string.match(raw, "^|H(.-)|h(.-)|h()", i)
            j = after - 1
            piece = linkToken(data) or string.gsub(text, "|T.-|t", "")
        elseif string.find(raw, "^||", i) then
            j, piece = i + 1, "||"
        else
            piece = string.sub(raw, i, i)
        end
        if cursor and not oc and cursor <= i - 1 then oc = n end
        if piece then out[#out + 1] = piece n = n + #piece end
        if cursor and not oc and cursor < j then oc = n end -- caret inside a unit → after it
        i = j + 1
    end
    return table.concat(out), cursor and (oc or n) or nil
end

-- Turns resolvable names (and item:ID) into ID tokens, except the argument under the caret (still being typed).
-- resolve(text) -> kind ("spell"|"rank"|"item"), id; or nil.
function Editor.linkify(src, c, resolve)
    local spans = Syntax.scan(src)
    for k = #spans, 1, -1 do
        local sp = spans[k]
        if sp.kind == "arg" and not (c and c >= sp.s - 1 and c <= sp.e) then
            local arg = string.sub(src, sp.s, sp.e)
            local tok
            if string.find(arg, TOKEN_ONLY) or string.find(arg, "^%d+$") then
                tok = nil -- already a token / an inventory slot number
            elseif string.match(arg, "^item:(%d+)$") then
                tok = Macro.token("item", string.match(arg, "^item:(%d+)$"))
            else
                local kind, id = resolve(arg)
                if kind then tok = Macro.token(kind, id) end
            end
            if tok then
                src = string.sub(src, 1, sp.s - 1) .. tok .. string.sub(src, sp.e + 1)
                if c and c > sp.e then c = c + #tok - (sp.e - sp.s + 1) end
            end
        end
    end
    return src, c
end

-- Source → raw EditBox text. style.color[kind] = "ffRRGGBB" (kinds from Syntax.scan plus "pending", "unknown");
-- style.ref(kind, id) = raw link text for a token. Returns raw, raw cursor.
function Editor.toRaw(src, c, style, resolve)
    local out, n, rc, i = {}, 0, nil, 1
    local function emit(s) out[#out + 1] = s n = n + #s end
    local function plain(s, e)
        if c and not rc and c >= s - 1 and c <= e then rc = n + (c - (s - 1)) end
        emit(string.sub(src, s, e))
    end
    for _, sp in ipairs(Syntax.scan(src)) do
        if sp.s > i then plain(i, sp.s - 1) end
        local text = string.sub(src, sp.s, sp.e)
        local kind, id = string.match(text, TOKEN_ONLY)
        if c and not rc and c <= sp.s - 1 then rc = n end
        if kind and sp.kind == "arg" then
            emit(style.ref(kind, tonumber(id)))
            if c and not rc and c < sp.e then rc = n end
        else
            local k = sp.kind
            if k == "arg" then
                k = string.find(text, "^%d+$") and "slot" or (resolve(text) and "pending" or "unknown")
            end
            local col = style.color[k]
            if col then emit("|c" .. col) end
            local start = n
            emit(text)
            if col then emit("|r") end
            if c and not rc and c <= sp.e then rc = start + (c - (sp.s - 1)) end
        end
        i = sp.e + 1
    end
    if i <= #src then plain(i, #src) end
    return table.concat(out), rc or n
end

-- One editing step: raw text + caret in, stored source + recoloured raw text + caret out.
function Editor.update(raw, cursor, style, resolve)
    local src, c = Editor.fromRaw(raw, cursor)
    src, c = Editor.linkify(src, c, resolve)
    local out, rc = Editor.toRaw(src, c, style, resolve)
    return src, out, rc
end
