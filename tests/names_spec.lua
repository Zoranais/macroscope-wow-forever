local ns = dofile("tests/helper.lua")
local Names = ns.Names

local function dict()
    local d = Names.new()
    d.addSpell("Fireball", 133, 143, 145)
    d.addSpell("Огненный шар", 133, 143, 145)
    d.addSpell("Fireball", 999) -- same name from another language merges
    d.addItem("Hearthstone", 6948)
    d.setRanks({ 133, 1, 143, 2, 145, 3 })
    return d
end

describe("Names", function()
    it("parses a rank number in any language", function()
        assert.same({ "Fireball", 3 }, { Names.parse("Fireball(Rank 3)") })
        assert.same({ "Огненный шар", 2 }, { Names.parse("Огненный шар (Уровень 2)") })
        assert.same({ "Berserking", nil }, { Names.parse("Berserking(Racial)") })
        assert.same({ "Fireball", nil }, { Names.parse("Fireball") })
    end)

    it("picks the highest rank the player knows", function()
        local known = { [133] = true, [143] = true }
        assert.same({ "spell", 143 }, { Names.pick(dict(), "Огненный шар", function(id) return known[id] end) })
    end)

    it("picks the highest rank when the player knows none", function()
        assert.same({ "spell", 145 }, { Names.pick(dict(), "Fireball", function() return false end) })
    end)

    it("picks the requested rank", function()
        assert.same({ "spell", 133 }, { Names.pick(dict(), "Fireball(Rank 1)", function() return true end) })
        assert.same({ "spell", 143 }, { Names.pick(dict(), "Огненный шар(Уровень 2)", function() return false end) })
    end)

    it("finds items and ignores unknown text", function()
        assert.same({ "item", 6948 }, { Names.pick(dict(), "Hearthstone", function() return false end) })
        assert.is_nil(Names.pick(dict(), "Nothing", function() return false end))
    end)
end)
