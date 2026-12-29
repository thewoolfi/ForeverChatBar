# Publishing ForeverChatBar

The page texts: `README.md` is the GitHub page; `docs/curseforge.md` is the CurseForge description (choose the
Markdown editor and paste the whole file). Below are the short fields and settings, in English and Russian.

## GitHub repository

- **Repository**: `thewoolfi/ForeverChatBar`, public.
- **About** (one field; ForeverTrading and ForeverNet use English there):
  - EN: One-click chat buttons for World of Warcraft: Forever (Say, Party, Guild, whispers, channels), in the
    spirit of the classic ChatBar.
  - RU: Кнопки чата в один клик для World of Warcraft: Forever («Сказать», группа, гильдия, шепот, каналы) по
    мотивам классического ChatBar.
- **Website**: the CurseForge page, once it is public.
- **Topics**: `world-of-warcraft`, `wow-forever`, `wow-addon`, `warcraft`, `warcraft-addon`, `wow`, `forever`,
  `chat`, `chatbar`, `chat-buttons`, `lua`, `curseforge`.

## CurseForge project

- **Game**: World of Warcraft, game version WoW Forever 1.60.1 (as ForeverTrading and ForeverNet).
- **Name**: ForeverChatBar
- **Summary** (one line, shown in search results, not on the page):
  - EN: One-click chat buttons above the chat window: Say, Party, Guild, whispers and every channel, in the spirit
    of the classic ChatBar.
  - RU: Кнопки чата над окном чата: «Сказать», группа, гильдия, шепот и все каналы в один клик — по мотивам
    классического ChatBar.
- **Main category**: Chat & Communication.
- **Comments**: on (the description invites bug reports in the comments).
- **Description**: Markdown editor, `docs/curseforge.md`.
- **License**: Apache License 2.0, as the repository's LICENSE.
- **Logo**: a square PNG of at least 400×400, original art (not a game icon, not one colour). Not made yet.
- **Images**: `docs/screenshots/bar.png` (square buttons with letters above them, Russian client). Worth adding
  from the game: the default round buttons, the options menu (right-click an end of the bar), the options page
  (*Esc > Options > AddOns*), a button's menu. An uploaded image can also go at the top of the description.
- **Source**: https://github.com/thewoolfi/ForeverChatBar
- **Issues**: https://github.com/thewoolfi/ForeverChatBar/issues
- **Donations**: the Boosty link is at the bottom of the description, where CurseForge asks donation links to be.

## Releases

CurseForge project 1874596 (https://www.curseforge.com/wow/addons/foreverchatbar) takes the releases from GitHub
itself: a webhook of the repository (push events) tells it about a new tag, and it packages the tag with `.pkgmeta`
and `CHANGELOG.md`.

1. Push `main` and the `vX.Y.Z` tag. The release workflow runs the tests and makes the GitHub release; CurseForge
   makes its own file from the same tag within a minute or so. A new project's files show up only after moderation.
2. Don't add `## X-Curse-Project-ID` to the TOC together with a `CF_API_KEY` secret: the packager would then upload
   the same release a second time.
3. When `docs/curseforge.md` changed, paste it into the project's description (the webhook doesn't do that).
