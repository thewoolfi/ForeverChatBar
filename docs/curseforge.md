**A bar of chat buttons above the chat window for World of Warcraft: Forever, in the spirit of the classic ChatBar.** One click and you are writing in Say, Party, Guild, a whisper or any of your channels, and the text you have already typed stays.

*Описание на русском — ниже.*

## Features

- **A button for every chat**: Say, Yell, Party, Raid, Raid Warning, Instance, Guild, Officer, Whisper, Emote and every channel you are in, in your own chat colours. A button shows up only when you can use it: Party in a group, Raid Warning for the raid leader and assistants, Officer for guild officers.
- **Glossy glass buttons** on a thin strip: round or square, normal or large. No letters by default: the colours and tooltips tell the buttons apart. Turn the letters on to see them on the buttons or above them.
- **Left-click** points the chat input at that chat. **Right-click** opens the button's menu:
    - **Sticky**: after you send a message, Enter opens the same chat again. All channels share this setting.
    - **Hide this button**. A channel is hidden by its name, so General stays hidden in every zone.
    - Channels: **List members** and **Leave channel**.
    - Whisper: **Reply**, **Whisper again**, **Whisper target** and **New whisper**.
- **The whisper button** answers whoever whispered you last (Battle.net friends too), otherwise writes to the person you whispered last, otherwise types `/w ` for you to add a name. If you switch to another chat before typing the name, your text comes back.
- **New messages**: a button glows for a few seconds when its chat gets a message (not your own).
- **Key bindings** for every chat type and for channels 1–10.

## Getting started

1. Install the addon with the CurseForge app, or unpack the ZIP into `World of Warcraft\_forever_\Interface\AddOns`.
2. Log in: the bar sits above the chat tabs. Hover a button to see its chat, click it and type.
3. Drag the bar by either end to move it. Right-click an end for the options.

## Options

Right-click an end of the bar, type `/fcb` or open *Esc > Options > AddOns > ForeverChatBar*:

- vertical bar, reverse order, large buttons, round or square buttons;
- letters on the buttons, above them (beside them on a vertical bar) or none; channel numbers or the first letter of the channel's name;
- glow on new messages, the background strip;
- which buttons to show (channels you have left included), hide all buttons;
- lock the bar, put it back above the chat window. The options page also has **Show the bar** and the bar's **scale** (50–200%).

The settings are shared by all the characters on your account.

## Key bindings and commands

- *Esc > Options > Keybindings > AddOns > ForeverChatBar*: Say, Yell, Party, Raid, Raid Warning, Instance, Guild, Officer, Whisper (reply), Emote and Channel 1–10.
- `/fcb` opens the options at the bar. `/fcb show` and `/fcb hide` show or hide the bar, `/fcb lock` and `/fcb unlock` lock or unlock it, `/fcb reset` puts it back above the chat window.

## Boss fights, keystones and PvP matches

WoW Forever plays by the Midnight rules: while the game restricts chat, an addon that has meddled with the chat input can get **your own** messages blocked. ForeverChatBar is made not to:

- it touches the chat input only the way the game's own chat menu does: it picks the input, activates it, sets its chat type or target and refreshes its header;
- it writes nothing into Blizzard's frames and tables, hooks no chat functions and never edits the chat windows' channel lists. That is why the old ChatBar's "block channel" is not here: the chat window's own settings do that;
- from chat events it reads only which chat a message came to and whether it was yours, never the secret text or names;
- **List members** and **Leave channel** are greyed out while the game refuses them.

## Credits

Inspired by **ChatBar** by AnduinLothar, later kept up by yarko and others. ForeverChatBar is written from scratch for WoW Forever and uses no code or artwork from the original.

