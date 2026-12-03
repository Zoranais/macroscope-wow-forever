local ns = dofile("tests/helper.lua")
local Syntax = ns.Syntax

local function kinds(text)
    local out = {}
    for _, sp in ipairs(Syntax.scan(text)) do
        out[#out + 1] = sp.kind .. "=" .. string.sub(text, sp.s, sp.e)
    end
    return table.concat(out, " ")
end

describe("Syntax.scan", function()
    it("splits commands, conditions, targets and args", function()
        assert.equal("command=/cast sep=[ target=@mouseover sep=, cond=help sep=] arg={spell:1} sep=; arg=Имя",
            kinds("/cast [@mouseover,help] {spell:1}; Имя"))
    end)

    it("flags unknown conditions and accepts no-prefixes", function()
        assert.equal("command=/cast sep=[ cond=nodead sep=, badcond=wat sep=] arg=X", kinds("/cast [nodead, wat] X"))
    end)

    it("handles castsequence reset and !", function()
        assert.equal("command=/castsequence cond=reset=3 arg=A sep=, arg=B",
            kinds("/castsequence reset=3 !A, B"))
    end)

    it("leaves non-spell commands and plain lines alone", function()
        assert.equal("command=/say", kinds("/say hello, world"))
        assert.equal("", kinds("just text"))
        assert.equal("meta=#showtooltip command=/cast arg=X", kinds("#showtooltip\n/cast X"))
    end)

    it("reports an unclosed condition", function()
        assert.equal("command=/cast badcond=[@focus X", kinds("/cast [@focus X"))
    end)
end)

describe("Syntax.dropRef", function()
    local T = "{spell:1}"

    it("starts an empty macro with #showtooltip and /cast or /use", function()
        assert.same({ "#showtooltip\n/cast {spell:1}", 28 }, { Syntax.dropRef("", nil, T) })
        assert.same({ "#showtooltip\n/use {item:2}", 26 }, { Syntax.dropRef("", nil, "{item:2}", true) })
    end)

    it("adds a /cast line when dropped below the text or on an empty line", function()
        assert.equal("#showtooltip\n/cast A\n/cast {spell:1}", (Syntax.dropRef("#showtooltip\n/cast A", nil, T)))
        assert.equal("/cast A\n/cast {spell:1}\n/cast B", (Syntax.dropRef("/cast A\n\n/cast B", 8, T)))
    end)

    it("writes only the skill on a line that already has a skill command", function()
        assert.same({ "/use {spell:1}", 14 }, { Syntax.dropRef("/use ", 5, T) })
        assert.equal("/cast [@focus] {spell:1}", (Syntax.dropRef("/cast [@focus]", 3, T)))
        assert.equal("#showtooltip {spell:1}\n/cast A", (Syntax.dropRef("#showtooltip\n/cast A", 4, T)))
    end)

    it("replaces the skill under the mouse, or the clause's skill", function()
        assert.equal("/cast [help] {spell:1}; B", (Syntax.dropRef("/cast [help] A; B", 13, T)))
        assert.equal("/cast [help] A; {spell:1}", (Syntax.dropRef("/cast [help] A; B", 17, T)))
        assert.equal("/cast [@focus] {spell:1}", (Syntax.dropRef("/cast [@focus] A", 9, T))) -- over the condition
    end)

    it("fills an empty clause after ;", function()
        assert.equal("/cast [help] A; [harm] {spell:1}", (Syntax.dropRef("/cast [help] A; [harm]", 22, T)))
    end)

    it("extends castsequence lists", function()
        assert.equal("/castsequence reset=3 A, B, {spell:1}", (Syntax.dropRef("/castsequence reset=3 A, B", 15, T)))
    end)

    it("writes only the skill after any command", function()
        assert.equal("/target {spell:1}", (Syntax.dropRef("/target", 3, T)))
        assert.equal("/stopcasting [@focus] {spell:1}", (Syntax.dropRef("/stopcasting [@focus]", 3, T)))
    end)

    it("puts the skill on a new line below a plain text line", function()
        assert.equal("note\n/cast {spell:1}", (Syntax.dropRef("note", 2, T)))
    end)
end)

describe("Syntax.moveLine", function()
    it("swaps with the line above or below and keeps the column", function()
        assert.same({ "/cast B\n/cast A\n/use C", 2 }, { Syntax.moveLine("/cast A\n/cast B\n/use C", 10, -1) })
        assert.same({ "/cast B\n/cast A\n/use C", 10 }, { Syntax.moveLine("/cast A\n/cast B\n/use C", 2, 1) })
    end)

    it("does nothing at the edges", function()
        assert.same({ "a\nb", 0 }, { Syntax.moveLine("a\nb", 0, -1) })
        assert.same({ "a\nb", 3 }, { Syntax.moveLine("a\nb", 3, 1) })
    end)
end)

describe("Syntax.toggleCondition", function()
    it("adds a group to a clause without one", function()
        assert.same({ "/cast [@focus] X", 16 }, { Syntax.toggleCondition("/cast X", 7, "@focus") })
        assert.same({ "/cast [help] ", 13 }, { Syntax.toggleCondition("/cast", 5, "help") })
    end)

    it("replaces the target and appends conditions", function()
        assert.equal("/cast [@focus,harm] X", (Syntax.toggleCondition("/cast [@target,harm] X", 21, "@focus")))
        assert.equal("/cast [@target,harm,nodead] X",
            (Syntax.toggleCondition("/cast [@target,harm] X", 21, "nodead")))
    end)

    it("removes a present condition and an emptied group", function()
        assert.equal("/cast [harm] X", (Syntax.toggleCondition("/cast [@focus,harm] X", 20, "@focus")))
        assert.equal("/cast X", (Syntax.toggleCondition("/cast [help] X", 13, "help")))
    end)

    it("works on the clause under the cursor", function()
        assert.equal("/cast [help] A; [@focus,harm] B",
            (Syntax.toggleCondition("/cast [help] A; [harm] B", 23, "@focus")))
        assert.equal("/cast A; [@player] B", (Syntax.toggleCondition("/cast A; B", 10, "@player")))
    end)

    it("ignores non-command lines", function()
        assert.same({ "hello", 2 }, { Syntax.toggleCondition("hello", 2, "help") })
    end)
end)

describe("Syntax.conditionsAt", function()
    it("lists the conditions of the clause under the cursor", function()
        assert.same({ ["@focus"] = true, harm = true }, Syntax.conditionsAt("/cast [help] A; [@focus, harm] B", 20))
        assert.same({}, Syntax.conditionsAt("/cast A", 3))
        assert.same({}, Syntax.conditionsAt("text", 2))
    end)
end)
