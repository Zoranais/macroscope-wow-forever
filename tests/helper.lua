-- Loads src/core the way the TOC does: every file gets (addonName, ns).
local ns = {}
for _, f in ipairs({ "src/core/macro.lua", "src/core/syntax.lua", "src/core/editor.lua", "src/core/names.lua" }) do
    assert(loadfile(f))("MacroScope", ns)
end

ns.names = { [1759] = "Коварный удар", [21082] = "Печать воина Света", [20306] = "Печать воина Света" }
ns.subtexts = { [1759] = "Уровень 4", [21082] = "Уровень 1", [20306] = "Уровень 4" }
ns.lookup = {
    name = function(id) return ns.names[id] end,
    subtext = function(id) return ns.subtexts[id] end,
}
-- Mimics Api.resolve on a ruRU paladin/rogue.
ns.resolve = function(text)
    if text == "Коварный удар" then return "spell", 1759 end
    if text == "Печать воина Света" then return "spell", 20306 end
    if text == "Печать воина Света(Уровень 1)" then return "rank", 21082 end
end
ns.style = {
    color = { command = "ffffd200", target = "ff4fd1c5", cond = "ffc9a0ff", badcond = "ffff5a5a",
        sep = "ff8c8c8c", meta = "ff8fa6c4", pending = "ff71d5ff", unknown = "ffff5a5a" },
    ref = function(kind, id)
        return "|cff71d5ff|Hmsref:" .. kind .. ":" .. id .. "|h|T136243:0|t " .. (ns.names[id] or "?") .. "|h|r"
    end,
}
return ns