Found a bug or have an idea? Leave a comment or open an issue on [GitHub](https://github.com/thewoolfi/ForeverChatBar/issues). The source code is on [GitHub](https://github.com/thewoolfi/ForeverChatBar) too.

---

**Панель кнопок чата над окном чата для World of Warcraft: Forever по мотивам классического ChatBar.** Один клик — и вы пишете в «Сказать», группу, гильдию, шепот или любой свой канал, а уже набранный текст остаётся на месте.

## Возможности

- **Кнопка на каждый чат**: «Сказать», «Крик», группа, рейд, объявление рейду, подземелье, гильдия, офицеры, шепот, эмоция и каждый канал, в котором вы состоите, — в цветах вашего чата. Кнопка появляется, только когда ей можно пользоваться: группа — в группе, объявление — у лидера и помощников рейда, офицерский чат — у офицеров гильдии.
- **Глянцевые стеклянные кнопки** на тонкой полосе: круглые или квадратные, обычные или большие. По умолчанию без букв — кнопки различают по цвету и подсказке; подписи можно включить на кнопках или над ними.
- **ЛКМ** переключает поле ввода на этот чат. **ПКМ** открывает меню кнопки:
    - **«Запоминать»**: после отправки сообщения Enter снова открывает тот же чат. У всех каналов эта настройка общая.
    - **«Скрыть кнопку»**. Канал скрывается по названию, поэтому «Общий» скрыт во всех зонах.
    - Для каналов: **«Список участников»** и **«Покинуть канал»**.
    - Для шепота: **«Ответить»**, **«Снова шепнуть»**, **«Шепнуть цели»** и **«Новый шепот»**.
- **Кнопка шепота** отвечает тому, кто шепнул вам последним (в том числе друзьям Battle.net), иначе пишет тому, кому писали вы, иначе вводит `/w ` — остаётся дописать имя. Если переключиться на другой чат, не введя имя, ваш текст вернётся.
- **Новые сообщения**: кнопка несколько секунд светится, когда в её чат приходит сообщение (кроме ваших).
- **Клавиши** для каждого типа чата и каналов 1–10.

## Начало работы

1. Установите аддон через приложение CurseForge или распакуйте ZIP-архив в `World of Warcraft\_forever_\Interface\AddOns`.
2. Зайдите в игру: панель стоит над вкладками чата. Наведите курсор на кнопку, чтобы увидеть её чат, щёлкните и пишите.
3. Панель перетаскивается за любой из краёв. ПКМ по краю открывает настройки.

## Настройки

ПКМ по краю панели, команда `/fcb` или *Esc → Параметры → Модификации → ForeverChatBar*:

- вертикальная панель, обратный порядок кнопок, большие кнопки, круглые или квадратные кнопки;
- подписи на кнопках, над ними (сбоку — на вертикальной панели) или без подписей; номера каналов или первая буква названия канала;
- свечение при новых сообщениях, фон панели;
- какие кнопки показывать (включая каналы, из которых вы вышли), скрыть все кнопки;
- закрепить панель, вернуть её на место над окном чата. На странице настроек есть ещё **«Показывать панель»** и **масштаб** панели (50–200 %).

Настройки общие для всех персонажей учётной записи.

## Клавиши и команды

- *Esc → Параметры → Назначение клавиш → Модификации → ForeverChatBar*: «Сказать», «Крик», группа, рейд, объявление рейду, подземелье, гильдия, офицер, шепот (ответ), эмоция и каналы 1–10.
- `/fcb` открывает настройки у панели. `/fcb show` и `/fcb hide` показывают и скрывают панель, `/fcb lock` и `/fcb unlock` закрепляют и открепляют её, `/fcb reset` возвращает её на место над окном чата.

## Боссы, ключи, PvP-матчи

В WoW Forever действуют правила Midnight: пока игра ограничивает чат, аддон, который вмешивался в поле ввода, может привести к блокировке **ваших собственных** сообщений. ForeverChatBar сделан так, чтобы этого не было:

- с полем ввода он делает ровно то же, что меню чата самой игры: выбирает поле, активирует его, ставит тип чата или адресата и обновляет заголовок;
- ничего не записывает во фреймы и таблицы Blizzard, не перехватывает функции чата и не меняет списки каналов окон чата. Поэтому функции «заблокировать канал» из старого ChatBar здесь нет: это делают настройки самого окна чата;
- из событий чата узнаёт только, в какой чат пришло сообщение и ваше ли оно, — секретный текст и имена не читает;
- **«Список участников»** и **«Покинуть канал»** недоступны, пока игра их запрещает.

## Благодарности

По мотивам аддона **ChatBar** от AnduinLothar, который позже поддерживали yarko и другие. ForeverChatBar написан с нуля для WoW Forever и не использует код или графику оригинала.

Нашли ошибку или есть идея? Напишите в комментариях или в [issues на GitHub](https://github.com/thewoolfi/ForeverChatBar/issues). Исходный код тоже на [GitHub](https://github.com/thewoolfi/ForeverChatBar).

---

Support the author · Поддержать автора: [boosty.to/andrewwoolfi](https://boosty.to/andrewwoolfi)
