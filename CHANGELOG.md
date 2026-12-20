# Changelog

What changed in the app, newest first. Every pull request adds one entry
at the top: the date it was merged, a short title and the pull request,
then a few lines on what changed for the user. The version is not written
here, because it is only known when the release is built: each release's
text on GitHub repeats the entries it contains, with its version. For the
entries before the changelog existed, the version is given at the end of
each entry.

## 2026-12-20: Choose where a new note goes (work, general, private) ([#342](https://github.com/ChristianGeng/roam-graph-mobile/pull/342))

- New: "Places for new notes" in "Folder and index" lists the folders a new note can go to on this device, each with tags its notes get (such as `internal` or `private`); the first is the default. A folder of a further notes folder can be a place, so on the phone a new note can go to the private notes. Without places, new notes go to `roam/` as before.
- New: the capture screen has a "Place" choice when there are two places or more. A note captured from another note, and a new note made for a link, go to that note's place; the AI's `create_node` can name a place. A kept voice recording goes next to its note. Closes #330.

## 2026-12-20: The scan and the change check no longer walk hidden folders or folders outside roam/ ([#339](https://github.com/ChristianGeng/roam-graph-mobile/pull/339))

- Changed: the scan and the 30-second change check list only what the graph reads: `roam/` when the notes folder has one, else the whole folder (a further folder without `roam/`). Hidden folders (`.git`, `.claude`, …) are never entered. A change outside `roam/` is no longer noticed, and images or conflict copies outside `roam/` are no longer found.
- Fixed: on the desktop the app no longer keeps a CPU core partly busy between checks when the notes folder holds large tool folders. Step 1 of #338.

## 2026-12-20: The update notice no longer covers the chat's input field ([#341](https://github.com/ChristianGeng/roam-graph-mobile/pull/341))

- Fixed: "Update available" now appears as a banner at the top of the screen, below the title bar, with "View" and "Later". It moves the screen down a little instead of covering its bottom, so the AI chat's input field stays free. Before, it sat at the bottom and stayed there until it was swiped away. "Later" hides it until the next start, and it closes by itself after 30 seconds; the About page still shows the update. Closes #340.

## 2026-12-17: Several notes folders in one graph ([#335](https://github.com/ChristianGeng/roam-graph-mobile/pull/335))

- Added: "Add notes folder" in "Folder and index" reads another folder (for example the private notes) into the same graph. Links across folders work, each note records its folder, and an ID found in two folders is reported. "Notes folder on the computer with Emacs" can be set for each further folder there.
- Changed: the folder chosen so far stays the first folder; nothing has to be set again. A folder inside another of the graph's folders, or an Emacs folder inside another folder's, is refused with a message. A folder that cannot be read is named in "Folder and index" and can be removed there; the others are still read. "Choose it again" after a refused edit in an added folder renews that folder's write access. Closes #334.

## 2026-11-27: A LaTeX tag in the middle of an align row is drawn at the row's end ([#325](https://github.com/ChristianGeng/roam-graph-mobile/pull/325))

- Fixed: a `\tag{...}` that stands before the last term of a formula row (`a &= b \tag{1} + c`) is now drawn after the row, as amsmath and KaTeX place it, not in the middle. Tags at the end of a row, in braces, in a nested environment (`cases`) or in a comment are drawn where they stand, as before. Closes #313.

## 2026-11-27: A setting saved from an older screen no longer undoes other settings ([#326](https://github.com/ChristianGeng/roam-graph-mobile/pull/326))

- Fixed: a choice made in a dialog or screen that was open while other settings were read or changed now changes only what you chose, so it no longer brings older values back.
- Changed: a setting chosen right after the start is saved once the saved settings are read, so the file is never left with the other settings reset. If the app closes before that, only this choice is lost. Closes #315.

## 2026-11-25: An image model that answers without an image is asked once more ([#321](https://github.com/ChristianGeng/roam-graph-mobile/pull/321))

- Fixed: when the image model finished without an image (Gemini through OpenRouter: "Gemini could not generate an image (STOP)", HTTP 400), the app showed the raw error. It now asks once more, with "Generate an image. Do not answer with text only." before the prompt. If that also gives no image, it says: "The model answered without an image. Try asking more directly, e.g. 'Create an image of …'."; the provider's answer stays in the details. A refusal for the content is not asked again. Closes #320.

## 2026-11-24: Nested formula scripts, matrix columns and PlantUML loops and notes drawn right ([#316](https://github.com/ChristianGeng/roam-graph-mobile/pull/316))

- Fixed: in LaTeX formulas, a superscript or subscript inside another one (`e^{-x^2/2}`, `x_{y_i}`) is now drawn at the smaller script size, and the columns of matrices, `array` and `align` are aligned as written (centred in a `pmatrix`, at the `=` in an `align`).
- Fixed: in PlantUML diagrams, an activity `while` loop is drawn with its loop-back and exit edges, a note in a class diagram (`note right of`) sits beside its class, joined by a dashed line, and in a sequence diagram a labelled message after a note moves down so the note no longer covers its label. Closes #317.

## 2026-11-24: A setting changed right after the start no longer resets the others ([#314](https://github.com/ChristianGeng/roam-graph-mobile/pull/314))

- Fixed: when a view setting was changed in the first moment after the app started, before the saved settings were read, the saved settings other than that one were replaced by the defaults. The change is now added to the saved settings. Closes #310.

## 2026-11-22: LaTeX formulas drawn on the device on every platform, inline ones too ([#311](https://github.com/ChristianGeng/roam-graph-mobile/pull/311))

