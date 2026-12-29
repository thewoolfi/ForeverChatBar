-- ForeverChatBar: texts. English is the key (a missing translation shows the English text);
-- Russian below. The language follows the game client.
local _, FCB = ...

local L = setmetatable({}, { __index = function(_, k) return k end })
FCB.L = L

-- Short labels on the buttons. Keys, not English text, so they need English values too.
local en = {
    ABBR_SAY = "S",
    ABBR_YELL = "Y",
    ABBR_PARTY = "P",
    ABBR_RAID = "R",
    ABBR_RAID_WARNING = "A",
    ABBR_INSTANCE_CHAT = "I",
    ABBR_GUILD = "G",
    ABBR_OFFICER = "O",
    ABBR_WHISPER = "W",
    ABBR_EMOTE = "E",
}

local ru = {}

-- button labels (two letters where one would repeat another button: Группа/Гильдия, Офицер/Объявление)
ru.ABBR_SAY = "С"
ru.ABBR_YELL = "К"
ru.ABBR_PARTY = "Гр"
ru.ABBR_RAID = "Р"
ru.ABBR_RAID_WARNING = "Об"
ru.ABBR_INSTANCE_CHAT = "П"
ru.ABBR_GUILD = "Ги"
ru.ABBR_OFFICER = "О"
ru.ABBR_WHISPER = "Ш"
ru.ABBR_EMOTE = "Э"

-- chat names (used only if the game's own names are missing)
ru["Say"] = "Сказать"
ru["Yell"] = "Крик"
ru["Party"] = "Группа"
ru["Raid"] = "Рейд"
ru["Raid Warning"] = "Объявление рейду"
ru["Instance"] = "Подземелье"
ru["Guild"] = "Гильдия"
ru["Officer"] = "Офицер"
ru["Whisper"] = "Шепот"
ru["Emote"] = "Эмоция"
ru["Channel %d"] = "Канал %d"

-- button tooltips
ru["Left-click: write to this chat"] = "ЛКМ: писать в этот чат"
ru["Left-click: reply to %s"] = "ЛКМ: ответить %s"
ru["Left-click: whisper %s"] = "ЛКМ: шепнуть %s"
ru["Left-click: whisper (type a name)"] = "ЛКМ: шепот (введите имя)"
ru["Right-click: menu"] = "ПКМ: меню"
ru["Drag: move the bar"] = "Перетаскивание: переместить панель"
ru["Right-click: options"] = "ПКМ: настройки"
ru["The bar is locked"] = "Панель закреплена"

-- options menu and Esc > Options > AddOns
ru["Show the bar"] = "Показывать панель"
ru["Vertical bar"] = "Вертикальная панель"
ru["Reverse order"] = "Обратный порядок кнопок"
ru["Large buttons"] = "Большие кнопки"
ru["Button style"] = "Вид кнопок"
ru["Round"] = "Круглые"
ru["Square"] = "Квадратные"
ru["Show button text"] = "Подписи кнопок"
ru["Text on the buttons"] = "Подписи на кнопках"
ru["Off: the text goes above the buttons (beside them on a vertical bar)."] =
    "Выкл.: подписи над кнопками (сбоку - на вертикальной панели)."
ru["Channel numbers on buttons"] = "Номера каналов на кнопках"
ru["Off: the first letter of the channel name."] = "Выкл.: первая буква названия канала."
ru["Flash on new messages"] = "Мигать при новых сообщениях"
ru["Show bar background"] = "Фон панели"
ru["Buttons"] = "Кнопки"
ru["%s (not joined)"] = "%s (нет в канале)"
ru["Hide all buttons"] = "Скрыть все кнопки"
ru["Lock position"] = "Закрепить панель"
ru["Reset position"] = "Вернуть на место"
ru["Position"] = "Расположение"
ru["Puts the bar back above the chat window."] = "Возвращает панель на место над окном чата."
ru["Scale"] = "Масштаб"
ru["Right-click the ends of the bar for these options in game."] = "Эти настройки есть и в игре: ПКМ по краю панели."

-- links (the bar's menu, the options page and the window to copy a link from)
ru["Links"] = "Ссылки"
ru["The project on GitHub"] = "Проект на GitHub"
ru["Support the author"] = "Поддержать автора"
ru["Show link"] = "Показать ссылку"
ru["Opens a window with the link to copy."] = "Откроет окно со ссылкой для копирования."
ru["ForeverChatBar on GitHub"] = "ForeverChatBar на GitHub"
ru["Support ForeverChatBar"] = "Поддержать ForeverChatBar"
ru["Source code, releases and bug reports. Copy the link and open it in your browser:"] =
    "Исходный код, релизы и сообщения об ошибках. Скопируйте ссылку и откройте её в браузере:"
ru["If the addon is useful to you - thank you for your support! Copy the link and open it in your browser:"] =
    "Если аддон вам полезен — спасибо за поддержку! Скопируйте ссылку и откройте её в браузере:"
ru["Ctrl+C to copy"] = "Ctrl+C — скопировать"
ru["Click the link, then Ctrl+C to copy"] = "Щёлкните по ссылке, затем Ctrl+C — скопировать"
ru["Copied"] = "Скопировано"
ru["Close"] = "Закрыть"

-- button menu
ru["Reply to %s"] = "Ответить: %s"
ru["Reply"] = "Ответить"
ru["Whisper %s again"] = "Снова шепнуть: %s"
ru["Whisper again"] = "Снова шепнуть"
ru["Whisper target: %s"] = "Шепнуть цели: %s"
ru["Whisper target"] = "Шепнуть цели"
ru["New whisper"] = "Новый шепот"
ru["List members"] = "Список участников"
ru["Leave channel"] = "Покинуть канал"
ru["Sticky"] = "Запоминать"
ru["Sticky channels"] = "Запоминать каналы"
ru["Enter reopens this chat after you send a message."] = "Enter снова открывает этот чат после отправки сообщения."
ru["Applies to all channels at once (the game keeps one setting for them)."] =
    "Действует на все каналы сразу (в игре это одна настройка)."
ru["Hide this button"] = "Скрыть кнопку"
ru["Unavailable while chat is restricted (boss fight, keystone, PvP match)."] =
    "Недоступно, пока чат ограничен (бой с боссом, ключ, PvP-матч)."

-- slash command
ru["Commands:"] = "Команды:"
ru["options menu"] = "меню настроек"
ru["show or hide the bar"] = "показать или скрыть панель"
ru["lock or unlock the bar"] = "закрепить или открепить панель"
ru["put the bar back above the chat window"] = "вернуть панель на место над чатом"
ru["Bar hidden. /fcb show brings it back."] = "Панель скрыта. Вернуть: /fcb show"
ru["Bar shown."] = "Панель показана."
ru["Bar locked."] = "Панель закреплена."
ru["Bar unlocked."] = "Панель откреплена."
ru["Bar position reset."] = "Панель возвращена на место."

-- key bindings (Esc > Options > Keybindings > AddOns)
ru["Whisper (reply)"] = "Шепот (ответ)"
ru["Press Enter to write to this chat: %s"] = "Нажмите Enter, чтобы писать в этот чат: %s"
ru["Nobody to whisper yet: click the Whisper button and type a name."] =
    "Пока некому шепнуть: нажмите кнопку шепота и введите имя."

for k, v in pairs(en) do rawset(L, k, v) end
if GetLocale and GetLocale() == "ruRU" then
    for k, v in pairs(ru) do rawset(L, k, v) end
end

FCB.LOCALE_RU = ru -- for the tests: every text has a translation
