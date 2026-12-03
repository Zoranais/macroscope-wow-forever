-- Pure Lua 5.1: macro syntax scanner and condition editing. Works on source text (with ID tokens) and on
-- plain macro text alike. Positions are byte offsets (1-based inclusive spans; cursors are "bytes before").
local _, ns = ...

local Syntax = {}
ns.Syntax = Syntax

-- Commands whose arguments are spells/items.
Syntax.SPELL_COMMANDS = {
    cast = true, use = true, castsequence = true, castrandom = true, userandom = true,
    showtooltip = true, show = true, cancelaura = true,
}

local CONDS = {}
for w in string.gmatch("actionbar bar bonusbar btn button canexitvehicle channeling combat cursor dead equipped"
    .. " worn exists extrabar flyable flying form stance group harm help indoors outdoors known modifier mod"
    .. " mounted overridebar party raid pet petbattle possessbar resting shapeshift spec stealth swimming talent"
    .. " unithasvehicleui vehicleui", "%S+") do
    CONDS[w] = true
end

local function knownCond(word)
    word = string.lower(word)
    return CONDS[word] or (string.sub(word, 1, 2) == "no" and CONDS[string.sub(word, 3)]) or false
end

-- s..e trimmed of spaces (and a leading "!" for args). Returns s, e or nil when empty.
local function trim(text, s, e, bang)
    local skip = bang and "^[%s!]" or "^%s"
    while s <= e and string.find(text, skip, s) do s = s + 1 end
    while e >= s and string.find(text, "^%s", e) do e = e - 1 end
    if s <= e then return s, e end
end

local function scanConds(text, s, e, add)
    local p = s
    while p <= e do
        local comma = string.find(text, ",", p, true)
        if not comma or comma > e then comma = e + 1 end
        local a, b = trim(text, p, comma - 1)
        if a then
            local item = string.sub(text, a, b)
            local word = string.match(item, "^(%a+)")
            if string.sub(item, 1, 1) == "@" or string.find(item, "^target=") then
                add(a, b, "target")
            else
                add(a, b, word and knownCond(word) and "cond" or "badcond")
            end
        end
        if comma <= e then add(comma, comma, "sep") end
        p = comma + 1
    end
end

local function scanClause(text, s, e, spellArgs, add)
    local p = s
    while true do
        local bs = string.match(text, "^%s*()%[", p)
        if not bs or bs > e then break end
        local be = string.find(text, "]", bs, true)
        if not be or be > e then add(bs, e, "badcond") return end
        add(bs, bs, "sep")
        scanConds(text, bs + 1, be - 1, add)
        add(be, be, "sep")
        p = be + 1
    end
    if not spellArgs then return end
    local rs, re = string.find(text, "^%s*reset=%S*", p) -- /castsequence reset=...
    if rs and re <= e then
        add(string.find(text, "r", rs, true), re, "cond")
        p = re + 1
    end
    while p <= e do
        local comma = string.find(text, ",", p, true)
        if not comma or comma > e then comma = e + 1 end
        local a, b = trim(text, p, comma - 1, true)
        if a then add(a, b, "arg") end
        if comma <= e then add(comma, comma, "sep") end
        p = comma + 1
    end
end

local function scanLine(text, s, e, add)
    local cmd, ce = string.match(text, "^([#/][%w_]+)()", s)
    if not cmd or ce - 1 > e then return end
    local name = string.lower(string.sub(cmd, 2))
    local meta = string.sub(cmd, 1, 1) == "#"
    add(s, ce - 1, meta and "meta" or "command")
    if meta and name ~= "show" and name ~= "showtooltip" then return end
    local spellArgs = Syntax.SPELL_COMMANDS[name]
    local p = ce
    while p <= e do
        local semi = string.find(text, ";", p, true)
        if not semi or semi > e then semi = e + 1 end
        scanClause(text, p, semi - 1, spellArgs, add)
        if semi <= e then add(semi, semi, "sep") end
        p = semi + 1
    end