- Changed: every LaTeX formula is now drawn by the app itself, on Android as on Linux, Windows and macOS, with no WebView: inline formulas (`\( \)`, `$ $`) sit on the line in the colour and size of the text around them (in a heading, the heading's colour), display formulas and environments on their own line. Also in the AI chat. A formula that cannot be drawn shows its source in the code font; a wide inline formula scrolls sideways. Automatic equation numbers are still not shown; a `\tag{...}` is shown after its formula. Closes #308 and #300.

## 2026-11-22: A setting that fails to save right after the start no longer resets the others ([#309](https://github.com/ChristianGeng/roam-graph-mobile/pull/309))

- Fixed: when a view setting was changed in the first moment after the app started and could not be saved, the app showed the default settings instead of those saved before, until the next change or restart. It now shows the saved settings. Closes #296.

## 2026-11-18: The notes folder on the computer with Emacs is a setting ([#306](https://github.com/ChristianGeng/roam-graph-mobile/pull/306))

- Added: Settings, "Note files", has "Notes folder on the computer with Emacs": the `org-roam-directory` there. The paths in the app's database start with it, so they match org-roam's own database and the MCP tools; changing it rebuilds the index. Not set, the desktop uses the notes folder itself and Android uses `/notes/<folder name>`. The index is rebuilt once after the update; to keep the paths as before, set it once to your `org-roam-directory`. Closes #303.

## 2026-11-18: A request refused for its content says so ([#305](https://github.com/ChristianGeng/roam-graph-mobile/pull/305))

- Fixed: when an AI provider refuses a chat or image request because of its content rules (for example Gemini through OpenRouter: "flagged for copyrighted or trademarked material"), the app now says "<provider> refused the request because of its content rules: …" and asks to change the prompt, instead of a plain "answered with an error (HTTP 400)", or "refused the API key" for OpenRouter's moderation. The app does not retry such a refusal itself (no automatic retry, no resend without the image), a chat no longer stops sending images to the model after one, and when the AI's image is refused it is told that the same prompt is refused again. Closes #298.

## 2026-11-16: LaTeX formulas on their own line are drawn on the desktop ([#301](https://github.com/ChristianGeng/roam-graph-mobile/pull/301))

- Added: on Linux, Windows and macOS, display formulas (`\[ \]`, `$$ $$`) and LaTeX environments such as `equation`, `align` and `gather` are drawn by the app instead of showing their source, in the text colour (also in the dark theme); a wide one scrolls sideways. Equation numbers are not shown. A formula that cannot be drawn shows its source. Inline formulas and Android are unchanged. Part of #300.

## 2026-11-15: Anthropic: a follow-up after an empty answer works ([#295](https://github.com/ChristianGeng/roam-graph-mobile/pull/295))

- Fixed: when Claude ended a turn without any text, for example after its tool calls, the next message in that chat failed with HTTP 400. The empty answer is now left out of what is sent, as it already was for Mistral (#79); the chat still shows "The model sent no text." for it. Closes #297.

## 2026-11-15: Source blocks, example blocks and fixed-width lines in a monospace font ([#293](https://github.com/ChristianGeng/roam-graph-mobile/pull/293))

- Changed: source blocks (coloured or plain), example and export blocks, `: ` fixed-width lines and inline source blocks are now shown in a monospace font, as inline `~code~` and `=verbatim=` already were; in notes, help pages and chat answers. Quote and verse blocks and normal text keep their font, and the colours are unchanged. Closes #239 and #238.

## 2026-11-13: PlantUML blocks are drawn on the device ([#292](https://github.com/ChristianGeng/roam-graph-mobile/pull/292))

- Added: a `plantuml` source block without a result image is drawn right below it, as `mermaid` blocks are, labelled "Drawn on the device"; tap it to zoom. The image Emacs made with `:file` is still shown instead when it is in the folder. A block without `@startuml` gets it added, as in Emacs. A source that cannot be drawn shows one line with the error. In the dark theme the drawing is on a light card. Nothing is sent anywhere. Closes #283.

## 2026-11-07: Anthropic's web search keeps to "Most web searches" in every request ([#274](https://github.com/ChristianGeng/roam-graph-mobile/pull/274))

- Fixed: with Anthropic's own web search, pages the AI read with "fetch web page" did not count against Anthropic's search limit, so a message could search and read more than "Most web searches for one message" (with 5: 4 pages, then 5 searches). Anthropic now gets the limit less the pages read, so searches and pages together stay within it. Searches don't change the request's start any more, so the cache keeps working; only a page read does, once. Closes #269.

## 2026-11-07: The Linux installer comes with the release, with its checksum ([#270](https://github.com/ChristianGeng/roam-graph-mobile/pull/270))

Added: every full release carries the Linux installer, `install.sh`, with
`install.sh.sha256`. The README's first install downloads both from the
newest release, checks them with `sha256sum -c`, then runs the installer;
it no longer runs a script from `main`. Closes #249.

## 2026-11-07: Update check: four fixes left from #258 ([#272](https://github.com/ChristianGeng/roam-graph-mobile/pull/272))

- Fixed: a damaged saved time of the last update check no longer resets
  all settings; only that time falls back.
- Fixed: the update check no longer hangs on a stalled name lookup; after
  15 s it counts as offline.
- Fixed: an update that was found is still shown when the time of the
  check can't be saved.
- Fixed: "Update and restart" is disabled, with "Updating…", while the
  installer runs, so it can't run twice, also not from a second About
  page. Closes [#268](https://github.com/ChristianGeng/roam-graph-mobile/issues/268).

## 2026-11-07: Old tool results are shortened in chat requests ([#271](https://github.com/ChristianGeng/roam-graph-mobile/pull/271))

- Changed: in a long chat, a tool result older than 3 of your messages and longer than 2,000 characters (a note the AI read, a web page) goes to the AI as a short note that says what it was; the AI can read it again. It happens in steps, so the provider's cache keeps working: only once such old results add up to about 50,000 characters are they all shortened together, so a single long result is sent whole until then. The chat on screen and the saved chat keep everything, and the chat's size counts what is sent.
- Added: "Shorten old tool results" under AI → Agent and limits, on by default, with the number of messages. Closes #251.

## 2026-11-07: Prompt caching for Mistral, Vercel and OpenRouter, and a cache line per chat ([#265](https://github.com/ChristianGeng/roam-graph-mobile/pull/265))

Added: caching hints for Mistral, Vercel AI Gateway and OpenRouter, so a
long chat costs less. Changed: Anthropic's own web search keeps the same
limit in every request of a message, so the cache holds. Changed: under a
chat, "Input so far: … tokens, … % from the cache". Closes #250.

## 2026-11-07: Desktop: Enter sends in the chat, and a key table in Settings → Keyboard ([#267](https://github.com/ChristianGeng/roam-graph-mobile/pull/267))

Added: on the desktop Enter sends a chat message, Shift+Enter makes a new
line, Ctrl+Enter (Cmd+Enter) sends or saves in the edit screens too.
Added: Settings → Keyboard with a Default and an Emacs set; each key can
be changed or reset. Android keeps Enter as a new line. Closes #256.

## 2026-11-07: Ask AI from the graph starts without a note; the start note is visible, removable and its link optional ([#262](https://github.com/ChristianGeng/roam-graph-mobile/pull/262))

Changed: "Ask AI" in the graph's More menu no longer sets the centre note
as every new chat's start note; a separate "About" button offers it.
Added: a chat with a start note shows an "About: <title>" chip; tapping
✕ detaches the chat with Undo, and the detached state is saved.
Closes #253.

## 2026-11-06: Desktop: check for updates, and "Update and restart" on Linux ([#258](https://github.com/ChristianGeng/roam-graph-mobile/pull/258))

Added: on the desktop, the app checks for a newer release on GitHub on start (at most once a day). A setting "Check for updates" (on by default) turns it off. If a newer release exists, a short notice appears on the start screen, and Settings → About shows "Update available: 0.2.x" with "What's new" (the CHANGELOG entries since this version) and a link to the release page. On Linux, if the app was installed via install.sh, an "Update and restart" button runs install.sh --update and restarts the app. On Windows and macOS, a download link is shown instead. On Android, update checking is off by default (Obtainium is the updater there); if turned on, a notice links to the release page. A setting "Include pre-releases" (off) checks for pre-release versions too. Closes #247.

## 2026-11-06: Opened headings stay open ([#255](https://github.com/ChristianGeng/roam-graph-mobile/pull/255))

Fixed: a heading opened in the note view no longer folds again after a while. The note keeps its folding when the folder is scanned again, when another note changed, and when the note itself changed elsewhere (open headings that are still there stay open; new headings follow the setting). A scan that finds nothing changed no longer makes a new graph. Closes #254.

## 2026-11-02: Desktop: API keys from environment variables ([#237](https://github.com/ChristianGeng/roam-graph-mobile/pull/237))

Added: on Linux, Windows and macOS a provider's key is read from its
environment variable (such as `MISTRAL_API_KEY`, `HF_TOKEN`,
`BRAVE_API_KEY`) when none is saved in the app; a saved key takes
precedence. Fixed: the key fields name the platform's secret store; settings that
depend on a key (automatic speech provider, web search line) count a key
from a variable. Closes #236.

## 2026-11-02: ~code~ and =verbatim= in a monospace font ([#240](https://github.com/ChristianGeng/roam-graph-mobile/pull/240))

Changed: inline `~code~` and `=verbatim=` are shown in a monospace font in
notes, help pages and chat answers, as in Emacs. Source blocks and
fixed-width lines follow in #239. Part of #238.

## 2026-11-04: "Follow Emacs" works with the installed Linux app ([#246](https://github.com/ChristianGeng/roam-graph-mobile/pull/246))

- Fixed: Emacs looked for the app's `follow.json` in `~/.local/share/io.github.christiangeng.roamgraph/`, but the installed app keeps its data in `~/.local/share/roam-graph/`, so following did nothing. Emacs now finds the file where the app writes it, again before every message; `roam-graph-follow-file` still wins when it is set.
- Changed: `docs/releases.md` names the right data folder. Nothing moves: settings, chats, the edit history and the index stay where they are.
- Closes [#245](https://github.com/ChristianGeng/roam-graph-mobile/issues/245).

## 2026-11-04: How to install, and share the app, with Obtainium ([#248](https://github.com/ChristianGeng/roam-graph-mobile/pull/248))

- Added: the README's Install section says how to add the app to Obtainium (the repository URL, or an `obtainium://add/` link that fills it in), what pre-releases and the release key mean for it, and that each person needs their own notes folder and AI key. So the app can be shared with others.
- Changed: the Linux install in the README downloads the installer, shows it, then runs it, and names the `XDG_DATA_HOME` path.

## 2026-11-03: "Open with" for Org files and recordings on Android ([#244](https://github.com/ChristianGeng/roam-graph-mobile/pull/244))

- Added: Roam Graph appears in a file manager's "Open with" (Total Commander, for example) for `.org` files and audio files.
- An Org file of the notes folder opens as its note; one from elsewhere opens read-only, with "Add to my notes", which goes through the capture screen. Nothing is written to the opened file.
- A recording opened this way becomes a voice memo, as when it is shared: transcribed, then the capture screen. Closes [#243](https://github.com/ChristianGeng/roam-graph-mobile/issues/243).

## 2026-11-03: Emacs loads "Follow Emacs" from the installed app ([#242](https://github.com/ChristianGeng/roam-graph-mobile/pull/242))

- Added: the desktop packages carry `roam-graph-follow.el`: on Linux `install.sh` puts it in `~/.local/share/roam-graph/app/emacs/`, on Windows it is in the `emacs` folder next to the app, on macOS in `Roam Graph.app/Contents/Resources/emacs/`. Updating the app updates it; on Linux `--remove` removes it.
- Added: Settings, "Copy Emacs snippet" copies the Emacs code (for Doom and plain Emacs) that loads the file from the running app's folder and turns following on. Replace an older setup that loads it from the repository.
- Closes [#241](https://github.com/ChristianGeng/roam-graph-mobile/issues/241).

## 2026-11-02: Web access set during a chat applies from its next message ([#234](https://github.com/ChristianGeng/roam-graph-mobile/pull/234))

Fixed: turning on *Web access for the AI*, or changing *Most web searches for one message*, now reaches chats that already have messages, from their next message. Before, such a chat kept the setting it was started with. Closes #232.

## 2026-11-02: Web search for every provider with Brave Search ([#235](https://github.com/ChristianGeng/roam-graph-mobile/pull/235))

- Added: the AI chat can search the web with every provider. Enter a Brave Search API key under AI → Web access; the AI then has `web_search` and reads the pages it picks with `fetch_web_page`. With Anthropic, "Search with" chooses between Anthropic's own search and Brave.
- Closes #233.

## 2026-11-02: Follow Emacs: the desktop graph shows the node at point in Emacs ([#231](https://github.com/ChristianGeng/roam-graph-mobile/pull/231))

- Added: with `roam-graph-follow-mode` on in Emacs (the file `emacs/roam-graph-follow.el` in the repository), the desktop app shows the node you open or move to in Emacs, in the graph and beside it. It listens on 127.0.0.1 only, with a secret in a file only you can read. Help, "The desktop app", shows the Doom setup.
- Added: Settings, *Follow Emacs* (desktop only, on by default) turns it off.
- Closes [#117](https://github.com/ChristianGeng/roam-graph-mobile/issues/117).

## 2026-11-02: The Linux app runs on Ubuntu 22.04 ([#230](https://github.com/ChristianGeng/roam-graph-mobile/pull/230))

- Fixed: the Linux app didn't start on Ubuntu 22.04 ("GLIBC_2.38 not found"), because it was built on Ubuntu 24.04. It is now built in Ubuntu 22.04 and runs on 22.04 and newer.
- Added: every build checks that no file of the Linux app needs a newer glibc than Ubuntu 22.04 has.
- Closes [#229](https://github.com/ChristianGeng/roam-graph-mobile/issues/229).

## 2026-11-01: The full release runs again ([#228](https://github.com/ChristianGeng/roam-graph-mobile/pull/228))

- Fixed: the full release stopped at "live-check" when more than 30 commits came since the previous full release: later pages of GitHub's comparison have no file list. The check now reads the first page only.

## 2026-11-01: Voice memos: transcribe a shared or dropped audio file ([#227](https://github.com/ChristianGeng/roam-graph-mobile/pull/227))

- Added: an audio file shared with the app (a recorder, a voice message) or dropped on the desktop window is transcribed with Mistral Voxtral or OpenAI and opens the capture screen as a new note to review; "Keep the recording with the note" copies the audio next to it.
- Added: AI → Speech to text (provider, models, language, speaker labels). The first time for a provider, the app asks before the recording is sent. It works in the background with a notification. Recordings over 30 minutes are refused (if the length cannot be read from a file, only its size is checked).
- Closes #221.

## 2026-11-01: The warning icon opens "Folder and index" at the problems ([#226](https://github.com/ChristianGeng/roam-graph-mobile/pull/226))

Changed: the warning icon in the graph's top bar opens the sheet scrolled to the first problem list. "More, Folder and index" still opens it at the top. Each problem list has its count in the heading, for example "Unreadable files (2)". Closes #199.

## 2026-11-01: Bring text in: shared files, chats and the desktop ([#224](https://github.com/ChristianGeng/roam-graph-mobile/pull/224))

- Added: text files (.txt, .md, .markdown, .org) shared on Android open the capture screen; several files become one note per file or one note; an .org file can be imported as it is.
- Added: "Ask AI" and "Add to a chat…" on the capture screen put the shared text into a chat's message field, without sending it.
- Added: on the desktop, drop text or files on the window or a chat, "New note from clipboard" (Ctrl+Shift+V) and "Open files…" in the More menu.
- Closes #220.

## 2026-11-01: Change headings from the note view ([#225](https://github.com/ChristianGeng/roam-graph-mobile/pull/225))

- Added: a long press on a heading (a right click on the desktop) opens a menu: Promote, Demote, Move up, Move down, TODO state… and Delete heading. Each change is a quick edit with Undo.
- Added: swipe a heading to the right for its next TODO state, to the left to delete it; a heading node asks first. Settings → View → "Swipe actions on headings" (on on Android, off on the desktop).
- Added: on the desktop, Alt+Shift+Left/Right, Alt+Up/Down, Shift+Left/Right, Delete and Ctrl+Z work on the heading clicked last.
- Closes #217.

## 2026-11-01: "Open in another app…" instead of "Open in Orgro" ([#222](https://github.com/ChristianGeng/roam-graph-mobile/pull/222))

- Changed: on Android, a note's "Open in Orgro" is now "Open in another app…". It shows Android's app chooser, so Orgro, Markor, a text editor or any other app that opens the file can be chosen; the app gets read access only.
- Changed: without such an app, the message is "No app on this phone opens Org files."; on the desktop, "Open in Emacs" is unchanged.
- Closes #218.

## 2026-11-01: Filled paragraphs wrap at the screen width ([#223](https://github.com/ChristianGeng/roam-graph-mobile/pull/223))

- Changed: a single line break inside a paragraph or a list item shows as a space, so a paragraph filled in Emacs (`M-q`) wraps at the screen width instead of looking ragged. Empty lines, `\\` at the end of a line, blocks, tables and fixed-width lines keep their lines. The file keeps its line breaks.
- Added: Settings → View → "Join lines of a paragraph", on by default; off shows the lines as written.
- Closes #219.

## 2026-10-31: Reach saved chats from a note and from the chat ([#216](https://github.com/ChristianGeng/roam-graph-mobile/pull/216))

- Changed: a note's AI menu has "New chat about this note" and "Chats" instead of "Ask AI". "Chats" lists the chats about this note first, under "About this note".
- Added: a "Chats" button in the bar of a chat goes back to the chat list.
- Closes #215.

## 2026-10-31: Subscripts and superscripts only with braces ([#214](https://github.com/ChristianGeng/roam-graph-mobile/pull/214))

- Changed: `real_time_streaming` and `x^2` show as typed. `H_{2}O` and `x^{2}` still show small text.
- Added: Settings → View → "Subscripts and superscripts" (only with braces, as typed, always), and a note's own `#+OPTIONS: ^:t`, `^:{}` or `^:nil` line wins.
- Closes #213.

## 2026-10-31: Links to a heading open the note at that heading ([#212](https://github.com/ChristianGeng/roam-graph-mobile/pull/212))

- Changed: a link like `[[id:…::*Caveats]]`, `[[id:…::#custom-id]]` or `[[file:note.org::*Caveats]]` opens the note at that heading, unfolded, scrolled to the top and marked for a moment. The headings above it show as one line each. If the heading is gone, the note opens at the top with a message.
- Changed: `[[*Heading]]` and `[[#custom-id]]` in the same note go to the heading, also when it is no node.
- Closes #211.

## 2026-10-30: Share a picture or a whole note with another app ([#210](https://github.com/ChristianGeng/roam-graph-mobile/pull/210))

Added: a picture (also an infographic or a chart) can be shared through Android's share menu: long press on it, or the share icon on its page. The caption goes with it, and for an infographic or a chart the source line too.
Added: "Share note…" in the note's ⋮ menu shares the note as text, as text with its images, or as an Org file. On the desktop, the text is copied and files are saved.
Closes #209.

## 2026-10-30: Settings: About, with the version and what is new ([#208](https://github.com/ChristianGeng/roam-graph-mobile/pull/208))

Added: Settings has a last row "About" with the installed version ("(pre-release)" for a pre-release). It opens a page with the version (select or copy it), "What's new" from this changelog (newest 20 entries, "Show more" for the rest), a link "All releases on GitHub", and "Licences".
Closes #207.

## 2026-10-29: AI chats work in the background and notify ([#206](https://github.com/ChristianGeng/roam-graph-mobile/pull/206))

Added: on Android, a chat keeps working when the app is in the background or the screen is off. An ongoing notification "AI is working on N chats" shows while any chat works. When an answer is ready in a chat that is not on screen, a notification says "Answer in '<chat>'" (or "Failed in '<chat>'"); a tap opens that chat. New setting "Notify when an answer is ready" (AI → Agent and limits). Android 13 and later ask for the notification permission at the first send.
Closes #202.

## 2026-10-29: Model for this chat ([#205](https://github.com/ChristianGeng/roam-graph-mobile/pull/205))

Added: the chat menu has "Model for this chat". It opens the model list of the chat's provider and uses the model you pick for this chat only; the AI settings stay as they are. "Use the default model" goes back. The chat shows "Model changed to …" where the model changed, and the chat file keeps the model.
Closes #203.

## 2026-10-29: AI chats: a chat list, kept on the device, working in parallel ([#204](https://github.com/ChristianGeng/roam-graph-mobile/pull/204))

Added: "Ask AI" opens a list of chats. Chats are kept on this device and can be continued, renamed and deleted (with Undo). Several chats can work at the same time; a chat goes on when its screen closes. New settings: "Most chats working at the same time" and "Keep chats for". "Save chat as note" makes a note from a chat.
Closes #201.

## 2026-10-28: Empty saved models take the defaults ([#200](https://github.com/ChristianGeng/roam-graph-mobile/pull/200))

- Fixed: OpenRouter (and any provider saved with empty model fields) showed no chat model after its preset got defaults; an empty saved model now takes the preset's model.

## 2026-10-28: The app opens the graph at once ([#198](https://github.com/ChristianGeng/roam-graph-mobile/pull/198))

- Changed: when the folder is known, the app opens the graph without a tap. The first page stays only when there is no graph: first start, access lost, no `roam/` folder, a failed scan. Back in the graph closes the app.
- Changed: the counts, the problem lists, "Scan again", "Rebuild index" and "Change folder" are in the sheet "Folder and index" in the graph's "More" menu.
- Added: a warning icon in the graph's top bar when there are skipped files, unreadable files or conflict copies. It opens the same sheet.

Closes #196.

## 2026-10-28: AI settings: sub-pages for Chat, Images, Agent and limits, Web access, Notes, Privacy ([#197](https://github.com/ChristianGeng/roam-graph-mobile/pull/197))

- Changed: the AI settings page is a short list of six rows: Chat, Images, Agent and limits, Web access, Notes and Privacy. Each row opens a page with the same fields and texts as before and shows its current choice under the name.
- Changed: all six pages change one draft. The check mark on the AI settings list saves it; the list says "Unsaved changes" until then, and going back asks "Discard changes?". Saved values and keys are stored as before.
- Changed: the help pages say where each AI setting is now.

Closes #194.

## 2026-10-28: Settings: a short main page with categories ([#195](https://github.com/ChristianGeng/roam-graph-mobile/pull/195))

- Changed: the Settings page is short. It has the rows "AI" and "View", then the heading "Note files" with "Folder for new images" and, on the desktop, "Emacs command". "AI" shows the chat provider and model; "View" shows the theme and the graph layout at start.
- Changed: the theme, the sections when a note opens, the graph layout at start and the graph width are on the new page "View", with the same texts. All saved values stay as they are.

Closes #189.

## 2026-10-27: Help pages: a task index, every page checked ([#193](https://github.com/ChristianGeng/roam-graph-mobile/pull/193))

- Added: the help starts with a "How do I …?" list of tasks, each linking to its section, and new pages: AI images, infographics and charts; AI privacy; Install and update the app; The desktop app.
- Changed: every help page was checked against the app. The AI page is split in three, Settings lists all settings (also Theme, Folder for new images and the AI settings), and the node view, search, capture, conflicts and graph pages name the buttons as the app shows them. Wrong statements were fixed: web links do open, and the app now writes files, so conflicts are possible.
- Added: a test checks that every help link points to an existing page or section.

Closes #192.

## 2026-10-27: Model advice in the picker and the help ([#191](https://github.com/ChristianGeng/roam-graph-mobile/pull/191))

- Added: the model lists mark recommended models with their purpose and price class, list them first, and have a "Recommended" chip. OpenRouter lists also have a "Calls tools" chip and an order by price.
- Changed: OpenRouter starts with a default chat model, a strong model and an image model. The help page "Choosing a model" starts with three ready setups.
- Added: a weekly check that the recommended models for Mistral, Vercel AI Gateway and OpenRouter are still in those providers' lists. Closes #190.

## 2026-10-26: Live image tests with real keys ([#188](https://github.com/ChristianGeng/roam-graph-mobile/pull/188))

- Added: a test workflow makes real pictures through Mistral, Vercel and OpenRouter every Monday, by hand, and at a full release when the image code changed. A failure opens the issue "Live image test failed"; at a full release it only warns in the release notes. This changes nothing in the app.

Closes #168.

## 2026-10-26: Exact charts drawn by the app ([#187](https://github.com/ChristianGeng/roam-graph-mobile/pull/187))

- Added: in the chat, the AI can draw a line, bar or area chart from exact data with the new tool `create_chart`. The app draws it itself, offline and without an image model, so every value is right.
- Added: the chart goes into the note with a caption, the data as an Org table and the source line; "Undo all changes of this message" takes it out. The AI is shown the chart and checks it.

Closes #184.

## 2026-10-26: Infographics through their own image model ([#186](https://github.com/ChristianGeng/roam-graph-mobile/pull/186))

- Added: "Infographics with:" in AI settings chooses the provider and image model for pictures with text and numbers; empty uses "Images with:".
- Added: in the chat, an infographic gets its data as an Org table and a line "Source: [[url][name]], retrieved <date>" below the image in the note; the AI checks the picture against it.
- Added: "Create image" has a choice "Illustration" / "Infographic", and the line above "Make image" names the model of the chosen setting.

Closes #183.

## 2026-10-26: Mistral images with data and sources ([#185](https://github.com/ChristianGeng/roam-graph-mobile/pull/185))

- Fixed: "Create image" with Mistral said "Mistral sent an image link to www.ecb.eu, which the app does not download" when Mistral answered with text and a source link instead of an image. The app now asks Mistral once more to use its image tool.
- Changed: when there is still no image, the message says "Mistral did not make an image" and shows the start of Mistral's text. The app's Mistral image agent is made again once, with clearer instructions.

Closes #181.

## 2026-10-26: Copy button for every error message ([#182](https://github.com/ChristianGeng/roam-graph-mobile/pull/182))

- Added: error messages in "Create image", the AI chat, "Edit with AI" and the change set screen have a copy icon, and the text can be selected. The copied text holds the message, the app version, the platform, the time (UTC) and, for AI errors, the provider, model, API kind and HTTP status.
- Added: when an AI request fails, the provider's own answer is copied too, under "Answer:", cut to 2000 characters and without keys or tokens. This shows why an image failed.
- Changed: snack bars that report an error have a "Copy" action and stay until dismissed.

Closes #180.

## 2026-10-25: Every merge is an Android pre-release; full releases by hand ([#179](https://github.com/ChristianGeng/roam-graph-mobile/pull/179))

- Changed: a merge publishes only the APK, as a pre-release `v0.2.1-dev.<run>`. In Obtainium, turn on "Include prereleases" to keep getting every merge.
- Changed: full releases, with Linux, Windows and macOS, are made by hand and get semantic versions, starting with `v0.2.0`. `install.sh --update` installs only full releases.

Closes #167.

## 2026-10-25: Releases build all platforms at the same time ([#178](https://github.com/ChristianGeng/roam-graph-mobile/pull/178))

- Changed: a new release comes out sooner. Android, Linux, Windows and macOS are built at the same time, and the Linux build keeps its Ubuntu packages in a cache, so a slow Ubuntu mirror no longer delays it.

Closes #166.

## 2026-10-25: Mistral images work ([#177](https://github.com/ChristianGeng/roam-graph-mobile/pull/177))

- Fixed: "Create image" with Mistral said that the model did not run its image tool, although Mistral had made the image. The app now finds the image where Mistral puts it.

## 2026-10-25: Language of AI-written notes ([#176](https://github.com/ChristianGeng/roam-graph-mobile/pull/176))

- Added: notes the AI writes get `#+language:`, taken from the note they start from, its linked notes, or the new AI setting "Language of new notes" (English by default). AI edits keep a note's language.
- Added: "Set language…" in the search selection sets `#+language:` in the selected notes' files, with one Undo.

Closes #172.

## 2026-10-24: Image model prices and help choosing models ([#175](https://github.com/ChristianGeng/roam-graph-mobile/pull/175))

- Added: image model lists show the provider's price per image, the lowest price with "from" where it varies, or token prices; missing prices are named. An optional price order puts the cheapest listed image prices first.
- Added: "Choosing a model" help, linked from AI and Settings, with suggestions for questions, agent edits, images and EU processing, using price classes.

Closes #169.

## 2026-10-24: Delete notes by hand ([#174](https://github.com/ChristianGeng/roam-graph-mobile/pull/174))

- Added: Delete note from the note menu, a graph node's long-press or right-click menu, and selected search results, with confirmation.
- Added: Choose whether incoming links become plain text or stay as links. Several selected notes are deleted in one action.
- Added: Undo a delete and its link changes together, from the message or Recent changes. Newer files stay unchanged and are named.

Closes #171.

## 2026-10-24: Quick-edit Undo for the note visit ([#173](https://github.com/ChristianGeng/roam-graph-mobile/pull/173))

- Changed: Undo is in the note view's bar. Each tap undoes one quick edit, newest first, for as long as you stay in the note. Leaving, opening an Edit-menu surface or an outside file change clears the steps.
- Fixed: quick-edit confirmations close after two seconds, without an action button.
- Fixed: link messages with Copy close after six seconds, whether or not another app can open the link.

Closes #170.

## 2026-10-24: Mistral images through an agent ([#165](https://github.com/ChristianGeng/roam-graph-mobile/pull/165))

- Fixed: "Create image" with Mistral said "Mistral sent no image, only text" with the prompt, because Mistral did not run its image tool. The app now makes an agent with the image tool at Mistral the first time ("Roam Graph images", one per image model), keeps its ID in the AI settings, and asks that agent for each image.
- Changed: when Mistral's answer only repeats the description, the message says "Mistral did not run its image tool".

Closes #163.

## 2026-10-23: Images with Mistral work ([#162](https://github.com/ChristianGeng/roam-graph-mobile/pull/162))

- Fixed: "Create image" (and the chat's images) with Mistral said "Mistral sent no image". The app now asks Mistral's image tool the way Mistral documents it (its Conversations API), without keeping the conversation on Mistral's servers. Follow-up to #126.
- Changed: when a model still answers with text only, the message shows that text.

## 2026-10-22: Hierarchical layout ([#161](https://github.com/ChristianGeng/roam-graph-mobile/pull/161))

- Added: a "Hierarchical (dot)" layout in the graph's View menu, as Graphviz's `dot` draws: the notes in layers from top to bottom, each link pointing down from the note that links, with few links crossing. Good for a hub and its sub-topics.
- "Graph layout at start" in Settings offers it too. On a graph too large to lay out in a few seconds, the force-directed layout is drawn instead, and a message says so.

Closes #155.

## 2026-10-22: Search inside a note ([#160](https://github.com/ChristianGeng/roam-graph-mobile/pull/160))

- Added: "Search in this note" in the node view's bar (Ctrl+F on the desktop) marks every match, upper and lower case alike, opens the sections they are in, and counts them; the arrows go from one to the next. "Only matching sections" folds the others away. Closing the search folds the sections as before.
- Changed: on a narrow screen, "New node from here" and "Open in Orgro" are in a "More" menu, so the bar fits.

Closes #152.

## 2026-10-22: Layout grouped by communities ([#159](https://github.com/ChristianGeng/roam-graph-mobile/pull/159))

- Added: a "Grouped by communities" layout in the graph's View menu: each community (the topics the "Communities" view colours) gets its own area, laid out force-directed inside, the largest first. Small communities and notes without links share one area at the end.
- "Graph layout at start" in Settings offers it too.

Closes #154.

## 2026-10-22: Buttons for headings and list items in "Edit text" ([#158](https://github.com/ChristianGeng/roam-graph-mobile/pull/158))

- Added: a row of buttons below the text in "Edit text": new heading, up or down a level, move up or down, new list item, checkbox on or off, and the next TODO state. They act on the line of the cursor or on the selected lines, as Org's commands do.
- A button that would change a property drawer or the heading above one does nothing and says why. Everything is saved, as before, with the diff.

Closes #151.

## 2026-10-22: Radial layout ([#157](https://github.com/ChristianGeng/roam-graph-mobile/pull/157))

- Added: a "Radial" layout in the graph's View menu: the selected note in the middle, the other notes on rings by how many links away they are, the notes reached from one note kept together. Notes not connected to it are drawn beside the rings.
- "Centre" in the More menu (and "Show in graph") draws the rings again around the selected note. "Graph layout at start" in Settings offers it too.

Closes #153.

## 2026-10-22: Tick checkboxes and change TODO states in the note view ([#156](https://github.com/ChristianGeng/roam-graph-mobile/pull/156))

- Added: tap a checkbox in a note to tick or untick it; the boxes and progress cookies above it follow. Slide a heading to the left for its next TODO state, or long-press it for the list of states (the note's `#+TODO:` keywords, or TODO and DONE).
- Saved at once without the diff, with Undo in the message. With `#+STARTUP: logdone`, a done heading gets a `CLOSED:` time.

Closes #150.

## 2026-10-22: Graph layouts in the View menu ([#144](https://github.com/ChristianGeng/roam-graph-mobile/pull/144))

- Changed: the graph's View menu has two groups, "Layout" (Circular, Force-directed) and "View" (Plain, Communities, PageRank, number of links, Shortest path), each with a check mark at the current one, then "About the layouts" and "About the views".
- Changed: the More menu keeps only Centre, Ask AI, Settings and Help. A layout chosen in the View menu is still remembered for "Last used".

Closes #143.

## 2026-10-22: SuperCollider source blocks in colour ([#148](https://github.com/ChristianGeng/roam-graph-mobile/pull/148))

- Added: `#+begin_src sclang` blocks are coloured, as `sclang-mode` colours them in Emacs: classes, symbols, `~` variables, keywords, numbers, strings, characters and comments (also nested `/* */`).

Closes #147.

## 2026-10-22: "Save as new node" in the chat: the AI makes the note ([#146](https://github.com/ChristianGeng/roam-graph-mobile/pull/146))

- Changed: "Save as new node" under a chat answer lets the AI make the note: a short, fitting title in the language of the answer, Org text without chat phrases, and links to the notes it used and to the note the chat was opened from.
- In agent mode the button sends that request as my message, and the AI makes the note itself, with "Undo all". In review and off mode the AI writes the title and text, and "New node" opens with them to check and save; if its answer cannot be read, the first line is the title, as before.

Closes #145.

## 2026-10-21: Web access for the AI chat ([#139](https://github.com/ChristianGeng/roam-graph-mobile/pull/139))

- Added: "Web access for the AI" in AI settings, off by default. With it on, the chat can read web pages (fetched from the phone, https only, never from the own network) and, with Anthropic, search the web; search words go to the provider.
- Added: "Most web searches for one message", 5 by default; each page read counts too.
- The AI names its sources as links, also in the notes it writes from web facts.

Closes #137.

## 2026-10-21: One tag field: chips and the existing tags ([#141](https://github.com/ChristianGeng/roam-graph-mobile/pull/141))

- Changed: in "Title, tags and aliases", "New node" and "Hidden from AI: tags", the chosen tags are chips with an x, and below them the graph's tags, the most used first with their number of notes, can be tapped. Typing filters them; space, comma, colon or Enter adds the typed tag.
- A tag that does not exist yet shows "New tag: …", so a typo is seen; characters Org does not allow in tags are refused.

Closes #140.

## 2026-10-21: Add links from the note view and the editor ([#136](https://github.com/ChristianGeng/roam-graph-mobile/pull/136))

- Added: "+" next to "Links" adds a link to another note on this note's "See also:" line; "+" next to "Backlinks" adds a link to this note on the other note's line. The diff comes first, as for every edit.
- Added: "Insert link" in "Edit text" puts a link at the cursor; selected text becomes its description.
- In the list of notes, text that is not a note's title can become a new note, as in Emacs's org-roam-node-insert, and the link goes to it.

Closes #135.

## 2026-10-20: Links removed show at once; trash icons for links and images ([#134](https://github.com/ChristianGeng/roam-graph-mobile/pull/134))

- Added: trash icons in the note view, on this note's links (a new "Links" list), on its backlinks and on its images. A removed link becomes its text; an image goes with its caption and prompt lines, and its file stays. The diff comes first, as for every edit.
- Changed: while the app is open, it checks the folder for changed files every 30 seconds, so notes changed in Emacs and brought by Syncthing show without leaving the app.

Closes #133.

## 2026-10-20: A broken connection no longer stops the AI ([#132](https://github.com/ChristianGeng/roam-graph-mobile/pull/132))

- When a request to the AI breaks off, or the provider is busy for a moment, the chat tries again by itself, after 2 and after 6 seconds, before it shows an error. An agent task with several steps no longer stops in the middle.
- The screen stays on while the AI works, so it does not lock during a request.

Closes #131.

## 2026-10-20: Images in the chat: the AI reads the notes, then draws ([#130](https://github.com/ChristianGeng/roam-graph-mobile/pull/130))

- In agent mode, ask the chat for an image, such as "an infographic of my training over the last 5 years for this note". The AI reads the notes first, writes the image prompt with the facts in it, and adds the image to the note with a caption it writes, and the prompt as a comment.
- The AI is shown the image, if its model can see images, and checks it. The chat now knows today's date.
- One image per message by default ("Most images the agent may make for one message" in AI settings). "Undo all changes of this message" takes the image out of the note.

Closes #129.

## 2026-10-19: Images with Mistral, and a provider for images of its own ([#128](https://github.com/ChristianGeng/roam-graph-mobile/pull/128))

- Added: "Create image" works with Mistral, through its built-in image tool (Mistral Medium by default). The image is downloaded only from Mistral's own servers. Mistral settings saved before get these defaults.
- Added: "Images with:" in AI settings. Images can come from another provider than the chat, with that provider's own key, image model and "EU only". By default it is the chat's provider, as before.
- With "EU only" on, Vercel AI Gateway now makes images with Gemini 2.5 Flash Image by default, as it is the only image model there with an EU route.
- "Create image" says which provider and model make the image, and whether that is in the EU, outside it, or not known.
- When an image model has no EU route and "EU only" is on, "Make this one outside the EU" makes this one image without the EU option. "EU only" stays on.

Closes #126. Closes #127.

## 2026-10-19: "Share graph with AI" removed ([#125](https://github.com/ChristianGeng/roam-graph-mobile/pull/125))

- Removed: "Share graph with AI" in the graph's "More" menu. It sent only titles, tags and links, with no note texts; the AI chat reads the graph and the notes itself.
- "Share with AI" for one note and for notes selected in search stays.

Closes #124.

## 2026-10-19: "Edit with AI" also changes the linked notes, after a plan ([#123](https://github.com/ChristianGeng/roam-graph-mobile/pull/123))

- "Edit with AI" has "Also the linked notes": the note, the notes that link to it and the notes it links to are sent, as far as AI may see them, so it can do tasks such as "remove all links to this note".
- The AI first says what it will do and which notes it will change. Nothing is changed until you tap "Go ahead"; "Back" keeps your instruction.
- Then all changes are reviewed together, one diff per note, and saved with "Save". If one of the notes changed since the AI read it, none is saved. The set can be undone as one, also later in "Recent AI changes".
- At most "Most notes one AI change set may edit" notes are sent; the plan says how many were left out.

Closes #122.

## 2026-10-19: Cheaper images with Qwen, and clearer image errors ([#121](https://github.com/ChristianGeng/roam-graph-mobile/pull/121))

- Added: "Create image" works with the Qwen provider too, with Qwen Image
  2.0 (about 0.035 USD per image).
- Added: the image model is told the note's title, so "an image for this
  note" works; a box turns it off.
- Fixed: with "EU only" on at Vercel, a model without an EU route now
  says so and names the ways out, instead of the gateway's error.
- Closes [#120](https://github.com/ChristianGeng/roam-graph-mobile/issues/120).

## 2026-10-18: The app for Windows and macOS, and a Linux installer ([#119](https://github.com/ChristianGeng/roam-graph-mobile/pull/119))

- Added: every release also carries the app for Windows
  (`-windows-x64.zip`) and macOS (`-macos.zip`), not signed yet; see
  docs/releases.md.
- Added: on Linux, `install.sh` in the package puts the app in the app
  menu, and `install.sh --update` installs the newest release.
- Part of [#116](https://github.com/ChristianGeng/roam-graph-mobile/issues/116).

## 2026-10-18: The app on Linux ([#118](https://github.com/ChristianGeng/roam-graph-mobile/pull/118))

- Added: a Linux build of the app with every release
  (`roam-graph-<version>-linux-x64.tar.gz`); see docs/releases.md. It
  reads the notes folder directly, and "Open in Emacs" opens a note at
  its heading with `emacsclient`, a command set in Settings.
- On Linux, links open in the browser, and "Share with AI" copies the
  text to the clipboard.
- Part of [#116](https://github.com/ChristianGeng/roam-graph-mobile/issues/116).

## 2026-10-18: Create images with AI ([#115](https://github.com/ChristianGeng/roam-graph-mobile/pull/115))

- Added: "Create image" in a note's edit menu. Describe the picture; the
  image model draws it; "Add to the note" saves it in the image folder
  and adds it to the note, where it shows inline with its description.
- Added: an image model per provider in AI settings, for Vercel AI
  Gateway, OpenRouter and Custom, and the folder for new images in
  Settings (`img` by default).
- Part of [#112](https://github.com/ChristianGeng/roam-graph-mobile/issues/112).

## 2026-10-18: Told when a chosen model is gone ([#114](https://github.com/ChristianGeng/roam-graph-mobile/pull/114))

- Added: AI settings mark a chosen model that is no longer in the
  provider's model list, and the chat says so when it starts, with a
  button to AI settings, instead of failing with the provider's error.
- Nothing is said offline or when the list cannot be fetched.
- Closes [#113](https://github.com/ChristianGeng/roam-graph-mobile/issues/113).

## 2026-10-18: The model list shows only models the chat can use ([#111](https://github.com/ChristianGeng/roam-graph-mobile/pull/111))

- Changed: "Choose model" in AI settings now lists only chat models that
  call tools, which the chat needs to read and change notes. Embedding,
  image, speech and similar models are hidden.
- Where a provider does not say which models call tools, its chat models
  are shown, marked "tools not known".
- "Also other models" still shows every model.
- Closes [#110](https://github.com/ChristianGeng/roam-graph-mobile/issues/110).

## 2026-10-17: Web links open in the browser ([#109](https://github.com/ChristianGeng/roam-graph-mobile/pull/109))

- Added: web links in notes and in the AI chat open in your browser,
  also plain addresses in the text; `mailto:` and `tel:` links open the
  mail or phone app, and `doi:` links open at doi.org.
- A short message names the address that opens, with "Copy".
- Images in notes are still shown in the note. `file:` links and other
  kinds of links are not opened.
- Closes [#108](https://github.com/ChristianGeng/roam-graph-mobile/issues/108).

## 2026-10-17: Reset a provider's models to the defaults ([#107](https://github.com/ChristianGeng/roam-graph-mobile/pull/107))

- Added: "Reset to the defaults" in AI settings, below the model fields,
  when the base URL, a model or "EU only" differs from the provider's
  defaults. It puts them back; Save keeps them.
## 2026-10-17: A default model for Vercel ([#105](https://github.com/ChristianGeng/roam-graph-mobile/pull/105))

- Changed: Vercel AI Gateway now starts with the model
  deepseek/deepseek-v4-pro, and with "EU only" off, which that model
  needs; it is processed outside the EU. Vercel is now listed with the
  providers outside the EU. For EU only, turn the switch on and use
  anthropic/claude-sonnet-5.5.
- A model or "EU only" choice you saved yourself stays.

## 2026-10-17: Edit one note with AI ([#104](https://github.com/ChristianGeng/roam-graph-mobile/pull/104))

- Added: "Edit with AI" in a note's edit menu. Type what to change, such
  as "fix the typos"; the AI rewrites only this note, and the change is
  saved only after you see it as a diff and tap Save.
- Parts of the note hidden from AI are not sent and stay as they are.
- Closes [#103](https://github.com/ChristianGeng/roam-graph-mobile/issues/103).
## 2026-10-17: No AI change lost from the log while it is trimmed ([#106](https://github.com/ChristianGeng/roam-graph-mobile/pull/106))

- Fixed: opening "Recent AI changes" while the AI was still changing notes
  could drop a change from the log when the log was trimmed, so "Undo
  these changes" undid only part of a message. Writing and trimming the
  log now run one after the other.

## 2026-10-17: Undo the AI's changes after the chat is closed ([#102](https://github.com/ChristianGeng/roam-graph-mobile/pull/102))

- Added: "Recent AI changes", the history button in the AI chat. It lists
  what the AI changed in the last 30 days, by message, with each note's
  change as a diff, and "Undo these changes" for each message.
- Changes made before this update are listed but cannot be undone there.
- Closes [#99](https://github.com/ChristianGeng/roam-graph-mobile/issues/99).
## 2026-10-17: Search the words inside notes ([#101](https://github.com/ChristianGeng/roam-graph-mobile/pull/101))

- Added: an "In the text" chip in Search finds notes by the words in
  their text, with a short snippet around the words. Accents and case do
  not matter.
- Added: the AI chat can search the text too, but never finds notes or
  headings hidden from AI.
- The index is rebuilt once after the update.
- Closes [#98](https://github.com/ChristianGeng/roam-graph-mobile/issues/98).
## 2026-10-17: Change a note's title, tags and aliases ([#100](https://github.com/ChristianGeng/roam-graph-mobile/pull/100))

- Added: "Title, tags and aliases" in the node view's Edit menu. The ID
  and the file name stay, so every link still works.
- Added: in agent mode, the AI can rename notes and set their tags and
  aliases, undoable as its other changes.
- Closes [#97](https://github.com/ChristianGeng/roam-graph-mobile/issues/97).

## 2026-10-17: The AI can delete notes when you ask ([#96](https://github.com/ChristianGeng/roam-graph-mobile/pull/96))

- Added: in agent mode, the AI deletes a note, or a heading with its
  subtree, when you ask it to. Links to it in your other notes become
  plain text, so none points nowhere. "Undo all" brings everything back.
- Closes [#93](https://github.com/ChristianGeng/roam-graph-mobile/issues/93).

## 2026-10-17: Copy answers and tool results in the chat ([#95](https://github.com/ChristianGeng/roam-graph-mobile/pull/95))

- Added: a Copy button on every answer of the AI chat, on opened tool
  calls (the call with its result) and on errors; answers can also be
  selected.
- Closes [#94](https://github.com/ChristianGeng/roam-graph-mobile/issues/94).

## 2026-10-17: Choose a light or dark theme ([#92](https://github.com/ChristianGeng/roam-graph-mobile/pull/92))

- Added: Settings, "Theme": System (as Android is set), Light or Dark.
- Changed: in the dark theme, the graph's community colours are lighter,
  so they show well on the dark background.
- Closes [#90](https://github.com/ChristianGeng/roam-graph-mobile/issues/90).

## 2026-10-17: The start layout is never missed ([#91](https://github.com/ChristianGeng/roam-graph-mobile/pull/91))

- Fixed: the graph could start with the default layout once, when it
  opened before the settings were read; and a layout chosen in the More
  menu in that moment could be replaced by the saved one.
- Closes [#81](https://github.com/ChristianGeng/roam-graph-mobile/issues/81).

## 2026-10-17: Agent mode: the AI changes notes itself ([#89](https://github.com/ChristianGeng/roam-graph-mobile/pull/89))

- Added: in the chat, the AI can create notes, add to them, change their
  text and link them, without a tap per change. Afterwards the chat shows
  what changed, each change as a diff, and "Undo all changes of this
  message".
- Added: AI settings, "Let the AI change notes": Off, Review each change
  first, or Agent (the default), and the most changes per message.
- Closes [#82](https://github.com/ChristianGeng/roam-graph-mobile/issues/82).

## 2026-10-17: The AI proposes edits, you review them ([#88](https://github.com/ChristianGeng/roam-graph-mobile/pull/88))

- Added: in the chat, the AI can propose an edit of a note, or a change set
  of edits to several notes. Each shows as a diff; nothing is saved until
  you accept it, and a saved change set can be undone together.
- Added: text shared from an AI app can be added to, or replace the text
  of, an existing node, again through the diff.
- Closes [#39](https://github.com/ChristianGeng/roam-graph-mobile/issues/39) and [#76](https://github.com/ChristianGeng/roam-graph-mobile/issues/76).

## 2026-10-17: Edit a node's text ([#87](https://github.com/ChristianGeng/roam-graph-mobile/pull/87))

- Added: "Edit text" in the node view's Edit menu. The ID, the property
  drawer and the title or heading line stay as they are; "Review" shows
  what changes, and only "Save" there writes, over the version you opened.
- Closes [#37](https://github.com/ChristianGeng/roam-graph-mobile/issues/37).

## 2026-10-17: See what an edit changes, and restore earlier versions ([#86](https://github.com/ChristianGeng/roam-graph-mobile/pull/86))

- Added: "Earlier versions" in the node view's Edit menu: the versions the
  app kept before each edit, newest first. Restoring one first shows, line
  by line, what it changes in the note as it is now.
- Closes [#38](https://github.com/ChristianGeng/roam-graph-mobile/issues/38).

## 2026-10-17: Add text to a node ([#85](https://github.com/ChristianGeng/roam-graph-mobile/pull/85))

- Added: "Add to this node" in the node view's Edit menu. The text goes to
  the end of the note, or of the heading's section, and is saved safely
  over the note as it is now, so what the laptop wrote meanwhile stays.
- Closes [#36](https://github.com/ChristianGeng/roam-graph-mobile/issues/36).

## 2026-10-17: Mistral answers after tool calls ([#84](https://github.com/ChristianGeng/roam-graph-mobile/pull/84))

- Fixed: with the Mistral preset, the answer after tool calls was not
  shown, and a follow-up failed with HTTP 400.
- Changed: an answer without text says "The model sent no text.", and
  HTTP 400 errors show the provider's message first.
- Closes [#79](https://github.com/ChristianGeng/roam-graph-mobile/issues/79).

## 2026-10-17: Choose the AI model from the provider's list ([#83](https://github.com/ChristianGeng/roam-graph-mobile/pull/83))

- Added: "Choose model" next to the model fields in the AI settings. It
  fetches the provider's model list and shows it searchable, with tool
  support, prices and EU routes where the list gives them.
- Closes [#75](https://github.com/ChristianGeng/roam-graph-mobile/issues/75).

## 2026-10-17: Edits are saved safely ([#77](https://github.com/ChristianGeng/roam-graph-mobile/pull/77))

- Added: the way edits of existing notes are saved. An edit is written
  only if the note is still the version it was made on, through a
  temporary file, and the old version is kept in the app (the newest 20
  per note). No edit action yet; they come next.
- Closes [#35](https://github.com/ChristianGeng/roam-graph-mobile/issues/35).

## 2026-10-17: The graph starts force-directed, as a setting ([#78](https://github.com/ChristianGeng/roam-graph-mobile/pull/78))

- Changed: the graph now opens with the force-directed layout, which shows
  the clusters.
- Added: Settings, "Graph layout at start": force-directed, circular, or the
  layout chosen last in the More menu.
- Closes [#71](https://github.com/ChristianGeng/roam-graph-mobile/issues/71).

## 2026-10-17: Tablet layout: a divider to drag, and a graph to fold away ([#72](https://github.com/ChristianGeng/roam-graph-mobile/pull/72))

- Added: on a tablet held sideways, drag the divider between graph and note
  to give the note more room; double-tap it for the default again.
- Added: fold the graph into a narrow strip with its arrow button, and
  unfold it again.
- Changed: the note now gets 60 % of the width by default. The layout is
  remembered, and Settings shows it with a Reset button.
- Closes [#69](https://github.com/ChristianGeng/roam-graph-mobile/issues/69).

## 2026-10-17: Rules for editing existing notes ([#73](https://github.com/ChristianGeng/roam-graph-mobile/pull/73))

- Changed: the rules for editing existing notes are agreed and written down
  (decision 10). An edit will be saved only over the version it was made
  on, through a temporary file, with the old version kept; the `:ID:` and
  the property drawer stay as they are. No change in the app yet.
- Closes [#34](https://github.com/ChristianGeng/roam-graph-mobile/issues/34).

## 2026-10-17: A changelog, and release notes taken from it ([#74](https://github.com/ChristianGeng/roam-graph-mobile/pull/74))

- Added: this changelog. Each release's text on GitHub (and so in
  Obtainium) now lists what changed, taken from here.
- Closes [#70](https://github.com/ChristianGeng/roam-graph-mobile/issues/70).

## 2026-10-16: Help pages ([#68](https://github.com/ChristianGeng/roam-graph-mobile/pull/68))

- Added: ten help pages, written as Org files that link to each other and
  shown by the node view. "Help" on the folder screen and in the graph's
  "More" menu; "About the layouts" and "About the views" next to those
  controls.
- Closes [#62](https://github.com/ChristianGeng/roam-graph-mobile/issues/62). Released as v0.1.114.

## 2026-10-16: AI chat ([#67](https://github.com/ChristianGeng/roam-graph-mobile/pull/67))

- Added: "Ask AI" in the graph's "More" menu and in the node view. The AI
  reads the graph with the tools of the org-roam MCP server; the tool calls
  and the tokens used are shown.
- Added: a switch between the provider's default and strong model, links in
  answers that open the note, and "Save as new node" through the capture
  screen.
- Closes [#60](https://github.com/ChristianGeng/roam-graph-mobile/issues/60). Released as v0.1.112.

## 2026-10-16: AI providers and API keys ([#66](https://github.com/ChristianGeng/roam-graph-mobile/pull/66))

- Added: in AI settings, a provider with its base URL, models and API key.
  Presets, grouped by whether the data stays in the EU: Claude on AWS
  Bedrock (EU), Mistral, Scaleway, Vercel (EU only); and Anthropic,
  DeepSeek, Qwen, OpenRouter, Hugging Face, and Custom.
- Added: keys are kept in Android's secure storage and never shown again.
  Requests are built so the provider can cache them.
- Closes [#59](https://github.com/ChristianGeng/roam-graph-mobile/issues/59). Released as v0.1.109.

## 2026-10-16: AI tools on the app's index ([#65](https://github.com/ChristianGeng/roam-graph-mobile/pull/65))

- Added: the 16 read tools of the org-roam MCP server (find, read node,
  backlinks, paths, PageRank, communities and the others), run on the
  app's own index, for the AI chat. Nothing visible changes yet.
- Closes [#58](https://github.com/ChristianGeng/roam-graph-mobile/issues/58). Released as v0.1.106.

## 2026-10-16: Notes open collapsed, and a Settings screen ([#64](https://github.com/ChristianGeng/roam-graph-mobile/pull/64))

- Changed: a note opens with only its top-level headings showing. Tap a
  heading to open it.
- Added: "Settings" in the graph's "More" menu, with "Sections when a note
  opens": Collapsed, Headings or Expanded. A note's own `#+STARTUP:` wins.
- Closes [#63](https://github.com/ChristianGeng/roam-graph-mobile/issues/63). Released as v0.1.104.

## 2026-10-16: Hide notes from AI by tag ([#61](https://github.com/ChristianGeng/roam-graph-mobile/pull/61))

- Added: AI settings, with "Hidden from AI", by default the tag `private`.
  Notes with that tag are left out of every share to an AI, and links to
  them lose their title.
- Closes [#57](https://github.com/ChristianGeng/roam-graph-mobile/issues/57). Released as v0.1.100.

## 2026-10-16: Mermaid diagrams drawn on the device ([#55](https://github.com/ChristianGeng/roam-graph-mobile/pull/55))

- Added: a mermaid block without a result image is drawn below its source,
  labelled "Drawn on the device". Blocks with a result image still show the
  image, as Emacs does.
- Closes [#48](https://github.com/ChristianGeng/roam-graph-mobile/issues/48) and [#49](https://github.com/ChristianGeng/roam-graph-mobile/issues/49). Released as v0.1.96.

## 2026-10-16: LaTeX display formulas ([#54](https://github.com/ChristianGeng/roam-graph-mobile/pull/54))

- Changed: `\[ \]` and `$$ $$` formulas show on their own line, larger.
- Closes [#50](https://github.com/ChristianGeng/roam-graph-mobile/issues/50). Released as v0.1.90.

## 2026-10-16: SVG images ([#53](https://github.com/ChristianGeng/roam-graph-mobile/pull/53))

- Added: SVG images in notes, on a white background in dark mode.
- Closes [#47](https://github.com/ChristianGeng/roam-graph-mobile/issues/47). Released as v0.1.87.

## 2026-10-16: Images ([#52](https://github.com/ChristianGeng/roam-graph-mobile/pull/52))

- Added: images from the notes folder, at their `#+ATTR_ORG: :width`, with
  tap to zoom. A missing image shows a placeholder; web images stay links.
- Closes [#46](https://github.com/ChristianGeng/roam-graph-mobile/issues/46). Released as v0.1.84.

## 2026-10-16: Coloured source blocks ([#51](https://github.com/ChristianGeng/roam-graph-mobile/pull/51))

- Added: source blocks are coloured by language, matched exactly as Emacs
  matches them.
- Closes [#45](https://github.com/ChristianGeng/roam-graph-mobile/issues/45). Released as v0.1.81.

## 2026-10-16: Share nodes with an AI ([#44](https://github.com/ChristianGeng/roam-graph-mobile/pull/44))

- Added: "Share with AI" on a node, and on a selection in search: the
  text, links and backlinks, through Android's share menu.
- Closes [#41](https://github.com/ChristianGeng/roam-graph-mobile/issues/41). Released as v0.1.78.

## 2026-10-16: Share the graph with an AI ([#43](https://github.com/ChristianGeng/roam-graph-mobile/pull/43))

- Added: "Share graph with AI" in the graph's "More" menu: every node's
  ID, title and tags and every link, as text for an AI app.
- Closes [#40](https://github.com/ChristianGeng/roam-graph-mobile/issues/40). Released as v0.1.78.

## 2026-10-16: The graph matches org-roam on real notes ([#33](https://github.com/ChristianGeng/roam-graph-mobile/pull/33))

- Fixed: link types as in Doom Emacs, code and verbatim across line
  breaks, and footnotes. The index is rebuilt once after the update.
- Closes [#5](https://github.com/ChristianGeng/roam-graph-mobile/issues/5). Released as v0.1.72.

## 2026-10-15: No MCP server on the device, for now ([#32](https://github.com/ChristianGeng/roam-graph-mobile/pull/32))

- Documentation only: the recommendation in `docs/decisions.md`. Refers to
  [#14](https://github.com/ChristianGeng/roam-graph-mobile/issues/14). Released as v0.1.69.

## 2026-10-15: Receive shared text as a new node ([#31](https://github.com/ChristianGeng/roam-graph-mobile/pull/31))

- Added: text shared from another app, for example an AI app, opens the
  capture screen as a new node.
- Closes [#15](https://github.com/ChristianGeng/roam-graph-mobile/issues/15). Released as v0.1.67.

## 2026-10-15: Safe writing next to Syncthing ([#30](https://github.com/ChristianGeng/roam-graph-mobile/pull/30))

- Added: new files are written through a temporary file and a rename.
  Syncthing conflict copies are listed.
- Closes [#13](https://github.com/ChristianGeng/roam-graph-mobile/issues/13). Released as v0.1.64.

## 2026-10-15: Link a new node to the current node ([#29](https://github.com/ChristianGeng/roam-graph-mobile/pull/29))

- Added: a new node can link to the node it was made from.
- Closes [#12](https://github.com/ChristianGeng/roam-graph-mobile/issues/12). Released as v0.1.59.

## 2026-10-15: Capture a new node ([#28](https://github.com/ChristianGeng/roam-graph-mobile/pull/28))

- Added: create a new node, named and written as org-roam does. The app
  asks for write access to the folder.
- Closes [#11](https://github.com/ChristianGeng/roam-graph-mobile/issues/11). Released as v0.1.59.

## 2026-10-15: Graph views from graph algorithms ([#27](https://github.com/ChristianGeng/roam-graph-mobile/pull/27))

- Added: the views Communities, Importance (PageRank and number of links)
  and Shortest path, computed as the org-roam MCP server computes them.
- Closes [#7](https://github.com/ChristianGeng/roam-graph-mobile/issues/7). Released as v0.1.59.

## 2026-10-15: Layouts for tablet and phone ([#26](https://github.com/ChristianGeng/roam-graph-mobile/pull/26))

- Added: on a tablet in landscape, the graph and the open note side by
  side; on a phone, one screen at a time.
- Closes [#16](https://github.com/ChristianGeng/roam-graph-mobile/issues/16). Released as v0.1.44.

## 2026-10-15: Open in Orgro ([#25](https://github.com/ChristianGeng/roam-graph-mobile/pull/25))

- Added: open a node's file in Orgro, read-only.
- Closes [#10](https://github.com/ChristianGeng/roam-graph-mobile/issues/10). Released as v0.1.41.

## 2026-10-15: Search ([#24](https://github.com/ChristianGeng/roam-graph-mobile/pull/24))

- Added: search nodes by title, alias and tag.
- Closes [#9](https://github.com/ChristianGeng/roam-graph-mobile/issues/9). Released as v0.1.36.

## 2026-10-15: Node view ([#23](https://github.com/ChristianGeng/roam-graph-mobile/pull/23))

- Added: a node's text rendered as Org, with its links and backlinks.
- Closes [#8](https://github.com/ChristianGeng/roam-graph-mobile/issues/8). Released as v0.1.33.

## 2026-10-15: Graph view ([#22](https://github.com/ChristianGeng/roam-graph-mobile/pull/22))

- Added: the graph, with the circular (circo) and force-directed layouts
  and the scopes of `org-roam-graph`.
- Closes [#6](https://github.com/ChristianGeng/roam-graph-mobile/issues/6). Released as v0.1.29.

## 2026-10-15: CI reports failing checks ([#21](https://github.com/ChristianGeng/roam-graph-mobile/pull/21))

- Fixed: failing analysis and tests now fail the build. No change in the
  app. Released as v0.1.29.

## 2026-10-15: The graph in org-roam's database format ([#20](https://github.com/ChristianGeng/roam-graph-mobile/pull/20))

- Added: the app keeps its index in an SQLite database with org-roam's
  tables, and updates only changed files. A "Rebuild index" button.
- Part of [#5](https://github.com/ChristianGeng/roam-graph-mobile/issues/5). Released as v0.1.23.

## 2026-10-13: Read nodes and links from the org files ([#19](https://github.com/ChristianGeng/roam-graph-mobile/pull/19))

- Added: the app reads org-roam nodes and links from the files, as
  org-roam does.
- Closes [#4](https://github.com/ChristianGeng/roam-graph-mobile/issues/4). Released as v0.1.19.

## 2026-10-11: Choose the org folder ([#18](https://github.com/ChristianGeng/roam-graph-mobile/pull/18))

- Added: choose the folder Syncthing fills, and keep access to it.
- Closes [#3](https://github.com/ChristianGeng/roam-graph-mobile/issues/3). Released as v0.1.9.

## 2026-10-11: First version ([#17](https://github.com/ChristianGeng/roam-graph-mobile/pull/17))

- Added: the app skeleton and the signed APK release, installed with
  Obtainium.
- Closes [#1](https://github.com/ChristianGeng/roam-graph-mobile/issues/1) and [#2](https://github.com/ChristianGeng/roam-graph-mobile/issues/2). Released as v0.1.4.
