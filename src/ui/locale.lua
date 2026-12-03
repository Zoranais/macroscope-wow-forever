-- UI strings. English default, ruRU override.
local _, ns = ...

local L = {
    tabTracked = "MacroScope",
    tabGame = "From the game",
    tabGameTip = "Macros made in the standard /macro window. Click one to take it under MacroScope.",
    noGameMacros = "The game has no macros yet.",
    alreadyTracked = "Already in MacroScope: click to open.",
    clickImport = "Click to import: spell names become references that follow the client language.",
    inList = "in list",
    character = "character",
    account = "account",
    importAll = "Import all",
    dragTip = "Drag onto an action bar",
    dragIconTip = "Drag this icon onto an action bar to place the macro. Save it to the game first.",
    saveFirst = "Save the macro to the game first",
    macroPanel = "Macro window",
    macroPanelTip = "Open the standard macro window.",
    openFromPanelTip = "Open the selected macro in MacroScope.",
    minimapLeft = "Left click: open / close",
    minimapRight = "Right click: macro window",
    minimapDrag = "Drag to move. /ms minimap hides the button.",
    minimapHidden = "minimap button hidden (/ms minimap to show it).",
    minimapShown = "minimap button shown.",
    newMacro = "New macro",
    macroBase = "Macro",
    name = "Name",
    perChar = "This character only",
    perCharTip = "Applies when the game macro is created for the first time.",
    target = "Target",
    conditions = "Conditions",
    toggleTip = "Click to add to the clause under the cursor; click again to remove.",
    save = "Save to game",
    untrack = "Stop tracking",
    untrackTip = "Removes the macro from this list. The macro in the game stays.",
    hint = "Drag a spell or item here from the spellbook, bags or action bars, type a macro, "
        .. "or paste one with Ctrl+V. Macros in any client language are recognised.",
    tooLong = "Longer than 255 characters: the game would cut it. Shorten it.",
    noSpell = "No data for spell %d yet.",
    unknown = "Not recognised: %s",
    unsaved = "Not saved to the game yet",
    upToDate = "Saved to the game",
    saved = "Saved",
    queued = "Will be saved after combat",
    nameTaken = "That name is already used",
    gameText = "What the game gets",
    resynced = "%d macro(s) re-rendered for this client's language.",
    desc = {
        ["@target"] = "current target", ["@mouseover"] = "unit under the mouse", ["@focus"] = "focus",
        ["@player"] = "yourself", ["@targettarget"] = "target's target",
        ["@cursor"] = "ground at the mouse (area spells)",
        help = "only a friendly unit", harm = "only a hostile unit", nodead = "unit is alive",
        exists = "unit exists", ["mod:shift"] = "Shift held", ["mod:ctrl"] = "Ctrl held", ["mod:alt"] = "Alt held",
        combat = "in combat", nocombat = "out of combat",
    },
}

if GetLocale() == "ruRU" then
    L.tabTracked = "MacroScope"
    L.tabGame = "Из игры"
    L.tabGameTip = "Макросы из стандартного окна /macro. Клик берёт макрос под MacroScope."
    L.noGameMacros = "В игре пока нет макросов."
    L.alreadyTracked = "Уже в MacroScope: клик откроет его."
    L.clickImport = "Клик импортирует: имена навыков станут ссылками и будут следовать языку клиента."
    L.inList = "в списке"
    L.character = "персонаж"
    L.account = "общий"
    L.importAll = "Импортировать все"
    L.dragTip = "Перетащите на панель команд"
    L.dragIconTip = "Перетащите иконку на панель команд, чтобы поставить макрос. Сначала сохраните его в игру."
    L.saveFirst = "Сначала сохраните макрос в игру"
    L.macroPanel = "Окно макросов"
    L.macroPanelTip = "Открыть стандартное окно макросов."
    L.openFromPanelTip = "Открыть выбранный макрос в MacroScope."
    L.minimapLeft = "Левый клик: открыть / закрыть"
    L.minimapRight = "Правый клик: окно макросов"
    L.minimapDrag = "Перетащите, чтобы сдвинуть. /ms minimap прячет кнопку."
    L.minimapHidden = "кнопка у миникарты скрыта (/ms minimap вернёт её)."
    L.minimapShown = "кнопка у миникарты показана."
    L.newMacro = "Новый макрос"
    L.macroBase = "Макрос"
    L.name = "Имя"
    L.perChar = "Только этот персонаж"
    L.perCharTip = "Действует, когда макрос создаётся в игре впервые."
    L.target = "Цель"
    L.conditions = "Условия"
    L.toggleTip = "Добавить в часть макроса под курсором; повторный клик убирает."
    L.save = "Сохранить в игру"
    L.untrack = "Убрать из списка"
    L.untrackTip = "Убирает макрос из этого списка. Макрос в игре остаётся."
    L.hint = "Перетащите сюда заклинание или предмет из книги, сумок или панелей, напишите макрос "
        .. "или вставьте готовый через Ctrl+V. Макросы на любом языке клиента распознаются."
    L.tooLong = "Длиннее 255 символов: игра обрежет макрос. Сократите."
    L.noSpell = "Пока нет данных о заклинании %d."
    L.unknown = "Не распознано: %s"
    L.unsaved = "Ещё не сохранено в игру"
    L.upToDate = "Сохранено в игре"
    L.saved = "Сохранено"
    L.queued = "Сохранится после боя"
    L.nameTaken = "Это имя уже занято"
    L.gameText = "Что получит игра"
    L.resynced = "Макросов пересобрано под язык клиента: %d."
    L.desc = {
        ["@target"] = "текущая цель", ["@mouseover"] = "юнит под мышью", ["@focus"] = "фокус",
        ["@player"] = "на себя", ["@targettarget"] = "цель цели",
        ["@cursor"] = "в точку под мышью (площадные заклинания)",
        help = "только союзник", harm = "только враг", nodead = "цель жива", exists = "цель есть",
        ["mod:shift"] = "зажат Shift", ["mod:ctrl"] = "зажат Ctrl", ["mod:alt"] = "зажат Alt",
        combat = "в бою", nocombat = "вне боя",
    }
end

ns.L = L
