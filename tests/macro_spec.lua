local ns = dofile("tests/helper.lua")
local Macro = ns.Macro

describe("Macro.render", function()
    it("renders spells as bare names, locked ranks with subtext, items as item:ID", function()
        local src = "#showtooltip\n/cast [@mouseover,help] {spell:20306}; {rank:21082}\n/use [mod:shift] {item:6948}"
        assert.equal("#showtooltip\n/cast [@mouseover,help] Печать воина Света; Печать воина Света(Уровень 1)\n"
            .. "/use [mod:shift] item:6948", Macro.render(src, ns.lookup))
    end)

    it("keeps unresolved text as typed", function()
        assert.equal("/say hi {x}", Macro.render("/say hi {x}", ns.lookup))
    end)

    it("fails when a spell name is unknown", function()
        local text, err = Macro.render("/cast {spell:999}", ns.lookup)
        assert.is_nil(text)
        assert.matches("999", err)
    end)

    it("counts UTF-8 characters, not bytes", function()
        assert.equal(3, Macro.charlen("жжж"))
        assert.equal(5, Macro.charlen("a\nжbc"))
    end)

    it("refuses to render past 255 characters", function()
        -- "#showtooltip" = 12; each "\n/cast Коварный удар" = 20 → 12 + 12*20 = 252 fits, 13 → 272 does not
        local src = "#showtooltip" .. string.rep("\n/cast {spell:1759}", 12)
        local text, n = Macro.render(src, ns.lookup)
        assert.truthy(text)
        assert.equal(252, n)
        local text2, err, n2 = Macro.render(src .. "\n/cast {spell:1759}", ns.lookup)
        assert.is_nil(text2)
        assert.equal("too long", err)
        assert.equal(272, n2)
    end)

    it("finds the first reference", function()
        assert.same({ "item", 5 }, { Macro.firstRef("/use {item:5}\n/cast {spell:1}") })
        assert.is_nil(Macro.firstRef("#showtooltip"))
    end)
end)

describe("Macro storage", function()
    it("saves, renames, lists and deletes by name", function()
        local db = {}
        local a, b = Macro.new("B"), Macro.new("A")
        Macro.save(db, a)
        Macro.save(db, b)
        assert.same({ "A", "B" }, Macro.names(db))
        assert.is_false(Macro.rename(db, a, "A")) -- taken
        assert.is_true(Macro.rename(db, a, "C"))
        assert.equal(a, Macro.get(db, "C"))
        assert.is_nil(Macro.get(db, "B"))
        Macro.delete(db, "C")
        assert.same({ "A" }, Macro.names(db))
        assert.equal("A 1", Macro.freeName(db, "A"))
    end)
end)
