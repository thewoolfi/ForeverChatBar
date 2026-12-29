# ForeverChatBar 1.0.1

## English

- **Fixed: an error with a gamepad** (`ADDON_ACTION_FORBIDDEN`, `SetPreferredGamepadInteractTarget()`). It showed up when you had clicked a chat button and later closed a window with the gamepad, for example the Chat Channels window. Thank you for the report!
- **Fixed: in fights the game could block your own messages** after you had used a chat button, until the next `/reload`. The notes for 1.0.0 promised the opposite, and that was wrong.
- Both had one cause: the addon opened the chat input itself, and the game no longer trusted it after that. Now a click on a button works like a click on a channel or a player's name in the chat window, and the game opens the input. The text you have already typed still stays.
- The right-click menus look and work as before but are now the addon's own: a game menu opened by an addon causes the same gamepad error.
- Keys bound to the buttons now go through the game's own "open chat" and "reply". A button bound to the mouse wheel only picks the chat: press Enter to open it. The whisper key needs somebody to answer; to type a name, click the whisper button.
- Shift-click on a chat's button now opens the Chat Channels window, as on the game's own chat links.
- **Sticky** no longer changes the game's own setting. Your choices are kept.

## Русский

- **Исправлена ошибка с геймпадом** (`ADDON_ACTION_FORBIDDEN`, `SetPreferredGamepadInteractTarget()`). Она появлялась, если нажать кнопку чата, а потом закрыть какое-нибудь окно геймпадом, например окно каналов чата. Спасибо за сообщение!
- **Исправлено: в бою игра могла блокировать ваши собственные сообщения**, если до этого вы пользовались кнопками чата, — до следующего `/reload`. В описании 1.0.0 было обещано обратное, и это была ошибка.
- Причина у обоих сбоев одна: аддон сам открывал поле ввода чата, и после этого игра ему не доверяла. Теперь щелчок по кнопке работает как щелчок по каналу или имени игрока в окне чата: поле открывает сама игра. Уже набранный текст по-прежнему остаётся.
- Меню по ПКМ выглядят и работают как раньше, но теперь это собственные меню аддона: меню игры, открытое аддоном, вызывает ту же ошибку с геймпадом.
- Клавиши, назначенные на кнопки, теперь передаются самой игре: её действиям «открыть чат» и «ответить». Кнопка, назначенная на колесо мыши, только выбирает чат — откройте его клавишей Enter. Клавише шепота нужен адресат; чтобы ввести имя, нажмите кнопку шепота.
- Shift+ЛКМ по кнопке чата теперь открывает окно каналов чата, как и на ссылках чата самой игры.
- «Запоминать» больше не меняет настройку самой игры. Ваш выбор сохранён.