end

-- Returns spans { s, e, kind } in order. kind: meta, command, sep, target, cond, badcond, arg.
-- Bytes not covered by a span are plain text.
function Syntax.scan(text)
    local spans = {}
    local function add(s, e, kind) spans[#spans + 1] = { s = s, e = e, kind = kind } end
    local pos = 1
    while pos <= #text do
        local nl = string.find(text, "\n", pos, true) or (#text + 1)
        scanLine(text, pos, nl - 1, add)
        pos = nl + 1
    end
    return spans
end

local function lineAt(text, c)
    local s = c
    while s > 0 and string.sub(text, s, s) ~= "\n" do s = s - 1 end
    local e = string.find(text, "\n", c + 1, true)
    return s + 1, (e or #text + 1) - 1
end

local LIST_COMMANDS = { castsequence = true, castrandom = true, userandom = true }

local function splice(text, from, to, ins) -- replace bytes from..to (to = from - 1: pure insert)
    return string.sub(text, 1, from - 1) .. ins .. string.sub(text, to + 1), from - 1 + #ins
end

-- Drops a skill token where the mouse released it: p = source position under the mouse, nil = below the text.
-- Empty line → "/cast <token>" ("/use" for items). A line with any command (/cast, /use, #showtooltip, /target…)
-- gets only the skill: the argument under the mouse is replaced; otherwise the clause's argument is filled,
-- replaced, or (for /castsequence-style lists) extended. A plain text line gets a new "/cast" line below it.
-- Returns new text, cursor after the token.
function Syntax.dropRef(text, p, token, isItem)
    local cmd = (isItem and "/use " or "/cast ") .. token
    if not p then
        if not string.find(text, "%S") then return splice("#showtooltip\n", 14, 13, cmd) end
        if string.sub(text, -1) ~= "\n" then text = text .. "\n" end
        p = #text
    end
    local ls, le = lineAt(text, p)
    local line = string.sub(text, ls, le)
    if not string.find(line, "%S") then return splice(text, ls, le, cmd) end
    local name = string.match(line, "^[#/]([%w_]+)")
    name = name and string.lower(name)
    if not name then return splice(text, le + 1, le, "\n" .. cmd) end -- plain text line

    local rp = p - (ls - 1) -- position within the line
    local spans = Syntax.scan(line)
    local function clauseOf(pos) -- number of ';' before pos
        local n = 0
        for _, sp in ipairs(spans) do
            if sp.kind == "sep" and sp.s < pos and string.sub(line, sp.s, sp.s) == ";" then n = n + 1 end
        end
        return n
    end
    local clause, last = clauseOf(rp + 1), nil
    for _, sp in ipairs(spans) do
        if sp.kind == "arg" then
            if rp >= sp.s - 1 and rp <= sp.e then return splice(text, ls - 1 + sp.s, ls - 1 + sp.e, token) end
            if clauseOf(sp.s) == clause then last = sp end
        end
    end
    if last and LIST_COMMANDS[name] then return splice(text, ls + last.e, ls - 1 + last.e, ", " .. token) end
    if last then return splice(text, ls - 1 + last.s, ls - 1 + last.e, token) end
    -- empty clause: after its last non-space character
    local cend = #line
    for _, sp in ipairs(spans) do
        if sp.kind == "sep" and string.sub(line, sp.s, sp.s) == ";" and clauseOf(sp.s) == clause then
            cend = sp.s - 1
        end
    end
    local q = cend
    while q > 0 and string.find(string.sub(line, q, q), "%s") do q = q - 1 end
    local glue = string.find(string.sub(line, q, q), "[%[!]") and "" or " "
    return splice(text, ls + q, ls - 1 + cend, glue .. token) -- also eats the clause's trailing spaces
end

-- Swaps the line under cursor c with the one above (dir -1) or below (dir 1). The caret stays on the moved line.
function Syntax.moveLine(text, c, dir)
    local lines = {}
    for l in string.gmatch(text .. "\n", "(.-)\n") do lines[#lines + 1] = l end
    local idx, start = 1, 0
    while idx < #lines and c > start + #lines[idx] do
        start = start + #lines[idx] + 1
        idx = idx + 1
    end
    local j = idx + dir
    if j < 1 or j > #lines then return text, c end
    local col = c - start
    lines[idx], lines[j] = lines[j], lines[idx]
    local newStart = 0
    for k = 1, j - 1 do newStart = newStart + #lines[k] + 1 end
    return table.concat(lines, "\n"), newStart + col
end

local function isTarget(item)
    return string.sub(item, 1, 1) == "@" or string.find(item, "^target=") ~= nil
end

-- Condition group of the clause under cursor c: ce (end of command word + 1), cs/cend (clause bounds),
-- gs/ge (brackets, nil if none), items (trimmed conditions). Nil when the line is not a command.
local function clauseAt(text, c)
    local ls, le = lineAt(text, c)
    local ce = string.match(text, "^[#/][%w_]+()", ls)
    if not ce or ce - 1 > le then return nil end
    -- clause bounds: [cs, ce2] within the line, split by ';'
    local cs, cend = ce, le
    local p = ce
    while true do
        local semi = string.find(text, ";", p, true)
        if not semi or semi > le then break end
        if semi < c + 1 then cs = semi + 1 else cend = semi - 1 break end
        p = semi + 1
    end
    local gs = string.match(text, "^%s*()%[", cs)
    local ge = gs and gs <= cend and string.find(text, "]", gs, true)
    local items = {}
    if ge and ge <= cend then
        for item in string.gmatch(string.sub(text, gs + 1, ge - 1), "[^,]+") do
            item = string.match(item, "^%s*(.-)%s*$")
            if item ~= "" then items[#items + 1] = item end
        end
    else
        gs, ge = nil, nil
    end
    return { ce = ce, cs = cs, cend = cend, gs = gs, ge = ge, items = items }
end

-- Set of conditions in the clause under cursor c ({ ["@focus"] = true, ... }).
function Syntax.conditionsAt(text, c)
    local set, cl = {}, clauseAt(text, c)
    for _, item in ipairs(cl and cl.items or {}) do set[item] = true end
    return set
end

-- Toggles a condition in the clause under cursor c. A target ("@focus") replaces the clause's current target.
-- The line must be a command line. Returns new text, new cursor (unchanged when nothing applies).
function Syntax.toggleCondition(text, c, cond)
    local cl = clauseAt(text, c)
    if not cl then return text, c end
    local ce, cs, cend, gs, ge, items = cl.ce, cl.cs, cl.cend, cl.gs, cl.ge, cl.items
    local found
    for i, item in ipairs(items) do
        if item == cond then found = i end
    end
    if found then
        table.remove(items, found)
    else
        for i = #items, 1, -1 do
            if isTarget(cond) and isTarget(items[i]) then table.remove(items, i) end
        end
        table.insert(items, isTarget(cond) and 1 or #items + 1, cond)
    end
    local group = #items > 0 and ("[" .. table.concat(items, ",") .. "]") or ""
    local from, to
    if gs then
        from, to = gs, ge
        if group == "" then -- drop the space that followed the removed group
            local sp = string.match(text, "^ +()", ge + 1)
            if sp and sp - 1 <= cend then to = sp - 1 end
        end
    else
        -- no group yet: insert after the leading space of the clause
        local first = string.match(text, "^%s*()", cs)
        from, to = first, first - 1
        if first == cs and cs == ce then group = " " .. group end -- "/cast" with nothing after it
        group = group .. " "
    end
    local out = string.sub(text, 1, from - 1) .. group .. string.sub(text, to + 1)
    local delta = #group - (to - from + 1)
    if c >= to then c = c + delta elseif c >= from then c = from - 1 + #group end
    return out, c
end
