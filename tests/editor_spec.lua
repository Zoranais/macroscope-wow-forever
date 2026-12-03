local ns = dofile("tests/helper.lua")
local Editor = ns.Editor

local LINK = "|cff71d5ff|Hmsref:spell:20306|h|T136243:0|t Печать воина Света|h|r"

describe("Editor", function()
    it("round-trips source through raw text", function()
        local src = "#showtooltip\n/cast [@mouseover,help] {spell:20306}; {rank:21082}\n/use {item:6948}\n/say hi"
        local raw = Editor.toRaw(src, nil, ns.style, ns.resolve)
        assert.equal(src, (Editor.fromRaw(raw)))
    end)

    it("renders a token as a link and colours syntax", function()
        local raw = Editor.toRaw("/cast [@focus] {spell:20306}", nil, ns.style, ns.resolve)
        assert.equal("|cffffd200/cast|r |cff8c8c8c[|r|cff4fd1c5@focus|r|cff8c8c8c]|r " .. LINK, raw)
    end)

    it("turns typed names into tokens once the caret leaves them", function()
        local src, c = Editor.linkify("/cast Коварный удар", 25, ns.resolve) -- caret at end: still typing
        assert.equal("/cast Коварный удар", src)
        assert.equal(25, c)
        src = Editor.linkify("/cast Коварный удар", nil, ns.resolve)
        assert.equal("/cast {spell:1759}", src)
        src = Editor.linkify("/cast Печать воина Света(Уровень 1); item:5; Нечто", nil, ns.resolve)
        assert.equal("/cast {rank:21082}; {item:5}; Нечто", src)
    end)

    it("shifts the caret when text before it is linkified", function()
        local src, c = Editor.linkify("/cast Коварный удар; X", 34, ns.resolve) -- caret after "; X" (bytes)
        assert.equal("/cast {spell:1759}; X", src)
        assert.equal(21, c)
    end)

    it("colours a name still being typed as pending or unknown", function()
        local raw = Editor.toRaw("/cast Коварный удар", 25, ns.style, ns.resolve)
        assert.equal("|cffffd200/cast|r |cff71d5ffКоварный удар|r", raw)
        raw = Editor.toRaw("/cast Нечто", 0, ns.style, ns.resolve)
        assert.equal("|cffffd200/cast|r |cffff5a5aНечто|r", raw)
    end)

    it("keeps the caret on the same character across recolouring", function()
        -- user typed "x" right after the link: raw caret sits after the typed byte
        local raw = "|cffffd200/cast|r " .. LINK .. "; x"
        local src, out, rc = Editor.update(raw, #raw, ns.style, ns.resolve)
        assert.equal("/cast {spell:20306}; x", src)
        assert.equal(#out - 2, rc) -- before the "|r" that closes the pending/unknown "x"
        assert.equal("x", string.sub(out, rc, rc))
    end)

    it("maps a caret inside a link to after the link", function()
        local raw = "/cast " .. LINK
        local _, c = Editor.fromRaw(raw, 6 + 20)
        assert.equal(#"/cast {spell:20306}", c)
    end)

    it("converts links pasted from chat", function()
        assert.equal("/cast {spell:133}", (Editor.fromRaw("/cast |cff71d5ff|Hspell:133:0|h[Fireball]|h|r")))
    end)
end)
