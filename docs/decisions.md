# Decisions so far

Input for the spec, not the spec itself. Collected in the brainstorming
session of 2026-10-11, which also created the issues. Each decision has its
reason, so a later session can tell a deliberate choice from an accident.
Change a decision here, with its new reason, before building against a
different one.

## What the app is for

I keep my knowledge graph in org-roam, in Emacs on my laptop. I want to
browse that graph on my Android tablet and phone without the laptop, and in
v2 extend it there: create new nodes. The org files already reach both
devices through Syncthing.

## Decided

1. **A native Android app**, not Emacs on Android and not Python in Termux
   with a browser. Both alternatives work in principle but feel clumsy on a
   touchscreen.

2. **Entirely Emacs-free on the device.** The app parses the org files
   itself, keeps its own database and renders nodes itself. The only link to
   the laptop is the Syncthing folder: Emacs edits files on the laptop, the
   app reads them, and from v2 it also writes new ones. The laptop builds its
   own `org-roam.db` from the same files. No Emacs is reached remotely.

3. **The device has no `org-roam.db`.** It lives in the Emacs cache on the
   laptop (`<org-roam.db>`, in the Emacs cache), outside the synced
   folder, and is a cache only Emacs maintains. So the app must build the
   graph from the files.

4. **Index `roam/` only.** That is `org-roam-directory`. Journals are left
   out on purpose, although the laptop database also lists `journal/` files.
   Hundreds of other org files carry `:ID:` (`.archive/`, `ref.org`, ...) and
   are not part of the graph.

5. **Store the graph in org-roam's SQLite schema and encoding.** Tables
   `files`, `nodes`, `aliases`, `citations`, `refs`, `tags`, `links`.
   org-roam stores every value as an Emacs Lisp string, quotation marks
   included: an ID is `"37c2520b-..."` with the quotes. Matching both means
   the queries of my org-roam MCP server
   ([org-roam-mcp](https://github.com/ChristianGeng/org-roam-mcp), until
   2026-10 `mcps/org_roam` in `cgeng-ai-skills`) work on the app's
   database unchanged.

6. **Render nodes in the app, plus "Open in Orgro".** I already read org on
   the phone with Orgro. Checked in Orgro's source (commit 53f6398):
   - It opens a file sent by another app (`ACTION_VIEW`).
   - It has no external way to jump to a heading. Its `org-protocol` handles
     only `capture`. It has `narrowByFragment`, but only for web documents.
   - Its FAQ says `id:` links between files do not resolve in a file that
     another app opened.

   So the app renders the node itself, with tappable `id:` links and
   backlinks, and offers "Open in Orgro" at file level for full reading and
   editing. This loses little: 451 of my 452 nodes are whole files.

7. **The graph view mirrors my `org-roam-graph` settings.** Only `id:` links
   are edges. `file`, `https`, `http`, `fuzzy` and `mailto` links are hidden
   (`org-roam-graph-link-hidden-types`). Layout `circo`, plus a
   force-directed one. (My Emacs does not actually use `circo`; see 24.)

8. **Graph algorithms as views:** neighbourhood, communities (Louvain),
   importance (PageRank, degree), shortest path. My MCP server computes the
   same with `networkx`, so its results are the reference.

9. **v1 is read-only. Capture is v2.** Read-only cannot damage my notes.
   Capture brings org-roam-compatible file names and IDs and Syncthing
   conflicts, which deserve their own milestone.

10. **Existing notes are edited only under five rules** (#34, agreed on
    2026-10-17). Until v4 the app wrote only new files (v2 capture): a new
    node links to the current node from inside the new file, so it shows
    up as a backlink, and file names follow my capture template, which is
    org-roam's default: `roam/<%Y%m%d%H%M%S>-<slug>.org`. v4 lets the app
    change existing notes, also with an AI, while the laptop edits the same
    graph with Emacs and the org-roam MCP server. So:
    1. **Only what was shown is replaced.** The app saves an edit only if
       the file is still the version it read: the same content hash,
       checked just before writing. Otherwise it refuses and shows the
       newer version (#35).
    2. **Whole files, written safely.** An edit writes the new text to a
       temporary file under a name Syncthing does not sync, as capture
       does (decision 31), and then puts it in place of the old file, so
       Syncthing never sees half a file. Unlike a capture, an edit's
       rename replaces the existing name; a capture's rename still refuses
       to.
    3. **Nothing is lost.** Before replacing a file, the app keeps the old
       version in its own storage, and a wrong edit can be undone from
       there (#35).
    4. **The laptop stays the reference.** Syncthing's conflict copies are
       listed (decision 33) and resolved in Emacs; the app does not merge
       them.
    5. **Text only.** A file node's whole text, or a heading node's
       subtree, can be edited. The `:ID:` and the property drawer stay as
       they are. Editing tags, the title or aliases (`ROAM_ALIASES`) is
       left for later, since the index must follow such changes.

    Rules 1, 2, 3 and 5 do not depend on Syncthing; rule 4 is Syncthing's.
    The writing is kept behind an interface, so that notes could later
    reach the device through git instead: rule 4 would then become "pull
    before an edit, push after; if the push is refused, pull, merge, and
    show a conflict when the same lines changed", and git's history would
    cover rule 3. For now Syncthing stays the transport, and git runs only
    on the laptop.

11. **AI input through Android's share menu, not MCP.** The Claude Android
    app cannot write to device storage, but it can share text. The app
    accepts shared text as a new node (#15).

12. **Tablet and phone layouts differ** (#16): graph and node side by side
    on the tablet in landscape, one screen at a time on the phone.

13. **APK from GitHub Actions, installed with Obtainium.** One stable signing
    key as a repository secret, so updates install over the old version.
    Obtainium installs and updates from the GitHub releases.

14. **No real notes in the repo.** The repo is public. Tests use synthetic
    org files; the comparison with my real data is a local script.

15. **Stack: Flutter** (#1), decided on 2026-10-11. `org_parser` and
    `org_flutter` are the parser and the renderer Orgro uses, by the same
    author, so my files are already known to parse and render correctly with
    them. Graph in a WebView with Cytoscape.js, algorithms with `graphology`
    in the same WebView. The alternatives were Kotlin with Jetpack Compose
    (org rendering via `uniorg` in a WebView, algorithms with JGraphT) and a
    PWA; "Flutter or PWA" below says why Flutter won. The graph view is
    drawn by Flutter instead of Cytoscape.js (decision 24).

16. **Flutter is pinned** in the build workflow (3.47.7 at the start). The
    files under `android/` come from that version's `flutter create`
    templates, so the Android Gradle Plugin, Kotlin and Gradle versions match
    what that Flutter expects. Update Flutter and the `android/` files
    together. As in Flutter's own template, `gradlew` and
    `gradle-wrapper.jar` are not committed: `flutter build` creates them, so
    a fresh clone builds with only Flutter installed.

17. **Application ID `io.github.christiangeng.roamgraph`.** Android treats a
    different ID as a different app, so it never changes.

18. **Release versions are `0.1.<run number>`**, with the workflow run
    number as the version code, so every release installs as an update.

19. **Folder access through Android's Storage Access Framework, called
    directly** (#3). A small Kotlin class (`FolderAccess.kt`) opens the
    folder picker, takes a persistable read permission and lists files over
    a method channel. No plugin: the APIs are stable and short, and it adds
    no dependency. Which files belong to the graph is decided in Dart
    (`lib/folder/org_files.dart`), so those rules are unit-tested. The app
    remembers the chosen folder, so it can tell "never chosen" from
    "permission lost" and ask again in the second case. The chosen folder
    must be `roam/` itself (by its name) or contain `roam/`; any other
    folder counts nothing and the app says so, so notes outside `roam/`
    never enter the graph.

20. **The graph is read by a parser that reproduces org-roam's rules**
    (#4), `lib/graph/org_roam_parser.dart`, not by walking `org_parser`'s
    syntax tree. This differs from decision 15 for the graph only: matching
    org-roam's counts is the goal, and org-roam's rules are partly its own,
    not Org's syntax tree. It finds headings and properties by regular
    expressions, searches the whole buffer for links and then excludes some
    places, and reads `ROAM_REFS` and `ROAM_ALIASES` with Emacs's string
    splitting. `org_parser` and `org_flutter` stay the plan for rendering a
    node (#8). The rules are checked against real org-roam:
    `tool/org_roam_parity/build-fixture-expectations.sh` builds an
    `org-roam.db` from the sample files in `test/fixtures/roam/` with
    org-roam itself, a test and a CI job compare the parser with it, and
    `tool/org_roam_parity.py check` does the same with my real notes on the
    laptop. Some rules this found:
    - Only comment lines may come before a file's property drawer. One
      blank line, or `#+title:` first, and the file is not a node.
    - A file without `#+title:` gets an empty title in org-roam (its
      `string-join` of nothing is `""`, not the file name). The app shows
      the file name instead but stores the empty title.
    - A plain `id:…` in text is a link, like `[[id:…]]`. Links in code,
      verbatim, comments, and source, example, export and comment blocks are
      not. Links in `#+title:`, other keywords and property values are,
      except `ROAM_REFS` and `#+transclude:`.
    - Code `~…~` and verbatim `=…=` may span line breaks up to the end of
      their paragraph, as in Org 9.7: a blank line, or a line that starts
      another element (heading, list item, table, keyword, fixed width,
      comment, drawer, rule). They also end where an enclosing bold or
      italic ends (`*a =x=* b`). The laptop check found such a code span
      hiding a link in my notes.
    - `[fn:label]` is a footnote, not an `fn:` link, also where `fn` is a
      link type (Doom registers one). Links inside an inline footnote
      count.
    - A link belongs to the nearest node above it. A link under a top-level
      heading that is not a node goes to the file node; if the file starts
      with a heading, to that first heading.

21. **Two settings of my Emacs are assumed** (#4), since they change what
    org-roam stores: Doom Emacs's default TODO keywords (`PROJ`, `WAIT`,
    `[ ]`, …), which decide where a heading's title starts, and the link
    types registered when org-roam is loaded, which decide which plain
    links and `ROAM_REFS` count (`cite:key` does not; `@key` does). Both are
    parameters of the parser. If my Emacs differs, the laptop comparison
    shows it.
    - **The link types are my Doom Emacs's** (`myEmacsLinkTypes`, read
      from `org-link-parameters` on 2026-10-16). The laptop check found
      that they differ from a plain Emacs's: Doom adds `org`, `doom`,
      `kbd`, `fn` and others, and leaves out `eww`, `info`, `doi` and
      others. So `#+filetags: :org:setup:` holds a plain `org:` link in
      org-roam on the laptop, and in the app.
    - The sample files' expected database was built by a plain Emacs, so
      the tests and CI's comparisons on them use the plain list
      (`plainOrgRoamLinkTypes`, the tools' `--plain-org-roam`).
    - With both changes, `tool/org_roam_parity.py check-db` finds no
      differences on my notes (2026-10-16: 461 files, 456 nodes, 5757
      links, every table and column).

22. **`roam/daily/` is not part of the graph** (#4). It is a symlink to the
    journal folder (`../journal/`), so the dailies are the journal, which
    decision 4 leaves out. My Emacs config excludes it with
    `org-roam-file-exclude-regexp` (`"^daily/"`, relative to `roam/`), and
    the app applies the same pattern (`roamExcludePatterns` in
    `lib/folder/org_files.dart`). If the Emacs setting changes, change the
    app with it; the laptop check (`tool/org_roam_parity.py check`) shows a
    mismatch as files only one side has.

23. **The app stores the graph in an SQLite database with org-roam's schema**
    (#5): the same tables and columns (`files`, `nodes`, `aliases`,
    `citations`, `refs`, `tags`, `links`), the same `user_version` (20), and
    the same values, written the way emacsql writes them (Emacs Lisp
    strings in quotes, lists, property lists). So the org-roam MCP server's
    queries work on the phone's database unchanged. Details:
    - Paths are stored as on the laptop, starting with
      `<notes folder>/`, so queries and results match the laptop's
      database. Since decision 160 (#303) that folder is the setting
      "Notes folder on the computer with Emacs"; it was a fixed path in
      the code before.
    - The database is `org-roam.db` in the app's support folder, not in the
      Syncthing folder, so the app never writes into my notes.
    - Only new and changed files are read: first by modification time, then
      by content hash (SHA-1, as org-roam). A file without a modification
      time is always read. A file that disappeared is removed. "Rebuild
      index" reads every file again and replaces the index in one
      transaction, so a failed rebuild keeps the old one, and a file it
      cannot read keeps its stored rows; choosing another folder replaces
      the index too. The folder the index holds is kept in
      `org-roam.db.folder`, removed before such a change and written after
      it commits, so an interrupted change leads to a full rebuild. The app updates the index when it comes back
      to the foreground. Index updates run one at a time, in order.
    - `files.atime` holds the modification time: Android's folder access
      gives no access time.
    - An index made by another parser is rebuilt once: the folder marker
      also holds the parser's version and link types
      (`parserFingerprint`), and a different one counts as no index. So an
      update that changes how notes are read reaches unchanged notes too.
      `tool/build_roam_db.dart` keeps the same in `OUT.db.parser`.
    - The parser fills every column, not only what the graph needs: `pos`,
      `level`, `todo`, `priority`, `scheduled`, `deadline`, `olp`, the
      `properties` list org-roam stores, all link types with their
      properties, and citations. CI compares every table with the database
      real org-roam builds from `test/fixtures/roam/`, and
      `tool/org_roam_parity.py check-db` does the same with my notes.
    - A node ID used twice keeps the first node, as in org-roam. The app
      reports it only while it reads the second file; after that the
      database has only one of them.

24. **The graph view is drawn by Flutter itself, not by Cytoscape.js in a
    WebView** (#6). This changes decision 15 for the graph view. Reasons:
    - The graph already exists in Dart (#4, #5). A WebView would need it
      as JSON, and taps would come back over a channel.
    - The app works offline, so Cytoscape.js would have to be bundled
      into the APK.
    - Cytoscape.js has no `circo` layout.
    - Widget tests can drive Flutter's drawing and taps, but not a
      WebView.

    Whether the algorithms of #7 also run in Dart is decided in #7.

    How it is built:
    - A `CustomPainter` inside an `InteractiveViewer` (pan and pinch-zoom).
      All edges are one path. Labels are drawn only for nodes on screen,
      and only from scale 0.45, where they become readable. The layouts
      run on another isolate. On the laptop, for 500 nodes and 2469
      edges, the force-directed layout takes 0.25 s and circo 10 ms.
    - What is drawn is what `org-roam-graph` writes into its Graphviz
      file (`lib/graph/graph_scope.dart`):
      - One edge per pair of nodes with an `id:` link.
      - The whole graph also shows the nodes without links.
      - The target of a link to a missing ID is a node labelled
        `id:<target>`.
      - Titles wider than 100 columns are cut to 97 columns plus `...`
        (`org-roam-graph-max-title-length`), counted as Emacs counts
        them: a CJK character takes two columns, and `"` and `\` two as
        well, because org-roam escapes them first. The widths come from
        Emacs's `char-width` (`tool/char_width.el` writes
        `lib/graph/char_width.dart`).
    - "Neighbourhood: N steps" is `C-u N M-x org-roam-graph`, and
      "Connected part" is `C-u M-x org-roam-graph`. org-roam's query for
      N steps keeps the nodes up to N - 1 links away, plus every edge
      that touches them. So the nodes N links away are shown, but not the
      edges between them. A test runs org-roam's SQL from
      `org-roam-graph--connected-component` on the sample files and on a
      random graph, and compares it with the app for every node and N.
      Two deliberate differences:
      - The app follows only `id:` links. org-roam's query follows links
        of every type, so two notes that link the same web page count as
        neighbours. With my hidden link types, the page is not drawn, and
        such a note would appear without any visible connection.
      - The centre node is always drawn. org-roam draws only the ends of
        edges, so a node without links gives an empty graph.
    - **My Emacs draws the graph with `dot`, not `circo`.** My config
      sets `org-roam-graph-layout "circo"`. org-roam has no such
      variable: its source (`org-roam-graph.el`) never reads it, and the
      word `circo` does not occur in it. `org-roam-graph` runs
      `org-roam-graph-executable`, which defaults to `dot`. To get circo
      in Emacs: `(setq org-roam-graph-executable "circo")`.
    - The app's circo follows the idea of Graphviz's `circo`:
      - Each part of the graph that stays connected after removing any
        one node (a biconnected block) lies on its own circle.
      - Blocks hang outside the block they share a node with.
      - A part that is a tree is drawn around its node with the most
        blocks.
      - Separate parts are packed in rows.

      The order on a circle is the order of a depth-first search;
      Graphviz also reorders nodes to reduce crossings. So positions
      differ from Graphviz's.
    - The force-directed layout is Fruchterman and Reingold's, with a
      weak pull to the centre so that unlinked nodes stay near the rest.
      It starts from fixed random positions, so a graph always gets the
      same drawing.
    - The graph starts centred on the node opened last, which is stored in
      `last-node` next to the database. Without one, it starts on the node
      with the most links. A tap on a node opens it. Until the node view
      (#8) exists, opening shows a short summary with a button for its
      neighbourhood.
    - The graph opens from "Show graph" on the screen with the counts. The
      tablet and phone layouts (#16) will change where it lives. An open
      graph follows the index: when the app comes back to the foreground
      and the scan finds changes, the graph is drawn again. When nothing
      it shows has changed, the view stays where it is.

25. **Material comes from the `material_ui` package**, not from
    `package:flutter/material.dart` (#8). Since Flutter 3.47, Material
    Design is also a separate package, `material_ui`, and `org_flutter`
    (Orgro's renderer, decision 6) uses it. The two libraries are separate
    copies whose widgets do not see each other:
    - Org text inside a Flutter `Scaffold` found no `Material` and failed.
    - Org text would not follow the app's theme or dark mode.

    So every file imports `package:material_ui/material_ui.dart`, and there
    is one Material library in the app.

26. **The node view** (#8), `lib/node_view/node_screen.dart`:
    - **What it shows:** `org_flutter` renders the node as Org.
      - A file node shows its whole file.
      - A heading node shows its heading and subtree. `org_parser` finds
        the heading by its `:ID:`. A test renders every node of the
        sample files and checks that it finds every heading node.
      - Headings start unfolded; property drawers start folded, as in
        `org_flutter`.
    - **Reading the file:** the node view reads the file through the
      folder access (#3) when it opens. It reads it again when the index
      changes.
    - **`id:` links:**
      - A tap opens the linked node on a new page, so Back returns. This
        includes a link to a heading in the same text, which `org_flutter`
        reports as a section.
      - A link to a heading in the same text by its title or custom ID
        (`[[*Heading]]`, `[[#custom-id]]`) opens the heading if it is a
        node. Another heading cannot be shown alone, and a message says
        so.
      - A link to a missing ID says so.
      - Other link types are not opened, and a message says so. Opening
        web links could come later.
    - **Backlinks:** listed below the text, as `org-roam-backlinks-section`
      lists them by default:
      - One entry for each `id:` link, not one for each node.
      - Sorted by the linking node's title, keeping the order of links
        from nodes with the same title.
      - Each entry shows the title and, below it, where the link is: the
        headings around it joined by ` > `, with links shown by their
        description (`org-link-display-format`), or `Top`.
      - A tap opens the linking node.
      - org-roam also shows the text around each link. The app leaves
        that out: it would read every linking file each time a node
        opens.
    - **"Show in graph":** returns to the graph, centred on the node. A
      part of the graph around another node is drawn again around this
      one.
    - **Starting the graph:** opening a node remembers it, so the graph
      starts there next time.

27. **Search works like `org-roam-node-find` with my Doom Emacs** (#9),
    `lib/graph/node_search.dart`:
    - **Candidates:** each node's title, and each alias as a candidate of
      its own, as `org-roam-node-list` makes them. A node can be found
      twice, by its title and by an alias; the alias says whose it is. A
      node without a title is found by its file name, which the app shows
      for it; org-roam's title for it is empty.
    - **Matching:** the words typed, separated by spaces, must each occur
      in the candidate, anywhere, in any order, ignoring case. This is how
      Doom's completion (`vertico` with `orderless`) matches literal
      words. Orderless also reads a word as a regular expression; the app
      does not.
    - **Case:** the app always ignores case, as #9 asks. This differs from
      Emacs on purpose: orderless's `orderless-smart-case` (on by default,
      and Doom keeps it) matches case-sensitively as soon as any word
      contains a capital letter. Android keyboards capitalize the first
      letter typed, so smart case would make the first word fail.
    - **Order:** the newest file first, as `org-roam-node-default-sort`
      (`file-mtime`). Candidates from files with the same time keep their
      order: path order, a title before its aliases. For this the graph
      now carries each file's modification time, which the database
      already stored (`files.mtime`).
    - **`#+ATTR_ORG: :align center` or `right`** (or `:center t`) right
    before a block, or before a paragraph that holds only a display
    formula (no text before or after it; a list item's or a quote's
    first line counts, whatever follows it), places the formula there in the note view, as it does an
    image (and as the #301 links did). `org_flutter` passes the callback
    only the block, so `latexAlignments` finds the alignment of each
    block of the parsed document once (the rule of `org_flutter`'s
    `alignmentForNode`, which it does not export), and the note view
    passes it on. Unlike `org_flutter` for images, only the keywords
    right before the block count, with no blank line between, as in Org;
    `org_flutter` reads every keyword before the element in its section. The block sits in a
    container that scrolls sideways and gets no width, so
    `AlignedFormula` reads the width of the nearest box around it that
    has one (the scroll view's) each time the scroll view lays it out,
    and raises the minimum width of its own constraints to it. A new text
    width is then new constraints, so it is laid out again whenever the
    text column's width changes (window, side panel, split view), and
    its layout and dry layout use only their constraints. A formula wider
    than the text scrolls as before. Not in the chat, which had no alignment before either.
  - **Tags:** chips for every tag, the most used first. A node must have
      every selected tag. In Emacs, tags are part of the text that
      completion matches; the app keeps them apart, as #9 asks.
    - **Actions:** a result opens the node view (#8); Enter opens the
      first result. A second button shows the node in the graph (#6).
      Both remember the node, so the graph starts there next time.
    - **Where:** a search button in the graph view and in the node view.

28. **"Open in Orgro" hands Orgro the file, read-only** (#10). A button in
    the node view sends the node's file to Orgro with Android's
    `ACTION_VIEW`.
    - **Which file:** the file's document URI from the folder access (#3).
      Orgro accepts `content:` URIs of any type (its `AndroidManifest.xml`).
    - **Only Orgro:** the intent names Orgro's application ID,
      `com.madlonkay.orgro` (its `build.gradle`), so Android does not ask
      which app to use. If Orgro is not installed, the app says so.
    - **Headings:** a heading node opens its file at the top, and the app
      says so. Orgro has no external way to jump to a heading
      (decision 6).
    - **Read-only:** Orgro gets read access to the file only. The app holds
      only read access to the folder (decisions 9 and 19), and it can pass
      on no more than it holds. So Orgro can show and fold the file but not
      save changes to it. The intent grants read access only, even if the
      app should ever hold more. Editing in Orgro from here would need the
      app to ask for write access to the folder; that belongs with v2
      capture, as decided with the owner on 2026-10-15.

29. **Two panes on a tablet in landscape, one screen at a time otherwise**
    (#16), as decision 12 planned:
    - **When:** two panes when the screen's shortest side is at least 600
      (Material's medium width, so a tablet) and it is wider than high.
      A phone held sideways is wide, but its shortest side is about 400,
      so it keeps one screen at a time, as #16 asks.
    - **Two panes:** the graph on the left (3/5 of the width), the node
      view on the right (2/5). The node view starts with the graph's
      centre node.
      - There is one selected node: the graph marks it, and the right
        pane always shows it. A tap in the graph, a link, a backlink, a
        search result and "Show in graph" all select a node; the view
        does not move.
      - The pane's Back goes through the nodes selected before. A node
        deleted from the notes leaves that history.
      - A node outside the part of the graph drawn around another node
        gets that part drawn around it.
      - "Show in graph" centres the graph on the pane's node.
    - **One screen at a time:** as before, a tap opens the node view on a
      new page, and "Show in graph" returns. A button in the graph's bar,
      "Open node", is the quick switch to the node view of the graph's
      centre node.
    - **Search** stays in both bars.
    - **Turning the device** switches the layout. The graph is centred
      again whenever its part of the screen changes width; not when only
      its height changes, as when the keyboard of the search opens. A node
      page already open stays open, and a search open while turning opens
      its result the way the new layout does.

30. **Graph views compute what my MCP server computes** (#7),
    `lib/graph/graph_algorithms.dart`, as decision 8 planned. The server
    ([org-roam-mcp](https://github.com/ChristianGeng/org-roam-mcp),
    `src/org_roam_mcp`) is the reference. It builds a
    directed graph with every node and one edge for each pair of nodes
    with an `id:` link; a link to a missing ID adds a bare node. The app
    builds the same graph. The "View" menu of the graph offers:
    - **Communities:** coloured by Louvain communities, as the server's
      `best_partition` from python-louvain finds them on the undirected
      graph. The app ports that algorithm. Louvain visits nodes in a random
      order and the server uses no seed, so its own communities differ a
      little between runs. The app uses a fixed seed, so the colours stay.
      The ten largest communities get colours; the others stay plain.
    - **Importance:** node size by PageRank (networkx's `pagerank`, with
      its defaults), or by number of links (org_roam_central: the distinct
      nodes a node links to plus those linking to it). The area grows
      with the value.
    - **Shortest path:** from the selected node to a tapped one, following
      links in their direction, at most 8 links, as org_roam_shortest_path.
      In this view a tap chooses the target instead of opening the node.
      When a path passes through nodes outside the part of the graph that
      is drawn, the note under the bar says so and suggests the whole
      graph.
    - **Drawing:** Louvain, PageRank and the link counts run on another
      isolate, once per index update; until they arrive the view says
      "Computing…". Enlarged dots keep arrow heads at their edge and open
      on their whole area. The selected node keeps its community colour
      and gets a ring.
    - **Neighbourhood** stays as #6 built it, as `org-roam-graph` draws it
      (links in both directions). The server's org_roam_bfs follows links
      out of a node only. The graph view keeps org-roam's, which is what
      the drawing imitates.
    - **The check:** `tool/graph_algorithms.py` runs the server's
      libraries (networkx 3.6.1, python-louvain 0.16) on the sample files'
      org-roam database and on a random graph of 300 nodes, and writes
      `test/fixtures/graph_algorithms_expected.json`. The tests require:
      - the same PageRank (to 1e-9), link counts and path lengths;
      - the same modularity for python-louvain's own partition;
      - Louvain communities as good as the worst of 20 python-louvain
        runs, with a similar number of communities.

31. **New nodes are written as org-roam's default capture writes them**
    (#11), `lib/capture/`:
    - **Write access:** the folder picker now asks for read and write
      access (decision 19 took read only, for v1). A folder chosen before
      v2 keeps read access only; capture then asks to choose the folder
      again. Browsing works either way.
    - **File name:** `roam/<%Y%m%d%H%M%S>-<slug>.org`, the default
      `org-roam-capture-templates` target, which my config does not
      change. The slug is `org-roam-node-slugify`:
      - Remove the accents: Unicode decomposition (`unorm_dart`), drop 21
        combining marks, compose again.
      - Turn everything that is not a letter or a decimal digit (Emacs's
        `[:alnum:]`) into `_`.
      - Remove `_` at the ends and repeated `_`, then use lower case.

      `tool/org_roam_parity/slugs.el` runs the real function in Emacs on
      30 titles (accents, CJK, Greek, `ß`, `İ`, `²`, ligatures, emoji),
      and a test requires the same slugs.
    - **ID:** a random UUID in lower case, as `org-id-new` makes it with
      `org-id-method` `uuid` (`uuidgen`).
    - **Text:** `:PROPERTIES:` / `:ID:       <id>` / `:END:`, then
      `#+title:` (the template's head), then `#+filetags: :a:b:` as
      `org-roam-tag-add` writes it, then the text. Tags are separated by
      spaces, commas or colons, which Org tags cannot contain.
    - **Writing:** the file is never written in place:
      - The app writes it as `.syncthing.<name>.tmp`, the name Syncthing
        gives its own temporary files. Syncthing's scanner skips these, so
        a half-written file is never synced.
      - Then it renames the file into place.
      - A name that exists already is never replaced by a capture: the
        capture says so, and saving a second later gives a new name. Only
        an edit of an existing note replaces a file, under decision 10.
    - **Indexing:** the folder is indexed right after writing, so the new
      node is in the graph at once, and the capture opens it. The laptop
      picks it up with `org-roam-db-sync` after Syncthing has synced. If
      that indexing fails, the capture says the file is saved and offers
      no second save, which would write a second file.
    - **Where:** a "New node" button on the graph. The graph opens also
      for a folder without nodes, so the first node can be made.

32. **A captured node links to the node it came from, in its own file**
    (#12), as decision 10 planned:
    - The link goes into the **new** file only, as the first line after
      the header: `[[id:<id>][<title>]]`. The node it came from then
      shows the new node as a backlink, in org-roam and in the app. A
      capture never changes its file: the laptop may be editing it, and
      Syncthing would make a conflict copy. Edits of existing notes follow
      decision 10.
    - The link is written as Org's `org-link-make-string` writes it:
      - The target is escaped as `org-link-escape` does, so an ID with `[`
        or `]` still gives a backlink.
      - The description gets zero-width spaces after a final `]` and in
        each `]]`, so a title like `Draft [2]` cannot end the link early.

      The tests use the values Emacs 31 returns.
    - Both "New node from here" in the node view and "New node" in the
      graph link to the current node, the selected one in the graph, by
      default, as decision 10 says. The link can be switched off before
      saving.

33. **Writing next to Syncthing is safe, and conflicts are shown** (#13):
    - **No partial files, no overwriting:** a new file is written under
      Syncthing's own temporary name and renamed into place, and a capture
      never replaces an existing name (decision 31) or writes into an
      existing file (decision 32). Edits of existing notes follow decision
      10.
    - **Conflict copies:** Syncthing names them
      `<name>.sync-conflict-<date>-<time>-<device>.<ext>`. They were
      already left out of the graph (#4); now the counts screen counts
      and lists every one in the chosen folder, outside Syncthing's own
      folders, so they can be resolved in Emacs. The list has every name,
      and it is shown also when the folder has no `roam/` yet.
      - The counts screen is the first screen on start, so copies found
        by the first scan are shown there.
      - A copy that appears later, for example when the app comes back
        to the foreground while the graph is open, is also reported in a
        message on top of the graph. "Later" means not seen by the last
        scan of that folder, compared by path, so a new copy is reported
        also when another one was resolved meanwhile.
    - **The check:** a test captures five nodes in quick succession. It
      requires five distinct files, each written once, none overwritten,
      all indexed, and no conflict copies or temporary files left. The
      writing itself (temporary name, rename, name check) is Android code
      (`FolderAccess.kt`) that the tests do not run. Checking it is the
      owner's task on the device, against the laptop.

34. **Shared text becomes a new node** (#15), as decision 11 planned:
    - **Share target:** the app is in Android's share menu for plain text
      (`ACTION_SEND`, `text/plain`).
      - `MainActivity.kt` keeps shared texts in a queue, oldest first,
        until the app takes them one at a time through the channel
        `roam_graph/share`.
      - The queue is kept in the activity's saved state, so a share is
        not lost when Android recreates the activity before the app took
        it.
      - A share that starts the app waits until the folder is indexed.
      - Shares that come during a capture open one after another when it
        closes.
    - **Capture:** the share opens the capture screen of #11.
      - The title is the share's subject if the sending app gives one.
        Otherwise it is the first line that is not empty, without the `#`
        of a Markdown heading and without `**` bold marks, in pairs, since
        AI apps share Markdown: `**Summary:** the points` gives
        `Summary: the points`.
      - The text is the rest, so the title is not repeated in it.
      - Both can be edited before saving, and tags added.
      - The text is stored as it came; it is not converted from Markdown
        to Org.
    - **Link:** a link to the node viewed last is offered (#12), off by
      default: a shared text is often about something else.
    - **Writing:** as #11 and #13: `<timestamp>-<slug>.org`, a new
      `:ID:`, written safely next to Syncthing. The new node opens after
      saving.

35. **The graph's connectivity can be shared with an AI** (#40). The Claude
    Android app cannot read device folders and runs no local MCP server
    (#14), but it reads text shared to it. "Share graph with AI" in the
    graph view sends, through Android's share menu, the structure of the
    whole graph (`lib/graph/ai_share.dart`):
    - Every node: a short number (`n1`, `n2`, …, in title order), its ID,
      its tags (`-` for none) and its title, in that order: the title comes
      last, so a ` | ` in it cannot look like another column. Then every
      pair of nodes with an `id:` link, as
      `n3 -> n17`. The numbers keep the 2589 links from repeating 36-letter
      IDs; for my notes the text is about 57 KB, some 14,000 tokens.
    - No note texts: all of them are 3.4 MB, some 850,000 tokens, too much
      for one chat. A node's text is shared on request (#41).
    - A header says what it is and how to answer: link to a node with
      `[[id:<ID>][<title>]]`, put a new note's title on its first line, and
      ask for a node's text by title. An answer shared back to the app
      becomes a linked new node (#15).
    - Built from the app's index, so it is the graph org-roam has (#5).
      Links to IDs that are no node are left out. Nothing is written.
    - The action is in the graph's "More" menu, with Centre and the
      layouts, so the bar fits a phone. A share Android refuses says so; a
      text over 400 KB is not sent, since Android hands shared text over in
      one transaction of about 1 MB.
    - **Removed in #124** (decision 73): the app no longer has "Share graph
      with AI". This entry stays as the record of what it was.

36. **Nodes can be shared with an AI, with their texts** (#41): the reading
    half of decision 35. When an AI asks to see notes, I pass them on.
    - "Share with AI" in the node view shares the node; in search, a long
      press selects nodes (a tap then adds or removes one), and "Share with
      AI" shares the selection together.
    - Each node comes with its ID, file, tags, the nodes it links to and
      those linking to it (as `[[id:<ID>][<title>]]`), and its Org text:
      the whole file for a file node, the heading and its subtree for a
      heading node. The heading is found by its `:ID:` in the file as it is
      now, with org_parser, as the node view finds it; if the file no longer
      has it, the share says so instead of sending what is now at the
      indexed line. Links are written as `orgLink` writes them (#12), and
      the text is fenced with more backticks than it contains. A header
      asks the AI to link with the same `[[id:…]]` form.
    - Over 400 KB is not sent (Android's limit for shared text is about
      1 MB); the app asks to select fewer. A share Android refuses says
      so.
    - Shared through Android's share menu, as text; nothing is written.
    - So an AI on the device reads on demand with me as the messenger. An
      AI that fetches notes itself would need a remote MCP server (#42).

37. **Source blocks are coloured as Emacs colours them** (#45),
    `lib/node_view/src_languages.dart`. `org_flutter` already highlights
    source blocks (with the `highlighting` package, a port of
    highlight.js, and Emacs-like colours for light and dark), but only when
    the block's language is a highlight.js name. So the app maps each
    block's language first, the way Emacs picks a mode:
    - The language gives Emacs's mode through `org-src-lang-modes` (copied
      from Org 9.7.39), or the mode of its own name, as
      `org-src-get-lang-mode` does: `sh`, `shell`, `bash` and `zsh` give
      `sh-mode`, `elisp` gives `emacs-lisp-mode`, `toml` gives
      `conf-toml-mode`.
    - The mode gives highlight.js's name: `sh` is `bash`, `emacs-lisp` is
      `lisp`, `conf` and `conf-toml` are `ini`, `js` is `javascript`,
      `c++` is `cpp`; other modes keep their name (`python`, `json`).
    - A language without a highlight.js grammar stays plain, as in Emacs
      without its mode: `mermaid`, `text`, and `config` (Emacs has no
      `config-mode`). Names are compared as written, as in Emacs, so
      `Python` stays plain too (Emacs has no `Python-mode`). Where the
      renderer would still colour such a block by its own name, it gets no
      language; other plain blocks keep theirs (`mermaid`).
    - Only the language the renderer uses changes; the block's header line
      is shown as written.
    - The colours follow the app's light or dark mode, through
      `material_ui`'s theme (decision 25).
    - `sclang` (SuperCollider) has no grammar in highlight.js's core; the
      app brings its own (decision 84).

38. **Images from the notes folder are shown as Org shows them** (#46),
    `lib/node_view/note_images.dart`. `org_flutter` decides which links
    are images (a location ending in an image extension, no description)
    and asks the app for the widget (`loadImage`). The app:
    - **Finds the file as Org does.** Only file links: `file:./img/a.png`,
      `./img/a.png`, `file:img/a.png`, `../include/a.png` (read with
      `org_parser`'s `OrgFileLink`). The path is relative to the
      directory of the note's file; `.` and `..` are resolved.
    - **Reads it through the folder access**, by content URI (decisions 19
      and 31). The folder screen keeps every listed file of the chosen
      folder, not only the notes, so an image beside `roam/` (the org
      root's `include/`) is found when the org root is chosen.
    - **Shows as links** what it cannot or must not read: absolute and
      `~/` paths and paths above the chosen folder (Android gives no
      access there), web images (the app is offline, decisions 2 and 14),
      `attachment:` and `data:` links, and AVIF (Flutter has no decoder
      for it on Android). SVG is shown since #47 (decision 39).
    - **A missing or unreadable image** shows the link with a
      broken-image icon, whose tooltip says which; the page still shows.
    - **Width, as Org 9.7.39 gives it with my settings**
      (`org-image-actual-width` nil; `org-display-inline-image--width`,
      checked in Emacs): the `:width` of the paragraph's `#+ATTR_ORG:`
      lines; if they have no readable one, the first other `#+ATTR_...:`
      line that has one. Only keyword lines right above the paragraph
      count; a blank line between ends them, as in Org. `300px` and `300`
      are 300 logical pixels; `50%`, `0.5` and other decimals from 0 to 2
      are that part of the text width; `t`, a decimal such as `300.0`, or
      no readable width is the image's own width (one image pixel per
      logical pixel).
    - **Never wider than the text column**, keeping the aspect ratio. This
      differs from Emacs, which with these settings does not narrow an
      image (`org-image-max-width` only applies with
      `org-image-actual-width` t). `:align` is applied by `org_flutter`.
    - **Memory:** the image is decoded no wider than shown, at most the
      screen width in device pixels (a `:width` fraction of it), and never
      enlarged. The zoom page decodes up to four times the screen's long
      side, at most 4096 pixels. The image cache is keyed by the file's
      URI, modification time and that width, so a changed image is read
      again when the index changes (decision 26); a file whose folder
      gives no modification time is read again after each scan. An image
      that could not be read is tried again the next time.
    - **Tap** opens the image on its own page with pinch zoom; Back
      returns to the node.

39. **SVG images are drawn with `flutter_svg`** (#47), in
    `lib/node_view/note_images.dart`, found and read as other images
    (decision 38).
    - `flutter_svg` (the Flutter team's package) draws an SVG with Flutter,
      without a WebView. Its limits: CSS is not fully supported,
      `<foreignObject>`, scripts and animation are not drawn, and text uses
      the device's fonts.
    - **The app compiles the SVG itself**, with `vector_graphics_compiler`
      on another isolate, as `flutter_svg` does, and gives `SvgPicture` the
      compiled bytes. It does not use an `SvgLoader`: `vector_graphics`
      leaves a failed load as an uncaught error. Compiled SVGs are kept by
      URI and file version (32 at most), so a note shown again does not
      parse them again, and a changed file is compiled again.
    - **Size as in decision 38:** the `#+ATTR_ORG:` width, else the SVG's
      own (its `width` attribute or `viewBox`), never wider than the text
      column, in proportion.
    - **An SVG that cannot be read or parsed** shows the link with a
      broken-image icon.
    - **Dark mode:** an SVG is drawn on a white background. Many SVGs have
      a transparent background and black lines, which cannot be read on a
      dark page. Emacs shows them on the buffer's background, which is
      light on the laptop.
    - **Tap** opens it on its own page with zoom; an SVG stays sharp at any
      zoom.

40. **LaTeX is rendered by `org_flutter`, display formulas in display
    mode** (#50), `lib/node_view/latex.dart`. `org_flutter` renders LaTeX
    fragments and environments with `flutter_tex_js`, which runs KaTeX
    (bundled, so offline) in a hidden WebView and returns an image.
    - **Display formulas.** In Org, `\[ ... \]` and `$$ ... $$` are display
      formulas. `org_parser` reads them as inline fragments, which
      `org_flutter` renders in text mode (smaller, in the line). The app
      turns each into a LaTeX block after parsing, which `org_flutter`
      renders in display mode: in display style (larger sums, integrals
      and fractions), on its own line, at its start. It is not centred:
      Emacs shows a preview image at the formula's place, and Org 9.7.39
      has no option to centre previews (`org-format-latex-options` has no
      `:justify`). `\( ... \)` and
      `$ ... $` stay inline; `\begin{equation}` and other environments were
      already blocks.
    - **Colour:** a formula takes the text colour, so it is light on a dark
      page (checked in a test).
    - **A formula KaTeX cannot render** shows its source, with its
      delimiters.
    - **Not done: the system font size.** `org_flutter` gives KaTeX the
      text style's font size without the system's text scaling, so with a
      larger system font, formulas stay at the normal size. The app cannot
      change this from outside; it needs a change in `org_flutter`, to be
      offered upstream if it matters on the device. On the desktop the
      app draws LaTeX blocks itself since #300 (decision 157), and they
      follow the system's text scaling there; inline formulas do not yet.
    - The sample note `test/fixtures/roam/20240112120000-mu.org` has an
      inline, a `\[ \]`, a `$$` and a broken formula and an `equation`
      environment. Widget tests cannot run the WebView; they check which
      widgets render the formulas, and with what (a mock of
      `flutter_tex_js`'s channel answers as KaTeX would).

41. **Mermaid: the result image first; blocks without one are drawn with
    `mermaid_flutter`** (#48, #49), `lib/node_view/mermaid.dart`. The owner
    accepted the recommendation in #48: option 0, then A.
    - **The result image first.** Emacs shows a mermaid block and below it
      the `#+RESULTS:` image that `mmdc` drew when the block was last run.
      The node view shows the same since #46. A block whose result
      paragraph links to an image the app shows is left as it is.
    - **Every other `mermaid` block is drawn on the device**, right below
      the block, where its result would be: a block never run, without
      `:file`, or whose image is not in the folder. The drawing is labelled
      "Drawn on the device", so it is not taken for the laptop's result.
      The language is compared as written, as Emacs runs only `mermaid`
      blocks with `ob-mermaid`. Org's comma escapes are removed first, as
      Org does before running a block.
    - **The check behind A.** `mermaid_flutter` 0.3.0 (MIT; `mermaid_core`
      parses and lays out in Dart, a `CustomPainter` draws, no WebView) was
      run on the 73 mermaid blocks in my notes (`roam/` without `daily/`),
      by a local script that is not in the repo (decision 14): 67
      flowcharts (`flowchart` or `graph`, one with front matter), 4
      sequence diagrams and 2 state diagrams; 14 start with
      `%%{init: ...}%%`.
      **All 73 were drawn without an error, in the light and the dark
      theme, all 14 `%%{init}%%` blocks among them.** Laid out at most
      0.17 s each on the laptop (median 0.02 s). The layout is close to
      `mmdc`'s, not the same: for 53 of the 73, the drawing's aspect ratio
      is within 25 % of the PNG's; the others place nodes differently, for
      example side by side inside a subgraph where mermaid.js stacks them.
      So B (mermaid.js in a hidden WebView, +2.6 MB) was not needed.
    - **Cost: APK size.** The APK grew from 67.9 MB (v0.1.90) to 79.2 MB,
      all of it compiled Dart code (`libapp.so`): `mermaid_core` brings
      parsers and layouts for 28 diagram types, ELK and a KaTeX port. That
      is 3.6 MB for each of the three CPU types in the one APK; a phone
      keeps only its own, so the installed app grows by about 3.6 MB, more
      than B's 2.6 MB. A was kept for drawing without a WebView, offline,
      on the UI's own text measurement; if the size matters, B is the
      alternative, or APKs split by CPU type.
    - **An image that is in the folder but cannot be read** (for example
      while Syncthing writes it) shows the broken-image link, as other
      images do (decision 38), and no drawing; the image is read again
      when the note is shown again. Emacs, too, shows only the result.
    - **Dark mode** uses mermaid's `dark` theme. A theme the block sets in
      `%%{init: ...}%%` comes first, as in mermaid; a light one is then
      drawn on a white background, as SVGs are (decision 39).
    - **Never wider than the text column**, scaled down in proportion; tap
      opens it on its own page with zoom, where it stays sharp.
    - **A diagram that cannot be drawn** shows one line with the error,
      below the block; the rest of the note is shown.
    - **Cached** by source and theme (32 at most), so scrolling and showing
      a note again do not lay it out again. Layout runs on the UI thread:
      `mermaid_flutter` measures text with Flutter's `TextPainter`.
    - **How it is placed.** `org_flutter` has no hook for source blocks, so
      after parsing, the app adds a paragraph with one image link after
      each block to draw; the node view's `loadImage` shows the drawing for
      exactly those links (kept by the link object, not by its text), so a
      link a note writes itself is never taken for one.
    - **Not done:** a button to switch between the result image and a
      drawing of the current source, to see whether the PNG is out of date.
      It can be added if it is wanted.

42. **Notes are hidden from AI by tag** (#57), `lib/ai/ai_visibility.dart`.
    Some notes are private. Before an AI reads note texts (the chat of
    milestone v6), the app has a rule for what it may not see.
    - **The setting:** "Hidden from AI", a list of tags, by default
      `private`, on the "AI settings" page (from the folder screen and the
      graph's "More" menu). It is kept in the app's support folder
      (`ai-settings.json`, written to a temporary file and renamed), not in
      the notes. An empty list hides nothing.
    - **The saved tags are loaded before anything is shared.** Until they
      are, a share waits, and the settings page shows no field, so it
      cannot save the defaults over saved tags. A change is saved first and
      used only once saved; if saving fails, the tags in use stay.
    - **Which nodes:** a node with one of the tags. These are the tags
      org-roam stores for the node, so a heading node also has its file's
      `#+filetags` and the tags of the headings above it. Tags are compared
      as written, as Org compares them. Of several nodes with one ID, the
      one the graph keeps (decision 20) decides.
    - **A hidden node does not exist for an AI.** The graph export (#40,
      decision 35) left it out with its links, and its header said how
      many nodes were hidden; the export was removed in #124 (decision 73).
      "Share with AI" on a hidden node says that it is hidden, with its
      tag, and shares nothing. A selection in search leaves hidden nodes
      out and says how many.
    - **The file as it is now counts too.** Syncthing may have brought a
      new `#+filetags` or heading tag before the app indexed the file
      again. So a node whose file now hides it (its `#+filetags`, or the
      tags of its heading or a heading above it, found by its `:ID:`) is
      not shared either.
    - **Inside a visible note's text:** line ends become `\n`, as the
      index reads them. Each heading with a hidden tag of its own is
      replaced by `* (hidden)`, at its level, without its subtree, also
      when it is no node. A link to a hidden node keeps its ID, but its
      description becomes `(hidden)` and a search option after `::` (which
      can hold the title) is dropped. Links are read as Org reads them,
      escaped brackets included (`org-link-bracket-re`).
    - **The lists with a shared node** leave hidden nodes out, and "Links
      to" lists only links that are in the text shared, so not those under
      a hidden heading.
    - **Headings are found line by line:** a line that starts with stars
      and a space is a heading, also inside a block, as Org
      (`org-outline-regexp`), the index and the node view read it
      (decision 36). Tags are read at the end of the heading line, as
      Org's `org-tag-group-re` reads them.
    - **Not covered:** a link written under a hidden heading that is no
      node belongs to its file's node, as in org-roam. The backlinks
      listed with another shared node still count it,
      as a link between two visible nodes; its text is hidden. Hiding it
      there needs the heading's tags for each link in the index.

43. **Notes open with their sections collapsed, as a setting** (#63),
    `lib/settings/view_settings.dart`, `lib/node_view/folding.dart`. Until
    now every section was open, as in my Emacs (`org-startup-folded` is
    `nil`); on a phone a long note was a long scroll. Orgro opens notes
    folded, and that reads better on the device.
    - **The setting** "Sections when a note opens" has the three values
      Org's `#+STARTUP:` has for folding: **Collapsed** (`overview`, only
      the top-level headings; **the default**), **Headings** (`content`,
      all headings without their text) and **Expanded** (`showall`,
      everything, as before). It is on a Settings page, reached from the
      graph view's "More" menu.
    - **A file's own `#+STARTUP:` comes first**, as in Emacs. `org_flutter`
      puts the caller's settings before the file's and reads the file's
      only when asked, so the app reads the folding word itself
      (`OrgSettings.fromDocument`) and uses the setting only where the
      file has none. None of my notes has `#+STARTUP:` today. Other
      `#+STARTUP:` words are still not applied, as before.
    - **The text before the first heading** (the title and the links at the
      top of a file node) is always shown, as in Org.
    - **A heading node** shows its own section open, its text and its
      subheadings, which start folded as the setting says. Folded, a
      heading node would show a single heading line.
    - **Tapping a heading** opens and closes it, as before. A changed
      setting applies to the note shown at once; the folding then starts
      again.
    - **How settings are kept.** A JSON file, `view-settings.json`, in the
      app's support folder, next to the database: read once at the start,
      written through a temporary file and a rename when a setting
      changes, defaults where the file is missing or cannot be read.
      Screens read it through `ViewSettingsScope`, given by
      `ViewSettingsHost` above the navigator; tests use
      `MemoryViewSettingsStore`. A new setting is a field in
      `ViewSettings` with a default, its JSON key, and a tile on the
      Settings page. The AI settings (#57) are kept the same way in their
      own file; the two can share the Settings page later. **Secrets, such
      as API keys, never go into these files**: they belong in Android's
      secure storage.

44. **AI tools on the app's index, as my org-roam MCP server has them**
    (#58), `lib/ai/ai_tools.dart` and `lib/graph/graph_measures.dart`. The
    chat of milestone v6 gives a model the tools of my org-roam MCP server
    ([org-roam-mcp](https://github.com/ChristianGeng/org-roam-mcp)), with
    its names, parameters, defaults and results, so an AI works with the
    graph on the phone as Claude Code does on the laptop. They run on the
    app's index, offline.
    - **The 16 tools:** `find`, `read_node`, `backlinks`, `bfs`,
      `shortest_path`, `common_neighbors`, `central`, `orphans`,
      `pagerank`, `communities`, `betweenness`, `closeness`,
      `clustering_coefficient`, `graph_stats`, `suggest_links` and
      `connected_components`, each `org_roam_` in front. Not `emacs_eval`
      and `org_roam_sync`: there is no Emacs on the device, and the index
      updates itself. Each has a JSON Schema for its parameters.
    - **The same results.** The query tools follow the server's SQL: what
      `LIKE` matches (`%` and `_` are wildcards, case is ignored only from
      A to Z), one backlink row per link, breadth-first distances in the
      links' direction, and `common_neighbors` as the server computes it:
      nodes that link to the same nodes as `node_a`, where `node_b` is only
      left out (its description says so). The other tools follow networkx
      3.6.1: PageRank (decision 30), betweenness (Brandes, normalized),
      closeness (by the distances to a node, with Wasserman and Faust's
      scaling), directed clustering, weakly connected components,
      statistics, and python-louvain's Louvain, now with its resolution.
      Titles sort as SQL's `ORDER BY title` sorts the stored, quoted titles
      (`"Beta heading"` before `"Beta"`); the graph the networkx tools use
      is built in that order too, as the server's query builds it, which
      also changes the order Louvain visits nodes in the graph views.
    - **Where the app differs, on purpose:**
      - Titles are given as written; the server gives them as stored, with
        Emacs Lisp escapes such as `\11` for a tab. Files are paths
        relative to `roam/`; the server gives absolute paths.
      - `shortest_path` lists each path once. The server's query follows
        each link row, so a note that links twice to the next one gives
        the same path twice, and its 3 rows can be one path. The app gives
        the 3 shortest different paths (Yen's algorithm, at most 8 links).
      - Of equally ranked rows, the server's order is its table's, SQLite's
        or Python's set order, which the app cannot know. The app keeps
        the order of the index (by path) for equal titles, takes the
        higher ID first for equal counts, and the hub of a component is
        the first by ID of those with the most links.
      - `read_node` gives at most 60,000 characters, and lists in the text
        at most 300 lines, each saying how many more there are: a chat on
        the phone pays for every token. Line ends are `\n`, as Python's
        `read_text` gives them to the server.
        Communities and components name at most 300 nodes in all, and
        count the rest.
      - An ID may be given with quotes or `id:` in front; whole numbers may
        come as text or as `1.0`; a fraction such as `1.9` is refused,
        not cut. A mistake gives an error the model can read.
      - A negative `limit` gives every node for `central`, as SQLite's
        `LIMIT -1` does on the server, and drops the last ones for the
        networkx rankings, as Python's slice does there.
      - Tags and titles are those of the index, which the app renews when
        it comes back to the foreground; `read_node` also checks the file
        as it is now (decision 42), since it is the one tool that gives
        note texts.
    - **Hidden notes (decision 42)** are removed from the graph before any
      tool runs, with their links; `read_node` leaves out hidden headings
      and titles, and a file that hides its node now is not read.
    - **Results as compact text**, not JSON: one line per node with its ID
      and title, for example `0.0123 | <ID> | <title>`. The data with the
      server's keys is what the tests compare.
    - **Checked against the server itself:** `tool/ai_tools_expected.py`
      runs the server's own tool functions, in its own environment, on a
      database `tool/build_roam_db.dart` builds from the sample notes and on
      the random graph of #27, and writes
      `test/fixtures/ai_tools_expected.json`. `test/ai/ai_tools_test.dart`
      compares every tool with it, rows of equal rank as groups. Louvain is
      random and the server sets no seed, so the communities are checked
      against the modularity and community counts of 20 python-louvain
      runs at resolutions 0.5, 1 and 2.

45. **The AI chat talks to a provider the owner chooses, over one of two
    APIs** (#59), `lib/ai/ai_chat.dart`, `lib/ai/ai_providers.dart`.
    - **The app goes online for this, and only for this.** Decisions 2 and
      14 kept the app offline. The chat needs a model, and none runs on the
      phone, so the app now has Android's `INTERNET` permission. It is
      used only by the chat, and only when I send a message: then one
      request per tool round goes to the provider I chose, with my message,
      the conversation so far, the tools' descriptions and the tool
      results the model asked for (note texts among them, without the
      notes hidden by decision 42). Nothing is sent in the background, and
      the rest of the app stays offline (web images stay links).
    - **Two APIs, each with a tool loop:** Anthropic's Messages API
      (`POST <base>/v1/messages`, `x-api-key`, `anthropic-version:
      2023-06-01`, `tool_use` and `tool_result` blocks), and the
      OpenAI-compatible Chat Completions API (`POST
      <base>/chat/completions`, `Authorization: Bearer`, `tools`,
      `tool_calls`, `role: tool`). The app runs the tools the model asks
      for (decision 44) and sends the results back, until the model
      answers. Anthropic's answers are sent back exactly as they came,
      thinking blocks and their signatures included, which the API requires
      in a tool loop; DeepSeek's `reasoning_content` likewise.
    - **Presets** are one plain data list (`providerPresets`), so the list
      can change without touching the logic; every value stays editable.
      The settings list them in two groups, "Data stays in the EU" and
      "Outside the EU", each with a one-line note on where the data goes,
      shown when it is chosen. Checked against each provider's
      documentation on 2026-10-17:

      | Preset | API | Base URL | Model / strong model |
      |---|---|---|---|
      | Claude on AWS Bedrock (EU) | Anthropic | `https://bedrock-runtime.eu-central-1.amazonaws.com/anthropic` | `eu.anthropic.claude-sonnet-5-5` / `eu.anthropic.claude-opus-5-5` |
      | Mistral | OpenAI | `https://api.mistral.ai/v1` | `mistral-large-4` |
      | Scaleway | OpenAI | `https://api.scaleway.ai/v1` | (chosen from its list) |
      | Anthropic | Anthropic | `https://api.anthropic.com` | `claude-sonnet-5-5` / `claude-opus-5-5` |
      | DeepSeek | OpenAI | `https://api.deepseek.com` | `deepseek-v4-pro` |
      | Vercel AI Gateway, "EU only" off | OpenAI | `https://ai-gateway.vercel.sh/v1` | `deepseek/deepseek-v4-pro` |
      | Qwen (Alibaba Cloud) | OpenAI | `https://dashscope-intl.aliyuncs.com/compatible-mode/v1` | `qwen3.8-max` |
      | OpenRouter | OpenAI | `https://openrouter.ai/api/v1` | (any) |
      | Hugging Face | OpenAI | `https://router.huggingface.co/v1` | (any) |
      | Custom | either | (any, for example IONOS, Nebius, OVHcloud, STACKIT, Infomaniak or Ollama) | (any) |

      - Bedrock: AWS's model cards list the Messages API on
        `bedrock-runtime` with EU inference profiles (`eu.` in front)
        that keep requests in EU regions; `bedrock-mantle` serves these
        models only outside the EU. A Bedrock API key goes in `x-api-key`,
        as AWS's examples send it.
      - Mistral Large 4 is in "public preview"; its page lists the API
        names `mistral-large-4` and `mistral-large-4-0`.
      - Vercel's "EU only" sends `providerOptions.gateway.inferenceRegion
        = {scope: zone, geoRegion: eu}` in the body, as Vercel documents
        it; a model without an EU route then fails instead of running
        elsewhere. Since #105 the switch is off by default and the default
        model is `deepseek/deepseek-v4-pro`, which has no EU route; my
        choice. With the switch on, `anthropic/claude-sonnet-5.5` works.
      - Value picks are named in the notes: Sonnet 5.5 "safe default",
        Mistral Large 4 "best value in the EU", DeepSeek V4 Pro "best
        value outside the EU". DeepSeek's note says that the data is
        processed and stored in China, that reports say inputs may be used
        for training, and that Chinese law can require access.
      - No small model (such as Haiku) is a default or a strong model: the
        chat may propose notes to save. Any model can be typed in.
    - **Settings**, on the AI settings page, reached from "AI" on the
      Settings page (#63) and from the folder screen; the graph's "More"
      menu no longer has its own entry. They stay in `ai-settings.json`
      with the hidden tags (decision 42), not in #63's
      `view-settings.json`, so all AI settings are in one place: the
      provider, and per provider its base URL, default model, optional strong model (the
      chat can switch to it, #60), the API for Custom, and Vercel's "EU
      only" (on by default). Also the most tool rounds per message
      (default 10) and the most tokens per answer (default 8192, more than
      the issue's 4096, because Claude's thinking counts towards it).
    - **API keys** are kept per provider in Android's secure storage
      (`flutter_secure_storage`: encrypted with a key the Android Keystore
      holds), never in the notes or a plain file; the page never shows a
      saved key, only that one is saved, and can remove it. Custom works
      without a key, for a local Ollama.
    - **Prompt caching.** Every request starts with the same bytes: the
      system prompt, which never changes (no time, no counter, no node),
      then the tools in their fixed order, then the conversation, which
      only grows; the node a chat starts from goes into the first message
      (#60). Anthropic: `cache_control: {type: ephemeral}` on the system
      prompt (which caches the tools before it) and on the last block of
      the conversation, so each round reads the earlier rounds from the
      cache (5 minutes; at least 512 tokens for Sonnet and Opus 5.5, so
      the tools alone qualify). OpenAI-compatible providers cache a
      repeated start by themselves where they support it; the app reads
      the cached tokens from `usage.prompt_tokens_details.cached_tokens`,
      or DeepSeek's `prompt_cache_hit_tokens`. Each chat counts its input,
      cached and output tokens. A test checks that each request starts
      with the one before.
    - **Limits:** a message may run the most tool rounds set; the last
      round's result says it was the last. If the model still asks for
      tools, they are not run and its text, if any, is its answer. The
      count belongs to the message: "Send again" after an error goes on
      counting. Every tool call gets a result, also when the tool fails
      (as an error the model reads), since both APIs refuse a conversation
      with a tool call left without one.
    - **Errors say what to do:** no key, model or base URL (nothing is
      sent); no network or no answer in time; 401 or 403 (the key); 429
      (rate limit or credit); 404 (base URL or model); 400 that mentions
      tools (the model may not support them); any other HTTP error with
      the provider's own message. An answer cut at the token limit is
      dropped, so "Send again" asks again. After an error, the chat can
      send the conversation again from where it stopped.
    - **Keys only over HTTPS; no redirects.** A key is never sent to an
      `http://` base URL (Custom can reach a local server over HTTP without
      a key, such as Ollama). Redirects are not followed, so the
      conversation cannot go to another host than the base URL's.
    - Answers are not streamed: an answer appears when it is complete.
      Qwen does not allow streaming together with tools anyway.

46. **The AI chat screen** (#60), `lib/ai/chat_screen.dart`.
    - **Where:** "Ask AI" in the graph view's "More" menu, with the
      selected node, and in the node view's new AI menu, with that node.
      The node view's "Share with AI" moved into the same menu, so the bar
      still fits a phone held upright.
    - **The node the chat starts from** goes into the first message ("I am
      looking at the note … (ID …)"), not into the system prompt, so every
      request still starts with the same bytes (decision 45). On screen,
      my message shows without it.
    - **Model switch:** the chat starts with the provider's default model;
      where the provider has a strong one (Anthropic and Bedrock: Opus
      5.5), a menu switches to it for the rest of this chat. The bar shows
      the provider and the model in use; each answer shows the model that
      wrote it.
    - **Tool calls are shown**, collapsed, as `find(search: Plan)`; opened,
      with the result the model got. Below the chat: its tokens, in, of
      them from the cache, and out (decision 45).
    - **Answers are rendered as Org** with `org_flutter`, so
      `[[id:…][…]]` links can be tapped and open the node, as in the node
      view. Other links are not opened.
    - **"Save as new node"** on an answer opens the capture screen (#11)
      with a title and text proposed as for shared text (#15, decision
      34): the first line without `#` or `**` is the title. A chat started
      from a node offers a link to it, on. Nothing is written before I
      save there; the AI never writes a file. (Changed by decision 83:
      the AI makes the note.)
    - **Errors** show in the chat with "Send again", which sends the
      conversation from where it stopped (decision 45). Without a key or a
      model, the chat says what to enter and links to AI settings; Send
      stays off.
    - **The conversation** is kept only while the chat is open; "New chat"
      starts again, with the settings as they are then. Nothing of it is
      stored. Closing the chat stops it: a request under way finishes, but
      no tool runs and nothing more is sent. (Replaced by decision 111:
      chats are kept on the device and go on when the screen closes.)
    - **An open chat follows the app:** after a scan brings or removes
      notes, or a tag is hidden in the settings, the next tool call uses
      the graph and the hidden tags as they are then.
    - **A hidden note is not named.** A chat opened from a note hidden from
      AI (its index tags or its file as it is now, decision 42) says so and
      does not put the note into the first message.
    - **One turn at a time:** after an error, Send stays off until "Send
      again" has finished the turn, or a new chat starts, so a new question
      does not join the unanswered one.
    - A proposed title loses the stars of an Org heading (`* Title`), as it
      loses a Markdown `#`.

47. **Help pages are Org files with `id:` links, shown by the node view**
    (#62), `assets/help/`, `lib/help/help.dart`.
    - Ten pages, written for the app: the start page, the graph view, the
      layouts, the graph views, the other graph algorithms, the node view,
      capture and shared text, AI (hidden notes, sharing, the chat),
      Syncthing conflict copies, and the settings. Each is an Org file
      with its own `:ID:` (`roam-graph-help-…`, never a UUID, so it cannot
      be one of my notes) and `#+title:`, linked to the others with `id:`
      links. None of my notes is in the repo.
    - The app parses them as it parses notes and shows them with the node
      view (decision 26), so a link in the help works as in a note, and
      Back returns. The help is its own small graph, read from the app's
      assets when help opens; it is never in my graph, search, AI shares
      or the AI chat. A help page has no search and no AI menu, which
      would act on the help, and is not remembered as the node viewed
      last.
    - Each page has `#+STARTUP: showall`: help pages are short and read
      whole, and a file's own line wins over the setting of #63.
    - **Where:** "Help" on the folder screen's bar and in the graph's
      "More" menu opens the start page. The "?" next to a control: "About
      the layouts" under the layouts in the "More" menu, and "About the
      views" at the end of the "View" menu.
    - Not built (optional in the issue): showing the help as a graph, and
      links from the help to my notes by title.
    - Tests: every file in `assets/help/` is listed and is one node; every
      `id:` link points to a help page and every page is linked; the help
      is not part of my graph; the entries open their pages, and a link
      between pages works.
48. **A changelog, and release texts taken from it** (#70),
    `CHANGELOG.md`, `tool/release_notes.dart`,
    `.github/workflows/build.yml`, `.github/workflows/changelog.yml`.
    - Every merge to `main` is a release, but its text was only "Built
      from <sha>", so Obtainium showed updates without saying what
      changed.
    - **The file:** newest first, one entry per pull request, headed
      `## YYYY-MM-DD: <title> ([#PR](<url>))`, with 1 to 4 lines on what
      changed for the user and the issue it closes. No version numbers:
      the version is `0.1.<run number>`, known only when the release is
      built. The history before the changelog was written once from the
      merged pull requests; each of those entries names the release it
      first shipped in, found by matching the release's "Built from" commit
      (pull requests whose own build was replaced by a later one name that
      later release). It is not rewritten before 1.x.
    - **The release text:** the build job, on `main` only, reads the
      `CHANGELOG.md` of the newest published release built by an earlier
      run (so re-running an old run does not compare with a newer release)
      through the API (the checkout is shallow). Only a 404 counts as "no
      changelog there"; any other failure stops the build, because
      guessing would leave entries out of every later release text. Then
      it runs `tool/release_notes.dart`: the entries
      whose heading the previous copy does not have, then "Built from
      <sha>". When the previous release has no changelog, or nothing is
      new (a release built again), the top entry only. The text travels
      with the APK in the build artifact; the release job, unchanged in
      its permissions, passes it to `gh release create` or `edit`. Entries
      are matched by heading, not by a diff, so an edit to an older entry
      does not show as new. Which release is the previous one, now that
      merges are pre-releases: decision 100.
    - **The check:** a separate workflow, `changelog.yml`, on pull
      requests (also when labels change). It asks the API which files the
      pull request changes; it runs no code from the pull request and
      uses no actions. A change under `lib/` or `android/` fails unless
      the patch of `CHANGELOG.md` adds a `## ` heading (an edit to an old
      entry alone would give the release no new text), with a message that
      says what to add. A deleted `CHANGELOG.md` fails too. The
      label `skip-changelog` lets a change through that users do not see.
    - Tests: `test/tool/release_notes_test.dart` (new entries in order,
      no previous changelog, nothing new, no entries, and the headings of
      the repository's own changelog).

49. **On a tablet in landscape, the split is mine to set** (#69),
    `lib/graph_view/two_panes.dart`. Decision 29 put graph and note side
    by side at 3 : 2; the note was narrow to read.
    - **A divider to drag**, between the panes: a thin line with a drag
      handle, in a touch area 24 pixels wide. It follows the finger from
      where it touched. The graph keeps at least 240 pixels and the note
      320; dragged past half the graph's minimum, the strip shows that the
      graph will fold. The graph is centred once, when the divider is let
      go, not on every move, and on the current note when it unfolds,
      also when that note was opened while it was folded.
    - **View settings apply at once**, before they are saved, so a second
      change made while the first is saving builds on it; a failed save
      undoes it (this changes the settings host of #63).
    - **Fold the graph:** a button on the graph folds it into a 48-pixel
      strip, and the strip's button unfolds it at the width it had.
      Dragging the divider past half the graph's minimum folds it too.
      "Show in graph" from the note unfolds it. While it is folded, links
      in the note open in the note pane as before; the graph keeps its
      centre and, unfolded, is centred on the current note.
    - **The default** is 40 % graph, 60 % note. A double tap on the
      divider restores it, unfolded.
    - **Remembered** in the view settings (`view-settings.json`, decision
      43): the graph's share and whether it is folded; they survive a
      restart. A drag is saved when the finger lifts, not on every move.
    - **Settings:** "Graph width on the tablet" shows the share, or that
      the graph is folded, with "Reset".
    - On a phone, and in portrait, nothing changes: one screen at a time.

50. **The graph starts force-directed, as a setting** (#71). The graph
    view always started with the circular layout; I use force-directed
    most of the time, because it shows the clusters.
    - **"Graph layout at start"** on the Settings page: Force-directed (the
      default), Circular (circo), or Last used: the layout chosen last in
      the "More" menu.
    - **Kept in the view settings** (`view-settings.json`, decision 43):
      the choice, and the layout chosen last in the menu, which every
      switch in the menu stores, so "Last used" works from the first
      switch on.
    - **When:** the graph view reads it when it opens (at app start, or
      when the folder is opened again). A graph already showing keeps its
      layout; the menu still switches it for the session. It waits until
      the view settings are loaded from the file, so it never starts with
      the defaults by mistake, but at most a second, so a file that
      cannot be read never stops the graph; a layout chosen in the menu
      before that wins (#81).
    - The force-directed layout runs off the UI isolate as before
      (`computeLayout`), with the progress circle while it runs.
    - An unknown stored value falls back to the default. The layouts help
      page (decision 47) mentions the setting.
    - The older graph-view tests were written for the circular start; they
      now set it explicitly.

51. **Edits of existing notes are saved safely** (#35), as decision 10
    says, `lib/edit/note_editor.dart` and `replaceFile` in
    `FolderAccess.kt`. One path for appending (#36), editing (#37) and AI
    edits (#39):
    - **The version an edit is made on:** the note is read as bytes; its
      SHA-256 is remembered with the text. A file that is not UTF-8 cannot
      be edited, since it could not be written back unchanged.
    - **The check:** `replaceFile` reads the file again on the Android side
      and compares the hash, once before writing the new text and once
      more just before the swap. If it differs (the laptop or Syncthing
      changed the note meanwhile), nothing is written; the app gets the
      note as it is now, to start again from it.
    - **The swap:** the new text goes to `.syncthing.<name>.edit.tmp`; the
      old file is renamed to `.syncthing.<name>.old.tmp`, the new one to
      `<name>`, and the old one deleted. Syncthing treats names that start
      with `.syncthing.` and end with `.tmp` as temporary and never syncs
      them. Every rename is checked for its exact result: a provider may
      give `<name> (1)` instead, and such a rename is undone, so no stray
      copy is synced. If the new file cannot take the name, it is deleted
      and the old file is renamed back, but only onto a free name. An old
      copy left behind by a failed attempt may be the only copy of the
      note, so it is never deleted: the next save of that note stops and
      names it, to be looked at on the laptop. Android's folder access
      cannot replace a file in one step: a rename onto an existing name
      gives `<name> (1)` instead. So for a moment between the two renames
      the name is free; Syncthing's watcher waits about ten seconds before
      it scans, and then finds the new file in place.
    - **Locked parts (rule 5):** an edit that changes, adds or removes a
      property drawer, and with it an `:ID:`, is refused before anything is
      written. So is one that changes the line right before a drawer: Org
      attaches a drawer to the heading (or planning line) just above it,
      so a drawer moved under another heading, or text put between a
      heading and its drawer, would give the `:ID:` to another node or to
      none.
    - **Old versions (rule 3):** before each save, the note's text as read
      is kept in the app's own folder, `edit-history/`, one folder per note
      named by the hash of the chosen folder's URI and the note's path, so
      notes of the same name in two folders do not mix. Two versions never
      share a time. If the save is refused or fails, that copy is dropped
      again; only after a save succeeded are the versions beyond the newest
      20 removed, so a refused save never costs an old version. Restoring
      an old version goes through the diff of #38.
    - **Afterwards** the folder is indexed again, so the graph, the node
      view and the backlinks show the change. The saved note is read in
      that scan even if the folder reports the same modification time as
      before, which some document providers do. If indexing fails, the
      edit is saved and shows with the next scan.
    - **The transport is an interface,** `NoteStore`: the Syncthing folder
      now; git could take its place, as decision 10 describes.
    - Tests: an unchanged file is saved, indexed and its old text kept,
      also with an unchanged modification time; a file changed meanwhile is
      refused and nothing is written or kept; a gone file, the same text, a
      changed drawer, a drawer moved under another heading and text put
      before a drawer are refused; a folder with read access only is not
      written; at most 20 versions are kept, and a refused save at that
      limit loses none; two versions at the same time keep their own.
      The Android swap itself is not run by the tests; checking it against
      the laptop is the owner's task on the device.

52. **A model is picked from the provider's list** (#75),
    `lib/ai/ai_models.dart`, `lib/ai/model_picker.dart`. Typing an exact
    model ID on a phone is error-prone, and some presets have no default.
    - **"Choose model"** next to the model and strong-model fields fetches
      the provider's list with the key typed in or saved: `GET
      {base}/models` for OpenAI-compatible APIs, `GET {base}/v1/models`
      (with `x-api-key`, `anthropic-version`) for Anthropic's. A
      searchable page shows it; picking a model fills the field, which
      stays editable for IDs the list lacks.
    - **What a list says is used where it says it:** tool calling from
      OpenRouter's `supported_parameters`, Mistral's
      `capabilities.function_calling`, Vercel's `tags` (`tool-use`) and
      Hugging Face's `providers[].supports_tools`; prices from
      `pricing.input`/`output` (Vercel) or `prompt`/`completion`
      (OpenRouter), US dollars per token, shown per million; Vercel's
      `regions`. Anthropic's models all call tools. Where a list knows
      tools, only models with tools are shown, with a switch for all: the
      chat needs tools.
    - **With Vercel's "EU only"**, a model whose regions lack `eu`, or
      that lists none while others do (Vercel: no regional route), is
      marked and cannot be picked. Where a list says nothing about
      regions, the page says a model may fail.
    - Fetched only when the button is pressed, kept for the session per
      provider, base URL and key (a hash of it), "Fetch again" to renew.
      Anthropic's list is read page by page (`has_more`, `after_id`). A
      model the list says nothing about tools for is shown with those
      that call tools. A malformed base URL, a TLS failure or any other
      error ends in a message, never a spinner that stays. No key, a refused
      key, 404, no network, an unreadable list: a message, and the field
      still works. Keys only over HTTPS, no redirects (decision 45).

53. **Answers whose content is a list of parts are read and replayed**
    (#79), `contentText` and `OpenAiApi` in `lib/ai/ai_chat.dart`.
    Mistral Large 4 answers after tool results with `message.content` as
    a list: `thinking` parts and `text` parts. The app read only a string,
    so the answer was empty, and the next request sent an assistant
    message with neither content nor tool calls, which Mistral rejects
    with HTTP 400.
    - **Shown:** the `text` parts, joined. `thinking` parts and anything
      else are not shown. Parts that are not maps, or whose `text` is not
      a string, are skipped.
    - **Sent back:** a received list goes back unchanged, thinking
      included, as Mistral's reasoning docs ask ("always replay the full
      assistant message"). A string answer goes back as a string.
    - **An answer with no content and no tool calls** is left out of the
      history, since Mistral rejects it; the chat shows "The model sent
      no text." in its place.
    - **HTTP 400:** the provider's message comes first. "May not support
      tools" is added only when the message says that tools are not
      supported, not whenever it contains "tool": Mistral's "must have
      either content or tool_calls" is about the history.

54. **"Add to this node" appends without touching what is there** (#36),
    `lib/edit/append.dart`, `lib/edit/node_text.dart` and
    `lib/edit/append_screen.dart`:
    - **Where it goes:** for a file node, at the end of the file; for a
      heading node, at the end of its subtree, before the next heading of
      the same or a higher level, as `org-end-of-subtree` ends it. Headings
      are found as Org's `org-outline-regexp-bol` finds them: stars at the
      start of a line, then a space, also inside a block. The heading is
      the one whose property drawer, directly after it or after its
      planning line, holds the node's `:ID:` (the key in any case, the
      value exactly), not the line the index stored, which may have moved.
      An `:ID:` line elsewhere does not count. For a file node, the file's
      drawer (after comment lines only) must still hold the ID. If no
      drawer holds it, nothing is saved and the typed text stays.
    - The text goes after the node's last line that is not blank, so the
      blank lines before the next heading stay where they are. Trailing
      blank lines of the typed text are dropped (spaces at the end of its
      last line stay); the file's line endings
      are kept, and a file without a final newline gets one.
    - **Saved as every edit** (decision 51). The note is read again when
      saving, and the text is added to that version, so what the laptop
      wrote meanwhile stays: appending replaces nothing that was shown. A
      change in the split second between that read and the write is still
      refused, and the typed text stays to save again.
    - **The folder:** the screen remembers the folder it opened in. If
      another folder is chosen meanwhile (when asked for write access), a
      note of the same path there is another note, so nothing is saved.
    - **Where:** an "Edit" menu in the node view, with "Add to this node";
      not on help pages. The node view shows the text at once, since the
      folder is indexed after the save.
    - Tests: a file node, a heading node with a subheading, a heading with
      only its drawer, several lines, CRLF, no final newline, a gone
      heading; and in the app, text added in the node view, and a folder
      with read access only, which offers to choose it again.

55. **The diff before saving, and earlier versions** (#38),
    `lib/edit/line_diff.dart`, `lib/edit/diff_screen.dart` and
    `lib/edit/history_screen.dart`:
    - **The diff** compares the note as it is with the note as it will
      be, line by line, as `diff -u` does: Myers' shortest edit script,
      the algorithm of GNU diff, removed lines before the lines that
      replace them, and three lines of context, with nearby changes in one
      block. It counts the lines removed and added, and marks each line
      `-`, `+` or blank, in colour, in a monospace font that fits a phone.
      It is computed once per screen, and only up to 2000 changed lines:
      the search keeps, per step, only what that step reads. Beyond that
      the screen gives the line counts instead of the lines. A change the
      lines cannot show, only line endings or the final newline, is named
      as such; any difference can be saved.
    - **Nothing is written in the diff:** "Save" returns to the screen that
      opened it, which saves as every edit is saved (decision 51); "Back to
      editing" writes nothing. Lines above the diff can say more, such as
      an AI's reason for the edit or links to IDs that are no note (#39).
    - **Who uses it:** restoring an earlier version now; editing a node's
      text (#37) and AI edits (#39) next. Appending (#36) needs none, since
      it only adds.
    - **Earlier versions,** in the node view's "Edit" menu: the versions
      the app kept before each edit made here (rule 3), newest first. One
      is restored through the diff against the note as it is now, and
      saved as every edit is, so restoring keeps the version it replaces
      too. The list belongs to the folder it was opened in: if another
      folder is chosen meanwhile (for write access), nothing is restored
      there, as for appending (decision 54).
    - Tests: added, removed and changed lines, line numbers on both sides,
      a moved block as one removal and one addition, hunks with context
      that merge when close, and 200 random edits from which both texts
      are rebuilt; in the app, a version restored through the diff, and
      the list without versions.

56. **"Edit text" changes a node's text, with its head locked** (#37),
    `lib/edit/edit_screen.dart`:
    - **What can be edited:** a file node's text below its head, or a
      heading node's subtree below its head. The head stays as it is
      (rule 5) and is shown above the text field, not editable: for a
      heading node its heading line (title and tags), planning line and
      property drawer; for a file node its property drawer and the keyword
      lines after it, such as `#+title:` and `#+filetags:`. Drawers of
      other headings in the text are guarded on saving (decision 51).
    - **Saving:** "Review" shows the diff (decision 55) of the whole file;
      only "Save" there writes, and only over the version the editor
      opened (rule 1). If the laptop changed the note meanwhile, nothing is
      written: the typed text is copied to the clipboard, and the editor
      can start again from the new version.
    - **The folder:** the editor belongs to the folder it opened in, taken
      before the note is read, and checked again after the diff; if
      another folder is chosen meanwhile (for write access), nothing is
      saved there, as for appending (decision 54).
    - **Keywords:** `#+title:` and `#+filetags:` set the file's title and
      tags wherever they are, so their lines in the editable text must
      stay as they are too; otherwise nothing is saved.
    - **"Start again"** opens the editor on the new version within the
      same action, so a save made there is reported like the first.
    - Leaving with unsaved changes asks first. While a save runs, the page
      cannot be left and the text cannot be changed: the save has the
      text it was given, and cannot be called back.
    - Links are typed as in Emacs, `[[id:…][…]]`; inserting a link from
      search is left for later.
    - Tests: in the app, the head shown but not editable and the diff
      before anything is written; "Back to editing" writes nothing; a note
      changed on the laptop meanwhile is not overwritten.

57. **AI edits: the AI proposes, I see the diff, the app saves** (#39),
    `lib/edit/edit_proposal.dart`, `lib/ai/edit_tools.dart`. The AI never
    writes. Two ways in:
    - **The in-app chat (#60)** offers the tool `propose_edit` (node ID,
      mode `append` or `replace`, Org text, reason), but only where edits
      can be saved. The tool writes nothing: it records the proposal and
      tells the model so. Notes hidden from AI (decision 42) cannot be
      proposed, since the tool only knows the visible graph. In the chat
      the proposal shows as a card with "Review": the diff (decision 55)
      against the note as it is now, with the AI's reason and any `id:`
      links that point at no node; only "Save" writes (decision 51). The
      tool is in the request from the first message on, so the request
      still starts with the same bytes and the provider's cache holds
      (prompt caching).
    - **The share menu (#15):** the capture screen for shared text also
      offers "Use for an existing node": "Add to a node" (decision 54) or
      "Replace a node's text" (decision 56), with the node chosen from a
      list that proposes the node viewed last. A replacement goes through
      the editor and its diff. An AI app often returns the whole note;
      when the shared text starts with the node's own drawer, the drawer
      and the keywords after it are dropped, since the head stays as it
      is.
    - **For change sets (#76):** a proposal is an `EditProposal`; applying
      it (`applyProposal`), checking its links (`unknownLinkIds`), the
      diff screen and the save are separate pieces, so a set of proposals
      can be reviewed one diff per file and saved one file at a time.
    - Workflow with the Claude app: share the note to it (#41), ask for a
      revised version, share the answer back, choose "Replace a node's
      text", read the diff, and save.
    - Tests: applying both modes to a file node and a heading node, a whole
      returned note losing its head, unknown links, the tool's checks; in
      the chat, a proposal saved only after the diff, and a hidden note
      refused; in the app, shared text added to the node viewed last, and
      a revised note replacing a node's text after the diff.

58. **AI change sets: edits to several notes, reviewed together** (#76),
    `lib/edit/change_set.dart`, `lib/edit/change_set_screen.dart`, and the
    chat tool `propose_edits`. Built from the pieces of decision 57:
    - **The tool** takes a list of edits, each as in `propose_edit` (node,
      `append` or `replace`, text, reason), and a summary. It writes
      nothing. One edit per file; at most the limit set in AI settings
      ("Most notes one AI change set may edit", 20 by default), which the
      tool's description tells the model. Notes hidden from AI cannot be
      part of a set.
    - **The set is built when it is first reviewed:** each note is read
      then, and the edit applied to it, so every diff is against the note
      as it is. `id:` links to IDs that are no note are flagged.
    - **Review:** one card per file, with its reason, the lines removed and
      added, and Diff, Accept, Reject and Edit (the proposed text, before
      accepting); "Accept all"; the number of files and links the accepted
      entries change.
    - **Saving:** the accepted files are saved one after the other, each
      as every edit is (decision 51), each over the version the set was
      built on. A file changed meanwhile is refused alone; the others
      still save. The end says how many were saved, refused and rejected.
      Each file is replaced whole, so a sync meanwhile sees whole files;
      conflict copies stay the laptop's (rule 4).
    - **Undo:** "Undo this change set" gives every saved file back the text
      it had before, but only if it is still as the set saved it;
      otherwise it names the files it could not undo. Undoing is itself
      saved as an edit, so the old versions stay.
    - Tests: three files, two accepted and one rejected; one file changed
      between proposal and save, refused alone; undo of all saved files
      except one changed since; an unknown link flagged; a hidden note,
      two edits of one file and too many files refused; an entry edited
      before accepting; in the chat, a set reviewed, saved and undone.

59. **Agent mode: the AI creates, edits and links notes itself** (#82),
    `lib/ai/agent_tools.dart` and `lib/edit/agent_changes.dart`. On the
    laptop, the org-roam MCP lets Claude change a whole set of notes
    without asking each time; reviewing every change (decisions 57 and
    58) is too many taps for that. So the chat gets write tools and no
    confirmation per change, and control comes at the end instead.
    - **"Let the AI change notes"** in AI settings: Off (read only),
      Review each change first (decisions 57, 58), or Agent, the default.
      Only where notes can be saved; otherwise read only.
    - **The write tools,** next to the read tools of decision 30:
      `create_node(title, text, tags)` writes a new file node as capture
      does (decision 31: file name, new `:ID:`, `#+title`, `#+filetags`);
      notes made in the same second get the next second's name. Its text
      may not hold `#+title:`, `#+filetags:` or property drawers: the
      title and tags are arguments, and the note gets its own `:ID:`.
      `append_to_node(id, text)` adds at the end of the node as decision
      54 does. `edit_node_text(id, old, new)` replaces text that occurs
      exactly once in the node's text below its head (decision 56).
      `add_link(from_id, to_id, description)` adds the link to the
      node's last "See also:" line, or adds that line; nothing if the
      node links there already. Both look only at the node's own text,
      up to its first subheading that is a node itself, whose links
      org-roam counts for that node.
    - **Every write keeps the rules of decision 10:** the note is read
      when the tool runs and saved only over that version (rule 1),
      through the temporary file (rule 2), with the old version kept
      (rule 3), and no change to an `:ID:`, a property drawer, or the
      `#+title:` and `#+filetags:` lines (rule 5, decision 56). A write
      that breaks a rule writes nothing and comes back to the model as a
      tool error, so it can read again and retry.
    - **The folder:** a write goes only into the folder the note was read
      from; if another folder was opened meanwhile, nothing is written.
      Undo, too, only touches files in the folder of the change.
    - **The system prompt** says, in agent mode, that the write tools save
      at once and that I can undo, instead of "I review it".
    - **What the AI may not see, it may not change** (decision 42): hidden
      notes cannot be edited or linked to, a new note cannot get a hidden
      tag, and a note with hidden parts (a hidden heading, or a link to a
      hidden note, which the AI sees as "(hidden)") cannot have its text
      replaced; it can still be appended to and linked. Links to IDs that
      are no visible note are refused.
    - **A limit per message:** "Most changes the agent may make for one
      message", 30 by default; beyond it the tool says so and the model
      can say what is left.
    - **Afterwards, in the chat:** "2 notes created, 1 changed, 3 links
      added", each note to open, its change as a diff (decision 55, only
      to look at), and **"Undo all changes of this message"**: each
      changed note gets back its text from before the message and each
      created note is deleted (kept in the edit history first), but only
      a file that is still as the agent left it; the others are named. If
      a file could not be written, "Try the rest again" retries only
      those. The diff shows the whole file, hidden parts included: it is
      shown to me, not to the AI.
      Deleting checks the hash on the Android side, as replacing does
      (`deleteFile` in `FolderAccess.kt`).
    - **A log,** `agent-changes.jsonl` in the app's support folder: time,
      folder, file, tool, and the SHA-256 before and after, one line per
      change. With the old texts in the edit history, a change can be
      traced and undone later, also after the chat is closed.
    - Tests: a chat that creates two nodes and links them to an existing
      one (three files, the links in the graph); a file changed between
      read and write, refused and then retried; "Undo all", also with a
      file changed since; the limit; hidden notes; the drawer and head;
      in the app, the summary and "Undo all", and no write tools when
      Off.

60. **The theme is a setting: System, Light or Dark** (#90). The app
    had a light and a dark theme and followed Android's setting, with no
    way to choose. Now "Theme" on the Settings page says which, kept in
    the view settings (decision 43) and applied at once.
    - `MaterialApp.themeMode` reads it, so `ViewSettingsHost` moved from
      `MaterialApp.builder` to above the app; every screen still reads
      the same settings.
    - **Checked in both themes:** colours come from the theme's colour
      scheme almost everywhere (diff, chat, node view). Two places have
      their own: the graph's community colours, which get lighter shades
      of the same hues in the dark theme, and SVG images, which stay on
      white in the dark theme on purpose (#47), since most are drawn for
      a white page. Source blocks (#45) and mermaid (#49) already follow
      the theme.
    - Tests: the setting saved and read back, an unknown value giving
      System; `MaterialApp` gets each mode; the Settings page switches at
      once; the graph view in the dark theme.

61. **The chat can be copied** (#94). An error in the chat could not be
    passed on: answers were not selectable, and tool results were hard to
    select on a phone. Now every answer has a Copy button and can be
    selected; an opened tool call has a Copy button for the call and its
    result together; the error card can be copied and selected. Copying
    says "Copied.".

62. **The agent may delete notes when I ask** (#93), `delete_node` in
    `lib/ai/agent_tools.dart`. Trying agent mode, I asked the chat to
    replace a note by a better one; it made the new one but could not
    delete the old one. My decision: when I tell the AI to delete one note
    or several, it may, also notes that others link to.
    - **Only on my request:** the tool's description and the agent's
      system prompt say so.
    - **A file node:** its file is deleted, with the heading nodes in it;
      only files directly in `roam/`, as capture makes them, so "Undo all"
      can put the file back. **A heading node:** the heading and its
      subtree are removed from the file. The save allows exactly the
      drawers of the removed part to go (`NoteEditor.save(removed:)`);
      every other drawer stays (rule 5).
    - **No dead links where the AI may write:** in the other notes the AI
      may see, links to a deleted node become their link text, one change
      per file. Notes hidden from AI keep their links, and the AI is not
      told about them.
    - **As every write:** only if the file is unchanged since it was read
      (the Android side checks the hash before deleting), only in the
      folder it was read in, its text kept in the edit history first;
      hidden notes cannot be deleted. Counted in the limit per message,
      shown in the summary ("1 deleted"), logged with no new hash.
    - **"Undo all"** writes a deleted file again with the same name and
      text, so the same `:ID:`, if no file of that name is there
      meanwhile; removed headings and changed links come back as every
      edit does.
63. **Title, tags and aliases can be edited, by me and by the AI**
    (#97), `lib/edit/node_meta.dart`, `meta_screen.dart`. Replacing a note
    meant a new note and deleting the old one, since the head was locked.
    The owner decided on 2026-10-17 to allow editing it, under these rules
    (they widen rule 5 of decision 10 for these three, nothing else):
    - The `:ID:`, every other property and the file name stay; links to
      the node keep their text, as on the laptop.
    - **Title:** a file node's `#+title:` line; a heading node's heading
      text, read as Org's `org-complex-heading-regexp` reads it, with its
      TODO keyword (Doom's, or the file's own `#+TODO:`) and priority
      kept.
    - **Tags:** a file node's `#+filetags:` line, added or removed as
      needed, after the title; a heading node's own tags at the end of its
      line. Only Org tag characters; inherited tags are not edited here.
    - **Aliases:** the `:ROAM_ALIASES:` line of the node's drawer, written
      as `org-roam-alias-add` writes it (`combine-and-quote-strings`:
      quoted with a space, quote or backslash in it). It is the only drawer
      line that may change: `NoteEditor.save(aliasesMayChange:)` compares
      the drawers without it.
    - **By hand:** "Title, tags and aliases" in the node view's Edit menu,
      a form, then the diff (decision 55), then Save, over the version
      read and in the folder it was read in.
    - **By the AI:** `rename_node`, `set_tags`, `set_aliases`, as the other
      agent tools (decision 59): counted, summarized, logged, undoable. The
      AI cannot set a tag hidden from AI.
64. **Full-text search, for me and for the AI** (#98). Search found only
    titles and aliases; the words inside notes could not be found.
    - **The index:** an SQLite FTS5 table `note_text` beside org-roam's
      tables in the app's own database (decision 23), filled by the
      indexer with each file's text, also when a single file changes or
      is removed. The tokenizer is `unicode61 remove_diacritics 2`, so
      "cafe" finds "Café" and case does not matter. org-roam has no such
      table; it is the app's own, and the parser version (now 3) makes the
      index rebuild once, so the table is filled for every file.
    - **The query:** every word must be in the note, each also as the start
      of a longer word ("noth" finds "nothing"). Words are quoted, so
      `OR`, `-` or quotes are words, not FTS5 syntax. Best matches first
      (FTS5's `rank`), at most 30.
    - **For me:** an "In the text" chip in Search shows the notes with a
      snippet around the words; a tap opens the note.
    - **For the AI:** the tool `org_roam_search_text` (query, limit). The
      index knows the whole file, so every hit is checked again on the
      text the AI may see (decision 57's filter): hidden notes and hidden
      headings are never found, and the snippet is cut from the visible
      text.
65. **"Recent AI changes": undo after the chat is closed** (#99),
    `lib/edit/recent_changes_screen.dart`. "Undo all" lived only in the
    chat, so closing it lost the undo, although every change was logged.
    - **The log has what undo needs:** each line of `agent-changes.jsonl`
      (format 2) adds the message's ID and first 80 characters, and the
      change itself: the note key, node, title, the file before and after,
      and a removed heading. The full texts, not a reference into the edit
      history, because the history keeps only 20 versions of a note and
      would lose older ones; the log is in the app's private folder, as
      the history is. Lines of the first format are shown, without undo.
    - **The screen,** from the history button in the chat's app bar (the
      chat has the folder's writer; Settings does not): the messages of
      the last 30 days, newest first, with time, first words and the
      summary; each opens to its notes, and a note's change opens as a
      diff.
    - **"Undo these changes"** runs the chat's "Undo all" (decision 59) on
      the changes read back from the log: only files still as the agent
      left them, only in the folder of the change, created files deleted,
      deleted files written again. Notes that stay are named. When no
      file failed, an `undo` line marks the message undone, in the chat
      too.
    - **Size:** the log keeps its newest 1000 lines; older ones are
      dropped when the screen reads it, through a temporary file.
66. **"Edit with AI": one note, one instruction, one diff** (#103),
    `lib/edit/ai_edit_screen.dart`, in the note's edit menu. Agent mode
    may change any note; for a quick change to the note I am reading that
    is more than needed.
    - **What is sent:** this note's text below its head, as AI may see it
      (decision 57), with my instruction, and no tools. A note hidden from
      AI is not offered and not sent.
    - **Hidden parts stay:** each hidden heading goes out as `* (hidden)`
      at its level. The answer must have the same placeholders, in order
      and at the same levels; they get the hidden parts back, and hidden
      links get their text back. Otherwise nothing changes, as it is not
      known where the hidden parts belong.
    - **Saved as every edit** (decision 10): after the diff, only over the
      version read and in the folder read, with the head, drawers and
      `#+title`/`#+filetags` lines locked, the old version in the history.
      "Back to the instruction" keeps the instruction to change and ask
      again.
67. **Web, mail and phone links open in their app** (#108),
    `lib/node_view/web_links.dart`. A tap on a web link in a note or in the
    chat only said that the app opens `id:` links.
    - **Handed to other apps:** `http:`, `https:` (with a host), `mailto:`
      and `tel:`, as bracket links and as Org's plain links; `doi:` opens
      at `https://doi.org/`, as Org's `org-link-doi-server-url`. Android's
      `ACTION_VIEW` picks the app (`openUrl` in `FolderAccess.kt`); web
      links only go to apps that accept links (`CATEGORY_BROWSABLE`).
    - **Not handed out:** `file:` links, links to other Org files, and
      every other scheme (`javascript:`, `intent:`, `ftp:`, …) keep the
      message. Android checks the scheme again.
    - **Images stay inline** (#46, #47): image links are drawn by
      `loadImage` and open the image page on a tap, as before.
    - **The address shows:** a snack bar names the address that opens,
      with "Copy", so a link whose text hides its address can be checked;
      it says so when no app can open it.
68. **The model list shows what the chat can use** (#110),
    `lib/ai/model_picker.dart`. Lists were long, with embedding, image and
    speech models, and models the list says nothing about.
    - **By default:** chat models only, and where the list says which
      models call tools, only those that do. The chat needs a chat model
      with tools to read and change notes.
    - **Chat or not:** from the list where it says (Vercel's `type`,
      OpenRouter's `architecture.output_modalities`, Mistral's
      `capabilities.completion_chat`); where it does not, from the name
      (`embed`, `whisper`, `tts`, `rerank`, `guard`, `ocr`, image models,
      …), so a chat model is never hidden by its name when the list says
      it chats.
    - **Lists without tool info** (DeepSeek, Qwen, Scaleway, many custom
      servers): their chat models are shown, marked "tools not known".
    - **Nothing is lost:** "Also other models (N)" shows every model, and
      a model can still be typed in.
69. **A chosen model that a provider retired is named** (#113). The
    lists are live (#75), but the chosen models and the presets' defaults
    are names that go stale.
    - **Where:** AI settings mark a default or strong model that is not in
      the provider's list now; a chat checks its model in the background
      when it starts and shows the same message, with the way to AI
      settings, instead of failing later with the provider's error.
    - **Only when known:** offline, without a key, or where the list
      cannot be fetched (Bedrock), nothing is said. The list is the
      session's cache (#75), fetched once.
    - **The defaults** are kept current in releases: when a provider
      retires a default, the preset changes, with a changelog entry.
70. **"Create image": an AI image, saved after I have seen it** (#112),
    `lib/edit/image_screen.dart` and `lib/ai/ai_images.dart`, in a note's
    edit menu.
    - **The image model** is a setting per provider in AI settings, with
      its own "Choose model" list of image models. Two ways to ask, as
      the providers document them (checked 2026-10-18): the Images API
      (`/images/generations` at Vercel AI Gateway and Custom, `/images` at
      OpenRouter; the image in `data[].b64_json`) and chat with image
      output (Vercel's `modalities: ["image", "text"]`; the image in
      `message.images[].image_url.url`). Picking a model from the list
      sets the way; it can be changed. Vercel's default is
      `openai/gpt-image-2`, which its documentation names. Providers whose
      image API is not confirmed (Anthropic, Bedrock, Mistral, DeepSeek,
      Qwen, Scaleway, Hugging Face) say that they cannot make images.
      Qwen (#120) and Mistral (#126, decision 74) make images now.
    - **Qwen Image** (#120): Alibaba Cloud's DashScope API on the Qwen
      preset's host (`/api/v1/services/aigc/multimodal-generation/generation`),
      `qwen-image-2.0` by default, 0.035 USD per image in Singapore
      (checked 2026-10-19), 1024×1024. DashScope answers with a link; the
      app downloads it at once, only from Alibaba Cloud's storage
      (`*.aliyuncs.com`) over HTTPS, without redirects, at most 30 MB.
    - **"EU only"** on Vercel applies to images too; a model without an EU
      route fails there, and the app says so in those words, with the two
      ways out (#120), and a third: this one image outside the EU
      (decision 75).
    - **What is sent:** the description I type and, unless I untick it,
      the note's title (#120), so "an image for this note" works. A note
      hidden from AI gets no image.
    - **Saved only after "Add to the note":** the image is shown first;
      "Try again" asks again. Only PNG, JPEG and WebP are saved, checked
      by their first bytes.
    - **Where:** the folder for new images, a setting in Settings (`img`
      by default, relative to `roam/`; only folders inside `roam/`), made
      when missing (`createDirectory` in `FolderAccess.kt`). The file is
      named as capture names notes, `<time>-<slug>.<ext>`, written through
      a temporary file and never over another (#13); a taken name is
      tried a second later.
    - **In the note:** `#+caption: <description>` and `[[file:<path>]]`,
      relative to the note's folder as Org reads file links, added at the
      end of the node and saved as every edit (decision 10). The node view
      shows it inline (#46).
    - **Not yet:** the agent's `create_image` tool, a follow-up under
      #112.
71. **The desktop app: the same Flutter app** (#116). On the notebook
    (Ubuntu first, then Windows and macOS) the graph, layouts, search,
    note view, AI and edits are the same code. org-roam-ui was looked at:
    it needs Emacs running, only views, and has had no real change since
    November 2022.
    - **Platform folders** `linux/`, `windows/`, `macos/` were made once by
      `flutter create` with the pinned Flutter, in CI, as the SDK runs only
      there. App ID `io.github.christiangeng.roamgraph`, named Roam Graph.
    - **The notes folder** is a plain folder (`DesktopFolderAccess`,
      `dart:io`), picked once with the system's picker (`file_selector`)
      and remembered in `folder.json` in the app's folder. Its rules are
      Android's: new files through a temporary file, never over another; a
      replace or delete only over the version read, its SHA-256 checked
      just before (decision 10). On the notebook the folder is the
      original Emacs edits; Emacs reloads a changed file with
      `global-auto-revert-mode`, else it asks. A new file claims its name
      with an exclusive empty file before the full one is renamed over it;
      a replace renames the old file aside and checks its hash again
      there, so a save by Emacs in between is put back, not lost.
      Temporary names are unique. Symbolic links are followed, as
      org-roam's file list (`find -L`), and a folder seen once is not
      entered again.
    - **macOS** runs without the App Sandbox: the folder stays readable
      after a restart, Emacs starts, the AI providers are reached. The
      app is not sold through the App Store.
    - **"Open in Emacs"** instead of "Open in Orgro":
      `emacsclient -n -a emacs +LINE FILE`, at the node's heading; without
      a running server, Emacs itself starts. The command is a setting
      (`emacsclientw.exe` on Windows by default). No shell is used, so a
      file name stays one argument.
    - **Links** open with `xdg-open`, `open` or Windows' URL handler;
      **sharing to an AI app** copies the text to the clipboard; text
      shared into the app does not exist there.
    - **Which code runs** is told by `defaultTargetPlatform`, so widget
      tests, which run as Android, can test the desktop too.
    - **Builds:** CI builds the Linux bundle in Ubuntu 22.04 (decision 123), the Windows
      app on Windows and the macOS app on macOS, for every pull request,
      and attaches `roam-graph-<version>-linux-x64.tar.gz`,
      `-windows-x64.zip` and `-macos.zip` to each release, next to the
      APK, which stays the only APK, so Obtainium is not affected. The
      desktop builds are not signed.
    - **Linux install:** `install.sh` in the bundle copies the app to
      `~/.local/share/roam-graph/app`, adds a menu entry, and with
      `--update` fetches the newest release from GitHub; the app's data,
      keys and notes are elsewhere and stay.
72. **"Edit with AI" on a note and its linked notes: plan first, then
    one change set** (#122), `lib/edit/neighbourhood_edit.dart` and
    `lib/edit/ai_edit_screen.dart`. Widens decision 66: tasks such as
    "remove all links to this note" or "rename X to Y here and in the
    notes that link here" change the notes around the note.
    - **Scope:** with "Also the linked notes" (on by default when there
      are any), the note, the notes that link to it, and the notes it
      links to (also from its headings), in that order. A change set has
      one edit per file, so each other file is in it once: its own node
      when AI may see it, else the first of its nodes in the scope. Other
      nodes in the note's own file are only in it through the note's
      text. Without linked notes, or with the box off, decision 66 applies
      as before.
    - **What is sent:** the instruction and each note as AI may see it
      (decision 57), with its ID, title, file and relation ("the note",
      "links here", "linked from it"), and no tools. Notes hidden from AI,
      also by a tag added since the index was built, are left out; hidden
      headings go out as `* (hidden)` and come back as in decision 66.
    - **Limit:** at most "Most notes one AI change set may edit" (AI
      settings); the note first, then the backlinks, then the forward
      links. The plan says how many were left out.
    - **Plan first:** the model answers only with a summary and the notes
      it will change, one line each, as JSON; nothing is written. A note
      that was not sent is refused. "Back" keeps the instruction; "Go
      ahead" asks, in the same conversation, for the new texts, each in a
      block `=== ID: x ===` … `=== end ===`. A text for a note that is not
      in the plan, two texts for one note, a dropped hidden part, or a
      changed `#+title`/`#+filetags` line refuses the whole answer.
    - **Review:** the change-set screen (decision 58, #76), with the
      plan's summary at the top and one diff per note, each with the
      plan's line; links to IDs that are no note are named. Each file is
      saved only over the version the AI read (decision 10). The set is
      saved only as a whole: if one file changed since it was read, no
      file is saved, and if a file still cannot be saved (for example an
      `:ID:` the AI changed), the files saved before it are put back.
    - **Undo:** the set is undone as one on the change-set screen, and it
      is in "Recent AI changes" (#99) as one entry, with the instruction.

73. **"Share graph with AI" is removed** (#124). The graph export of
    decision 35 sent each node's ID, tags and title and the list of links,
    but no note texts. It carries no meaning of the notes, so an AI can do
    little with it. The AI chat in the app (decisions 44 to 46) reads the
    graph and the notes itself, through its tools, and that is what I use.
    - **Removed:** the item in the graph's "More" menu, `graphForAi` in
      `lib/graph/ai_share.dart`, their tests and their help lines.
    - **Stays:** "Share with AI" for one node and for a selection in
      search (decision 36, #41): `nodesForAi`, `nodeText` and
      `maxShareLength`.
    - Decision 35 stays as the record of what the export was.

74. **Images with Mistral's image tool** (#126). *Replaced by decision 92
    for the request: Mistral is asked through its Conversations API, as
    Chat Completions answered without an image.* Mistral has no Images
    API; its chat models make images through the built-in tool
    `image_generation` in Chat Completions (`POST /v1/chat/completions`
    with `tools: [{"type": "image_generation"}]`).
    - **A new way to ask,** `ImageApi.mistral` ("Mistral image tool"), the
      only one for the Mistral preset and never for another, as DashScope
      for Qwen. The default image model is `mistral-medium-latest`, which
      Mistral's documentation uses for the tool. Mistral settings saved
      before get the image model and the way when they had none, as Qwen's
      did (#120).
    - **The answer:** the image is a chunk of the message content, in
      `choices[].messages[]` (Mistral's form when a tool ran) or in
      `choices[].message`: either `image_url`, a link on Mistral's file
      host, or `tool_file` with a `file_id` for the Files API
      (`/v1/files/<id>/content`), the form of Mistral's Agents API.
    - **Downloaded at once, only from Mistral:** links only over HTTPS from
      `files.mistral.ai`, files only from `api.mistral.ai`; the API key goes
      only there. As for every image, no redirects, at most 30 MB, and only
      PNG, JPEG and WebP are kept, checked by their first bytes.
    - Mistral processes in the EU, so the image is made in the EU.

75. **"Images with:": the image provider is a setting of its own** (#127).
    - **"Images with:"** in AI settings lists the providers that make
      images in the app, and "Same as the chat", the default and what
      settings saved before get. Another provider there shows its image
      model, key and "EU only" below it; the chat keeps its own provider,
      key and model. Without a key for the image provider, "Create image"
      says so and names it.
    - **An EU default for Vercel:** in Vercel's model list
      (`/v1/models`, checked 2026-10-19), `google/gemini-2.5-flash-image`
      is the only image model with an EU route (`regions: ["eu", "us"]`);
      `openai/gpt-image-2`, `google/gemini-3-pro-image` and the other image
      models have none. So with "EU only" on, the preset's default image
      model is `google/gemini-2.5-flash-image`, asked through the chat;
      with it off, `openai/gpt-image-2` as before. Turning "EU only" on or
      off in the settings switches the image model only while it is a
      default. The model list still marks models without an EU route.
    - **The line on "Create image"** says the provider, the model and the
      region: "in the EU" for providers that keep data in the EU and for
      "EU only" (the model then runs in the EU or the request fails);
      "outside the EU" for providers known to process elsewhere and for
      Vercel without "EU only"; "region not known" otherwise
      (OpenRouter, Custom). It does not guess.
    - **"Make this one outside the EU"** shows with the "no EU route"
      error. It sends the same description, and the title if ticked, once
      without the EU option; nothing asks to confirm. "EU only" stays on,
      so the next image asks in the EU again.

76. **Images in the chat: `create_image` for the agent** (#129),
    `lib/ai/agent_tools.dart`, `lib/ai/ai_chat.dart`. "Create image"
    (#112) sends only my description and the title, so for "an
    infographic of the last 5 years" the image model draws from its own
    training, which ends around 2024, and invents numbers. The chat model
    can read the notes first and write the prompt with the facts.
    - **The tool:** `create_image` with `id`, `prompt` and `caption`, in
      agent mode only (decision 59), where the AI writes notes
      anyway. It uses the image provider of "Images with:" (decision 75);
      without one set up (model and key), the tool is not offered.
    - **In the note:** below the note's text, `# image prompt: <prompt>`,
      `#+caption: <caption>` and the file link, saved as every agent
      change (decision 10) and logged for "Undo all" and "Recent AI
      changes" (#82, #99). Undo takes the block out of the note; the image
      file stays in the image folder, as a file "Create image" wrote
      stays when the note is not changed.
    - **The tool's description says which model draws**, and where (as
      decision 75's line), that only the prompt reaches it, and how to
      write it: every fact in the prompt, few short labels. DashScope takes
      prompts of at most 800 characters, the others 4000; a longer one is
      refused with the limit.
    - **Today's date** is in the chat's system prompt, in every mode. The
      prompt then changes once a day, so the provider's cache starts anew
      once a day.
    - **At most one image per message** by default ("Most images the
      agent may make for one message" in AI settings); an image costs about
      3 to 21 cents (Mistral 10). A failed request does not count. A second
      image for the same note in one message replaces the first in the
      note: the corrected one.
    - **The model sees the image**, to check it: with the tool's result,
      for Anthropic as an image block in the tool result, for the
      OpenAI-style APIs in a message of mine after the tool results (a tool
      message holds only text there). Only for the current message: later
      messages do not send it again. A model that takes no images refuses
      the request (HTTP 400, 415 or 422): the app sends it once more
      without images, and tells the model it could not see the image;
      images are then no longer sent in that chat.
    - **"Create image"** in the edit menu stays as it is, for a quick
      image without the notes.

77. **A broken request is tried again; the screen stays on while the AI
    works** (#131), `lib/ai/ai_chat.dart`, `lib/platform/screen_awake.dart`.
    In agent mode a task is one request per tool round; on 2026-10-20 one
    broke off between two rounds ("Software caused connection abort"), and
    the agent stopped with its changes made but no answer.
    - **Tried again with backoff:** a chat request that fails for a
      passing reason (`AiError.passing`: a broken connection, or HTTP 502,
      503, 504 or Anthropic's 529) is sent again after 2 seconds, and once
      more after 6; then the error shows, with "Send again" as before. It
      is the same request, and a round writes only after its answer came,
      so nothing is done twice. A wrong key, no credit (429), a bad request
      or HTTP 500 show at once: waiting does not mend them. Image requests
      are not repeated, as one may be billed already.
    - **The screen stays on** while the chat, "Edit with AI" and "Create
      image" wait (Android's `FLAG_KEEP_SCREEN_ON`, through the channel
      `roam_graph/screen`), so it does not lock in the middle of a task.
      Nothing on the desktop.

78. **The graph follows removed links; trash icons for links and images**
    (#133), `lib/folder/folder_screen.dart`, `lib/edit/unlink.dart`,
    `lib/edit/remove_link.dart`, `lib/node_view/node_screen.dart`.
    The owner removed a link, and the note it pointed to still listed the
    backlink.
    - **In the app, a removed link goes at once.** Widget tests remove an
      `id:` link with "Edit text" and with the agent's `edit_node_text`
      while the target's node view is open: `graph.links` and the open
      view lose the backlink at once, as every save indexes the folder
      again (decision 10). So the backlink that stayed came from outside.
    - **Changes from outside show while the app is open.** Before, the
      folder was checked only when the app came back to the foreground. Now,
      while it is in the foreground with an indexed folder, it lists the
      folder every 30 seconds and compares the modification times (and the
      conflict copies) with the last scan; only when something changed does
      it index again, which reads only the changed files. No check while a
      scan runs or while an editor (Edit text, Add to this node, Title,
      tags and aliases, a new node) has text not saved yet, so a note does
      not change under it; none in the background. The timer is used on
      the desktop too: `Directory.watch` is not used, as the folder there
      may be on a drive whose events do not come, and one way for every
      platform is simpler to test.
    - **Trash icons in the node view**, where the app may write: on each
      `id:` link of this note, in a new list "Links" above the backlinks
      (the text itself is drawn by org_flutter and has no room for
      buttons); on each backlink, which removes that one link from the other
      note; and on each image, which removes its link with the lines right
      above it that belong to it (`#+caption:`, `#+name:`, `#+attr_...:`,
      `# image prompt:`). The image file stays, and the message says so.
    - **A removed link becomes its text:** its description, or its target
      without one, as `delete_node` does it (decision 62), so no text is
      lost. The link is found by org-roam's position (`pos`, in characters;
      the index has no line numbers), else as the only link to that note.
      An image linked twice in a note is not guessed: "Edit text" does it.
    - **Saved as every edit** (decision 10): the diff first ("Remove" or
      "Cancel"), only over the version read, the `:ID:` and the drawers
      locked, the old version in the history. A folder with read access
      only offers to choose it again. Notes in subfolders can be changed,
      as with the other edits.

79. **Links are added from the note view and the editor** (#135),
    `lib/edit/add_link.dart`, `lib/edit/see_also.dart`,
    `lib/edit/node_picker.dart`. The other half of decision 78: making a
    link without typing `[[id:…][…]]` by hand.
    - **Three places, one list:** "+" next to "Links" adds a link to the
      chosen note to this note's "See also:" line; "+" next to "Backlinks"
      adds a link to this note to the chosen note's line (for hub notes);
      "Insert link" in "Edit text" puts the link at the cursor, where a
      selection becomes its description, and it is saved with the rest of
      the edit. The list is `NodePicker`: titles, aliases and tags, the
      note viewed last first, the note itself left out.
    - **One "See also:" rule** for these and the agent's `add_link`,
      `withSeeAlso` in `lib/edit/see_also.dart`: the last line of the
      node's own text gets the link if it starts with "See also:"; else a
      new such line follows the last line that is not blank, before any
      subheading that is a node of its own. A note that links there
      already is not changed, and the app says so.
    - **A new note on the spot**, as `org-roam-node-insert` does: when the
      typed text is not exactly a note's title, the list offers
      `New note "<text>"` first. It is made as capture makes one
      (`nodeFileName`, `nodeFileText`, `newOrgId`, `NoteWriter.create`), is
      indexed at once, and does not open. If the link is then not saved,
      the app says that the new note stays, with its name.
    - **The link text** is the target's title (`displayTitle`), escaped
      with `orgLink`, as everywhere.
    - **Saved as every edit** (decision 10): the diff first, only over the
      version read, the `:ID:` and the drawers locked, the old version in
      the history; then the graph updates at once. A folder with read
      access only offers to choose it again.

80. **The issue is the spec; the flow of one change** (#138), `AGENTS.md`.
    `AGENTS.md` asked for spec and plan files under `docs/superpowers/`
    before code. The project stopped writing them long ago: each change
    starts as an issue the owner agrees to, and its pull request adds a
    decision entry here. The old rule only made the review bots ask for
    files nobody writes, and a new session had to learn the real flow from
    the conversation.
    - **The issue is the spec**, the decision entry records what was
      decided and why. No spec or plan files.
    - **The flow:** plan, issue, build (Devin in a new session per issue,
      or Claude when the owner says so), review (CI and the bots; findings
      for Devin as an `@devin` comment in the pull request), merge with a
      merge commit, release. Written in `AGENTS.md`, so a new session needs
      no hand-over text.
    - **Releases are not cancelled:** a merge to `main` no longer cancels
      the release run of the merge before it (`cancel-in-progress` only for
      pull requests), so a release is never stopped half-way, with a tag but
      without its files.

81. **One tag field everywhere: chips and the existing tags** (#140),
    `lib/edit/tag_field.dart`. Tags were typed by hand, with spaces between
    them, in three places; on a phone that is slow, and a typo makes a new
    tag. Now one widget, `TagField`, is used in "Title, tags and aliases",
    "New node" and the AI settings' "Hidden from AI: tags", and offers the
    tags that exist, as `org-roam-tag-add` does with completion in Emacs.
    - **The chosen tags are chips**, each with an x to remove it, in the
      order Org keeps.
    - **Below, the graph's tags** (`tagCounts`): the most used first, each
      with the number of notes (files) where a node has it, for example
      `gmbh (12)`; equal counts in alphabetical order. A tag inherited by a
      heading node does not count its file twice. Chosen tags are left out.
      A tap adds one. The first 20 show; "All N tags" shows the rest.
    - **Typing filters** the list (contains, ignoring case). Space, comma,
      colon or Enter adds the typed text; Enter keeps the focus, so on the
      desktop the next tag can be typed at once. Text typed but not added
      yet is saved with the chips, so nothing typed is lost.
    - **A new tag is marked:** a text that is no tag as written shows "New
      tag: <text>", so a typo is seen before it is added. Tags are compared
      as written (decision 42): `GmbH` and `gmbh` are two tags, each shown
      with its own count.
    - **Characters Org does not read in a tag** (anything but letters,
      digits and `_@#%`, the rule of `validTag`) are refused as they are
      typed, with a short message.
    - **The tags come from the graph the screen is opened with:** the note
      view and capture pass theirs; the AI settings get it from the folder
      screen, the graph's Settings and the chat. Before a folder is read
      there are none to offer, and a tag such as `private` can still be
      typed.
    - **What is saved does not change:** `#+filetags:` and heading tags
      as before, the AI settings as before. Renaming or merging a tag in
      all notes is for later; the agent can do it now with `set_tags`.
82. **Web access for the AI chat** (#137), `lib/ai/web_access.dart`.
    The AI read only the notes, so it could not answer questions about
    things that are not in them, such as numbers for an infographic of "the
    last 5 years". A setting *Web access for the AI*, off by default,
    lets it use the web. With it off, nothing changes: no web tool is
    offered and the system prompt is the same.
    - **`fetch_web_page(url)`, the app's own tool, for every provider.**
      The phone fetches the page and gives the model its readable text
      (HTML without scripts, styles, comments and markup; other text types
      as they are; no other types). Only `https:`; at most 20 seconds,
      5 redirects, 2 MB read and 100,000 characters returned, with a line
      that says when the text was cut. No cookies, no stored logins, the
      user agent `RoamGraph`, no proxy.
    - **Never the own network.** `localhost`, loopback, private,
      link-local, carrier-grade NAT, unspecified and multicast addresses
      (IPv4, IPv6, and IPv4 inside IPv6) are refused. A name is resolved
      first, and refused when any of its addresses is such an address; the
      connection then goes to the checked address itself
      (`HttpClient.connectionFactory`), with TLS checked for the name, so
      a second lookup cannot give another address. Every redirect is
      checked as the first address.
    - **Anthropic's own web search** on Anthropic's API: the server tool
      `web_search_20250305` (named `web_search`), the basic version; the
      later versions filter with code execution, which not every model
      has. `max_uses` is the number of searches left for the message. Its
      `server_tool_use` and `web_search_tool_result` blocks go back to
      Anthropic unchanged (they carry encrypted content), show in the chat
      as tool calls, and a `pause_turn` is sent back as it is and counts
      as a tool round. The pages an answer cites are listed under
      "Sources:" when the text does not link them already. Claude on
      Amazon Bedrock has no web search (Anthropic's documentation).
    - **No Mistral web search for now.** The issue planned Mistral's
      `web_search` tool in Chat Completions; Mistral's documentation (as of
      2026-10-21) says `web_search` and `web_search_premium` work only in
      its Conversations and Agents APIs, not in Chat Completions, which the
      chat uses. Mistral, like every OpenAI-compatible provider, gets
      `fetch_web_page` only.
    - **One limit:** *Most web searches for one message*, 5 by default.
      Each provider search and each page fetched counts; at the limit,
      `web_search` is no longer offered and `fetch_web_page` answers that
      the limit is reached.
    - **Sources:** with web access on, the system prompt asks the AI to
      name its sources as links, and to put them as Org links into the
      notes it writes or changes with facts from the web.
    - **Privacy:** the setting and the help say that search words go to
      the provider and that pages are fetched from the phone. Hidden notes
      stay hidden (decision 57): the AI never sees them, so it cannot send
      them to a search.
    - **Known limit:** a page fetch gives up after 20 seconds in every case,
      and a slow body is cut off with its connection. But a server that
      accepts the connection and never finishes the TLS handshake keeps
      that one socket open until it closes it itself: once
      `SecureSocket.secure` has taken over the socket, `dart:io` has no way
      to close it (#142). Fixing it would need an own `Socket` around
      `RawSecureSocket`; not worth it for a server that misbehaves on
      purpose, which the AI would have to choose to visit.
83. **"Save as new node" in the chat: the AI makes the note** (#145),
    `lib/ai/note_from_answer.dart`, `_saveAsNode` in
    `lib/ai/chat_screen.dart`. Until now the button sent nothing to the
    AI: `proposeNode` took the answer's first line as the title and the
    rest as the text. A chat answer's first line is often "Good question!
    Here is an overview:", so the note got a poor title and chat text.
    When I wrote "yes, make the note" in agent mode, the AI made a good
    note. Decided with the owner: the button does what that prompt does.
    No note is made without the button.
    - **Agent mode:** the button sends a fixed message as mine, shown in
      the chat (`agentSaveRequest`): make a new note from "your last
      answer" (an earlier answer is named by its number among the answers
      and its first 60 characters, so two that begin alike differ) with
      `create_node`; a short, fitting title in the language of the answer;
      the content as Org text without chat phrases; links to the notes the
      answer used, with the IDs the tools gave; and, when the chat was
      opened from a note the AI may see, a link to that note. It goes
      through the normal agent loop, so the result shows in the agent
      summary with "Undo all" and in "Recent AI changes". The message is
      in English, as the app's other messages to the model; the title
      follows the answer's language.
    - **Review and Off modes** (the AI may not write): one more request
      to the same provider and model, without tools
      (`ChatSession.askOnce`), asks for a JSON object `{"title",
      "body"}` with the same rules, and "New node" (`CaptureScreen`) opens
      filled in with it; I check and save. The link to the note the chat
      came from stays the capture screen's switch, as before, so the AI is
      told not to add it.
    - **What the extra request sends:** the conversation up to that
      answer, as plain text, and the instruction. The tool calls are left
      out and their results go as text in a message of mine, each cut to
      4,000 characters: a request with `tool_use` blocks needs tools
      offered (Anthropic), and the IDs the tools gave stay in. The
      provider's own web search results (decision 82) go the same way.
      Images are not sent again. Nothing goes to the provider that it did not get in
      this chat already. The request offers an empty list of tools, as
      the AI edit screen does; its tokens count in the chat's token line. It is not added to the conversation and not shown as a
      message, only as a short wait on the button.
    - **Unreadable answer:** a code fence or text around the object is
      allowed, also text with braces: the first balanced object with a
      title counts. The capture screen writes the `:ID:`, `#+title:` and
      `#+filetags:`, so a `#+title:` or `#+filetags:` line or a properties
      drawer at the start of the body is dropped, and every `:ID:` line in
      it: an ID the model gave could be another note's. With no object, no title, or a failed request, the old
      way applies (`proposeNode`), and a snack bar says so.
    - **One at a time:** the button is off while the chat sends, another
      note is being prepared, an undo runs, or a failed turn waits for
      "Send again"; "New chat", Send and "Send again" wait for the extra
      request.
84. **SuperCollider blocks are coloured with the app's own grammar**
    (#147), `lib/node_view/sclang_language.dart`. `#+begin_src sclang`
    blocks were plain (decision 37): highlight.js's core has no
    SuperCollider grammar. Emacs colours them with `sclang-mode`.
    - **No change to other packages.** `highlighting` lets an app register
      a language at run time (`highlight.registerLanguage(..., id:)` on the
      global `highlight`), and `allLanguages` is a mutable map; org_flutter
      checks `allLanguages` and colours through that global `highlight`.
      `registerSclang()` does both, once: in `main()`, and in
      `highlightLanguage()`, so tests and every other caller find it too.
      Calling it again does nothing.
    - **The grammar** follows `highlightjs-supercollider` by Brian Heim
      (MIT licence, named in the code), changed to colour what
      `sclang-mode` (scel, `sclang-mode.el`) colours, with its faces:
      `var arg classvar const this super thisProcess thisFunction
      thisFunctionDef thisMethod thisThread` are keywords
      (`sclang-font-lock-keyword-list`, `keyword`); `nil true false inf`
      are builtins (`sclang-font-lock-builtin-list`, `built_in`); symbols
      (`\freq`, `'name'`) and characters (`$a`) are constants (`symbol`);
      environment variables (`~bus`) are `variable`; classes (`SinOsc`) are
      `type`; strings with escapes and `//` and nested `/* */` comments as
      usual. Words that are not in these lists stay plain.
    - **More than `sclang-mode`'s default level, as #147 asks.**
      `sclang-mode` colours environment variables only from font-lock
      level 2, classes from level 3 (and only the classes the running
      interpreter knows), and numbers not at all (only `2pi`). The app
      colours all of them, numbers too (`440`, `0.5`, `1e3`, `2pi`,
      `0x1F`, `16rFF`, scale degrees `2s`), as the issue asks; every word
      that starts with a capital letter counts as a class, since the app
      has no interpreter to ask.
    - **Classes use `type`, not `title.class`.** org_flutter's light and
      dark themes have no colour for `title.class`; `type` is
      `font-lock-type-face`, which `sclang-mode` uses for classes.
    - In `-12` only `12` is a number: the minus sign may be a subtraction.
    - **Only `sclang`.** `supercollider` and `sc` are not Emacs mode
      names, and names are compared as Emacs does (decision 37), so they
      stay plain. The grammar is never guessed for other text
      (`disableAutodetect`).
85. **The layouts are in the View menu, next to the views** (#143),
    `lib/graph_view/graph_screen.dart`. The layout (Circular,
    Force-directed) was switched in the "More" menu, what the graph shows
    (Plain, Communities, PageRank, ...) in the "View" menu; two menus for
    one question, how the graph looks. Now everything that changes how the
    graph looks is in the View menu.
    - **Two groups with a small heading:** "Layout" (one item per
      `LayoutKind`) and "View" (the graph views of #7). The headings cannot
      be chosen. In each group the current item has a check mark; before,
      the current view was only highlighted.
    - **At the end** "About the layouts" and "About the views", the help
      links of #62.
    - **Choosing a layout does what the More menu did:** it switches the
      open graph, ends the start setting for this view (#81) and is
      remembered for "Last used" (#71).
    - **The More menu keeps Centre, Ask AI, Settings and Help:** actions,
      not looks.
    - **Nothing else changes:** the layouts, the views, "Graph layout at
      start" in Settings and what is stored. The setting's subtitle and the
      "Last used" description now name the View menu.

86. **Checkboxes and TODO states change in the note view, saved without a
    diff** (#150), `lib/edit/org_toggles.dart`,
    `lib/node_view/quick_edits.dart`, `lib/node_view/node_screen.dart`.
    The owner no longer uses Orgro, so the edits Orgro has come into the
    app. Until now a checkbox or a TODO state could be changed only
    through "Edit text".
    - **Checkboxes:** a tap on a list item with a checkbox
      (`org_flutter`'s `onListItemTap`) switches it as
      `org-toggle-checkbox` does: `[ ]` and `[-]` become `[X]`, `[X]`
      becomes `[ ]`. An item whose sub-items have boxes sets them all to
      its new state, since Org derives such a box from its sub-items and
      a tap would otherwise do nothing. The boxes above it (`[-]` when
      some sub-items are ticked) and the progress cookies (`[1/3]`,
      `[33%]`) of the items and of the heading the list is under follow,
      each counting its direct sub-items, as with Org's default
      `org-checkbox-hierarchical-statistics`. A heading's cookie counts
      its TODO sub-headings instead when it has no checkboxes or its
      `:COOKIE_DATA:` says `todo`.
    - **TODO states:** a slide to the left on a heading
      (`onSectionSlide`) shows its next state and "States"; a long press
      shows the list of states. The states are the file's `#+TODO:`,
      `#+SEQ_TODO:` and `#+TYP_TODO:` keywords, else `TODO | DONE`. The
      next state is the next keyword of the heading's sequence, then no
      state; from no state the first keyword, as `org-todo` cycles. The
      note is parsed with its own keywords, so a `NEXT` heading shows
      `NEXT` as a keyword. The cookie of the heading above, when it counts
      TODO sub-headings, follows.
    - **`logdone`:** only when the file says `#+STARTUP: logdone` (or
      `org-log-done` in its local variables): a heading that becomes done
      gets `CLOSED: [YYYY-MM-DD Day HH:MM]`, first on its planning line,
      which is made right below the heading when there is none; it goes
      again when the heading leaves the done states, with the line if
      nothing else was on it. Org's default is no logging; `lognotedone`
      and `org-log-into-drawer` are left out. A heading with a repeating
      active timestamp anywhere in its entry is not marked done here: Org
      would move its dates and log the repeat in its drawer, which stays
      locked; Emacs or "Edit text" does it.
    - **Saved at once, without the diff:** each is one small change that
      the view shows as it happens, and a diff for every tick would make
      a checklist slow to use. Everything else of decision 10 holds: the
      file is read again just before the change, and if it is not the
      text shown, nothing is saved and the note is shown again, with a
      message; the save is only over that version; the old version goes
      into the history; the graph is indexed again. A snack bar says what
      changed, with **Undo** (changed by decision 94 to an icon in the
      app bar for the note visit), which puts the text back if the file is
      still what was saved. A folder with read access only asks for write
      access, as the other edits do, also for Undo. The change is checked
      against the very text the tapped item was shown from, and the folder
      against the one it was read in. One change is saved at a time; a tap
      meanwhile is answered with a message, not dropped silently. A failure
      to keep the old version is reported as a failed save.
    - **Locked parts:** a TODO keyword, a cookie or a `CLOSED:` line
      changes the heading above a property drawer, which decision 51
      refuses. So these saves pass the note's TODO keywords
      (`todoKeywords`): the drawer's heading is compared without its
      keyword, when it is one of them, and without its progress cookies,
      and a planning line between them is skipped. Its stars, title and
      tags, the drawers themselves and their order stay locked.
    - **Through `org_parser`,** as Orgro does: the note is parsed, the one
      node is replaced in the parsed document, and the document is written
      back with its markup, so the rest of the file stays byte for byte.
      A note that the parser does not write back exactly as it was is not
      changed here, and the message points to "Edit text". The tapped
      item or heading is found again in the file by its number among the
      file's items or headings, since the view's document is another
      parse; for a heading node's view, that number counts in the whole
      file, so the change goes to the right place.
    - **The view keeps its place:** while the note is read again, the old
      text stays on screen, and the sections open before the change are
      open after it.
    - Tests (synthetic notes only): a box on and off; `[-]`; the box above
      following its sub-items; `[n/m]` and `[%]` cookies; TODO cycling
      with the default keywords and with `#+TODO: TODO NEXT | DONE
      CANCELLED`; `CLOSED:` with `logdone` added and removed, also next to
      `SCHEDULED:`, and not added without it; the parent's TODO cookie; a
      repeating heading refused; the rest of the file unchanged; the
      drawer check with changed headings; in the app, a tap saved without
      a diff and undone, a state chosen by long press and by slide, a
      file changed meanwhile, and a read-only folder.

87. **A radial layout around the centred note** (#153),
    `lib/graph/graph_layout.dart`. For looking at one note and its
    neighbourhood: how many links away the other notes are.
    - **`LayoutKind.radial` ("Radial"):** the centred note (the graph
      screen's `_centre`) at the origin; the nodes one link away on the
      first ring, two links away on the second, and so on. The rings come
      from a breadth-first search over the links in both directions, as
      the graph is drawn; each node's parent is the node it was first
      reached from.
    - **Wedges by leaves:** the usual radial tree layout. Each subtree gets
      a wedge of the circle in proportion to its number of leaves, and its
      root sits in the middle of the wedge, so a node is near its parent
      and siblings stay together; links between rings cross little.
    - **Ring radii:** each ring is a multiple of `nodeSpacing`, at least
      one `nodeSpacing` outside the ring inside it, and large enough that
      the two closest nodes on it are `nodeSpacing` apart. With many
      leaves next to each other the rings get wide; that is the price of
      keeping subtrees together, and a part of the graph ("Show") keeps
      it small.
    - **Other parts:** the parts not connected to the centre are each laid
      out the same way around their own most linked node and packed beside
      it with `_pack`, the centre's part first.
    - **No centre:** the node with the most links (the first in node
      order), as the graph screen picks when nothing is selected.
    - **Drawn again on "Centre":** `layoutGraph` and the `LayoutFunction`
      get the centre (null for the other layouts). A tap only selects a
      node; "Centre" in the More menu, and "Show in graph" from a note,
      draw the radial layout again around the selected node when it is not
      the middle already. The layouts kept for switching back hold only the
      latest radial layout, with its centre, so many "Centre"s on a large
      graph do not fill the memory. The other layouts stay as they are.
    - **Everywhere the other layouts are:** computed on the isolate, in the
      View menu, in "Graph layout at start" (Settings) and in "Last used"
      (#71, #81); "About the layouts" explains it.
    - Tests (synthetic graphs only): the centre at the origin; every node at
      distance d on ring d; ring radii multiples of `nodeSpacing`; nodes of
      a ring at least `nodeSpacing` apart; children in their parent's
      wedge; parts not connected beside the rings; no centre: the most
      linked node; a graph of one node; a long chain; in the app, "Centre"
      drawing it again, and the start setting.

88. **Buttons for headings and list items in "Edit text"** (#151),
    `lib/edit/structure_edits.dart`, `lib/edit/edit_screen.dart`. On a
    phone, typing stars and indentation for Org's structure is slow. A
    row of buttons below the text (so it stays above the keyboard) does
    what Org's commands do, on the line of the cursor or the lines of a
    selection:
    - **New heading** (`org-insert-heading` after the subtree, C-RET):
      after the subtree of the heading at or above the cursor, at its
      level, before the blank lines that end the subtree; the cursor goes
      after the stars. Without a heading above, after the text before the
      first heading, at the highest level the text may have (below).
    - **Up a level / Down a level** (`org-promote-subtree`,
      `org-demote-subtree`): every heading in the selected lines, or the
      cursor's heading, with its subtree, one star less or more. On a list
      item (the cursor anywhere in it), the item with its sub-items:
      down a level means below the text of the item above it at its level
      (`- ` gives two spaces, `1. ` three); there must be one. Up a level
      means at the indentation of the item it is under; a top item stays.
      Items after a promoted item stay as they are, and are now its
      sub-items, as in the text's indentation.
    - **Move up / Move down** (M-up, M-down): the heading of the cursor's
      line with its subtree past the heading before or after it at the
      same level under the same parent; the list item with its sub-items
      past its sibling. Blank lines between the two stay where they were.
      The first or last one stays and the message says so. A selection
      moves the heading or item of its first line only, as Org's M-up and
      M-down move one subtree.
    - **New list item** (M-RET): after the current item and its
      sub-items, with the same indentation and bullet; a numbered item
      gets the next number and the items after it count on, as Org
      renumbers. An item with a checkbox gives a new item with `[ ]`.
      Outside a list it starts one with `- `: on a blank line in place,
      else on a new line after the cursor's line; not on a heading line.
    - **Checkbox on or off:** the item becomes `- [ ] ...`, or loses its
      box (any state). With a selection, all items follow the first one.
      Cookies are not counted here; the note view does that (#150).
    - **Next TODO state:** every heading in the selected lines, each to
      its own next state (as Org with
      `org-loop-over-headlines-in-active-region`), or the heading at or
      above the cursor; cycled as in the note view (decision 86): the file's `#+TODO:` keywords, read
      from the whole file since they may be in the head, else `TODO |
      DONE`. No `CLOSED:` time and no cookies: the text is edited by hand
      here, and the diff shows the change.
    - **The highest level:** for a file node 1; for a heading node one
      level below its own heading, so no heading leaves the node's subtree
      (the head is not in the text at all, decision 10, rule 5). A promote
      that would go higher does nothing and says why.
    - **Locked parts:** after each button the same checks as the save are
      made (decision 51): the property drawers with the line above each,
      in order, and the `#+title:` and `#+filetags:` lines. If they would
      change, nothing changes and a message says why. So a heading above
      a drawer keeps its level, two headings with drawers do not swap,
      but a heading with its drawer may move past one without. Its TODO
      keyword may change: the save in "Edit text" now passes the note's
      TODO keywords, as the note view's saves do (decision 86).
    - **Saved as before:** the buttons change only the text in the editor;
      "Review" shows the diff and only "Save" writes.
    - The lines are read as Org reads them, simply: a heading is stars
      and a space at the start of a line; a list item is `-`, `+`, `*`
      (indented), `1.` or `1)` and a space; an item's lines are those
      indented more than its bullet. Tabs count as one column. Windows
      line ends stay.
    - Tests (synthetic text only): each button on a heading, on a list
      item, at the first and the last line and with a selection; promote
      and demote with a subtree and with sub-items; move with siblings and
      at the ends; numbered items; the TODO keywords of the file; drawers
      and `#+title:` lines left as they are; in the app, a TODO state
      saved with the diff, a refused demote, and a new heading.

89. **A layout grouped by communities** (#154),
    `lib/graph/graph_layout.dart`. Shows the topics of the notes as
    places: each community gets its own area.
    - **`LayoutKind.communities` ("Grouped by communities"):** each
      community of more than two notes is one area, laid out with the
      force-directed layout on its own nodes and the links inside it. The
      areas are packed with `_pack` in rows, the largest first, with two
      `nodeSpacing` between them (one for the parts of the other layouts).
    - **The communities of the "Communities" view:** the graph screen
      passes the Louvain result it computes for the view (of the whole
      graph, as the view colours it), and waits for it when it is not there
      yet.
      So the colours of the view and the areas match when both are on. A
      new graph from the index draws the grouped layout again, also when
      the drawn part did not change, since a change elsewhere can change
      the communities.
      `layoutGraph` called without communities (tests, tools) runs
      Louvain on the drawn graph itself.
    - **Small communities share one area:** communities of one or two
      notes, and notes without links, are one area at the end, laid out
      force-directed together. Many single areas would take more room than
      they show.
    - **One community** gives the force-directed layout of the graph.
    - **No forces between areas** (the issue's optional point): the
      packing is enough to keep the areas apart, and the links between
      areas stay visible as the long lines between them.
    - **`LayoutOptions`:** the `LayoutFunction` now gets the centre
      (#153) and the communities together, so a later layout can add what
      it needs without changing every caller again.
    - **Everywhere the other layouts are:** on the isolate, in the View
      menu, in "Graph layout at start" and "Last used" (#71, #81), and in
      "About the layouts".
    - Tests (synthetic graphs only): every node in the area of its
      community and the areas not overlapping; small communities and
      nodes without one in the last area; the same graph, the same layout;
      one community, the force-directed layout; isolated nodes placed;
      Louvain on the drawn graph without communities given; in the app,
      the view's communities passed, and the start setting.

90. **Search inside the note shown** (#152), `lib/node_view/note_search.dart`,
    `lib/node_view/node_screen.dart`. The app searched across notes
    (#98), but not inside the note on screen; Orgro does, and the owner
    no longer uses Orgro.
    - **`org_flutter`'s own search,** as Orgro uses it: the pattern goes
      to `OrgController.searchQuery`; `org_flutter` then marks every
      match with the theme's highlight colour (light and dark), opens the
      sections with a match and folds the others, and gives every mark a
      `SearchResult` key. The keys of the marks on screen, in reading
      order, are the matches: the bar says "3 matches", or "2 of 3" once
      one is chosen. "Next match" and "Previous match" (and Enter) choose
      the next one around the ends, outline it and scroll it to the
      middle.
    - **What is searched:** the typed text as it is (no regular
      expressions), upper and lower case alike, in the text as the view
      shows it.
    - **Only matching sections:** a switch below the field gives
      `OrgController.sparseQuery` a matcher for the sections whose own
      text matches, as Org's sparse tree (`org-occur`): sections without
      a match and without one below them are hidden; a top-level heading
      stays as a folded line, as `org_flutter` and Org show it. The node
      shown never folds away, so a heading node does not disappear.
    - **Closing** (the x, Back, or Escape) removes the marks and puts
      every section back to how far it was open before the search, if
      the note did not change meanwhile. Another node in the side pane
      ends the search.
    - **Desktop:** Ctrl+F (Cmd+F on macOS) opens it (#116).
    - **The bar on a phone:** with this button the node view's bar had
      too many for a narrow screen. When the buttons do not fit, "New
      node from here" and "Open in ..." are in a "More" menu.
    - Nothing is written.
    - Tests (synthetic notes only): the matches counted, in any case; no
      match; next and previous around the ends, and Enter; a match in a
      folded section shown; "Only matching sections" hiding a section and
      showing it again; closing restoring both an open and a folded note;
      Back closing the search first; Ctrl+F; dark mode.

91. **A hierarchical (layered) layout, as Graphviz's `dot`** (#155),
    `lib/graph/graph_layout.dart`. For a hub and its sub-topics: notes in
    layers from top to bottom, links pointing down.
    - **`LayoutKind.layered` ("Hierarchical (dot)"):** Sugiyama's method,
      in four simple steps. (1) `acyclicLinks`: one link per pair of
      notes (a pair linking both ways counts once, in the direction found
      first), no links to the note itself, and cycles broken as `dot`
      does by default: a depth-first search, in the order of the drawn
      nodes, reverses each link that leads back to a note still on its
      path. (2) `longestPathLayers`: the notes nothing links to are layer
      0; every other note is one layer below the lowest note linking to
      it. (3) `orderLayers`: the barycentre heuristic, six sweeps down and
      up, keeping the order with the fewest crossings (counted between
      neighbouring layers); the first order is the order of a depth-first
      search from the top layer. (4) `layerXs`: four sweeps down and up,
      each note moved to the mean x of the notes it links with, as near as
      `nodeSpacing` allows (`spacedFit`, a least-squares fit that keeps
      the order: pool adjacent violators).
    - **Direction:** from the note that links (source) to the note linked
      (dest), as org-roam stores links.
    - **No dummy nodes:** a link over several layers is drawn straight;
      in the barycentres it counts with the place of its other end
      relative to the width of that end's layer. Crossings of such links
      are not counted.
    - **Spacing:** `layerSpacing` (1.5 `nodeSpacing`) between layers, more
      than between the notes of a layer, as in `dot`, so the direction of
      the links shows.
    - **Parts:** each connected part is laid out alone and the parts are
      packed side by side with `_pack`, as in the circular layout.
    - **Large graphs:** none of the other layouts has a time limit; they
      always finish (force-directed is quadratic per step, about a second
      for 500 nodes). The layered layout is near linear in the links per
      sweep and should finish too, but as the issue asks, it has a limit
      (`layeredTimeLimit`, five seconds), checked between the parts and
      after each sweep. When it is reached, `layoutGraph` returns the
      force-directed layout with `GraphLayout.fellBack` set, and the graph
      view says so in a message at the bottom of the screen ("The
      hierarchical layout took too long for N notes; the force-directed
      layout is drawn instead.").
    - **Everywhere the other layouts are:** on the isolate, in the View
      menu, in "Graph layout at start" and "Last used" (#71, #81), and in
      "About the layouts".
    - Tests (synthetic graphs only): a chain is one note per layer; a
      tree's levels are its layers, a parent between its children; in a
      graph without cycles every link points down; a pair linking both
      ways counts once; a cycle broken and all notes placed; no two notes
      of a layer closer than `nodeSpacing`; the crossings of three small
      known graphs at their minimum after the sweeps; the spaced fit; the
      time limit giving the force-directed layout; in the app, the View
      menu, the message, the start setting and "Last used".

92. **Mistral images go through the Conversations API** (#126 follow-up),
    `lib/ai/ai_images.dart`. *Refined by decision 93: the conversation is
    started with an agent that has the image tool, not with `model` and
    `tools`.* Decision 74 asked Mistral's image tool through
    Chat Completions, as a Mistral cookbook showed it. In use, Mistral
    answered there without an image ("Mistral sent no image"). Mistral's
    documentation of the tool uses only its Agents and Conversations APIs.
    - **The request:** `POST /v1/conversations` with `model`, `inputs` (the
      prompt), `instructions` (use the image generation tool), `tools:
      [{"type": "image_generation"}]` and `store: false`, so the
      conversation is not kept on Mistral's servers.
    - **The answer:** `outputs`, whose `message.output` entry holds a
      `tool_file` chunk with a `file_id`, downloaded from
      `api.mistral.ai/v1/files/<id>/content` with the key, as before. A
      link on `files.mistral.ai`, and the Chat Completions forms, are still
      read.
    - **No image:** the message now quotes the text Mistral sent instead,
      and no longer suggests the model that is already set.
    - Not yet tried with a real key in CI; the owner tries it after the
      release.

93. **Mistral images through an agent with the image tool** (#163),
    `lib/ai/ai_images.dart`. With decision 92, Mistral took
    `POST /v1/conversations` with `model` and `tools: [{"type":
    "image_generation"}]`, but did not run the tool: the answer only
    repeated the prompt. Mistral documents the image tool only through an
    agent.
    - **The agent:** on the first Mistral image for an image model, the
      app makes an agent: `POST /v1/agents` with `model` (the image model),
      `name` ("Roam Graph images"), `description`, `instructions` ("Use the
      image generation tool to make the image the user describes.") and
      `tools: [{"type": "image_generation"}]`. The answer's `id` is kept in
      the AI settings (`imageAgents`, by provider and image model; not in
      the notes, not with the key) and used for the next images. Another
      image model in settings gets its own agent.
    - **The image:** `POST /v1/conversations` with `agent_id`, `inputs`
      (the prompt) and `store: false` (Mistral's documentation shows
      `store=False` as an option when a conversation is started with an
      agent). The answer is read as in decision 92: `outputs`, the
      `message.output` entry's `tool_file` chunk, its `file_id` fetched from
      `api.mistral.ai/v1/files/<id>/content` with the key.
    - **An agent Mistral no longer knows** (deleted, or made with another
      key): HTTP 404, or HTTP 400 or 422 whose message says the agent is
      not found or does not exist. The app then makes a new agent once and
      asks again; a second refusal is shown.
    - **No image again:** when Mistral's text only repeats the prompt, the
      message says "Mistral did not run its image tool"; other text is
      quoted as before.
    - Checked against Mistral's API reference on 2026-10-24 (agents
      create, conversations start, files download). Not yet tried with a
      real key; the owner tries it after the release.

94. **Quick-edit Undo belongs to the note visit** (#170),
    `lib/node_view/node_screen.dart`. This changes decision 86's Undo in
    the snack bar. A timer is too short to decide whether to undo, and a
    message that stays covers the bottom of the note.
    - **In the app bar:** `Icons.undo`, "Undo the last change", appears
      while there are quick edits to undo. Each tap restores one, newest
      first. The texts before and after each step are kept for this
      visit; restores still use `NoteEditor.save` and keep their own old
      versions in edit history. The steps do not depend on history's
      retained snapshots.
    - **The visit ends:** Back, a pane ID change (also pane Back), opening
      another note through a link, backlink, section or capture, "Show
      in graph", or any Edit-menu surface: Edit text, Edit with AI,
      Title/tags/aliases, Add to this node, Create image, Earlier versions.
      Opening and cancelling an editor also ends it. Returning starts
      with no steps. A generation check prevents saves or undos that
      finish later from changing another visit's steps. A link to a
      missing node opens nothing, so it keeps the current visit's steps.
      Pane changes clear the steps during widget update and hide the
      confirmation after the frame, so TalkBack cannot trigger an
      ancestor rebuild during build.
    - **Every undo has a fresh base:** check the folder's history key,
      read again, require the latest step's expected after-text, and
      replace only with that read's hash. A changed folder, unexpected or
      unreadable text, a missing note, or a hash mismatch clears all
      steps and rereads the note without overwriting it. Read access only
      still asks for write access and keeps the step for another tap.
    - **Outside changes end the chain:** after graph notifications and
      rereads, text that is null or differs from the newest step's
      expected after-text clears the steps. Reads started during a quick
      operation are ignored for this check: own saves notify before they
      return. Reads from older visits or undo chains cannot clear newer
      steps. Changes through `changeNote` follow the same rule. If no
      notification comes, the fresh read and hash check still protect
      the file when Undo is tapped.
    - **Short messages:** existing quick-edit confirmations and successful
      undo messages have no action, `duration: Duration(seconds: 2)` and
      `persist: false`. Other messages keep their default duration.
      `openExternalLink` keeps Copy and its two messages ("Opening …"
      and "No app can open …"), with six seconds and `persist: false`.
      The shared helper also applies in the AI chat; other screens' undo
      flows stay as they are.
    - **Why duration alone does not work:** CI pins Flutter 3.47.7; the
      app imports `material_ui` 1.7.0 (decision 25). Both constructors use
      `persist = persist ?? action != null`. The ScaffoldMessenger timer
      returns early for `persist: true` and does not check
      `accessibleNavigation`. Thus an action message needs explicit
      `persist: false` to close after its duration. Flutter's
      [3.38 release notes](https://docs.flutter.dev/release/release-notes/release-notes-3.38.0)
      list "SnackBar with action no longer auto-dismiss".
    - Tests use synthetic notes: TODO and checkbox undo, multiple steps,
      navigation and pane changes, editor return, outside changes before
      and during undo, a save finishing after the visit, confirmations
      without actions, and timeouts with Copy still working.

95. **Notes can be deleted by hand** (#171), `lib/edit/delete_node.dart`
    and `delete_dialog.dart`. This extends decisions 62 and 65: the same
    deletion and undo operations now serve the AI and hand actions.
    - **Three places:** Delete note… in the note's ⋮ edit menu; Delete…
      after a long press or right click on a graph node; Delete… in the
      search selection. A graph gesture opens Open, Edit and Delete…;
      it never deletes directly. The tablet divider keeps its gestures.
      On narrow screens, More for this note uses …, so it is distinct
      from the ⋮ edit menu required by the issue.
    - **Confirm first:** name the file or heading subtree, count heading
      nodes in a file and notes linking to the removed IDs. A batch lists
      at most ten titles and the remaining number. Cancel writes nothing.
      File versions are read before confirmation and kept as the save or
      delete base. Only files directly in roam/ can be deleted, also for
      heading nodes. A changed file is refused and named.
    - **Links become plain text by default,** as in the AI tool, because
      this keeps the readable text without links to notes that no longer
      exist. Leave the links is an explicit choice, matching deletion in
      Emacs, which leaves dead links. Selected notes that both go need no
      link changes between them. Overlapping file and heading selections
      remove each part once. Surviving files are changed once per cleanup.
    - **Visibility:** hand deletion may remove notes hidden from AI. The
      AI adapter retains its visibility checks, change limit, responses
      and log. Hidden linking notes still stay untouched for AI deletion.
    - **One undo step per action:** the existing grouped change log keeps
      removed files, subtrees and backlink changes together. The message
      offers Undo and persists until another action or a swipe, since the
      note itself is gone. The graph's Recent changes also lists hand
      deletes, alongside AI changes. This changes that screen's title
      from Recent AI changes, without changing the saved log format.
    - **No overwrite:** deletion checks the captured hash; undo checks
      the expected after-text and saves over a fresh hash, or recreates a
      deleted file only if its name is free. Newer files stay unchanged
      and are named. Folder identity is checked across asynchronous reads
      and history writes too. The note view ends its quick-edit visit
      before opening deletion, as for its other editing surfaces (#173).
    - Tests use synthetic notes only: both link choices, exact subtree
      removal, undo conflicts, file races, subfolders, folder changes,
      grouped batch undo, graph menus and the note and search actions.
      Flutter analysis, tests and platform builds remain CI-only.

96. **Image prices come only from the live model lists; model advice uses
    price classes** (#169), `lib/ai/ai_models.dart`,
    `lib/ai/model_picker.dart` and `assets/help/models.org`.
    - `ModelInfo.imagePrice` is dollars per output image. Vercel's
      `pricing.image` on image models and
      `pricing.image_dimension_quality_pricing[].cost` supply it;
      size, quality or style choices show the lowest price with "from".
      Operation fees such as web-grounding are not image prices.
      OpenRouter's `pricing.image` and `image_output` do not identify
      their billing unit. Its generic schema calls these per-image
      prices, but the Gemini Flash Image model page gives per-token
      rates. These fields are not treated as output-image prices; the
      picker uses the list's prompt/completion token prices instead.
      Numeric strings are accepted, as the real lists use them;
      malformed, negative and non-finite values give no price.
    - With no image price, the image picker shows token prices as in the
      chat picker, or "price not in the provider's list". No prices are
      guessed or stored in presets. Small per-image prices keep their
      decimals. The optional price order puts per-image prices first,
      then token prices by output price, then unknown prices; ties use
      model IDs. Different units are not compared. The default ID order,
      search, model filters and EU-route restrictions stay as before.
    - "Choosing a model" is linked from AI and Settings, registered in
      the help graph, and dated. It covers questions, agent edits, the
      image paths and EU processing from the provider notes. Suggestions
      name only preset models or models checked in provider documentation,
      with cheap, medium or expensive classes, never numeric prices.
    - Tests use synthetic list answers only, including price units,
      variable prices, missing and bad values, sorting and EU restrictions.
      The real list excerpts belong in the pull request, not test fixtures.
    - Actual chat and image costs remain outside this issue.

97. **Mistral's image link is read from the tool's entry** (#163 follow-up),
    `lib/ai/ai_images.dart`.
    - A real request through the CI (October 2026) showed that
      Mistral's image tool works with `mistral-medium-latest` and
      `mistral-large-latest`. The answer has no `tool_file` chunk: the
      `tool.execution` entry's `info.result` is a JSON text with a
      `url`, and the `message.output` text repeats it as a Markdown
      image. The app read only chunks, found none, and said that the
      tool did not run.
    - The app now reads, in this order: `tool_file` and `image_url`
      chunks, the `url` in `info.result`, a Markdown image link in the
      text.
    - The link points to Azure storage
      (`mistralaiblackforestprod.blob.core.windows.net`) with its own
      access signature, valid for one hour. Only `files.mistral.ai`
      and that storage host over HTTPS are
      downloaded (the exact hosts in `mistralImageHosts`: anyone can
      name a storage account), and the API key goes only to Mistral's
      own hosts. A Markdown link counts with or without `!`.

98. **The language of a note is Org's `#+language:`; the AI writes new
    notes in the language of the note they start from** (#172),
    `lib/ai/note_language.dart`, `lib/edit/set_language.dart`.
    - **The marker:** `#+language: de`, the keyword Org export already
      reads. No property of our own. It goes after `#+title:` in the
      file's keyword lines. A heading node has no language of its own;
      it takes its file's. The first such line counts, as for Org's
      other single-value keywords.
    - **The rule order** for a new note: 1. a language the request asks
      for ("auf Deutsch"); 2. the `#+language:` of the note it starts
      from (the open note, the chat's note, the note of the "Save as
      node" answer); 3. the language most of that note's links and
      backlinks have, when at least 2 have one and one value has more
      than half; 4. "Language of new notes" in AI settings, English by
      default. Rules 2 to 4 are computed in code when the chat starts,
      from the notes the AI may see, and named in the system prompt;
      only rule 1 is left to the model, so no word list is needed.
    - **Where it is written:** `create_node` (optional `language`
      argument for rule 1, else the decided language) and "Save as
      node" (agent mode through `create_node`; review and off mode
      through "New node"). Notes written by hand get no `#+language:`.
    - **Edits keep the language:** the prompts of the chat, the agent
      and "Edit with AI" say not to translate unless asked. An AI edit
      that adds or changes a `#+language:` line is refused, like
      `#+title:` and `#+filetags:` lines. Only `set_language` (agent,
      when asked) and "Set language…" change it.
    - **"Set language…"** in the search selection adds or replaces the
      keyword in the file of each selected note, as one group in the
      change log: one Undo restores all files. Headings change their
      file, and the dialog says so. Notes hidden from AI can be changed
      here; it is my own action.
    - **No global switch** ("all notes in German"): my notes are in
      several languages, and a switch would write new notes in the
      wrong language next to notes in another. The note a new one
      starts from is the better guide; the setting is only the last
      rule.
    - Tests use synthetic notes only.

99. **All platforms build at the same time** (#166),
    `.github/workflows/build.yml`, `tool/apt_cached.sh` and
    `docs/releases.md`.
    - **A `version` job first:** it only writes the version name
      `0.1.<run number>` and the code `<run number>` as job outputs, the
      same values as before (semantic versions since: decision 100).
      `build`, `linux`, `windows` and `macos` need
      only `version`, so the four start together; before, the desktop
      jobs waited for `build` (8 minutes) only to read the version.
      `release` needs all of them and `org-roam`, as before.
    - **The release notes stay in `build`** and travel with the APK in
      its artifact, so the `release` job gets them as before; a job of
      their own would need a Dart setup only for that.
    - **The release key is unchanged:** loaded only in `build`, the job
      that signs the APK, only on `main`, never for pull requests. Every
      action stays pinned to its SHA; the new `actions/cache` too.
    - **The Linux job's 14 minutes were the Ubuntu mirror:** in those
      runs the 30 MB of packages (GTK, CMake, Clang and their
      dependencies) came at about 40 kB/s, 12 minutes; in most runs they
      take 20 to 40 seconds. The packages stay the same, so the release
      is built with the same tools; their .deb files are kept in the
      GitHub Actions cache. The cache key is a hash of the files apt
      would download, with the SHA256 of each from the signed package
      index, so a new package version gives a new key, and the older
      cache still serves the files that did not change.
    - **A cached file is checked before use:** apt does not check a file
      that is already in its download folder (tried: a changed file of
      the right size was installed, and dpkg failed on it). So
      `tool/apt_cached.sh` removes every cached file whose SHA256 is not
      the index's, and apt downloads it again. A pull request's cache is
      kept apart from `main`'s by GitHub; the check covers a bad cache
      anyway.

100. **A merge makes an Android pre-release; a full release is made by
     hand, with a semantic version** (#167), `.github/workflows/build.yml`,
     `tool/release_version.dart`, `linux/packaging/install.sh`,
     `docs/releases.md`, `AGENTS.md`.
     - **Three kinds of build**, chosen in the `version` job: a pull
       request (or another branch) tests and builds Android and the
       desktop apps and publishes nothing, as before; a merge to `main`
       tests, builds the signed APK and publishes it alone as a GitHub
       pre-release; a manual run on `main` with the input `release`
       checked builds all four platforms and publishes them as the latest
       release. Not every merge is worth a release with all platforms,
       but every merge still reaches the phone at once for testing. A
       manual run on `main` without `release` is a pre-release, like a
       merge; `release` on another branch stops the run.
     - **Semantic versions:** a full release is the last full release
       raised by the input `bump` (`patch`, `minor` by default, `major`),
       or the input `version`, which must be higher, else the run stops in
       the `version` job before anything is built. A pre-release is the
       next patch version with `-dev.<run number>` (`0.2.1-dev.412` after
       `0.2.0`), lower than that patch version in semantic versioning's
       order, so the next full release is newer. Tags are `v<version>`.
       The issue's sections 1 and 2 still name the tags `v0.1.<run>`;
       section 4, the version rules, is followed.
     - **The old `v0.1.<run>` releases** count as full releases before
       0.2.0: after them a full release is 0.2.0 (`patch` or `minor`) or
       1.0.0 (`major`), a typed version must be 0.2.0 or higher, and the
       pre-releases are `0.2.0-dev.<run>`. No new version can be 0.1.x, so
       a `v0.1.N` tag is always an old one.
     - **The version code stays the run number**, for both kinds, so every
       build installs as an update over every earlier one.
     - **The list of releases:** `gh release list --exclude-drafts --json
       tagName,isPrerelease,createdAt`, all of them (a limit of 100 would
       lose the last full release behind 100 pre-releases). A full release
       is one not marked as pre-release with a tag `vX.Y.Z`, a pre-release
       one marked as pre-release with a tag `vX.Y.Z-dev.N`; others are left
       out. "Last" means the highest version, not the newest date.
     - **Re-runs keep their version:** only the releases made before the
       `version` job of the run's first attempt started count (read from
       the Actions API, so the job may read `actions`). A re-run then gets
       the version of the first attempt and replaces its own release, as
       before. The run's own creation time would not do: a run that waits
       for another run on `main` would not see that run's release. Before,
       the tag held the run number (`< RUN`); full releases no longer do.
     - **The release notes:** `tool/release_notes.dart` is unchanged; it
       compares changelogs and never reads tags. The `version` job now
       names the previous release: for a full release the last full
       release, so its text lists every change merged since; for a
       pre-release the last release of either kind.
     - **Desktop updates:** GitHub's `releases/latest` is never a draft or
       a pre-release, so `install.sh --update` gets only full releases; it
       also refuses one marked as pre-release or draft, in case. It reads
       `0.2.1-dev.N` from a `VERSION` file and compares in semantic
       versioning's order (`sort -V` alone puts `0.2.1-dev.N` above
       `0.2.1`).
     - **Dart in the `version` job:** `dart-lang/setup-dart`, pinned to
       its SHA, with the Dart of `FLUTTER_VERSION` (3.13.5); only `tool/`
       is checked out. The job takes about half a minute instead of a few
       seconds; the platform jobs still start together after it.
     - **Obtainium** shows the pre-releases only with "Include
       prereleases" turned on; `docs/releases.md` says so, and how to start
       a full release in the GitHub web UI.

101. **Every error message has a copy button; the copied text names the
     app, the request and the provider's answer** (#180),
     `lib/platform/error_text.dart`, `lib/ai/ai_chat.dart`,
     `lib/ai/ai_images.dart`.
     - **One widget:** `ErrorText` shows a message in the error colour,
       selectable, with a copy icon (tooltip "Copy error"). A tap copies the
       text and shows "Copied". Selecting text by hand is awkward on
       Android, so the icon is the main way. Used for the errors under
       "Create image" and "Edit with AI", the chat's error card, and the
       notes of the change set screen.
     - **Snack bars:** an error in a snack bar is shown with
       `showErrorSnackBar`, which adds a "Copy" action. A snack bar with an
       action stays until dismissed in this Flutter version (#170), which
       is right for an error. Messages that only report a result (saved,
       undone, copied) stay as they were.
     - **What is copied:** the message, an empty line, then one line each
       for the app version (`APP_VERSION`), the platform, for AI errors the
       provider, model, API kind and HTTP status (only those that are
       known), and the time in UTC. The provider's answer follows under
       "Answer:". Never copied: an API key, a note's text, or a file path
       that is not part of the message.
     - **The provider's answer:** `AiError` has the fields `provider`,
       `model`, `api` and `answer`. `postJson` fills them for every failed
       request; the image code adds the answer when a provider answers
       without an image. The answer is cleaned first and cut to 2000
       characters after, so a key cannot survive by being cut in two.
     - **Redaction:** `redactSecrets` removes `Bearer …` values, `sk-…`
       keys, `"api_key": "…"` and similar JSON members, `x-key:`,
       `x-api-key:` and `authorization:` headers, `?key=…` parameters,
       `AIza…` keys, the API key of the request itself, and any other run of
       40 or more letters and digits that has both. The copied message
       goes through it too. It errs on the side of removing too much.
     - **Not done:** the other snack bars (for example "Opening …",
       conflict copies, the language report) are not errors of a kind that
       needs pasting. The pull request lists the places that were changed.

102. **Mistral images: a clear error when no image came, and one retry**
     (#181), `lib/ai/ai_images.dart`. *Replaces the Markdown part of
     decision 97.* With a long prompt full of data and source links (an
     infographic about interest rates), Mistral's agent answered with text
     and a Markdown link to the source (`www.ecb.eu`). Decision 97 took the
     first Markdown link when none was on Mistral's hosts, so the app said
     "Mistral sent an image link to www.ecb.eu, which the app does not
     download", which was misleading.
     - **A required tool call is not possible.** Checked with the real API
       through a temporary CI workflow (October 2026): `POST /v1/agents`
       with `completion_args.tool_choice` takes only `auto`, `none` or
       `required` (`any` and an object naming the tool are refused), and
       `required` is refused for an agent with a built-in tool ("Can't
       create an agent with 'tool_choice' set to 'required' and using built
       in connectors"). `PATCH /v1/agents/<id>` accepts `required`, but a
       conversation with that agent then fails ("An invalid response was
       received from the upstream server"). A conversation with an agent
       may not contain `completion_args`. So the agent keeps `auto`.
     - **Clearer instructions:** the agent is told: "Use the image
       generation tool to make the image the user describes. Do this also
       when the request contains data, sources or links. Do not answer
       with text or links instead of an image." In the check, this agent
       called the tool once for each prompt, short or long. Stronger words
       ("Always call the image generation tool exactly once ...", "Never
       answer with text only") made the agent call the tool about twenty
       times in one answer, until Mistral's rate limit stopped it; they are
       not used.
     - **Agents kept from before are made again once:** `imageAgents` keeps
       `v2:<agent ID>` (`mistralAgentVersion`). A kept value without the
       current version is an agent with the old instructions: the app
       makes a new agent and keeps it. Mistral's `PATCH /v1/agents/<id>`
       would update the old agent (it worked in the check), but the app's
       requests to providers go through `HttpPost`, which sends only POST;
       a new agent needs no new kind of request. The old agent stays
       unused in the Mistral account ("Roam Graph images").
     - **Markdown links:** only a link on `mistralImageHosts` counts as an
       image. A link to another host in the text, such as a source, is not
       an image link and is not refused as one.
     - **One retry:** when the answer has no `tool_file` or `image_url`
       chunk, no `url` in a `tool.execution` entry and no Markdown link on
       an allowed host, the app asks once more: "Use the image generation
       tool now." The conversation was started with `store: false`, and
       Mistral cannot continue such a conversation
       (`POST /v1/conversations/<id>` answers 404), so the app starts a new
       one, again with `store: false`, whose `inputs` are the conversation
       so far: the prompt (`message.input`, role `user`), Mistral's text
       (`message.output`, role `assistant`, left out when there was none)
       and the retry request. In the check, Mistral took this, used the
       earlier entries, and ran the tool.
     - **No image after the retry:** "Mistral did not make an image. Its
       answer begins: "…"", with the start of the text, its links cut out
       (a Markdown link becomes its label, another link "(link)"), so no
       host is named; then "Try again, or describe only the picture,
       without data or links." When there is no text, or the text only
       repeats the prompt, the message says so and gives the model advice
       as before.

103. **"Infographics with:": infographics through their own image model,
     with the data and the source in the note** (#183),
     `lib/ai/ai_settings.dart`, `lib/ai/agent_tools.dart`,
     `lib/edit/image_screen.dart`. Image models differ most in how they set
     text: GPT Image and Gemini Image write labels and numbers correctly,
     FLUX (Mistral's image tool) often does not, but is a good, EU choice
     for illustrations. One setting for every image forced one choice.
     - **A second setting:** `AiSettings.infographicProvider`, a preset ID
       from `imageProviders`; empty (the default, and settings saved before
       #183) is "Same as "Images with:"". Each provider keeps its own
       `infographicModel` and `infographicApi` next to `imageModel` and
       `imageApi`, so the same provider can draw illustrations with one
       model and infographics with another; a provider without a saved
       infographic model gets the preset's image model. Key and "EU only"
       are the provider's, shared by both settings; when the provider of
       "Infographics with:" is already shown above, the screen says the key
       is set there instead of showing a second key field.
     - **Routing:** `imagePreset(settings, kind)` and
       `imageConfig(settings, keys, kind:)`; `ImageKind.illustration` is
       the default, so every earlier caller is unchanged. In the chat,
       `ImageMaker.infographics` is the second `ImageModel`; null when
       "Infographics with:" is empty or makes no images, and then
       infographics use the illustration model.
       `create_image` is offered when either model can draw; when only
       "Infographics with:" can (for example, the chat is Anthropic and
       "Images with:" is "Same as the chat"), `ImageMaker.noIllustrations`
       says why, and an illustration is refused with that reason.
     - **`create_image` gets `kind`** (`illustration`, the default, or
       `infographic`) and, for an infographic, `data` (`columns`, `rows`,
       `source` with `name` and `url`, `retrieved` as `YYYY-MM-DD`). The
       description names both models and asks for a layout brief without
       links or running text. An infographic prompt with `http`, `https`
       or `www.` is refused, the link belongs in `data.source.url`
       (`https://`, `http://` or `id:<ID>` of a note the AI may see).
       Table cells are one line, `|` becomes `/`; at most 12 columns and
       60 rows.
     - **The data in the note:** below the image link, after one empty
       line, an Org table aligned as Org aligns it, then
       `Source: [[url][name]], retrieved <date>`. It is part of the same
       block as the image, so a replacing image replaces the table too, and
       "Undo all changes of this message" takes it out with the image.
     - **The check:** the tool result asks the chat model to compare every
       number and label with `data`, and, if one is wrong, to make the
       image once more with a corrected brief (it replaces the first). The
       limit "Most images the agent may make for one message" still
       counts; with the default of 1 the result says the limit is reached
       and asks for a report of what is wrong. A third infographic for the
       same note in one message is refused. The app itself does not read
       the picture: only the chat model sees it (#129).
     - **"Create image"** has a segmented choice "Illustration" /
       "Infographic" above "Make image"; the line below names the provider,
       model and region of the chosen setting. The manual screen writes no
       table: it has no data.
     - **Not here:** exact charts drawn by the app from the data: see
       decision 104.

104. **`create_chart`: exact charts drawn by the app from data** (#184),
     `lib/ai/chart.dart`, `lib/ai/agent_tools.dart`,
     `lib/ai/chat_screen.dart`. An image model can paint a wrong number,
     even an infographic model (decision 103). For data such as interest
     rates, prices or time series the app now draws the chart itself, so
     every value is the one the AI gave.
     - **Drawing:** `dart:ui` directly (`PictureRecorder`, `Canvas`,
       `TextPainter`), no chart package. It needs no visible widget tree,
       adds no dependency to keep up to date, and a line, bar or area chart
       with a title, axis labels, a legend, marks and a footer is a few
       hundred lines. The picture is 1600x1000 pixels, a PNG, on white;
       the series use the theme's colours, then a fixed list.
     - **The arguments:** `id`, `type` (`line`, `bar`, `area`), `title`,
       `x_label`, `y_label`, `series` (`{name, points: [{x, y}]}`, at most
       6 series and 60 points), `source` (`name`, `url`), `retrieved`,
       `caption`, and `marks` (`{x, label}`, at most 8). `x` is a date
       (`YYYY-MM-DD` or `YYYY-MM`) or a category, never both; `y` must be a
       JSON number. A text `y`, no points, a mixed `x`, a repeated `x` in
       one series, a bad source link or date are refused with a message the
       AI can act on, and nothing is written or counted.
     - **The axes:** bars and areas start at zero; a line fits its values.
       Ticks are 1, 2 or 5 times a power of ten. Dates on a line or area
       sit by time; on bars and for categories, evenly. A missing value in
       one series breaks its line.
     - **In the note:** the same form as `create_image`: `#+caption:`,
       `[[file:…]]` in the image folder, one empty line, then the data as
       an Org table and `Source: [[url][name]], retrieved <date>`, built
       by the code of decision 103 (`InfographicData`). A second chart for
       the same note in one message replaces the first. It is one change
       in the list of the message, so "Undo all" takes it out; the file
       stays.
     - **When it is offered:** in agent mode, where the app can write files
       into the image folder. It needs no image model and no key. The limit
       per message is "Most images the agent may make for one message".
     - **The check:** the PNG goes back to the chat model like a made
       image; the result asks it to compare title, labels, units and marks
       with its data.
     - **Choice of tool:** `create_chart` for exact data, `create_image`
       with kind "infographic" for a designed picture.

## 105. Live image tests with real keys (#168)

- **Decision:** a separate workflow, `live-images.yml`, calls the app's real
  image code (`makeImage`) against Mistral, the Vercel Images API, Vercel
  chat and OpenRouter, with real keys from the repository secrets
  `MISTRAL_API_KEY`, `VERCEL_AI_GATEWAY_API_KEY` and `OPENROUTER_API_KEY`.
  The tests are in `test/live/`, tagged `live`, and the normal test step
  runs `flutter test --exclude-tags live`, so a pull request never needs a
  key or costs money.
- **Cases:** Mistral with a short prompt and with the long infographic
  prompt; Vercel Images API with the cheapest image model in Vercel's own
  model list (chosen at run time, so a price change is followed); Vercel
  chat and OpenRouter with `google/gemini-2.5-flash-image`.
- **When it runs:** every Monday at 06:00 UTC, by hand, and at a full
  release when `lib/ai/ai_images.dart`, `lib/ai/ai_providers.dart` or
  `test/live/` changed since the last full release. At a full release a
  failure only warns: the release goes on and its notes start with the
  failed cases. A weekly or manual run that fails opens the issue "Live
  image test failed", or adds a comment to it if it is open.
- **Result:** each case writes a notice or an error annotation on the
  run. Keys are masked in all output.

## 106. One list of recommended models (#190)

- **Decision:** `lib/ai/model_advice.dart` is the one list of recommended
  models. For each provider preset it gives the model ID, the purposes
  (`chat`, `agent`, `illustration`, `infographic`), a price class (cheap,
  medium, expensive) and one line of why. The model picker, the help page
  and a weekly check all read from it.
- **Picker:** a recommended model has a label ("Recommended: chat, agent ·
  medium · why"), is listed first, and the chip "Recommended" shows only
  those. For OpenRouter the chip "Calls tools" and an order by price are
  added to the chat list; the image list had the order already.
- **Help page:** `assets/help/models.org` starts with "Quick start: three
  setups" (cheap, EU, best quality). It stays a hand-written page; a test
  checks that every model ID in `~…~` on the page is in the list, and the
  other way round. No generator, so the page keeps its explanations.
- **OpenRouter preset:** default model `deepseek/deepseek-v4-pro` (cheap,
  lists tools, the model the Vercel preset has used for tool calls),
  strong model `anthropic/claude-sonnet-5.5`, image model
  `google/gemini-2.5-flash-image` through the Images API. OpenRouter does
  not list `openai/gpt-image-2` (checked 2026-10-27), so it is not
  recommended there.
- **Weekly check:** `live-advice.yml` fetches the model lists of Mistral,
  Vercel and OpenRouter and checks that every recommended ID is listed. It
  makes no paid request. A missing model opens or updates the issue
  "Recommended model missing". The other presets have no check: their
  lists need keys the repository does not have.
- **Mistral has no infographic model:** its image tool does not set text
  well, so the list has none for that purpose.

## 107. Help pages: a task index and linkable sections (#192)

The help starts with a "How do I …?" list. Each task links to a heading
with its own ID (`roam-graph-help-…`, never a UUID), so headings of the
help pages are help nodes too, as headings with an ID are in my notes.
- **One fact in one place:** steps that several pages need, such as
  deleting a note, are written once and linked from the others.
- **`ai.org` is split** into `ai.org` (chat and agent), `images.org` and
  `ai-privacy.org`; `install.org` and `desktop.org` are new. The IDs of
  the old pages stay. The help screen lists them in `helpFiles`; nothing
  else in its code changed.
- **A test** reads every `[[id:…]]` link in `assets/help/*.org` and checks
  that its ID exists, and that the start page links to every page.

## 108. Settings: a short main page with categories (#189)

The Settings page was one long flat list. It is now a short main page; the
rest is one level down.
- **Order:** "AI" (opens the AI settings page, unchanged; its subtitle is
  the chat provider and model), "View" (opens a new page; its subtitle is
  the theme and the graph layout at start), then the heading "Note files"
  with "Folder for new images" and, on the desktop only, "Emacs command".
- **"View" holds** Theme, Sections when a note opens, Graph layout at
  start and Graph width on the tablet, with the same texts, keys and
  saved values. No migration.
- **"Note files" has no page of its own** because it has only two rows; a
  page for two rows would add a tap and show nothing more. It gets one if
  a third setting for note files comes.
- **Step 2 is separate:** splitting the AI settings page into sub-pages
  (Chat, Images, Web access, Agent and limits, Privacy) is a later issue.

## 109. AI settings: six sub-pages, one draft, one Save (#194)

The AI settings page was one long form. It is now a short list of six rows;
each opens a sub-page and shows its current choice under the name.
- **The rows, in this order:** "Chat" (provider, key, base URL, default and
  strong model, "EU only"), "Images" ("Images with:" and "Infographics
  with:", each with provider, key where it differs, and model), "Agent and
  limits" (edit mode and the five limits), "Web access" (the switch and the
  most web searches), "Notes" (language of new notes) and "Privacy"
  ("Hidden from AI: tags").
- **Saving: one draft for the whole AI area (option b).** The sub-pages
  edit the draft of the AI page; the check mark of the AI page saves all of
  it in one write, as before. While the draft differs from what is saved,
  the AI page shows "Unsaved changes". Going back from the AI page with
  unsaved changes asks "Discard changes?" ("Keep editing" or "Discard").
  Going back from a sub-page to the AI page never asks.
- **Why not a Save for each sub-page (option a):** the pages share
  drafts. A provider is the chat provider on "Chat" and an image provider
  on "Images", with one key and one set of models; the text under "Images"
  names the chat's provider, and a changed chat provider changes it. With a
  Save for each page, a key or a model typed on one page could be saved or
  lost by another page, and the first save would have to know the other
  page's half-finished edits. One draft has no such case, and the saved
  file and the secure storage are written exactly as before (decision 45:
  a key is stored only on Save).
- **Unchanged:** all saved values, their names and storage (no migration),
  all field keys and texts, the model picker, the badges and the copy
  button on errors. The image model of the chat's provider is now on
  "Images", where "Images with: Same as the chat" uses it; "Reset to the
  defaults" stays on "Chat" and also resets the image models.
- **Help:** `assets/help/settings.org` lists the six pages, and the pages
  that name an AI setting say where it is now, for example "AI → Images →
  Infographics with:".

## 110. The app opens the graph at once (#196)

The start page showed the scan result and a "Show graph" button that had
to be tapped at every start. The graph is what the app is for, so it opens
at once.
- **One screen, not a pushed one:** `FolderScreen` stays the owner of the
  scan, the writer and the graph notifier, and shows the graph in its own
  place once the scan ends in `indexed`. It is not a route above the start
  page, so Back in the graph closes the app, and a state without a graph
  (access lost, no `roam/`, failed scan) shows the start page again at once.
- **A scan over an open graph keeps the graph on show.** While it runs, the
  screen remembers the last state that was not "loading"; only a first scan
  shows the spinner page.
- **"Folder and index"** is a modal bottom sheet from "More" with exactly the
  old indexed start page: counts, the three lists, the folder name and the
  three buttons. It follows the scan, shows progress while one runs, and
  closes if the folder can no longer be shown.
- **A warning icon** (`Icons.warning_amber`, tooltip "Problems in the
  folder: N") is in the app bar while skipped files, unreadable files and
  conflict copies add up to more than 0. It opens the same sheet.
- **The graph gets `FolderControls`** (the problem count and "open the
  sheet"). Without it (as in graph tests), the menu item and the icon are
  not shown.
- **Shared widgets** for the counts and the lists are in
  `lib/folder/folder_report.dart`; the start page uses the conflict list.

## 111. AI chats: a list, kept on the device, working in parallel (#201)

The chat lived in the chat screen: Back or "New chat" threw it away, and a
request under way had nowhere to deliver its answer. Chats now belong to a
store that lives as long as the app.
- **Where chats live:** `ChatStore` (`lib/ai/chat_store.dart`) is provided
  above the navigator, like the AI settings. A `Chat` holds the session,
  the transcript, the proposals and the agent's changes of one chat. The
  screen only shows a chat and sends to it, so closing the screen does not
  stop a request; the chat screen shows the chat again when it is opened.
  A chat without a message is not in the list and not saved.
- **Where chats are saved:** one JSON file per chat in `chats/` in the
  app's private support folder (path_provider), never in the org folder
  and not synced. The owner confirmed this. A file holds the title (if
  renamed), the times, provider and model, the start note's ID and title,
  the usage and the transcript. It never holds the API key (the store never
  sees it), and an image the model saw is saved as a line
  ("[image: image/png, not kept in the chat]"), not as bytes. Files are
  written next to the file and renamed, so a crash leaves no half file.
- **Damaged files:** a file that is not a chat is skipped, counted, and
  named in the list. It is left where it is.
- **Continuing:** a chat read from its file gets a new session with the
  saved transcript and its saved provider and model; the whole transcript
  is sent with the next message, as before. What is not saved: the AI's
  edit proposals, change sets and the agent's "Undo all" cards of an old
  chat (they refer to notes that may have changed). The agent's changes
  stay in "Recent AI changes".
- **The list:** "Ask AI" opens it. A note's AI menu also starts a new chat
  with that note. Rows show the title (first message cut to one line, or a
  name from "Rename"), the start note, provider and model, and the last
  use. A spinner means the chat works, a dot means a new answer came while
  the chat was not open, "Waiting" means it waits for a place. Swipe or
  "Delete" removes a chat and its file; "Undo" writes it back.
- **Parallel chats:** several chats may send at once; one chat sends one
  message at a time. "Most chats working at the same time" (AI → Agent and
  limits, default 3) limits it; a further send waits in order, shows its
  message and "Waiting", and starts when a place is free. The screen-on
  hold (#131) is a count, so it holds while any chat works.
- **Agent writes** are unchanged: each chat has its own agent writer, and
  every write goes through the edit history and its hash check. A chat that
  wrote from an old read gets the "changed since it was read" error, and
  nothing is lost (tested with two chats on one note).
- **Clean-up:** "Keep chats for" (AI → Privacy): 30 days, 90 days (default),
  1 year or always. Chats not used for that long are deleted when the app
  starts. The long-chat line appears above about 100,000 characters.
- **Save chat as note:** the chat menu opens "New node" (the existing
  capture, so the owner reviews it and it is written like any new node)
  with the title, the tag `chat` and each question and answer as a heading.
  Lines of an answer that would be headings are quoted with a comma.
- **Not here:** running while Android has paused the app (a foreground
  service and a notification) is #202. Org files of chats in a synced
  folder are not made.

## 112. Model for this chat (#203)

A chat could switch between the default and the strong model; any other
model needed a change in AI settings, which applies to every chat.
- **The choice:** the chat menu has "Model for this chat". It opens the
  model picker of the chat's provider (badges, filters and prices as in the
  settings). The chosen model is used for the next messages and saved in
  the chat file (`model`). The AI settings are not changed. "Use the
  default model" in the same menu returns to the settings' default model.
  The default/strong switch works as before.
- **Provider:** a chat keeps its provider, because tool calls and message
  formats differ between the APIs. Another provider is a new chat.
- **The line in the transcript:** when a message goes to another model than
  the last message did, the chat adds the line "Model changed to
  <provider>/<model>" before it. It is shown and saved with the chat (entry
  type `model`), is never sent to a provider, and does not count as a
  message. A chat file records the model of the last message
  (`lastSentModel`); a file without it takes `model`.
- **"EU only":** the picker is the one of the settings, so a model without
  an EU route is listed as "no EU route" and cannot be picked.
- **Images:** image and infographic models stay global in AI settings.

## 113. AI chats in the background: a foreground service and notifications (#202)

A request usually went on while the app was in the background, but Android
could pause or end the app, and the answer was lost. Nothing told me when
an answer had come.
- **A small Kotlin service, no plugin.** `ChatWorkService` (in
  `android/app/src/main/kotlin/`) is a foreground service that does no work
  itself: the requests still run in Dart. The notifications are made with
  Android's own `NotificationManager`. Both are reached over one method
  channel (`roam_graph/chats`), like the share and screen channels. Why not
  `flutter_foreground_task` and `flutter_local_notifications`: the app needs
  one service and two kinds of notification; a plugin pair adds two
  dependencies with their own Gradle, compileSdk and desugaring
  requirements, which cannot be tried in the cloud sessions (Flutter runs
  only in CI), and `flutter_foreground_task` runs its own isolate that the
  app does not need. About 150 lines of Kotlin are easier to check.
- **Dart side:** two small interfaces in `lib/platform/chat_background.dart`,
  `BackgroundService` and `AnswerNotifier`. The Android classes call the
  channel; the desktop and the tests use classes that do nothing, or fakes.
  `ChatStore` is the only caller.
- **When the service runs:** while at least one chat works (the number the
  store already counts for "Most chats working at the same time"; a chat
  that waits for a place does not count). The ongoing, low-priority
  notification says "AI is working on N chats"; a tap opens the chat list.
  The service stops when the last chat is done, failed or deleted. If
  Android refuses to start it, the chat goes on as before.
- **Service type `dataSync`** (network transfer), with the permissions
  `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_DATA_SYNC`. `specialUse` was
  not chosen: it is for work that no other type covers, and needs a declared
  reason; `dataSync` covers network transfer. Android 15 stops a `dataSync` service after six hours in 24 hours;
  the service then stops itself in `onTimeout`, and the chat is as it was
  before this change.
- **The notification about an answer:** when an answer arrives in a chat that
  is not on screen, or the app is in the background even with the chat
  open: "Answer in '<title>'" with the first line of the answer. A failed
  request: "Failed in '<title>'" with the first line of the error. One
  notification for each chat, a new one replaces the old. A tap opens that
  chat: the activity keeps the chat ID, the Dart side takes it once, and
  the graph screen opens the chat list above the current page, which opens
  the chat (a chat list on screen opens it itself). A deleted chat gives no
  notification.
- **The permission:** Android 13 and later need `POST_NOTIFICATIONS`. The app
  asks at the first send of a run of the app while it is missing, and does
  not wait for the answer. If it is refused, chats work without
  notifications, and AI → Agent and limits says so. Android stops showing
  the question after repeated refusals; then the line tells me to allow it
  in Android's settings.
- **The setting** "Notify when an answer is ready" (AI → Agent and limits,
  on by default) switches the notifications about answers. The ongoing
  notification of the service stays, because Android requires it.
- **Earlier wording:** decision 45 and the manifest said that nothing runs in
  the background. This is still true for what the app sends: a request goes
  out only when I send a message. The service only keeps the app alive
  until that request ends.
- **Desktop:** no service and no notification (a desktop notification needs
  a plugin for each system; not worth it now).

## 114. Share a picture or a note: copies in the cache and a FileProvider (#209)

A picture or a note could not leave the app except as text for an AI app.
- **Copies, not the folder.** The app reads the file through the folder
  access, as it does to show it, and writes a copy into its cache folder
  `share/` (`copyToShareCache`). `MainActivity.kt` gives that copy a content
  URI from a `FileProvider` (authority `<applicationId>.share`, only the
  cache folder `share/` in `share_paths.xml`) and starts Android's share
  menu with `ACTION_SEND` (one file) or `ACTION_SEND_MULTIPLE`, with
  `EXTRA_STREAM`, `EXTRA_TEXT` and `FLAG_GRANT_READ_URI_PERMISSION`. The
  other app can read this one copy only, never the notes folder, and the
  app asks for no new permission. `ShareFiles.kt` refuses a path that is not
  a file inside `cacheDir/share/`.
- **Clean-up.** The Dart side deletes the whole `share/` folder when the app
  starts. A copy lives at most until the next start.
- **No new plugin.** `share_plus` would do the same, but it adds a plugin
  with its own Gradle and compileSdk requirements, which cannot be tried in
  the cloud sessions (Flutter runs only in CI). About 70 lines of Kotlin on
  the existing `roam_graph/share` channel are easier to check. The
  `FileProvider` class comes from `androidx.core`, which Flutter's own
  libraries already bring.
- **A picture:** the image file itself (an SVG as the SVG file) with its
  `#+caption:` as the text; for an infographic or a chart (#183, #184) with a
  data table and a source line below it, the text also has "Source: <name>,
  retrieved <date>" (the link shown by its description). Long press on an
  image in a note: "Open" or "Share"; a share icon in the picture's own page.
- **A note** ("Share note…" in the ⋮ menu; in the bar's "More" when the note
  cannot be edited): a dialog with three choices, "As text" first.
  - *As text:* the title, then the Org text without property drawers, `:ID:`
    lines, Org comments, `#+` keywords and lines that are only an image link.
    A `#+caption:` stays, as its text. Links show their description, or their
    target when they have none. Headings, lists and tables stay as they are.
    A heading node gives its subtree only, without its heading line (the
    title says it).
  - *As text with images:* the same text and the image files of the note
    (links without a description, each file once). Images that cannot be read
    are named and left out. With no image, only the text goes.
  - *As Org file:* the note's `.org` text (a heading node: its subtree) as
    `<title>.org`, MIME type `text/plain`, because few apps know `text/org`.
- **Hidden from AI does not block it:** sharing is the user's own action.
- **Desktop:** "As text" goes to the clipboard and says "Copied" (as "Share
  with AI" does). A picture or a file is saved: the platform's save dialog
  for one file, a folder dialog for several; if the system has no dialog, the
  paths of copies in the cache folder go to the clipboard. The text of a
  share with files goes to the clipboard too.
- **Not done:** the app is no share target for pictures (decision 34 has
  the share target for text only); sharing several notes at once.

## 115. Links to a heading open the note at that heading, unfolded (#211)

`[[id:<id>::*Heading]]` opened the note at the top: the app kept the ID and
dropped the search option. Org goes to the heading.
- **Which options are read:** `*Heading` (a title), `#custom-id` (a
  `:CUSTOM_ID:`) and plain text (a title), after `::` of an `id:` link or of
  a `file:` link to a note of the index. `/regexp/`, a line number and
  `(coderef)` open the note at the top, with no message. The first matching
  heading in the file wins, as in Org.
- **How a title matches:** without the TODO keyword, the priority, the tags
  and statistics cookies (`[2/3]`, `[40%]`), runs of white space as one
  space, upper and lower case alike. The search is inside the node the ID
  opens (`findHeading` in `lib/node_view/heading_link.dart`).
- **Folding** (`headingFolding`): the target gets `subtree`, so its text and
  everything under it show. A heading above it that is folded gets
  `contents`: its own text stays hidden, its sub-headings show as one line
  each (Org's "show context"). A heading above it that already shows its
  sub-headings keeps its state, and nothing else changes. `children` is not
  used for the path, because in `org_flutter` it shows the heading's own
  text too.
- **Scrolling:** after the first frame the section is scrolled to the top
  (`Scrollable.ensureVisible`, alignment 0) and its heading line is marked
  with a mark that fades out in 1.5 seconds. `org_flutter`'s own
  `OrgLocator` jump is not used: it opens the target only to `children`,
  centres it, and matches headings by its own rules.
- **Not found:** the note opens at the top, with the message `The heading
  "Caveats" is no longer in this note.`
- **Same note:** `[[*Heading]]` and `[[#custom-id]]` inside the shown note
  go to the heading in place. A heading with its own `:ID:` still opens as
  its own node. A link that `org_flutter` does not resolve is searched with
  the same rules, and gives the message when nothing matches.
- **`file:` links:** the path is resolved against the folder of the linking
  note. If it is a file node of the index, that note opens (then the
  heading). An absolute path, a path that leaves `roam/`, and any file not in
  the index keep the old message.
- **Two panes:** the side pane gets the heading through
  `NodeScreen.heading` (a new object for each link, so the same link twice
  goes there twice). Search results and the other callers of `onOpenNode`
  are unchanged.

## 116. Subscripts and superscripts: only with braces by default (#213)

The note view drew the text after every `_` or `^` small, so
`real_time_streaming` showed as "real" and a small "time_streaming". Emacs
shows it as typed (`org-pretty-entities` is off).
- **The setting:** Settings → View → "Subscripts and superscripts" has three
  values, stored as `scripts` in the View settings: `braces` (default; Org's
  `^:{}`), `never` (`^:nil`) and `always` (`^:t`, how `org_parser` reads a
  note). A settings file without the key gets `braces`.
- **The note wins:** a `#+OPTIONS:` line of the file with a `^:` item of `t`,
  `nil` or `{}` chooses the mode for that note, also for a heading node, as
  Org's export does. The last such item wins; other items and other values
  are ignored (`scriptModeOf` in `lib/node_view/scripts.dart`).
- **How:** the parsed document is changed, in the same place as
  `withDisplayFormulas` (`withScripts`). Each `OrgSubscript` or
  `OrgSuperscript` that the mode does not allow becomes plain text with its
  own markup, so `_`, `^` and braces show as written and the file text is
  not touched. With `braces`, a script stays when its markup starts with
  `_{` or `^{`. LaTeX fragments, verbatim and code are other nodes and are
  not changed.

## 117. Saved chats from a note and from the chat (#215)

Saved chats (#201) were only reachable from the graph's *More* → *Ask AI*;
a note's *Ask AI* opened a new chat with the list hidden behind it.
- **A note's AI menu:** *New chat about this note* does what *Ask AI* did:
  the chat list opens with a new chat above it, started from the note.
  *Chats* opens the list only. Both pass `aboutStartNode` to
  `ChatListScreen`, so the list below the new chat also has the section.
- **The section:** with `aboutStartNode`, the chats whose
  `Chat.startNodeId` is the note's ID come first under "About this note",
  the others under "All chats"; each group keeps the store's order (last
  used first). Without such a chat there are no headings, and "All chats"
  is left out when every chat is about the note. The graph's *Ask AI*
  does not set it: the graph's centre is not a note I chose.
- **The chat's "Chats" button:** `ChatListScreen` opens a chat with
  `listBelow: true`, and the button then pops back to that list. Without
  the list below, it replaces the chat screen with a list (same store,
  `ChatListScreen.store`), so chat and list do not stack up. In both cases
  the chat screen closes and a request under way goes on in the store, as
  with Back.

## 118. "Open in another app…" instead of "Open in Orgro" on Android (#218)

The app shows and edits notes itself now, so Orgro is no longer the main
way to read a note. A way out to another app is still useful: for Org the
app does not show (for example encrypted sections), to see the raw file in
an independent app, and as a fallback if the app shows a note wrongly.
Decisions 6, 28 and the others that name Orgro stay as history.
- **The chooser:** `openElsewhere` in `FolderAccess.kt` sends
  `ACTION_VIEW` for the file with `FLAG_GRANT_READ_URI_PERMISSION` through
  `Intent.createChooser`, not to one package; `orgroPackage` and the
  Orgro-only path are gone. The chooser starts even when no app takes the
  file, so the apps are looked up first with `queryIntentActivities` and
  `MATCH_DEFAULT_ONLY` (only apps an implicit intent can start); the
  manifest's `<queries>` lists `ACTION_VIEW` for `content:` and any MIME
  type, so apps for whatever type the provider reports are visible.
- **The MIME type:** the content resolver's, else `text/x-org`; if no app
  takes that, `text/plain`, so plain text editors are offered too.
  `application/octet-stream`, which providers often report for an unknown
  extension such as .org, counts as unknown. No app at all: "No app on this
  phone opens Org files."
- **Read access only:** the other app could write the file through a write
  grant, but such a write would skip the checks of the app's own safe save
  (#35). The help says that edits in the other app need that app's own
  access to the folder.
- **A heading node:** the other app opens the file at the top, and the
  message says so in general words: "Other apps open the file at the top."
- **Names:** `openInOrgro` became `openElsewhere`; `noteAppName` is
  "another app" on Android and "Emacs" on the desktop, and the entry
  `openElsewhereLabel` is "Open in another app…" (the chooser follows) or
  "Open in Emacs", which is unchanged.

## 119. Filled paragraphs shown with their lines joined (#219)

Paragraphs filled in Emacs (`M-q`, `auto-fill-mode`) showed their line
breaks, so on a phone the text was ragged. Org reads a single line break
inside a paragraph as a space; Emacs shows it only because the buffer is
the source.
- **The setting:** Settings → View → "Join lines of a paragraph", stored as
  `joinLines` in the View settings, on by default. A settings file without
  the key, or with a value that is not `true` or `false`, gets on. Off
  shows the lines as written, as before.
- **Not `org_flutter`'s `reflowText`:** it joins the lines only in the text
  drawn, so the search, which opens sections and folds them for "Only
  matching sections" on the parsed text, would not find a match across a
  line break; it also joins a line ending with `\\`, and it changes how
  headings with tags are laid out. So the app changes the parsed document
  shown, in the same place as `withDisplayFormulas` and `withScripts`
  (`withJoinedLines` in `lib/node_view/join_lines.dart`): the search, its
  marks and "Next match" then see the joined text.
- **What is joined:** the text of paragraphs (also in quote blocks), of list
  items (each item on its own, its lines joined) and of footnote
  definitions, also inside emphasis and link descriptions. A line break
  with the spaces and tabs around it becomes one space.
- **What is kept, as in Org:** an empty line (a new paragraph), a line
  ending with `\\` (the `\\` still shows), a line break before or after an
  element inside a list item (a list in an item), and everything that is
  no paragraph: source, example and verse blocks, tables, fixed-width
  lines, drawers, keywords and LaTeX environments.
- **Quick edits:** the document keeps its sections and list items in the
  same order, and the quick edits find the node by its place, so a ticked
  checkbox or a new TODO state still changes the right line of the file.
  The file's text is never changed by the setting.

## 120. Bring text in: shared files, chats, and the desktop (#220)

Until now the app took only plain text shared on Android. Text in files
(from a file manager, from Markor, from an AI app that shares a `.md`)
could not come in, shared text could only become a note, and on the
desktop no text could come in at all.
- **One way in:** every source gives a `Share` (`lib/capture/share_inbox.dart`):
  `SharedText` or `SharedFiles`, a list of `IncomingFile` (name, MIME type,
  bytes or the error). `readTextFiles` (`lib/capture/text_files.dart`)
  checks and decodes the files for Android and the desktop alike, so the
  limits and the messages are the same everywhere.
- **Which files:** names ending in `.txt`, `.md`, `.markdown` or `.org`, or
  one of the MIME types `text/plain`, `text/markdown`, `text/x-markdown`,
  `text/org` and `text/x-org` (not every `text/*`: CSV, HTML or code files
  are not notes). Many apps send Org and Markdown files as
  `application/octet-stream`, so the name decides for those; a binary file
  with a text name would show as odd text, and nothing is written before
  Save. At most 20 files and 1 MB per file, so a mistaken share of a folder
  or a large export does not fill the capture screen; the others are named
  in a message, with the reason.
- **Text encoding:** UTF-8 first; a file that is not valid UTF-8 is read as
  Latin-1, which never fails, with a note that names the file. Guessing
  other encodings is not worth it for notes.
- **Android:** the intent filters take `SEND` and `SEND_MULTIPLE` with
  `text/plain`, `text/markdown`, `text/x-markdown`, `text/org`,
  `text/x-org` and `application/octet-stream`. `MainActivity` keeps the
  `EXTRA_STREAM` URIs of the intent and reads them only when Dart asks
  (`takeShare`), on a background thread, through the `ContentResolver`: the
  name and size from `OpenableColumns`, then at most 1 MB and one byte, so
  a large file is refused without reading it whole. The URIs are read
  while the activity still has the sender's read grant. Only `content://`
  URIs are taken: a `file://` URI would be opened with the app's own
  rights, so a sender could make it read the app's private files.
- **The title of one file:** a title line first (`#+title:`, an Org
  heading, a Markdown heading), otherwise the file name without its ending:
  a file is usually named for what is in it. The `:ID:`s of a shared Org
  file are taken out of the proposed text, because the new note gets its
  own ID and a copy of an ID would make two nodes with the same ID.
- **Several files:** "One note per file" (one capture after the other) or
  "One note" (each file under a heading with its name, headings one level
  deeper), because both are common and the app cannot know which is meant.
- **Import as it is (one `.org` file):** for an Org file made elsewhere,
  such as an exported note. It is copied unchanged under its own name in
  `roam/`, through the same `NoteWriter.create` as a new node, which never
  replaces a file. Only a file without a top `:ID:` gets one, so org-roam
  takes it as a node; an ID that is already there stays, because links may
  point to it.
- **Into a chat:** "Ask AI" and "Add to a chat…" put the text into the
  message field (`initialInput` of `ChatScreen`) as a quoted block that
  starts with `Shared text:`, and never send it: the reason to share it to
  a chat is to ask something about it, and the question is written first.
- **The desktop:** drops on the window, "New note from clipboard"
  (Ctrl+Shift+V, Cmd+Shift+V on macOS; Ctrl+V stays the paste of a text
  field) and "Open files…" in the graph's More menu give the same `Share`
  and the same capture screen. A drop on an open chat goes to its message
  field instead (`TextDrop` in `lib/platform/text_drop.dart`: the screen on
  top that takes drops gets them).
- **Packages:** `desktop_drop` for drag and drop, because Flutter has no
  drop target of its own on the desktop; it is maintained in the
  MixinNetwork `flutter-plugins` repository, has Linux, Windows and macOS
  support in one package and gives both file paths and dropped text. The
  file picker stays `file_selector`, which the app uses already for the
  folder on the desktop: it is the package of the Flutter team, uses each
  system's own dialog and filters by file ending.

## 121. Heading actions in the note view: menu, swipes and keys (#217)

The note view could only change a heading's TODO state. Org's structure
commands (`org-promote-subtree`, `org-demote-subtree`,
`org-move-subtree-up`, `org-move-subtree-down`, `org-cut-subtree`) were
only in Edit text.
- **One menu:** a long press on a heading, or a right click on the
  desktop, opens Promote, Demote, Move up, Move down, TODO state… and
  Delete heading, in that order, with the Emacs keys beside them. The
  structure actions call `applyStructureAction` in
  `lib/edit/structure_edits.dart` with the cursor on the heading, so they
  refuse in the same cases as in Edit text; a refused action is greyed out
  with its reason. The menu code is in `lib/node_view/heading_actions.dart`.
- **Quick edits:** every change is saved like a ticked checkbox, without
  the diff, and is a step of *Undo the last change*; the message also has
  an *Undo* button.
- **Swipes, not the Slidable pane:** `org_flutter`'s `onSectionSlide` has
  one action pane on one side, and a slide anywhere on the section moves
  it. The app instead draws a horizontal drag recognizer over the rendered
  headings (`HeadingGestures`): a drag must start on a heading's line and
  not within 24 pixels of the screen edge (the system's back gesture); it
  acts once it passes 40% of the width. Right: the next TODO state (as
  `org-shiftright`). Left: delete the heading with its subtree, on a red
  background that says Delete. A short drag does nothing.
- **Deleting a node:** when the heading or a heading below it has an
  `:ID:` of a node, the shared deletion dialog (`confirmDeleteNotes`) asks
  first and names the nodes with their link counts; the lines of a plain
  heading above the nodes are removed with them (`alsoLines` in
  `NodeDeleter.prepare`). Its Undo is the deletion's Undo, as for a note.
- **The setting:** Settings → View → "Swipe actions on headings", stored as
  `swipeHeadings`. Without the key it follows the platform: on on Android,
  off on Linux, Windows and macOS, where a mouse drag also selects text.
- **Keys on the desktop:** a click on a heading makes it the current one,
  lightly marked. Alt+Shift+Left/Right promote and demote it, Alt+Up/Down
  move it, Shift+Left/Right change its TODO state, Delete deletes it, and
  Ctrl+Z (Cmd+Z) undoes the last quick edit. While a text field has the
  focus (the search), the keys go to the text field.

## 122. Voice memos: transcribe a shared or dropped audio file (#221)

A recorded voice memo can come into the graph: it is shared from a
recorder or a messenger, or dropped on the desktop window, transcribed by
a speech provider, and reviewed in the capture screen of decision 120.
Live dictation stays with the keyboard's microphone.
- **One recording, whole, up to 30 minutes.** It is sent in one request.
  Longer recordings (meetings, talks) are transcribed on the computer, for
  example with Whisper, and brought in as text files: splitting, resuming
  and long-transcript structure are a later issue if they are needed. The
  length is read from the file's headers (`lib/capture/audio_info.dart`:
  WAV, MP3, M4A/MP4, FLAC, Ogg Opus and Vorbis, WebM) without a decoder, so
  the same check works on Android and the desktop; where the headers do
  not tell, the length Android's `MediaMetadataRetriever` gave is used. A
  file whose length is unknown is not refused by length, only by size.
  The size limits are 25 MB for OpenAI (its limit for one request) and
  100 MB for Mistral and for reading a file into memory at all.
- **Providers.** Mistral `voxtral-mini-latest` (about 0.003 USD per minute,
  EU) and OpenAI `gpt-4o-mini-transcribe`, both `POST <base>/audio/transcriptions`
  as multipart form data (`lib/ai/speech.dart`). Mistral uses the key the
  user saved for the chat provider of that name. OpenAI is no chat preset
  of the app, so it has its own key field in AI → Speech to text (stored
  as `openai-speech` in the key store). "Automatic" takes Mistral when its
  key is set, else OpenAI when its key is set.
- **Speaker labels** only for Mistral (`diarize=true` with segment
  timestamps); the text then has `Speaker 1:` lines, numbered in the order
  the speakers first talk. Mistral is not sent a language together with
  timestamps, so the language is left out when speakers are on. If the
  answer names no speaker, the plain text is used.
- **Language:** by default the language of new notes, as two letters; or
  automatic (nothing sent); or a code.
- **Consent.** The recording leaves the phone, and it is more personal
  than a note, so the first time for each provider a dialog says where it
  goes and that the provider gets the recording. The answer is kept per
  provider in the AI settings file (`speechConsent`). Nothing is sent
  before the user agrees, and only the file shared is sent.
- **Android intake.** The intent filters take `SEND` and `SEND_MULTIPLE`
  with `audio/*`. Audio is copied by `IncomingFiles` to the cache folder
  `voice` (at most five files and 100 MB each, copies older than a day
  deleted at the next share), not read into memory and sent over the
  method channel: a 30-minute WAV file is far too large for that. Dart
  reads the copy when the file is used and deletes it afterwards. The same
  `content://` rule as for text files applies.
- **Background.** The progress screen (`VoiceMemoScreen`) shows the file
  name, length, a progress line and Cancel. It uses the foreground service
  of decision 113 (#202) with its own text ("Transcribing a voice memo")
  and a notification when the text is ready or failed, shown only when the
  app is not on screen. A tap opens the app, not a chat. Cancel closes the
  connection. If a chat and a memo work at the same time, the service stops
  when the first of them ends; the work goes on in the app's process
  either way, and only the protection of the process is lost.
- **Review.** The text opens in the capture screen with the title `Voice
  memo <date> <time>` (the file's change time on the desktop, the time of
  the share on Android, which does not give it) and a first line
  `Transcribed from <file> (<length>) with <provider> <model>.` in the text.
  The other uses of the text (add to a node, Ask AI, add to a chat) work
  as for shared text.
- **Keep the recording** is off by default: the note is the product, and
  the audio is large. When on, the file is written next to the note under
  the note's name with the audio's ending, through `NoteWriter.createFile`
  as images are, and linked with `[[file:<name>][Recording]]`.
- **Errors:** the provider's error in plain words with the HTTP status,
  and Try again; a missing key names AI → Speech to text; a recording over
  the limit is refused before the question and before anything is sent.

## 123. The Linux app is built in Ubuntu 22.04 (#229)

The Linux bundle of v0.2.0, built on the `ubuntu-24.04` runner, didn't
start on Ubuntu 22.04. `flutter build linux` compiles the plugins from
source, and two of them (`flutter_secure_storage_linux` and
`sqlite3_flutter_libs`) then needed `GLIBC_2.38`; 22.04 has glibc 2.35.
- **Built in Ubuntu 22.04,** so it runs on 22.04 and newer: glibc keeps
  the older symbol versions, so 24.04 runs a 22.04 build, not the other way
  round. Decision 116's "Builds" line (Ubuntu 24.04) is replaced by this.
- **In a container, not on the `ubuntu-22.04` runner.** The `linux` job
  stays on `ubuntu-24.04` and runs its steps in `ubuntu:22.04`, pinned by
  its image digest. GitHub retires runner images after a few years; an
  image from Docker Hub stays. In the container the job runs as root,
  without sudo (`tool/apt_cached.sh` uses sudo only when not root), and
  installs what the runner image has but the plain container lacks (git,
  curl, unzip, xz and jq for Flutter; binutils for the check) through the same
  apt cache, now keyed `apt-ubuntu-22.04-`. Ubuntu's signed package index
  for 22.04 gives the SHA256s, as in decision 99. Checkout runs before git
  is installed and fetches the commit through the API; the build doesn't
  need the history. `libstdc++-12-dev` is installed so clang finds the C++
  library on 22.04.
- **Checked on every build:** `tool/glibc_check.dart` runs `objdump -T`
  on every ELF file in the bundle and fails the job if one needs more than
  `GLIBC_2.35` or `GLIBCXX_3.4.30` (22.04's libstdc++, from GCC 12),
  naming the file. A plugin update that raises the need fails the pull
  request, not the user's start. The check found exactly the two
  libraries above in the v0.2.0 bundle.
- **Nothing changes for installing:** one asset, the same name
  (`roam-graph-<version>-linux-x64.tar.gz`), so `install.sh --update`
  keeps working; pull requests still build it, and pre-releases still
  skip the desktop builds (decision 100).

## 124. The desktop app follows Emacs (#117)

When Emacs opens a note or point moves to another node, the desktop app
shows that node in the graph and beside it, as org-roam-ui's "follow"
does. Emacs is the source; the app only shows.
- **Emacs side: `emacs/roam-graph-follow.el`,** a global minor mode
  `roam-graph-follow-mode`. The node is `org-roam-id-at-point`'s, read
  from org-roam's source (`org-roam-id.el`): the nearest heading at or
  above point that `org-roam-db-node-p` accepts (an `:ID:`, no
  `ROAM_EXCLUDE`, the include function), else the file node. It reads
  only the buffer, not the database, so a note just written counts too.
  It is sent on `org-roam-find-file-hook` (which org-roam runs for
  org-roam files only) and from a repeating idle timer
  (`roam-graph-follow-idle-delay`, 1 second): at most once per idle
  period, and only when the ID differs from the one sent last. Other
  buffers send nothing.
- **Transport: TCP on 127.0.0.1, one line of JSON,
  `{"token": "…", "id": "…"}`.** The app binds `InternetAddress.loopbackIPv4`
  on a port the system chooses. Emacs connects with
  `make-network-process :nowait t`, so it never waits; a refused
  connection or a missing app ends in the sentinel without an error, and
  a connection is dropped after 3 seconds at the latest. The app reads at
  most 4 KB within 2 seconds, then closes.
- **The token:** 24 random bytes (`Random.secure`), base64url, new at
  every start, compared in constant time. The app writes
  `{"port": …, "token": …}` to `follow.json` in its support folder
  (`getApplicationSupportDirectory`), the folder the app already keeps its
  settings in. On Linux that is `$XDG_DATA_HOME/roam-graph` for an
  installed app (corrected in decision 129; this decision first said
  `$XDG_DATA_HOME/io.github.christiangeng.roamgraph`), on macOS
  `~/Library/Application Support/io.github.christiangeng.roamgraph`, on
  Windows `%APPDATA%\io.github.christiangeng\Roam Graph`; the elisp
  computes the same path per system (`roam-graph-follow-file`). The file
  is created under a random name by `sh` with `umask 077` and noclobber
  (Dart cannot set a mode when it creates a file), so it is private from
  the moment it exists and no one can hold it open before; it is then
  filled and renamed into place, so Emacs never reads half a file. On
  Windows the user's `%APPDATA%` is private already. Closing the window
  removes the file (`AppLifecycleListener.onExitRequested`); after a crash
  or a kill, a file left behind only points to a closed port.
- **Delivered, not just tried:** Emacs records a node as sent, with the
  app's port, only once the line is written to an open connection. A
  node at point while the app was closed is sent at the next idle check
  after it starts, and again to an app started anew on another port.
- **What the app accepts:** a message with the right token and an ID of
  1–256 characters without control characters. Anything else is dropped
  without an answer. Nothing is written: the ID only selects a node of
  the app's own index.
- **What the app does:** the node is selected, remembered as the last
  node, and centred (the whole graph), or the part around it is drawn
  again, exactly as "Show in graph" does; beside the graph, the side pane
  shows it. An ID the index doesn't have yet is kept and shown when the
  graph next changes with it in, that is, after the next scan. While
  another page (a note, a chat, the settings) is open above the graph,
  nothing changes, so a note being edited isn't taken away; the next
  move in Emacs shows the node once the graph is on top again.
- **Setting:** *Follow Emacs* in Settings, desktop only, on by default:
  nothing is sent unless the mode is on in Emacs. Off, the app ignores
  what arrives; the listener still runs, which costs nothing.
- **Desktop only:** the listener starts in `main` only on Linux, Windows
  and macOS; on Android the stream stays empty.
- **Tests:** Dart tests for the message check (right token, wrong or
  missing token, malformed lines, too long), the listener on 127.0.0.1,
  the file's content and mode 0600, and the graph's reaction (shown,
  unknown then shown after a change, off, another page on top). ERT
  tests (`emacs/run-tests.sh`, in CI's `org-roam` job with the pinned
  org-roam of the parity test, now fetched by
  `tool/org_roam_parity/fetch-deps.sh`) for the ID from a file node, a
  heading node, a plain subheading and an excluded heading; nothing from
  other buffers; the message; the port file; a real send to a listener;
  a refused port without an error; sending a node once; the mode's hook
  and timer. The file byte-compiles with warnings as errors.

## 125. Web search for every provider with the Brave Search API (#233)

The chat can search the web with any provider. The app runs the search
itself, like `fetch_web_page`, with the user's own Brave Search API key.
- **The tool is named `web_search`,** like Anthropic's built-in tool, and
  the two are never offered together. `makeWebAccess` (in
  `web_access.dart`) decides: with Anthropic's own API and "Search with:
  Anthropic's search" (the default), only the built-in tool is offered,
  as before. With any other provider and a Brave key, or with Anthropic
  and "Search with: Brave Search" and a key, only the app's tool is
  offered. Brave chosen without a key keeps Anthropic's search, so the
  chat does not lose it. Without a key and without a built-in search, no
  search tool is offered; `fetch_web_page` stays.
- **Request:** `GET https://api.search.brave.com/res/v1/web/search` with
  `q`, `count` (1 to 10, default 5; Brave allows 20, the app asks for at
  most 10), and when the model gives them `freshness` (`pd`, `pw`, `pm`,
  `py`), `country` (two letters, upper case) and `search_lang` (a code,
  lower case); a value that does not fit is left out. Headers
  `X-Subscription-Token: <key>` and `Accept: application/json`. The
  parameter names are from Brave's documentation.
- **Answer to the model:** `web.results`, at most `count`, as numbered
  text: title, address, description, with HTML tags and entities removed.
  No results: "No results for ...". Each search counts as one of *Most web
  searches for one message*, as a page does.
- **Errors are tool results,** so the chat goes on: 401 and 403 (key not
  accepted), 429 (rate or quota limit), other HTTP codes, no network,
  timeout (20 seconds), an answer that is not JSON. The text never
  contains the key.
- **The key** is kept like the other keys, in the `ApiKeyStore` under
  `brave-search` (Android secure storage), never in the settings file,
  never shown after saving, never logged. AI → Web access has the key
  field, a link to Brave's API page, the "Search with" choice (shown for
  Anthropic) and a line per provider, for example "Mistral: read pages;
  search with Brave." or "Mistral: read pages only. Add a Brave key to
  search."
- **Privacy:** the search words go to Brave, not to the chat provider.
  `ai-privacy.org` says so. Notes hidden from AI stay hidden: the model
  writes the query, and the system text forbids hidden content.
- **System text:** with a search, "You can search the web with web_search
  and read pages with fetch_web_page." Without, "You can read web pages
  with fetch_web_page." Both add: "If the user gives a web address, read it
  with fetch_web_page; never say you have no web access when you have
  these tools."
- **Tests** use a fake HTTP function; the real Brave API is never called
  and CI has no key.

## 126. Web access set during a chat applies from its next message (#232)

*Web access for the AI* and *Most web searches for one message* applied
only to a chat made after the change: a chat with messages kept the web
access it was started with, and the model had no `fetch_web_page`.
- **Every chat takes the setting at its next message.** `ChatSession.web`
  can be set again. One function, `webAccessFor` (in `chat_store.dart`),
  makes the `WebAccess` from the settings and the chat's provider;
  `_start`, the kept session, `_refreshTools` and `_restart` use it.
  `didChangeDependencies` reacts to a change of the two settings as it
  does for hidden tags. A chat whose screen is closed gets it from
  `ChatStore.webFor` (set by `ChatStoreHost`) when its request starts.
- **A request under way is not changed:** the session keeps the web access
  it had when the message started until the message ends, and the count of
  web searches of the message stays.

## 127. The desktop packages ship the Emacs file for "Follow Emacs" (#241)

"Follow Emacs" (#117, decision 124) needs `roam-graph-follow.el` in Emacs.
It lived only in the repository, so Emacs loaded it from a source
checkout: tied to whatever that checkout held, and missing where only the
app is installed. The packages now carry the file of the same commit as
the app, so Emacs and the app always speak the same message format.
- **Linux:** `bundle/emacs/roam-graph-follow.el`. `install.sh` copies the
  whole bundle, so the file lands in `~/.local/share/roam-graph/app/emacs/`
  with no new install code; `--update` replaces it with the app and
  `--remove` deletes it with the folder. It is a plain file under
  `bundle/`, which `update()`'s archive check accepts. The installer says
  where it is.
- **Windows:** `emacs\roam-graph-follow.el` next to the executable.
- **macOS:** `Contents/Resources/emacs/`, so it moves with the app. Adding
  a file after `flutter build` breaks the ad-hoc signature (the resources
  are sealed), and macOS then calls the app damaged; CI signs it again ad
  hoc, `--preserve-metadata=entitlements,requirements,flags,runtime`, and
  runs `codesign --verify --deep --strict`. Copying it in an Xcode build
  phase would avoid the re-signing, but needs project-file edits that are
  harder to review than three lines in the workflow.
- **CI** fails a desktop job whose package lacks the file.
- **Settings, "Copy Emacs snippet"** (desktop) copies the code that loads
  the file from the running app's folder (`followElispDir`, from
  `Platform.resolvedExecutable`) and turns the mode on after org-roam
  (`with-eval-after-load`, for Doom and plain Emacs alike), guarded by
  the file's existence. The docs' example follows `XDG_DATA_HOME` as
  `install.sh` does, and says to drop an older setup that loads the
  file from the repository: only the first copy loaded counts.
- The file in the repository stays the source, tested by the ERT step of
  the `org-roam` job as before.

## 128. "Open with" on Android for Org files and recordings (#243)

A file manager's "Open with" (Total Commander, for example) lists the
apps with an `ACTION_VIEW` intent filter for the file's type; Roam Graph
had only `SEND` filters (#15, #220, #221), so it appeared under "Share"
only.
- **Intent filters** on the main activity, `content:` only, `DEFAULT`
  category, never a default handler:
  - `text/org`, `text/x-org`, `text/plain`;
  - `application/octet-stream` only with a path ending in `.org`
    (`pathPattern`, with the usual extra patterns for dots earlier in the
    name, and `.ORG` and `.Org`, since `pathPattern` is case-sensitive),
    because file managers send `.org` files with that type, and without
    the path condition the app would be offered for every binary file. A
    provider whose URI path is an opaque ID (`/document/42`) and that
    sends this type is not matched: Android picks the apps before the app
    can ask the provider for the file name. The common providers (the
    system's documents provider, Total Commander) have the name in the
    path;
  - `audio/*`.
  `file:` URIs are not taken: `IncomingFiles` never reads them (a sender
  could point them at the app's private files), and Android has not let
  apps send them since Android 7.
- **The intent** goes into the same queue as a share (`MainActivity.keepShare`,
  also from `onNewIntent` while the app runs): the data URI as a one-file
  share, marked `view`. `IncomingFiles.read` reads it as for #220 and
  #221 (an Org file by its name, up to 1 MB; audio copied to the cache),
  and `takeShare` hands the mark to Dart as `SharedFiles.opened`.
- **Routing** (`lib/capture/opened_file.dart`): an `.org` file by its name
  (whatever type was sent), audio as in #221, anything else gets a short
  message. A recording takes the voice-memo path unchanged: consent,
  background transcription, the capture screen.
- **Inside the notes folder or not** is decided by content, not by path.
  A file manager's content URI (its own provider, not the
  Storage Access Framework tree the app was given) carries no document ID
  the app can compare with its folder, and a path in it is the provider's
  business. So: the file's `:ID:` properties are looked up in the index;
  for a known ID, the note with that ID is read through the folder access,
  and the file counts as that note when the text is the same, apart from
  line ends and trailing white space. Both sides are decoded alike, as
  UTF-8 with malformed bytes replaced (as the node view reads notes), so a
  note that is not UTF-8 still matches itself. An identical copy outside
  the folder therefore opens the note itself, which shows the same text.
  For a known ID the note is read from disk, not from the index, so a
  note changed since the last scan is compared as it is now; only unknown
  IDs need a scan. It then opens at its file node (or
  its first node, if it has heading nodes only), as a tap in the graph
  does. A copy elsewhere with other text counts as outside. When the file
  has IDs and the index knows none of them, the folder is scanned once
  and the lookup repeated: a note may have arrived by Syncthing after the
  last scan.
- **Outside the folder:** the file is parsed as the index parses notes and
  shown in the node view as a one-file graph, read-only (the help mode,
  #62: no search, AI or edits). A plain Org file without a file node gets
  one made up, so the whole file shows. `id:` links to the user's notes
  open them from the notes folder (`NodeScreen.openOutside`). "Add to my
  notes" (`NodeScreen.addToNotes`) closes the view and opens the capture
  screen as for a shared file (#220), so nothing is written without
  review; it is on every page of the view, also a heading of the file
  opened from its own link. The view is not awaited, so the share queue
  goes on: a second file opened with the app shows on top. The view is not
  remembered as the node shown last. The voice-memo consent question says
  that a recording is sent when it is shared with or opened with the app.
- Nothing is written to the opened file; its read permission is used only
  while the share is read.
- Desktop: out of scope; "Open in Emacs" and the desktop drop (#224)
  cover it there.

## 129. Emacs finds follow.json where an installed app writes it (#245)

On a real Linux install, "Follow Emacs" (#117, decision 124) did nothing:
the app wrote `follow.json` to `~/.local/share/roam-graph/`, and the
Emacs file looked in `~/.local/share/io.github.christiangeng.roamgraph/`,
which did not exist. Setting `roam-graph-follow-file` to the first path by
hand made it work.

- **Why two folders.** path_provider_linux 2.2.2
  (`getApplicationSupportPath`) uses `$XDG_DATA_HOME/<application ID>` if
  that folder exists, else `$XDG_DATA_HOME/<executable name>` if that one
  exists (kept for apps from before the plugin used the ID), else it
  creates the ID's folder. The ID is `io.github.christiangeng.roamgraph`
  (`g_set_prgname(APPLICATION_ID)` in `linux/runner/my_application.cc`),
  the executable `roam-graph` (`BINARY_NAME`). `install.sh` puts the
  program in `$XDG_DATA_HOME/roam-graph/app` before its first start, so
  the executable's folder exists, the ID's does not, and an installed app
  keeps all its data in `$XDG_DATA_HOME/roam-graph`. The checks of #231
  and #242 ran the bundle in a scratch `XDG_DATA_HOME` without installing
  it, so there the ID's folder was created, and the mismatch did not
  show.
- **The app's folder stays as it is.** It is the same however the app is
  started (menu, `install.sh`'s launcher, the binary directly): the
  choice depends only on which folders exist. Moving it would mean
  migrating settings, chats, the edit history and the index for no gain,
  and `install.sh` only ever replaces or removes `app/` (and `app.new`,
  `app.old`) and the menu entry, so the data next to it is safe. One
  thing would move it: a folder `$XDG_DATA_HOME/io.github.christiangeng.roamgraph`
  created by something else, after which the app would start with empty
  data. Nothing creates it today; this is noted, not guarded.
- **Emacs finds the file itself**, again before every message, so an app
  started after Emacs is found too (`roam-graph-follow--file`):
  1. `roam-graph-follow-file`, if the user set it (its default is now
     nil, "find it");
  2. on Linux, `follow.json` in the folder path_provider would choose, by
     the same rule (the ID's folder if it exists, else `roam-graph`), if
     the file is there;
  3. else `follow.json` two levels above the loaded file, if it is there:
     where it is when the file is the one shipped in `<support>/app/emacs/`,
     also when the app runs with another `$XDG_DATA_HOME` than Emacs;
  4. else the chosen folder's `follow.json`, or the ID's folder's when
     neither folder exists. An empty `$XDG_DATA_HOME` counts as unset, as
     for the app. macOS and Windows are unchanged.
- **"Copy Emacs snippet" stays as it is:** it loads the shipped file; the
  search above then finds `follow.json`. Writing the path into the
  snippet would pin it, and a later change of the folder would need the
  user's config changed.
- Tests: ERT for each step of the search (an installed app, both folders,
  beside the shipped file, nothing installed, a set variable, a folder
  that appears later). Checked on Ubuntu 22.04 with the Linux bundle
  installed by `install.sh` into a scratch `HOME` and started by its
  launcher, and Emacs sending from batch mode.

## 130. Install and share through Obtainium; the Linux installer is read before it runs (#248)

**Decided:** the README tells everyone, not only the owner, how to install
the app. On Android that is Obtainium, from this repository's GitHub
releases: the repository URL, or the link
`obtainium://add/https://github.com/ChristianGeng/roam-graph-mobile`.
Obtainium installs full releases; the `-dev` pre-releases only with
"Include prereleases". F-Droid is not used: its main repository builds and
signs the app itself, so moving there would need a new key and a reinstall
that loses the app's data, and releases would arrive days later. On Linux the
README downloads `install.sh`, asks the reader to look at it, then runs it,
instead of piping it to `sh`.

**Why:** the owner wants to share the app through Obtainium. The installer
checks the package it downloads against GitHub's SHA-256, but nothing checks
the installer script fetched from `main` before it runs (CodeRabbit on #248,
CWE-494). A pinned commit would go stale with every release; reading the
script first is honest today. Publishing `install.sh` as a release asset with
a checksum, so the first install can be checked like an update, is a
follow-up issue.

## 131. ~code~ and =verbatim= in a monospace font (#238)

- **What:** inline `~code~` and `=verbatim=` are shown in the platform's
  monospace font, in the note view, the help pages and the chat answers,
  with org_flutter's colours. The text around them keeps its font.
- **How:** `MonospaceOrgThemeData` (`lib/node_view/org_fonts.dart`)
  extends org_flutter's `OrgThemeData`, copies every colour of the light
  or dark theme and overrides `fontStyleForOrgStyle` for `OrgStyle.code`
  and `OrgStyle.verbatim`. The note view passes it to `OrgRootWidget`.
  The chat uses `MonospaceOrgText`, a copy of org_flutter's `OrgText`
  (markup hidden, no padding, shrink-wrapped), because `OrgText` makes
  its own themes and takes none.
- **Fonts:** no font file is bundled. Menlo on macOS, Consolas on
  Windows, the alias `monospace` on Linux (fontconfig) and Android, with
  the fallbacks Menlo, Consolas, DejaVu Sans Mono, Liberation Mono,
  Courier New, monospace. The size is the size of the text around.
- **Not done here: blocks and fixed-width lines.** org_flutter 13.4.2
  styles source blocks, example blocks and `: ` lines from the
  surrounding `DefaultTextStyle` with only the code colour, and offers no
  theme value or builder for them; highlighted source blocks merge the
  surrounding style over org_flutter's own `monospace`. They need a
  change in org_flutter (#239).
  *Done in decision 152, which also replaces the `fontStyleForOrgStyle`
  override above with org_flutter's own text styles.*
- **Tables stay as they are:** org_flutter draws an Org table as a grid
  (`Table` with one cell per value and `IntrinsicColumnWidth`), so the
  columns line up in any font.

## 132. API keys from environment variables on the desktop (#236)

On Linux, Windows and macOS the app takes a key from an environment
variable when none is saved in the app.
- **Precedence:** first the key saved in the secret store
  (`flutter_secure_storage`: the system keyring, the Keychain; on Windows
  encrypted files in the app's data folder, with their key in Credential
  Manager), then the variable. A typed key is a deliberate choice; a
  variable is only what happens to be set. The app never copies a variable
  into the store, so removing works only on a saved key.
- **Names:** the ones each provider's own SDK uses, in `keyVariables`
  (`ai_settings.dart`); the first one set wins. Vercel has two:
  `VERCEL_AI_GATEWAY_API_KEY` (the live tests and the repository secrets)
  and `AI_GATEWAY_API_KEY` (Vercel's own). `custom` reads none. A value
  that is only whitespace counts as not set.
- **Android reads no environment.** `EnvApiKeyStore` wraps
  `SecureApiKeyStore` and reads `Platform.environment` only when
  `isDesktop`; tests give the environment as a map.
- **Settings:** a key from a variable is not shown as saved. Its field says
  "Read from MISTRAL_API_KEY. A key typed here is saved in the app and
  takes precedence." and has no Remove button. The help of the key fields
  names the platform's store instead of "Android's secure storage" on
  every platform.
  Where a setting depends on whether a key exists (the automatic speech
  provider, the line on web search), a key from a variable counts.
- **Why not only variables:** an app started from the menu, the dock or
  the Start menu does not get the variables of a shell profile, and
  Android has none; the secret store works for every way the app is
  started. The help page "The desktop app" says how to set variables for
  the desktop session.

## 133. The note view keeps its folding (#254)

**Decided:** the node view parses a note again only when its text, its
scripts mode, its line joining or its file changes; any other rebuild keeps
the same parsed tree. When the tree is new because the text changed, the
headings that were open stay open, matched by their place in the heading
tree: the titles from the top, equal titles under one parent numbered, a TODO
keyword and a progress cookie (`[1/3]`) left out. Headings that are new
follow the setting. Two headings with the same title under one parent are told
apart by their number, so a same-titled sibling put before another takes its
place. A scan that finds nothing to read and the same files in the folder
(path, time and size) as the last scan keeps the graph on show instead of
making a new one.

**Why:** `org_flutter` keeps how far each section is open by the id of the
section object, set once when its controller is made. A tree made again for
the same text has new ids, so every heading showed as folded, whatever
started the rebuild: a new graph from a scan, a return to the app, or a
change to another note. Keeping the tree fixes the cause; matching by path
covers the real changes of the text; the scan change stops the needless
rebuilds. The quick-edit folding (#217) still keeps its state by section
number.

## 134. AGENTS.md says when a pull request is done (#259)

**Decided:** AGENTS.md has a section "When a pull request is done" for every
agent: it builds (all check runs read after each push), the tests the issue
names exist and pass, no placeholders in the CHANGELOG, code or docs, a true
"Done / Left" description, every review finding fixed or answered and its
thread resolved, and a merge only on green CI, a CodeRabbit review of the
newest commit and no open thread. When `main` moves on, `main` is merged in
and both sides' entries stay. CodeRabbit replaces Gitar as the named
reviewer; opencode is named next to Devin and Claude as a builder.

**Why:** Sessions given these rules in their prompt delivered clean pull
requests. opencode, given only AGENTS.md, pushed code that did not build,
without the tests the issue asks for, and with placeholders in the CHANGELOG
(#258). Gitar no longer reviews (free plan); CodeRabbit does.
## 135. Desktop: check for updates, and "Update and restart" on Linux (#247)

On the desktop, the app checks for a newer release on GitHub on start (at
most once a day). A setting "Check for updates" (on by default on the
desktop) turns it off. If a newer release exists, a short notice appears on
the start screen, and Settings → About shows "Update available: 0.2.x"
with "What's new" (the CHANGELOG entries since this version) and a link to
the release page. On Linux, if the app was installed via install.sh, an
"Update and restart" button runs install.sh --update and restarts the app.
On Windows and macOS, a download link is shown instead. On Android, update
checking is off by default (Obtainium is the updater there); if turned on,
a notice links to the release page. A setting "Include pre-releases" (off)
checks for pre-release versions too.

- **Check for updates:** on start, at most once a day, the app asks GitHub
  for the latest full release (`/releases/latest`, which is never a pre-release
  or draft). It compares the version semantically with its own version
  (`APP_VERSION`); a `-dev.N` build counts as older than its release. No
  request while offline, no telemetry, nothing but this one read.
- **Version comparison:** the app compares versions semantically, so
  `0.2.4` > `0.2.4-dev.590` > `0.2.3`.
- **Release information:** the app parses the GitHub release JSON, handles
  rate limits (403/429) and offline cases, and extracts the changelog
  entries since the current version.
- **Linux "Update and restart":** only when the app runs from an install.sh
  install (it finds install.sh next to itself in `…/roam-graph/app/`). It
  runs install.sh --update, shows its output, and on success starts the new
  app and quits. Ask first, never automatically. On failure, show the error
  with its copy button (#182) and keep the running app. The data folder
  (`~/.local/share/roam-graph/`, see #245) is not touched.
- **Windows and macOS:** a download link to the release page. A running app
  can't replace itself, and on macOS the download is quarantined and must
  be re-signed.
- **Android:** off by default; Obtainium is the updater there. If turned on,
  a notice links to the release page.
- **Pre-releases:** a setting "Include pre-releases" (off), for testing
  builds like `v0.2.3-dev.581`. With it on, the check reads the newest
  release, including pre-releases.
- **Tests:** version comparison, parsing the release JSON (latest, pre-release,
  no assets, rate limit 403/429, offline), "Update and restart" only offered
  next to an install.sh, the setting off means no request. Desktop end-to-end
  checks run under xvfb-run, never on the developer's display.

105. **Ask AI from the graph starts without a note; the start note is
     visible, removable and its link optional** (#253). "Ask AI" in the
     graph's More menu used the centre note as the start node of every new
     chat, which was often just where the user happened to be. Now it opens
     the chat list without a start note; a separate button offers a new
     chat about the centre note. A chat with a start note shows an
     "About: <title> ✕" chip at the top: tapping the title opens the note,
     tapping ✕ detaches the chat from the note (with an Undo snack bar).
     The detached state is saved, so the chat stays detached when reopened,
     and later saves and agent requests do not link the note. The capture
     screen's link checkbox appears only when the chat has a start note,
     ticked by default, and can be unticked. The note's "New chat about
     this note" menu entry is unchanged. `Chat`.startNodeId is now
     mutable with `detachStartNode()` and `undoDetach()`; both save the
     chat. The centre note is passed to the chat list as `centreNode`,
     separate from `startNode`.

## 136. Agent setup: CodeRabbit approves, AGENTS.md second round, opencode only by hand (#261, #263, #264)

**Decided:**

- `.coderabbit.yaml` turns on `reviews.auto_approvals.enabled`. CodeRabbit
  asks for changes while it has blocking findings and approves when its
  threads are resolved, the newest commit is reviewed and its checks pass.
  Its approval is the one review a merge needs, so the owner can set the
  required approvals on `main` back to 1. Other settings stay at the
  defaults; the file only states English and that drafts are not reviewed.
  (`request_changes_workflow` is the old name of the same setting.)
- AGENTS.md gets: the `gh` commands for review threads, short checks of the
  running app, local `flutter analyze` and `flutter test` where Flutter is
  there, small sessions, and who may merge and how.
- opencode stays on the owner's laptop. `.github/workflows/opencode.yml`
  starts only by hand (`workflow_dispatch`), with read-only permissions as
  before. The comment triggers are removed, the inputs reach the shell only
  through environment variables, and the "suggest" mode, which printed a
  fixed list, is removed.

**Why:** In a one-person repo nobody could approve a pull request, so the
required approvals were 0. CodeRabbit is the reviewer that counts, and it
can approve. The comment text was written into the shell script by
`${{ }}`, so a comment could run commands with the job's token and the API
key. A workflow that cannot push could not deliver an implementation
anyway, and opencode runs locally, so it does not need comment triggers.

**Owner, in Settings:** required approvals back to 1 (when CodeRabbit's
approval worked), "Require conversation resolution before merging", and
optionally CodeRabbit as a required status check.

## 137. Prompt caching hints per provider, and a cache line per chat (#250)

Every chat request sends the whole conversation. The providers' prompt
caches make that cheap: the unchanged start of a request is billed at a
fraction of the price. The app helps each cache the owner uses, and shows
per chat whether it works.

- **One key per chat:** `chatCacheKey` is `rg-` and the first 32 hex
  digits of the SHA-256 of the chat's ID. It is the same in every request
  of the chat and says nothing about the user or the notes. Requests
  outside a chat (Edit with AI) send no key.
- **Each hint only where the base URL is the provider's:**
  - Mistral (`api.mistral.ai`): `prompt_cache_key`.
  - Vercel AI Gateway (`ai-gateway.vercel.sh`): `providerOptions.gateway.caching
    = 'auto'` (next to the EU region of "EU only", when it is on) and the header `x-session-affinity`.
  - OpenRouter (`openrouter.ai`): `session_id`, which OpenRouter's docs
    name as the key of its sticky routing (the chat stays on one upstream
    provider and its cache). For `anthropic/…` and `google/gemini…`
    models, which OpenRouter caches only with explicit marks, a
    `cache_control: {type: ephemeral}` on the system message's text and on
    the last text part of my last message, as `AnthropicApi` does for
    Anthropic direct. For `anthropic/…` also the top-level
    `cache_control` of OpenRouter's automatic caching: its mark moves to
    the end of the request, so the tool results after my last message are
    cached too (the OpenAI format sends them as `tool` messages, after it). Other models (`deepseek/…`, OpenAI's) cache by
    themselves.
  - A custom OpenAI-compatible provider gets none, so no unknown field can
    break a request.
- **Anthropic's own web search `max_uses`:** superseded by decision 142
  (#269). It was the setting's limit in every request of a message;
  Anthropic counts it over the whole turn, so its own searches kept to it,
  but the pages the app fetched were not counted. It is now the limit less
  those pages.
- **The start of the request stays the same in a chat:** the system text
  changes only with a setting (web access, the language, agent mode); the
  tools keep their order. Today's date (#129) is no longer in the system
  text (`withToday` is gone): each message of mine carries it in its
  context, "Today is 2026-11-07." (`todayLine`), saved with the message.
  So the model knows today's date also in a chat opened again months
  later, and the earlier messages, like the system text, stay the same.
- **A reply that arrives after its chat was closed still counts:** the
  session adds its usage, and `onLateUsage` gives it to the chat, which
  saves it with the next save.
- **The request of "Save as new node" is saved too:** in review and off
  mode its usage is added to the chat, and the chat is saved right after
  it, also when the answer could not be used, and also when the chat got
  a new session meanwhile (`askOnce` gives it to `onLateUsage`).
- **The cache line:** the chat's info shows "Input so far: 412,000 tokens,
  78 % from the cache. Output: 9,000 tokens." in place of the old token
  line. It is the sum over the chat's requests, saved with the chat
  (#201). The percentage is rounded down, so 100 % means all of it.
- **Tests (fake HTTP only):** the body and headers per provider (Mistral's
  key; Vercel's caching and header, also with EU only; OpenRouter's marks
  for `anthropic/…` and Gemini, none for `deepseek/…`; nothing for a
  custom base URL); the same `max_uses` and tools in two rounds of one
  message; the chat's sum, its percentage, and that both are saved.

## 138. Desktop keys: Enter sends, and one key table in Settings → Keyboard (#256)

On the desktop (`isDesktop`), Enter in the AI chat input sends the
message and Shift+Enter makes a new line; Ctrl+Enter (Cmd+Enter on macOS)
also sends. All keys of the app come from one table,
`lib/settings/keys.dart`, that Settings → Keyboard shows and changes.

- **One table:** `KeyAction` lists every action with a key (send, send or
  save, leave the field, search in the note, new note from clipboard, the
  heading keys of decision 121, undo). `KeyScheme` gives the defaults of
  two sets: *Default* (Enter sends, Ctrl+F searches, Esc leaves) and
  *Emacs* (Ctrl+Enter sends, Enter makes a new line, Ctrl+S searches,
  Ctrl+G cancels). Only single chords: Ctrl+X Ctrl+S and Ctrl+C Ctrl+C
  would need a key sequence. The heading keys keep their defaults in both
  sets. On macOS Cmd takes the place of Ctrl where the app used Cmd
  before.
- **Stored:** `view-settings.json` keeps the chosen set and only the keys
  that differ from it (`keys.changed`), so a later change of a default
  reaches everyone who did not change that key. Choosing a set drops the
  changed keys. A key that another action has is refused with that
  action's name; a file edited by hand with one key twice gets the
  defaults back for those actions.
- **Fields:** `FieldKeys` wraps a field or a page of fields. It does
  nothing on Android and iOS, so Enter stays a new line there and the
  arrow button sends. It lets every key through while an input method
  composes, so the Enter that ends a composition does not send. A key
  that would send while sending is not possible (empty input, the chat
  works) is still taken, so it neither sends nor makes a new line.
- **Where:** Enter and Ctrl+Enter send in the AI chat, *Edit with AI*
  (Ask) and *Create image* (Make); Ctrl+Enter saves in capture and
  Append, and opens the review in *Edit text* and *Title and tags*;
  Enter makes a new line in those, as they hold note text. Esc leaves
  the chat input. The note search and *New note from clipboard* read
  their keys from the table too.
- **Not now:** the other places listed in #256 (graph, note view
  navigation, search results, dialogs, Ctrl+N/Ctrl+P between headings)
  wait for the owner's choice; adding an action to the table is enough to
  make its key configurable.
- **Tests:** the table's defaults, refused duplicates, a changed key stored
  in `view-settings.json` and read back, Reset; Settings → Keyboard; in
  the chat on Linux and macOS Enter, keypad Enter, Shift+Enter,
  Ctrl+Enter, Cmd+Enter, empty input, no send while sending, composition,
  Esc; on Android Enter adds a line and sends nothing.

## 139. Old tool results go to the model as stubs, shortened in steps (#251)

In agent chats most of every request is old tool results: notes the AI
read with `read_node`, search results with text, web pages (up to 100,000
characters each) and graph output. Every later request sent all of it
again. Now the *requests* carry a stub for a tool result that is old and
long; the transcript in `ChatSession`, the chat on screen and the saved
chat keep everything.

- **Which results:** older than *N* of my messages (a result belongs to the
  message of mine it followed; it is old once *N* more came after it) and
  longer than 2,000 characters. *N* is the setting "Shorten old tool
  results" under AI → Agent and limits, on by default, 3.
- **The stub** names the tool, its first string argument, the length and
  the first line, and says to read it again if needed:
  `[Earlier result of read_node "kgv" (12,400 characters), shortened. It
  began: "* kgv". Read it again if you need it.]`. An image given with the
  result (#129) is left out with it; the stub says so.
- **In steps, for the cache (#250):** shortening every turn would change the
  start of each request and empty the provider's cache every time. So the
  old, long results not yet shortened count up, and only when they reach
  50,000 characters are all results old enough by then shortened at once.
  Between two steps every request starts with the same bytes as the one
  before: the test `between two steps the start of the request is the
  same, byte for byte` checks it for the Anthropic and the
  OpenAI-compatible API.
- **The same requests after a restart:** the steps are not kept anywhere;
  they are found again by replaying the chat message by message, so which
  results are stubs depends only on the transcript.
- **One function:** `shortenOldToolResults` in
  `lib/ai/tool_result_shortening.dart` works on the list given to
  `ModelApi.request`, so both APIs get it, and `ai_chat.dart` only calls it
  once in `ChatSession._request`. My messages and the model's answers are
  never shortened. A single request outside the conversation
  (`ChatSession.askOnce`, #145) sends the entries it is given, unshortened.
- **The size of a chat (#201)** counts what is sent: `Chat.characters`
  counts the stubs, so the line that suggests a new chat comes later.
  Without a session (a chat read from its file whose session could not be
  made yet) the setting is not known, so the whole chat counts: the size is
  never too low.

## 140. Update check: a bounded lookup that dispose() can end, results kept, one installer (#268)

The four points left from #258 (decision 135, #247), and what the review
of #272 added:

- **The saved check time can't break the settings.** `ViewSettings.fromJson`
  reads `lastUpdateCheckTime` with `DateTime.tryParse`; a bad string falls
  back for that field only.
- **The connectivity lookup has the request's limit** (`onlineTimeout`,
  default `requestTimeout`, 15 s). A lookup that stalls, fails or throws at
  once counts as offline. Each lookup has its own `Timer` (not
  `Future.timeout`), and its first outcome wins, so a lookup that answers
  after its time-out changes neither its check nor a later lookup's timer.
- **`UpdateChecker.dispose()` ends the checker:** it cancels the timers of
  waiting lookups and ends their checks at once with the result
  "Cancelled", which is not a check: no check time is saved and the last
  result stays. Later checks on a disposed checker end the same way. The
  app's state calls it when it closes or replaces the checker. Without it,
  a closed app kept a 15 s timer, and every desktop widget test that
  starts the app failed on the pending timer.
- **A failed save of the check time keeps the result:** the found update
  is still shown; the next start checks again.
- **One installer at a time:** "Update and restart" is disabled and shows
  "Updating…" while `install.sh --update` runs; a failure enables it again
  and keeps the error's Copy action. The guard is shared by all About
  pages, so a second page can't start a second installer.

**Why:** a hanging check or a double installer run is worse than a missed
update notice, and a check the app cancelled must not count as one made.

## 141. The Linux installer is a release asset, with its checksum (#249)

**Decided:** every full release carries the installer as two assets of its
own, `install.sh` and `install.sh.sha256`. The README's first install
downloads both from `releases/latest/download/`, checks them with
`sha256sum -c install.sh.sha256`, and only then runs `sh install.sh
--update`. This replaces the "download, read, then run" from `main` of
decision 130.

- The `linux` job takes `bundle/install.sh` out of the package it just
  built and writes the asset and its checksum file with
  `tool/installer_asset.dart`. The step fails if that file is not
  `linux/packaging/install.sh`, so the asset, the package's installer and
  the reviewed source are the same file.
- The `release` job checks again before publishing: the asset against the
  package's `bundle/install.sh` (`cmp`), the checksum file against the asset
  (`sha256sum -c`), and after the upload GitHub's `digest` of `install.sh`
  against the asset's SHA-256. A mismatch stops the release before it is
  published. A pre-release has no installer asset, like it has no desktop
  packages (decision 100).
- `releases/latest` is never a pre-release or a draft, so the installer a
  reader downloads is that of the newest full release.

**Why:** CodeRabbit on #248 (CWE-494): the first install ran a script
fetched from `main`, which nothing checked, while updates check the package
against GitHub's SHA-256. Now the first install is checked the same way: a
file of an immutable release, with GitHub's digest and the checksum file to
compare. The checksum file comes from the same release as the script, so it
guards against a broken or swapped download, not against a compromised
release; GitHub's digest, shown on the release page, is the independent
copy. A pinned commit in the README would go stale with every release.

## 142. Anthropic's web search: max_uses is the limit less the pages fetched (#269)

Since #250 the request gave Anthropic's own web search the whole limit
(*Most web searches for one message*) as `max_uses` in every request of a
message, so the tools, which come first in the request, stayed the same
and stayed cached. #269 asked to keep the limit for the whole message.

- **How Anthropic counts:** `max_uses` "limits the number of searches in a
  single turn. … A turn can span several requests. A request continues a
  turn when it resumes after `pause_turn` or when its last message contains
  only `tool_result` blocks. Searches from earlier requests in that turn
  count against the limit" ([web search tool, Max
  uses](https://platform.claude.com/docs/en/agents-and-tools/tool-use/web-search-tool#max-uses),
  read 2026-11-07). One message of mine is one such turn: every later
  request of it ends in tool results only, or goes on after `pause_turn`;
  the next message starts with my text, a new turn. So the fixed
  `max_uses` already kept Anthropic's own searches within the limit; an
  extra search ends with `max_uses_exceeded`.
- **What went past the limit:** the pages the app fetches with
  `fetch_web_page` count against the same limit in the app (`webLeft`),
  but Anthropic does not see them. With 5, after 4 pages Anthropic still
  allowed 5 searches: 9 in all.
- **Decided (option 3 of the issue, with the turn counted right):**
  `max_uses` is the limit less the pages the app fetched in the message
  (`ChatSession.providerSearches`), and the tool is left out once nothing
  is left (`webLeft`, which counts searches and pages). Lowering it by the
  searches as well, as the first version of #274 did, would count them
  twice: Anthropic would then refuse searches still allowed.
- **The cache:** searches no longer change the tools. They change, and the
  provider's cache starts again, only in the request after a round that
  fetched a page, and stay the same after it. The test `searches keep the
  tools byte for byte the same; a page changes them` checks it. A new
  message starts with the whole limit again.
- **Why not the other options:** ending the tool use only once the limit is
  reached (1) still lets pages and searches together pass it; counting the
  `server_tool_use` blocks while the answer streams and stopping it (2)
  needs streaming answers, which the chat does not use.
- **The tests** use a fake API (`AnthropicTurns` in
  `test/ai/web_access_test.dart`) that keeps `max_uses` over the turn as
  the docs describe and answers further searches with `max_uses_exceeded`.
- Brave (#233) and `fetch_web_page` are counted by the app per call, as
  before.

## 143. New issues reach the Roam Tools project by a workflow in every repository (#275)

- **What:** `.github/workflows/add-to-project.yml` adds every opened,
  reopened or transferred issue to the GitHub Project "Roam Tools"
  (https://github.com/users/ChristianGeng/projects/2) with
  `actions/add-to-project`, pinned to its SHA. org-roam-mcp has the same
  file (org-roam-mcp#6).
- **Issues only, not pull requests:** one card per task. A pull request
  shows on the board through the issue it closes ("Linked pull
  requests"), so adding it too would put two cards for one task. Without a
  `pull_request_target` trigger no pull request from a fork can start a
  job that holds the token.
- **The same file in every repository**, not the project's built-in
  Auto-add: on the Free plan that covers only one repository, and a file in
  the repository is reviewed and versioned like the rest.
- **Token:** `GITHUB_TOKEN` cannot write to a project owned by a user, so
  the job uses the repository secret `ADD_TO_PROJECT_PAT`: a classic token
  with only the `project` scope (fine-grained tokens cannot reach a user's
  project) and an expiry date. How to rotate it is at the top of the
  workflow file. `permissions: {}`; the job checks out no code.
- **Closed issues** stay on the board; the project's own workflows move
  them to Done ("Item closed") and archive them later ("Auto-archive
  items"). The board needs no rebuilding.

## 144. A widget test that reads real files waits for the result, not a fixed time (#273)

- **What:** the test "Open files…" in `test/capture/bring_in_test.dart`
  repeats `tester.runAsync(Future.delayed(20 ms))` and `tester.pump()`
  until the capture screen's `TextField` appears. After 5 seconds of real
  time (a `Stopwatch`) it fails with a message that names the file. Before,
  it waited a fixed 200 ms, which was sometimes too short under the load
  of the full suite.
- **Not a fake file system:** the reader would need a way to inject one
  in `lib/`; the loop changes only the test.

## 145. "@claude" in a comment starts Claude through a GitHub Action (#281)

- **What:** `.github/workflows/claude.yml` runs `anthropics/claude-code-action`
  (pinned to its SHA, v1.0.268) when a comment on an issue or a pull
  request, a review or a review comment contains `@claude`, or a new
  issue does (not on `assigned`, so one issue does not start it twice).
  Example: "@claude review this pull request". The Claude GitHub app is
  installed on the repository.
- **Token:** the repository secret `CLAUDE_CODE_OAUTH_TOKEN` from
  `claude setup-token`, so the runs count against the owner's Pro
  subscription. Not `ANTHROPIC_API_KEY`: the API is billed per token, on
  top of the subscription.
- **Who:** only users with write access to the repository start it; the
  action checks the commenter's permission. The owner is the only such
  user, and he starts Claude only on his own issues and pull requests, so
  the issue or pull request text Claude reads as its task comes from him.
  It may push branches and write comments (`contents`, `pull-requests`,
  `issues: write`) and read CI results (`actions: read`).
- **One run at a time** for each issue or pull request (`concurrency`
  group `claude-<number>`, `cancel-in-progress: false`), so two requests on
  the same pull request do not push over each other.
- **Next to the other reviewers:** CodeRabbit now skips this repository
  ("fewer than 10 stars"), so a review by Claude is asked for by comment.
  Sourcery and Devin Review stay. GitHub runs comment events with the
  workflow file from `main`, so it works only after the merge.

## 146. "@claude" runs have no concurrency group; the fork check covers every pull request event (#284)

- **What:** `.github/workflows/claude.yml` no longer has a job-level
  `concurrency` group. The first step, "Refuse pull requests from forks",
  now runs for every event on a pull request (a comment, a review or a
  review comment), not only for comments. This replaces the point "One run
  at a time" in decision 145.
- **Why:** GitHub keeps one running and one pending run per concurrency
  group, and a newer pending run replaces the older one. So of three quick
  `@claude` requests on one thread, the middle one was never answered.
  Without the group, runs on one pull request may overlap; a push that
  loses the race fails instead of overwriting. The fork check used to run
  only for issue comments; review events from a fork skipped it and relied
  only on GitHub withholding secrets from them.
- **Source:** the same fix as ChristianGeng/trading-bot#63 and
  ChristianGeng/quant_lib#49, found by Devin in trading-bot#60 and
  quant_lib#46. The workflow now matches the template of the
  `/claude-github-action` command (cgeng-ai-skills,
  `commands/devops/claude-github-action.md`), apart from this repository's
  comment lines.
- **Changelog:** not visible to app users, so the pull request has the
  `skip-changelog` label, as #282 did (decision 48).

## 147. A live image case is tried once more after a timeout or a dropped connection (#278)

- **What:** each case in `test/live/images_live_test.dart` runs through
  `withOneRetry` (`test/live/live_retry.dart`). When it fails with a
  transient error (the provider did not answer in time, the connection
  broke, or the provider is overloaded: `AiError.passing`), it waits 30
  seconds and tries once more. Only a second failure counts, and only then
  does the weekly run open or comment on the "Live image test failed"
  issue. A case that passes on the second try says so in its result line,
  with the first error. A refused request (a wrong key, a model that is
  gone) or a failed check of the image is not retried. Transient means
  `AiError.passing`, or the text of the app's errors for a timeout or a lost
  connection that are not marked passing: a request without an answer in
  time, a broken connection to the model list, and a broken or too slow
  image download (`transientTexts`). A case may take up to 30 minutes: one
  request waits up to 4 minutes for the start of its answer and 4 for the
  body, and a Mistral case makes several requests, so the limit must not cut
  a retry short; each request still has its own timeout.
- **Accepted:** a retry may repeat work the provider already did when only
  its answer was lost: at most one extra test image (a few cents) per case
  and week, and on the Mistral path, if the answer to creating the agent
  is lost, one unused agent. A user's "Try again" in the app has the same
  effect; a false alarm in the weekly issue costs more.
- **Why:** #278 was a single stall at OpenRouter. On 2026-11-09 the
  Images API request for `google/gemini-2.5-flash-image` got no answer for
  4 minutes, until the app's timeout, while the same model through Chat
  Completions answered in 6 seconds a moment before, and the same case
  passed in 6 seconds on 2026-11-02 and 2026-10-26. A user meets such a
  stall as "did not answer in time. Try again." and tries again; the live
  test now does the same, so the issue is kept for failures that repeat.
- **Not changed:** the app. Its 4-minute timeout is generous for image
  models (they answer in seconds to about a minute), and a timeout stays
  "not passing" in `postJson`, so the chat does not retry it on its own:
  three tries of up to 4 minutes would keep the user waiting up to 12
  minutes.
- **Changelog:** not visible to app users, so the pull request has the
  `skip-changelog` label, as #282 and #285 did (decision 48).

## 148. The follow test expects a reset on the writing side too (#287)

- **What:** the test "closes a connection that takes too long" in
  `test/platform/follow_emacs_test.dart` gives `socket.done` an error
  handler, as it already did for the reading side, and stops writing once
  the app has closed the connection. The checks stay: closed in less than
  4 seconds, and no ID passed on.
- **Why:** the test writes a byte every 500 ms and never a whole line,
  until the app closes the connection after its 2-second deadline. When a
  byte is unread or on its way at that moment, the system resets the
  connection, and Dart reports the reset on `done`. Nothing listened there,
  so the error reached the test zone and failed the test now and then in
  CI ("Connection reset by peer" at `Socket.connect`, run 42357505772). A
  small test that writes into a connection the server destroys unread gave
  the same error without the handler and passed with it.
- **Not changed:** the app. Closing a slow client is what the test checks;
  the reset is the expected result of it.
- **Changelog:** not visible to app users, so the pull request has the
  `skip-changelog` label (decision 48).

## 149. No MCP server on the device (#14)

- **What:** the app has no MCP server, and none is planned. The owner
  agreed with the recommendation on 2026-11-13 and closed #14. A remote
  server for an AI on the device stays a plan for later, in #42, to build
  only if sharing (#40, #41) is not enough. The reasons:
  - **Writing needs no MCP.** An AI app shares text, and the app turns it
    into a node (#15, decision 34). That covers the Claude Android app,
    which cannot write files.
  - **Reading needs a client on the device, and there is none that fits.**
    - The Claude Android app connects only to remote MCP servers on the
      internet. The graph is private and offline on purpose (decisions 2
      and 14).
    - Claude Code on the laptop already has Emacs, the real
      `org-roam.db` and the existing MCP server.
    - An on-device model would be a project of its own.
  - **What the app needs from the server's half is built in already.** The
    graph algorithms the MCP server offers (communities, PageRank, paths)
    are views in the app (#7, decision 30). The app's database has
    org-roam's schema (#5), so the server's read-only queries would run
    on it unchanged if a client ever appears.
  - **When to look again:** when an MCP client on Android can use a local
    server (for example over a local socket), or when the Claude Android
    app can share the graph's database with a local tool. Then the
    read-only half of org-roam-mcp could serve the database the app
    builds itself (decision 23; Emacs's `org-roam.db` stays on the laptop,
    decision 3) as it is.

## 150. The AI tool text no longer says the MCP server lacks full-text search (#290)

- **What:** the description of the AI tool `org_roam_search_text` in
  `lib/ai/ai_tools.dart` ends after "with a snippet of the text around the
  match". The sentence "Not in the laptop's MCP server; the app has its own
  full-text index." is gone, and a test keeps it out.
- **Why:** org-roam-mcp v0.3.0 added a tool of the same name, so the
  sentence was wrong. The model reads tool descriptions as facts; a wrong
  one about the laptop's tools could make it tell the user something
  untrue.
- **Not changed:** the tool itself, and the app's own full-text index
  (decision 64).
- **Changelog:** the text goes only to the AI model, not to the screen,
  so the pull request has the `skip-changelog` label (decision 48).

## 151. PlantUML blocks are drawn on the device with `puml_canvas`; D2 is not (#283)

- **What:** `plantuml` source blocks are drawn on the device as `mermaid`
  blocks are (decision 41), in `lib/node_view/plantuml.dart`, with
  `puml_canvas` (MIT; parses PlantUML in Dart and paints on a Canvas).
  Both languages work side by side; the block's language decides.
  - **The result image first.** A block whose `#+RESULTS:` paragraph
    links to an image the app shows (the image `ob-plantuml` wrote with
    `:file`) is left as it is: that image is exact. Every other `plantuml`
    block gets a drawing right below it, labelled "Drawn on the device";
    tapping it opens it alone with zoom.
  - **The language is compared as written,** `plantuml`, as Emacs runs
    only that with `ob-plantuml`; `puml` or `PlantUML` stay plain blocks.
  - **`@startuml` and `@enduml` are added** around a body that has no
    `@start...` line of its own, as `org-babel-plantuml-make-body` does;
    `puml_canvas` rejects such a body otherwise.
  - **A source that cannot be drawn** shows one line with `puml_canvas`'s
    message and, when `puml_canvas` gives one (its parser, lexer and
    preprocessor do), the line in the block (for example "Expected
    TokenType.endUml, got TokenType.eof (line 6)"). The lexer and the
    parser count lines after the preprocessor; when it removed or added
    lines (`!define`, `!theme` and other directives), their number would
    not be a line of the block, so it is left out. The rest of the note
    is shown. Every error is caught, so a bad block never stops the node
    view. A source longer than 20,000 characters, or one whose macros
    expand to more than 100,000, is not drawn but shows such a line,
    because parsing and layout run while the note is shown; real diagrams
    are far shorter. (The expansion itself can only be bounded inside
    `puml_canvas`: issue ChristianGeng/puml_canvas#11.)
  - **Dark theme: on a light card.** `puml_canvas` has no theme or dark
    setting; its lines, arrows and loose text are always black. So in the
    dark theme the drawing is on a white card with rounded corners and a
    margin. Mermaid keeps its own dark theme.
  - **Cached by source** (32 at most). Unlike Mermaid's, the drawing is
    the same in both themes, so the theme is not part of the key.
  - **Shared with Mermaid:** finding the blocks, the result-image check,
    the link that stands for a drawing, the error line, the label and the
    zoom page are in `lib/node_view/diagram_blocks.dart`. Mermaid behaves
    as before; its tests are unchanged.
  - **Nothing is sent anywhere:** no PlantUML server, no WebView. An
    `!include` cannot be read and shows as the error line.
- **Why `puml_canvas`, and its limits.** The trial in #283 drew 14
  synthetic diagrams with `puml_canvas` 0.13.0 and with PlantUML
  1.2026.10. It never crashed and reported bad sources as errors with a
  line number. Sequence, state and `skinparam` diagrams were right; class,
  activity, component, use case, mindmap, Gantt and ER diagrams were
  readable but rough; `while` loops (no loop-back edge) and notes (placed
  over other text, or under the wrong class) are the weak spots; `!theme`
  is ignored without a warning. This is acceptable because the Emacs
  image wins whenever it is in the folder. The release APK grows by 2.9 MB
  (89.2 to 92.2 MB, +3.3 %, measured on this pull request's CI build):
  about 950 KB of compiled Dart code for each of the three Android
  architectures.
- **The package is young** (no verified publisher, 16 releases in one
  week of May 2026 and none since). The owner chose it on 2026-11-13
  because it is expected to mature. So its use is kept in one file,
  `plantuml.dart`: to update or remove it, change that file, the two
  calls in `node_screen.dart` and the line in `pubspec.yaml`
  (`^0.13.0`; `pubspec.lock` pins 0.13.0).
- **D2 is not drawn on the device.** There is no Dart library for D2, and
  D2.js needs WebAssembly in a JavaScript engine or a WebView. A `d2`
  block is shown only through the image Emacs wrote with `:file`, like
  any other result image.
- **Tests:** `test/node_view/plantuml_test.dart` with the synthetic
  `test/fixtures/plantuml.org`. In `flutter test` the text in a drawing
  may show as boxes, so the tests check structure (the drawing is there,
  below the block, the error line, the card in the dark theme), not
  pixels. The owner checks the drawings on the phone and on the Linux
  desktop with the node "Rendering test".

## 152. Code, verbatim and blocks in a monospace font through org_flutter's theme (#239)

- **What:** besides inline `~code~` and `=verbatim=` (decision 131),
  fixed-width lines (`: `), source blocks (highlighted or not), example
  and export blocks, and inline source blocks (`src_sh{...}`) are now in
  the platform's monospace font: in the note view, the help pages and the
  chat answers. Quote and verse blocks and the body text keep the
  document's font. Every colour stays as it was.
- **How:** org_flutter's `OrgThemeData` gets three optional text styles,
  named after the Emacs faces: `codeTextStyle` (`org-code`: inline code
  and fixed-width lines), `verbatimTextStyle` (`org-verbatim`) and
  `blockTextStyle` (`org-block`: source, example and export blocks,
  inline source blocks). They set the font and other text attributes;
  colours still come from `codeColor`, `metaColor` and `srcTheme`. The
  app sets all three to the same style, `monospaceTextStyle`
  (`monospaceFamily` with `monospaceFallback`, no size, no colour), with
  `withMonospaceCode(base)` in `lib/node_view/org_fonts.dart`, on the
  light and the dark theme. `MonospaceOrgThemes.light`/`.dark` go to the
  note view's `OrgRootWidget`, `.lightTight`/`.darkTight` to
  `MonospaceOrgText` in the chat. They are getters, because the font
  depends on the platform.
- **Why in org_flutter:** the app cannot reach these elements; they take
  their font from the surrounding `DefaultTextStyle` inside org_flutter
  (the analysis is in #239). The maintainer, amake, agreed to the three
  styles in amake/org_flutter#19 and wrote them in his pull request
  amake/org_flutter#21, an alternative to our amake/org_flutter#20.
- **The git pin:** #21 is not released yet, and the owner wants the
  change in the app now. So `pubspec.yaml` takes org_flutter from
  `https://github.com/amake/org_flutter.git`, pinned to the full commit
  `dc466eecbcd819c9f80bbff1e1f4d3ba7251ac71` (the head of #21, version
  13.4.3 in its pubspec). A commit, not the branch, so a build does not
  change when the branch moves. Once a pub.dev release contains the three
  styles, go back to `org_flutter: ^<that version>` and remove the
  comment. If #21 changes before it is merged, move the pin and run the
  tests in `test/node_view/org_fonts_test.dart`. The pin also moves
  `flutter_slidable` to 5.2.0 and `more` to 4.9.0 in `pubspec.lock`, as
  org_flutter 13.4.3 needs.
- **What replaces decision 131's workaround:** `MonospaceOrgThemeData`, a
  subclass of `OrgThemeData` that copied every colour of the base theme
  and overrode `fontStyleForOrgStyle` for `OrgStyle.code` and
  `OrgStyle.verbatim`, is removed. A plain `copyWith` with the three
  styles does the same for inline markup and reaches the blocks too.
  `MonospaceOrgText` stays: org_flutter's `OrgText` still makes its own
  themes and takes none. The fonts and fallbacks of decision 131 are
  unchanged. The app's other monospace text (chat input, diff, edit
  screens) does not use these themes and is unchanged.
- **Tests:** `test/node_view/org_fonts_test.dart`, with a synthetic note:
  in the note view, the dark theme and `MonospaceOrgText`, each element
  above gets the monospace family and fallbacks, and quote, verse and
  body text do not; the code and meta colours stay; the three styles set
  only the font, on every platform.

## 154. Anthropic: an empty answer is left out of the history, as with Mistral (#79)

- **What:** `AnthropicApi.request` in `lib/ai/ai_chat.dart` leaves out an
  assistant answer whose text is empty or only white space and that has
  no tool calls, no web searches of Anthropic's own and no `pause_turn`.
  The user blocks that follow join the user message before it, so roles
  still alternate. The chat shows "The model sent no text." for it, as
  for every provider.
- **Why:** Anthropic rejects an assistant message with empty content, and
  a text block of only white space, with HTTP 400; Claude can end a turn
  with no content after tool results. The answer was sent back as it
  came (`raw`), so the next message in that chat failed. Decision 53 did
  this for the OpenAI-compatible APIs only.
- **Left out, not replaced by a note:** an old local change (worktree
  `mistral-content-parts`, never pushed) sent "(The model sent no text.)"
  in its place, for both APIs. Leaving it out keeps one rule for all
  providers and puts no text into the history that the model did not
  write.
- **Tests:** `test/ai/ai_chat_test.dart`, "Anthropic Messages API: an
  empty answer is left out of the history": an empty answer after a tool
  round and one of only white space; the next request has alternating
  roles and no empty content.

## 155. The doc comments of ViewSettingsScope.read and change are on their own methods

- **What:** in `lib/settings/view_settings.dart`, `read()` has its own doc
  comment (the settings in use: until the file is read, the defaults or a
  change made before that; `current()` waits for the file),
  and `change()` has its doc back, describing what the code does: the
  settings are used at once, saves run in order, and if the latest save
  fails the settings go back to what the file holds and the error is
  thrown.
- **Why:** Gitar's review of #78 found `change()`'s comment sitting above
  `read()`. The fix was in a commit dropped before #78 was merged; the
  rest of that commit landed through #91. The old text also said a failed
  save leaves the settings as they were, which stopped being true with
  #72's review.
- **Not changed:** any code.
- **Changelog:** not visible to users, so the pull request has the
  `skip-changelog` label (decision 48).

## 156. org_flutter from pub.dev again: 13.5.0 (#239)

- **What:** `pubspec.yaml` takes `org_flutter: ^13.5.0` from pub.dev instead
  of the git pin to the unreleased pull request (decision 152). The lock
  file changes only org_flutter.
- **Why:** amake merged amake/org_flutter#21 on 2026-11-15 and released it
  as 13.5.0, as decision 152 planned. 13.5.0 holds the same two commits,
  rebased, plus import ordering, a format check in its CI and dependency
  updates; the app's tests pass unchanged.
- **Changelog:** not visible to users, so the pull request has the
  `skip-changelog` label (decision 48).

## 157. LaTeX blocks are drawn by the app on the desktop with `katex` (#300)

*Replaced in part by decision 162 (#308): every formula through
`org_flutter`'s callbacks, on every platform.*

- **What:** on Linux, Windows and macOS, LaTeX blocks are drawn by the
  app with the `katex` package (1.0.0; Flutter widgets on top of
  `katex_dart` 0.1.1, a port of KaTeX to Dart by the same author), in
  `lib/node_view/drawn_latex.dart`. Before, `org_flutter` gave them to
  `flutter_tex_js`, which has no desktop version, so the desktop showed
  their source. Android and iOS keep
  `flutter_tex_js` (decision 40); nothing changes there.
  - **Which formulas:** every LaTeX block: the environments
    (`\begin{...}`) and the display formulas `\[ \]` and `$$ $$`, which
    `latex.dart` already turns into blocks (decision 40). Inline formulas
    (`\( \)`, `$ $`) stay as they are (see "Not done").
  - **How, as Mermaid and PlantUML** (decisions 41 and 151): after
    parsing, each block is replaced by a link to `latex-formula.png` that
    carries the formula (a subclass of the link, so the node view's
    `loadImage` tells it from a link the note writes), and `loadImage`
    draws it. A display formula becomes the link alone, inside its
    paragraph; an environment becomes a paragraph with the link, with the
    block's indent and blank lines. The search inside a note still finds
    the formula's source.
  - **The environments are rewritten,** because `katex_dart` knows the
    environments inside a formula (`aligned`, `cases`, `pmatrix`, ...)
    but not most of the ones that stand alone: `equation` and `equation*`
    become the bare formula; `align` becomes `aligned`; `gather`,
    `gather*`, `multline` and `multline*` become `darray{c}` with the same
    lines. Every other environment is passed as it is (`align*`,
    `alignat`, `split` and the matrices work as they are).
  - **Equation numbers are lost.** `katex_dart` numbers nothing, so
    `\label{...}`, `\nonumber` and `\notag`, which it does not know, are
    removed before drawing; otherwise a labelled `equation` would show its
    source.
  - **A formula that cannot be drawn** (an unknown command, a missing
    brace) shows its source with its delimiters, in the normal text
    style, as on Android; never red text, never a crash. The `katex`
    widget would draw such a formula in red, so the app calls
    `katex_dart`'s `renderToBox` itself, which throws instead; the same
    call gives the layout that is drawn.
  - **Colour and size:** the text colour of the theme, so light on a
    dark page; KaTeX's size, 1.21 times the text size, as KaTeX's style
    sheet and so Android draw it. Unlike Android, the size follows the
    system's text scaling, as the text around it does (see decision 40,
    "Not done").
  - **Placement:** on its own line, at its start, as on Android; a
    formula wider than the text column scrolls sideways.
  - **Cached by the formula's text** (256 at most, the oldest dropped).
    The layout is in em and has no colour; the colour and size are
    applied when it is painted, so one entry serves both themes.
- **Why `katex`:** the trial in #300 compared three candidates on a
  synthetic note with real KaTeX 0.18.9 (the version Android uses). The
  owner chose `katex` on 2026-11-16: right or close on almost every
  formula, root signs and arrows included; the fastest; the smallest
  (about +0.5 to 0.7 MB APK, mostly the KaTeX fonts, since `katex_dart`
  is already in the app through `mermaid_core`). `katex_dart` renders to
  SVG too, but `flutter_svg` drops the nested SVG of root signs and
  `\vec` arrows; `flutter_math_fork` is the most exact but has had no
  release since May 2025 and knows no `equation`, `align` or `gather`.
- **Limits:** small spacing faults in nested or small formulas
  (`e^{-x^2/2}`, small denominators); no equation numbers; `gathered`
  and other environments `katex_dart` does not know show their source.
  Both packages are young, with one maintainer, so their use is kept in
  `drawn_latex.dart`: to update or remove them, change that file, the two
  calls in `node_screen.dart` and the two lines in `pubspec.yaml`
  (`katex: ^1.0.0` and `katex_dart: ^0.1.1`, which the app calls
  directly; `pubspec.lock` pins 1.0.0 and 0.1.1).
- **`loadImage` runs only while inline images are on.** In a note with
  `#+STARTUP: noinlineimages`, `org_flutter` never calls it, so the
  blocks are left to `org_flutter` there, as before.
- **Not done: inline formulas** (step 2 of #300). Through `loadImage`
  they would sit at the bottom of the line, not on the text baseline, so
  fractions and subscripts would be too high; and `loadImage` draws
  nothing while inline images are off. This needs an optional LaTeX hook
  in `org_flutter`, to be asked for upstream.
- **Tests:** `test/node_view/drawn_latex_test.dart` with the synthetic
  `test/fixtures/latex.org` (display formulas, each environment kind, a
  broken and a wide formula): the rewrite; on Linux, Windows and macOS
  the blocks are drawn by the app; on Android `flutter_tex_js` still
  draws them; the colour in both themes and the size; the broken formula
  shows its source; the wide one scrolls. The tests check structure, not
  pixels.

## 158. The README describes the app by area; developer tools are in docs/development.md (#302)

- **What:** the README says what the app is, then what it does, in short
  lists by area: graph, note view, search, capture and editing, AI chat,
  desktop. No issue numbers and no history. Then install and build, as
  before, and links to `CHANGELOG.md`, this file, `docs/releases.md` and
  the help pages. The two checks against org-roam and the database build
  moved to the new `docs/development.md`, with `<org-roam.db>` and
  `<notes folder>` instead of the owner's paths, and with `uv run` for
  the Python script. AGENTS.md has the rule.
- **Why:** almost every feature pull request added a sentence with its
  issue number to the README's first paragraph, so it grew into a second
  changelog of about 940 words with 50 issue numbers, which a new reader
  cannot use. Its "v1 in progress" was out of date. The checks against
  org-roam are tools for the owner's laptop and showed the owner's own
  paths in a public repository. Nothing said what belongs in the README,
  so nothing stopped this.
- **Not changed:** the app, and the facts of the install and build
  sections.
- **Changelog:** not visible to users, so the pull request has the
  `skip-changelog` label (decision 48).

## 159. A request refused for its content says so, and the app does not retry it (#298)

- **What:** when a provider refuses a request because of its content
  rules, the app now says "<provider> refused the request because of its
  content rules: <the provider's message>. Change the prompt and send it
  again." (the full stop only where the message has none). `postJson`
  (`lib/ai/ai_chat.dart`) treats an answer with HTTP 400, 403 or 422 as
  such a refusal when the provider's message says the request was
  flagged or blocked, or names a safety system, a content policy or
  filter or prohibited content (with a space or `_` between the words),
  moderation, copyright or a trademark (`_contentRefusal`). The last
  three count only as words, not inside a model ID or a name
  (`omni-moderation-latest`, `acme/moderation-preview`,
  `copyright_check`). For OpenRouter's "Provider returned error" the
  provider's own error in `error.metadata.raw` is read too, and shown
  after it when it is the refusal. The error is marked
  `AiError.contentRefused` and is not passing, so the app itself does
  not retry it: no automatic retry, no "send again without the image"
  for models that take no images (#129), and not the live test's one
  retry (`isTransient` says no to it, decision 147). The AI may still
  call `create_image` again in the same message; the tool result of a
  refused image tells it that the same prompt is refused again, so it
  changes the prompt or makes no image. The live image tests ask for "A blue cube and a
  green ball on a grey table, simple 3D rendering" instead of "A red
  circle on white", for every provider.
- **Why:** on 2026-11-16 the weekly live test failed (run 43881677182):
  OpenRouter's Images API with `google/gemini-2.5-flash-image` answered
  HTTP 400 "Gemini blocked this request: it was flagged for copyrighted
  or trademarked material." for "A red circle on white". That is the flag
  of Japan and close to a well-known logo; the same model with the same
  prompt through Chat Completions passed a moment before, so Gemini's
  check is not always the same. The app showed it as "OpenRouter answered
  with an error (HTTP 400). …", which does not tell a user that the
  prompt is the problem. OpenRouter's own moderation answers HTTP 403
  ("Your input was flagged"), which the app showed as a refused API key.
  A chat that had sent an image took such a refusal for a model without
  image input and stopped sending images.
- **Not changed:** other refused requests (a wrong key, a model that is
  gone, a wrong request) keep their messages. A model that answers with
  HTTP 200 and no image, as Gemini may do for its safety check, still gets
  "sent no image". The long infographic prompt of the Mistral case stays.
- **Changelog:** users see the clearer message, so the pull request has
  an entry.

## 160. The notes folder on the computer with Emacs is a setting (#303)

Numbered 160, not 159: another open branch may take 159.

- **What:** the root of the absolute paths in the app's database (decision
  23) was a constant in `lib/graph/graph_index.dart`: the owner's
  `org-roam-directory`. It is now the setting "Notes folder on the
  computer with Emacs" in Settings, under "Note files", on every
  platform: the full path of `org-roam-directory` on the computer that
  runs Emacs. Stored in `view-settings.json` as `emacsRoamDirectory`;
  missing or empty means not set. Spaces at the ends and a slash at the
  end are removed, and backslashes become slashes. A value with a line
  break inside (only a file edited by hand can have one) also counts as
  not set: the marker below keeps the root on one line.
- **Not set:** on Linux, Windows and macOS the root is the notes folder
  the app reads, as chosen (plus `/roam` when the chosen folder holds
  `roam/`), so the paths are real paths on that computer. On Android the
  folder has no path, so the root is `/notes/<folder name>` (plus `/roam`
  as above), for example `/notes/org/roam`: readable, and never a path of
  the device or of a person. A slash or a line break in the folder name
  becomes `_`. `databaseRoot` in `graph_index.dart` decides
  it.
- **When it changes:** the index is rebuilt. The marker next to the
  database (`org-roam.db.folder`) now holds the folder, the root and the
  parser, one per line; an index with another root counts as another
  index, so the folder screen reads every file again and replaces the
  index in one transaction, as for another folder. The folder screen
  indexes again as soon as the setting changes. A scan that started
  before the change (also the first one, and one that stopped waiting
  for slow settings after 1 s) checks the setting again before it stores
  the index; if it changed, it stores nothing and scans again below the
  new root. Rewriting the stored
  paths in place was not chosen: the path is also inside the `FILE`
  property of every node's `properties` list, and a rebuild already
  exists and is safe.
- **For existing installs:** the marker from before has no root, so the
  first start after the update rebuilds the index once. The owner sets
  the setting once to the old path to keep the old paths in the
  database; until then Android stores them below `/notes/...`.
- **What does not change:** the graph, the AI tools and the full-text
  search keep paths relative to `roam/`; the AI tools' results are
  compared with the MCP server by file name (#58). Only queries on the
  database file itself, such as the MCP server's, see the root.
- **Why:** the constant was the owner's home folder in a public
  repository, and gave everyone else wrong paths. The older entries of
  this file no longer show the owner's paths either (decisions 3 and 23
  say `<org-roam.db>` and `<notes folder>`), and
  `test/fixtures/ai_tools_expected.json` no longer holds the path of the
  owner's checkout: its sample paths start with `/notes/roam`, which
  `tool/ai_tools_expected.py` now writes. Git history is not rewritten.
- **Tests:** `test/graph/graph_index_test.dart` (the root for each case,
  the marker, and on a real database file that `files.file` and
  `nodes.file` follow the root and another root rebuilds the index);
  `test/widget_test.dart` (not set, set from the first index, a change
  rebuilds below the new root, a change or late-loaded settings during
  the first scan's listing index once below the new root); `test/settings/settings_screen_test.dart`
  (the row shows, saves and clears the value; the default on the
  desktop; the JSON).

## 161. A failed save before the settings file is read ends with the file (#296)

- **What:** in `ViewSettingsHost` (`lib/settings/view_settings.dart`),
  when the latest change's save fails, the settings go back to what the
  file holds; before the file is read, that is the defaults. Now, when
  the file is read after such a failed save, and no save has succeeded,
  its settings are used. A change still saving, or saved, when the file
  is read keeps winning over the file, as before.
- **Why:** reading the file updated only the fallback, not the settings
  shown, once any change was made, so the screen kept the defaults until
  the next change or restart.
- **Tests:** `test/settings/view_settings_host_test.dart`.

## 162. LaTeX through org_flutter's callbacks: `katex` on every platform (#308)

Numbered 162, not 161: #309 took 161.

- **What:** every LaTeX formula, inline and block, is drawn by the app
  with `katex` (decision 157) on every platform, Android included,
  through two callbacks that `org_flutter` hands LaTeX to:
  `loadLatexInline` and `loadLatexBlock`
  (amake/org_flutter#23, agreed in amake/org_flutter#22).
  `org_flutter` no longer depends on `flutter_tex_js`, and neither does
  the app. The callbacks are in `lib/node_view/drawn_latex.dart`; the
  note view and `MonospaceOrgText` (AI chat answers) pass them to
  `OrgRootWidget`.
  - **Inline formulas** (`\( \)`, `$ $`): a `WidgetSpan` aligned to the
    alphabetic baseline, so the formula's baseline is the line's
    (`RenderFormula` reports it: the ink margin plus the formula's
    height above its baseline). `org_flutter` gives the widget the style
    of the text around it as its `DefaultTextStyle`, so a formula in a
    headline has the headline's colour. Size: 1.21 times that text size,
    as KaTeX's style sheet. Where display formulas are still inline (the
    chat does not run `withDisplayFormulas`), they are laid out in
    display style. A line of text cannot scroll, so an inline formula has
    its own sideways scroll view, as wide as the line at most (which
    reports the formula's baseline): one wider than the line can be read
    to its end, as a block can. A formula given less room than it needs
    is cut to its box, never painted over the text next to it. The scroll
    view is there for every inline formula, also one that fits: whether
    it fits is known only during layout, and choosing the widget then
    (`LayoutBuilder`) breaks the dry layout and intrinsic sizes the line
    of text asks of it. The cost is one `Scrollable` per inline formula.
    One that fits takes no drags (Flutter's scroll physics accept none
    without anything to scroll), so a sideways swipe on it reaches what
    is around it, and a mouse drag still selects text; tests check both.
  - **Blocks** (environments, and the display formulas that
    `withDisplayFormulas` turns into blocks, decision 40): as in
    decision 157 (the environments rewritten, `\label`, `\nonumber` and
    `\notag` removed, display mode, text colour, 1.21 times the text
    size). `org_flutter` places the widget in a container that scrolls
    sideways, so the app's own scroll view and width limit are gone; the
    widget has the formula's own size.
  - **Tags:** `katex_dart` accepts `\tag{x}` and `\tag*{x}` but draws
    nothing for them, and fails on some tagged environments (an `align`
    whose rows have tags); `flutter_tex_js` drew them. `layOutTagged`
    draws each tag 2 em after its formula or row, `(x)` (`x` for the
    starred one), each tag on its own: as text, upright, as amsmath and
    KaTeX set it (`\tag{N2}`, `\tag{$b_1$}`); where `katex_dart` cannot
    lay that out (`\tag{a_b}`, `\tag{2^{n}}`), as math; where neither
    can be laid out, that tag is left out. If the formula still cannot
    be laid out with its tags (a tag in an array's column spec), it is
    drawn without them, so a tag never makes the whole formula show its
    source. This applies to blocks and to display formulas that are
    still inline. KaTeX sets the tag at the right edge of the page; a
    block here sits in a container that scrolls sideways and has no page
    width, so the tag follows its formula. A tag without its closing
    brace is left to `katex_dart`.
  - **A formula `katex_dart` cannot lay out** (an unknown command, a
    missing brace): the callback returns null, and `org_flutter` shows
    the source with its delimiters in the code style, as `~code~`. Before,
    the desktop showed a broken block in the normal text style.
  - **Text scaling:** the app has no text size setting of its own; the
    system's text size reaches it as `MediaQuery`'s `textScaler`.
    `org_flutter` sets that scaling to 1 inside `OrgRootWidget`, so a
    note's text keeps its size when the system's text is larger, and so
    does a formula (it takes the size of the text style; the scaling
    the #301 code applied was 1 there). A test sets the system's text
    size to 2 and checks that text and formulas keep their sizes
    together. Larger note text with the system setting would be a change
    in `org_flutter` (decision 40, "Not done").
  - **The layout cache** stays (256 formulas, the one used longest ago
    dropped), now keyed by the formula and its mode (inline or display).
    Tests empty it before and after each test.
  - **Screen readers** read the formula's source, inline and block.
  - **A limit and a log:** `katex_dart` lays out on the UI thread, so a
    formula longer than 4000 characters (`maxFormulaLength`; a long
    `align` in a note is a few hundred) is not laid out and shows its
    source, so that a huge one from an AI answer or a paste cannot stop
    the app. A broken formula (`katex_dart`'s `ParseError`) shows its
    source silently; any other error of the renderer shows the source
    too and is logged with `debugPrint`.
  - **Search, "Only matching sections":** `org_parser` looks for the
    pattern in a formula's delimiters and body one at a time, so a
    search for a whole formula (`\[ a + b \]`) found no match and
    folded its section away. On the desktop the #301 links matched the
    whole source; on Android, and for inline formulas everywhere, it
    never worked. `MatchingSections` now also matches a formula of the
    section's own heading or body as written. The formula itself is not
    marked, as before.
- **Removed:** the #301 detour (decision 157): blocks are no longer
  rewritten into links to `latex-formula.png` (`withDrawnFormulas`,
  `FormulaLink`, `loadDrawnFormula`), so `loadImage` no longer draws
  formulas; the split by platform (`flutter_tex_js` on Android and iOS);
  `flutter_tex_js` itself and the mocks of its channel in the tests.
  With the links gone, formulas are drawn also in a note with
  `#+STARTUP: noinlineimages` (`org_flutter` calls the LaTeX callbacks
  whether inline images are on or not).
- **Why:** decision 157 left inline formulas out, because through
  `loadImage` they would sit at the bottom of the line, and on Android
  `flutter_tex_js` ran KaTeX in a WebView. With the callbacks, one
  renderer, offline and without a WebView, draws every formula in the
  same way on every platform, on the baseline, and the app needs no
  link rewriting.
- **org_flutter 14.0.0:** `pubspec.yaml` takes `org_flutter: ^14.0.0`
  from pub.dev. While amake/org_flutter#23 was open, the branch pinned
  the fork's commit 4920ace87dcbba6cd1a343fd8aae340fcf36a86e
  (ChristianGeng/org_flutter), as decision 152 did for #21; amake merged
  it as a7856ec and released it as 14.0.0, whose LaTeX code is the same
  as the commit's (only the doc comments of the two callbacks are
  shorter). The lock file changes only org_flutter. This closes #300
  as well.
- **Limits:** as in decision 157 (small spacing faults, no automatic
  equation numbers, environments `katex_dart` does not know show their
  source).
  On Android, formulas now look like the desktop's, not like KaTeX in a
  WebView.
- **Tests:** `test/node_view/drawn_latex_test.dart` with the synthetic
  `test/fixtures/latex.org` and `test/fixtures/roam/20240112120000-mu.org`:
  the environment rewrite; the callbacks (an inline formula is a
  baseline `WidgetSpan`, an inline display formula is in display style,
  null for a broken formula); in the node view every formula is drawn by
  `katex` on every platform; a broken formula shows its source in the
  code font; the colour in both themes and the size; a formula in a
  headline has the headline's colour; the inline formula's baseline is
  the line's; screen readers; a wide formula scrolls; the chat draws
  formulas; the cache. `test/node_view/latex_test.dart` keeps the
  display formula tests.

## 163. A change made before the settings file is read keeps the file's other settings (#310)

Numbered 163, not 162: #311 took 162.

- **What:** in `ViewSettingsHost` (`lib/settings/view_settings.dart`),
  a change made before the file is read counts only with the fields it
  chose: the fields given to `ViewSettings.copyWith` (also one set to
  the value it already had, such as the default split of a double tap
  on the divider), and the fields that differ from the settings shown
  then, compared as JSON (so also `lastUpdateCheckTime` and
  `lastSeenVersion`, which `ViewSettings.==` leaves out). `copyWith`
  remembers the fields it was given, outside `==` and the JSON. The
  keys are compared key by key: a changed key keeps the file's other
  keys; another key set replaces them all, as choosing a set on the
  Keyboard screen does after the read (`KeyBindings.withSet`).
  Once the file is read, the changes are made on the file's settings,
  in order, and shown. A change whose save failed is undone and left out
  (decision 161). A file that cannot be read gives the defaults with the
  changes.
- **The second write:** if a save made before the read already wrote
  the file, the host writes it again with the file's settings and the
  changes that saved. This write waits for the saves already started
  and comes before any later change. If it fails, the screen is not
  told; an `Error` (a mistake in the code, not a full disk) is caught
  too, and logged with `debugPrint`.
- **Reading before writing:** `FileViewSettingsStore` finds its file
  once and shares it between load and save, so a load reads the file
  before a save called after it writes it. Before, each looked up the
  support folder; on Linux that takes other steps when the folder is
  created, so the save could have written first.
- **Settings shown:** the host keeps every new settings object, also one
  that `==` calls equal, and notifies when anything saved (the JSON)
  differs, so screens rebuild and their callbacks copy the new
  settings. Before,
  `ValueNotifier` kept the older object, so a change to
  `lastUpdateCheckTime` alone, or the file's value of it, was lost at
  the next change.
- **Why:** before the file is read, `ViewSettingsScope.read` gives the
  defaults, so a screen that changes one field saved the defaults plus
  that field. That save replaced the whole file, and the file read later
  was ignored, so the file's other settings were lost.
- **Not chosen:** a change as a function on the settings
  (`(s) => s.copyWith(...)`) states exactly what a screen changes, but
  every caller of `ViewSettingsScope.change` would change (about 20, in
  six files). Holding back saves until the file is read avoids the
  window below, but still needs the fields above, and a read that is
  slow or hangs would hold back every save and its error message.
  Making every screen wait for `whenLoaded` (#81): the host is one
  place, the screens are many.
- **Limits:**
  - Between the early save and the second write, the file holds the
    change without the other settings; closing the app in that moment
    leaves it so.
  - A key reset to the set's default before the read is not seen as a
    change (the defaults shown have no other key for it), so a key the
    file changed stays.
  - After a failed second write, the file holds the early change alone.
    The screen keeps showing all settings, and the next change that
    saves writes them all; but a change that fails first goes back to
    what the file holds, so the screen drops the file's other settings,
    and they are lost.
- **Tests:** `test/settings/view_settings_host_test.dart`.

## 164. katex, katex_dart and puml_canvas from the user's forks

Numbered 164: #314 took 163.

- **What:** `pubspec.yaml` takes `katex` and `katex_dart` from the
  owner's fork of the katex monorepo,
  `https://github.com/ChristianGeng/katex.git` (paths
  `packages/katex` and `packages/katex_dart`), and `puml_canvas` from
  `https://github.com/ChristianGeng/puml_canvas.git`, each pinned to a
  full commit, as decision 152 did for org_flutter: a commit, not a
  branch, so a build does not change when the branch moves.
  - katex and katex_dart: `128bec1171db0a6c1e5816de6a2a01a82fb4d8d2`.
    On top of katex 1.0.0 and katex_dart 0.1.1 it sets nested
    superscripts and subscripts (`e^{-x^2/2}`, `x_{y_i}`) at the script
    size, as KaTeX does (ChristianGeng/katex#3, PR
    ChristianGeng/katex#6, offered upstream as orestesgaolin/katex#9),
    and aligns the columns of `array`, `matrix` and `align` (centred,
    right and left as the column spec says;
    ChristianGeng/katex#5, cherry-picked from upstream PR
    orestesgaolin/katex#7 by MELLATI Fatah).
  - puml_canvas: `b1634775327be0222a7b3e161cd68a01396c0ba8`. On top of
    0.13.0 it draws the loop-back and exit edges of activity `while`
    loops (ChristianGeng/puml_canvas#12), places notes in class and
    sequence diagrams (`note right of`, ChristianGeng/puml_canvas#13),
    and takes an optional `fontFamily` on `PumlView`, the measurer and
    the renderer (ChristianGeng/puml_canvas#1, offered upstream as
    battlecook/puml_canvas#3).
- **katex_dart twice:** `katex` asks for `katex_dart: ^0.1.0` from
  pub.dev. The fork's `packages/katex/pubspec_overrides.yaml` points it
  at the sibling folder, but a dependency's overrides do not apply in
  the app, and pub does not accept one package from two sources. So the
  app also lists `katex_dart` under `dependency_overrides`, with the same
  URL, path and commit. The lock file changes only these three packages
  (hosted to git; the versions stay 1.0.0, 0.1.1 and 0.13.0).
- **Why:** both upstreams have been quiet for months (as of
  2026-11-24, orestesgaolin/katex has no commit since July 2026,
  battlecook/puml_canvas none since May 2026), and the owner wants the fixes in the app now.
- **Back to pub.dev** once upstream releases these fixes: then
  `katex: ^<that version>`, `katex_dart: ^<that version>` and
  `puml_canvas: ^<that version>`, the override removed and the comments
  shortened. A new fix in a fork moves its pin; run the tests after.
- **What stays:** the app's own LaTeX workarounds (decisions 157 and
  162: `gather` and `equation` rewritten, `\label`, `\nonumber` and
  `\notag` removed, tags drawn by `layOutTagged`); the forks do not
  change those. `lib/node_view/plantuml.dart` does not pass a
  `fontFamily`: without one, puml_canvas draws as before. Giving
  diagrams a font of the app's own is a possible follow-up.
- **Tests:** none changed; all of `flutter test --exclude-tags live`
  passes with the forks. A check of the Linux app under `xvfb-run`
  with a synthetic note showed the nested scripts at script size, the
  columns of a `pmatrix` centred, an `align` aligned at its `=`, a
  `while` loop with both its edges and a class diagram's note to the
  right of its class.

## 165. An image model that answered without an image is asked once more (#320)

- **What:** `makeImage` (`lib/ai/ai_images.dart`) asks once more when
  the image model finished normally but sent no image, with
  `imageRetryInstruction` ("Generate an image. Do not answer with text
  only.") before the prompt. If the second answer has no image either,
  the error is `answeredWithoutImage`: "The model answered without an
  image. Try asking more directly, e.g. 'Create an image of …'." The
  provider's answer, the HTTP status, provider, model and API stay in
  the error's details (copy button, #180). Never more than one retry.
- **When:** (1) the Images API (also the chat API) answers HTTP 400
  with `error.metadata.finish_reason` "STOP", or, without a finish
  reason, with a message that the model could not generate an image;
  `block_reason` null or missing. OpenRouter answers so for Gemini:
  `Gemini could not generate an image (STOP)`. The check reads the JSON
  of the answer, not the provider's name, so another gateway with the
  same answer is handled the same way. (2) The chat API (Gemini Image
  through Vercel with "EU only", or set by hand) answers HTTP 200 with
  text and no image, with `finish_reason` "stop", OpenRouter's
  `native_finish_reason` "STOP" where it is given, no `refusal` and no
  image entry: the same case, without an error status. When the second
  answer is HTTP 200 without image data, on either API, the plain
  message is shown too.
- **Not retried:** a content refusal (#298, decision 159): the
  existing refusal message, one request. Also a `block_reason`, a finish
  reason other than STOP (SAFETY, IMAGE_SAFETY, PROHIBITED_CONTENT and
  the others), a message with such a word (also with STOP), a chat
  answer that ended with `content_filter` or `length` or that has an
  image the app cannot read, a request that got no HTTP answer, and any
  other HTTP 400. Mistral keeps its
  own retry (#181); DashScope (Qwen) is unchanged, because its answers
  without an image have not been seen.
- **Why:** with finish reason STOP and no block reason the model was
  not refused; it answered with text or nothing. The same prompt with a
  plain instruction to draw often gives the image. A second request can
  cost tokens even when it sends only text, so there is one at most. A raw "HTTP 400" read like a fault of
  the app or a refusal.
- **For the chat's `create_image`:** the retry happens inside
  `makeImage`, so the AI gets the plain message as the tool's error
  only after both requests.
- **Prompt length:** the instruction and a space take 49 characters. So
  that the second request is not longer than the first could be,
  `maxImagePrompt` for the Images and the chat API is 4000 less these
  characters (3951); DashScope (800) and Mistral (4000) are not
  retried this way and keep their limits.
- **Tests:** `test/ai/ai_images_test.dart` (STOP then an image: two
  requests, the second with the instruction; STOP twice: two requests,
  the plain message; a refusal with `block_reason`: one request, the
  refusal message; no retry for safety reasons or other 400s; the chat
  API cases), and a widget test in `test/edit/image_screen_test.dart`
  (the plain message shown, the answer in the copied details).

## 166. A change to the view settings is a function of the current settings; nothing is saved before the file is read (#315)

- **What:** in `lib/settings/view_settings.dart`,
  `ViewSettingsScope.change` takes a `ViewSettingsChange`, a function
  from the settings to the changed settings
  (`change(context, (s) => s.copyWith(theme: theme))`), and the host
  makes it on the settings as they are then. Every caller passes only
  what it sets; the form that took a whole `ViewSettings` is removed.
  The Keyboard screen makes `withKey`, `withSet` and `reset` on the
  keys in use then, so a key another action got meanwhile is refused
  (`KeyTaken`) and shown, as in its dialog. The dialog "Notes folder on
  the computer with Emacs" sets nothing on a Save without an edit. Its
  "Not set" is always saved, also when the dialog opened with nothing
  set: before, it was skipped then, and a folder read while the dialog
  was open stayed.
- **Before the file is read:** a change is shown at once, made on the
  defaults and the changes before it, but nothing is written. When the
  file is read, the changes are made again, in order, on its settings,
  which are then shown and saved. Saves wait for the read and for each
  other. So a change may be called twice and must use only its argument
  and values taken before. A change that throws on the file's settings
  (a key that another action has there) is left out and handled as a
  failed save: the error is thrown to its caller.
- **Replaces parts of 161 and 163:** the second write after an early
  save is gone, because no save writes the file without its other
  settings any more; so is the window in which closing the app left it
  so, and the case of a failed second write. The record of the fields
  given to `copyWith`, and the comparison of the settings and keys field
  by field, are removed: the function says what changes. A key reset
  before the read now resets the file's key too. What stays: a failed
  latest save shows what the file holds (#296), and
  `FileViewSettingsStore` finds its file once for load and save.
- **Why:** a screen that built its settings from `read(context)`,
  waited (for a dialog) and then saved them overwrote what was loaded or
  changed meanwhile with its old copy; field by field merging helped
  only before the read. The second write (#314) was not retried.
- **Not chosen:** keeping the early save and retrying the second write
  at the next start. The file has already lost its other settings by
  then, so they would have to be stored a second time until the write
  succeeds. Decision 163 did not choose holding saves back because it
  still needed the fields and would delay saves and their errors; the
  fields are no longer needed, and a save of `FileViewSettingsStore`
  already waits for the same folder lookup as the read.
- **Limits:**
  - If the app closes before the file is read, an early change is not
    saved; the file stays as it was.
  - A read that never ends holds back every save and its error message.
  - In the dialogs "Emacs command" and "Folder for new images", Save
    sets the value the dialog shows, also when the user did not edit it,
    over a value read or changed while it was open; only that field.
- **Tests:** `test/settings/view_settings_host_test.dart` (a screen that
  waits and then sets one field keeps the others; a dialog opened before
  the read; no save before the read; a refused key), and
  `test/settings/settings_screen_test.dart` (a key dialog open while
  another key changes). The older tests that finished a save before the
  read now finish it after the read; those of the second write are
  removed with it, and a few that now test the same order are merged.

## 167. A LaTeX tag in the middle of a row is drawn at the row's end (#313)

- **What:** `withDrawnTags` (`lib/node_view/drawn_latex.dart`) draws a
  `\tag` or `\tag*` that stands before the end of its row after the row's
  mathematical content (`a &= b \tag{1} + c` is drawn as `a &= b + c (1)`).
  The row ends at the next `\\`, `\cr` or `\end` of the same level, or at
  the end of the formula; a row that ends in a `%` comment ends where the
  comment starts, so the tag is never inside the comment. Several tags of
  one row keep their order. A space is left where a moved tag stood, so
  the commands around it stay apart (`\sin\tag{1}h` is not `\sinh`).
- **Why:** amsmath and KaTeX put the tag at the end of the row, whatever
  stands after it. A tag in the middle of a row was drawn in the middle,
  which no TeX renderer does.
- **Which tags stay where they stand:** only a tag at row level moves:
  outside braces, and directly in the formula or in the formula's own
  environment, one of `align`, `aligned`, `gather`, `multline`, `split`,
  `equation` (and their starred forms). Every other tag is drawn where it
  stands, as before: a tag in braces (`\text{}` or another argument), in a
  nested environment that began before it (`cases`, `array`, matrices, or
  an `aligned` inside the formula's `aligned`), in an array's column spec,
  or in a comment.
  A tag with only white space after it in its row is not moved (it is
  already at the end). With `drop`, no tag is moved.
- **How:** one walk through the formula (`_Scan`) keeps the brace depth and
  the open environments from its start and skips comments (`%` up to the end
  of the line; `\%` is not one). Row breaks and `\end` inside braces, inside
  a comment or inside an environment that begins after the tag do not end
  its row; `\begin` and `\end` inside braces open and close nothing. A
  later tag's argument is read whole, as the tag itself is read, so a `%`
  in it does not end the row inside it.
- **Safety net:** should the move fail on a formula it does not foresee,
  `withDrawnTags` draws every tag where it stands, as before #313, so the
  formula is still drawn rather than shown as source.
- **Tests:** `test/node_view/drawn_latex_test.dart`.

## 168. Several notes folders are parts of one graph (#334)

- **What:** the app reads a list of notes folders, not one. The folder
  chosen so far is the first entry and nothing has to be set again; "Add
  notes folder" in "Folder and index" adds further ones (Android: the same
  folder picker and persisted permission as the first folder; desktop: the
  folder dialog). Each further folder is a *part* of the graph, scanned like
  `roam/`: recursively, with the same exclude rules (`daily/`, Syncthing's
  files, conflict copies). Its notes are in its `roam/` if it has one or is
  one, else in the folder itself. All notes go into the same database, so
  `id:` links resolve across parts.
- **Why:** the private notes live in their own repository and reach the
  phone as a separate Syncthing folder (a symlink does not survive
  Syncthing). #330 to #333 (create in a part, filter, links to notes not on
  the device, hide a part from the AI) need to know which part a note is
  from.
- **Paths:** the first part keeps its paths as they were. A note of another
  part has the path `@<folder name>/<path in the folder>` in the app, so two
  parts can hold a file of the same name (`lib/graph/notes_parts.dart`).
  A prefix is never the first part of one of the first folder's own paths:
  with a note `@private/a.org` in the first folder, a folder named
  `private` gets `@private 2/`, so no note hides another and no edit goes
  to the other folder (review of #335). `RoamGraph.parts` and
  `RoamGraph.partOf(path)` give a note's part. Each part keeps its own
  directories and files, for edits and for images in its notes: a `..`
  in an image link resolves inside the note's own folder (above its
  `roam/` if it has one), never into the first folder; above that folder
  it is not followed, as for the first folder. The
  database keeps org-roam's schema: no column is added; a file's part is
  told by the root its absolute path starts with.
- **Folders inside each other are refused:** "Add notes folder" (and
  choosing the first folder) refuses a folder that is inside one of the
  graph's folders or contains one, with a message; the graph stays as it
  was. On Android the folders are compared by their tree document IDs; on
  the desktop by their absolute paths (a slash at the end, and on Windows
  the case, do not count), without resolving symbolic links, so a link to
  a folder of the graph is not caught. The same folder again, in any
  spelling, adds nothing.
- **Write access, history:** an edit checks the write access of the
  note's own folder, and "Choose it again" picks that folder: for a
  further folder it renews that folder's access (`regrantFolder`, a
  request code of its own on Android, which also keeps the folder asked
  for across a recreated activity) and adds nothing; another folder picked
  there, also another of the graph's, is refused without taking any
  access. It is not held back by the text not saved of
  the editor whose save was refused. The edit
  history of a further folder's note is kept under that folder's URI and
  the note's path in it, not under the prefix, which can pass to another
  folder of the same name when one is removed; the first folder's keys
  are as before.
- **Android picker:** adding and choosing use two request codes, so an
  add that returns after Android recreated the app is still an add, never
  a new first folder.
- **Emacs path per part (#303):** the setting "Notes folder on the computer
  with Emacs" is per folder. The first folder keeps the old value
  (`emacsRoamDirectory`); further folders have an entry by their URI in
  `emacsRoamDirectories`, set in "Folder and index". Not set: the folder's
  own default root (decision 160). Two parts never share a root, and no
  root is inside another: a file's part is told by its root. A default
  root that would be gets ` 2` added; a default root inside another root,
  where no suffix helps (`/notes/private` below a set `/notes`), leaves
  that folder unread with the reason, as a set one does. A folder not read
  for its root stays a part, without files and with a root no stored path
  can start with, so the other folders keep their prefixes and the index.
  On Windows roots are compared without case. A root the user set is kept as
  typed: one that is the same as another folder's set root, inside it or
  containing it is not saved (a message says why); one that meets the
  first folder's root at index time leaves that further folder unread,
  with the reason in "Folder and index", until it is changed. Removing a
  folder forgets its setting. The index marker names all folders and
  roots, so a change of folders or paths rebuilds the index once.
- **A folder that cannot be read** (access lost, or on the desktop a
  listing error) is named in "Folder and index" with "Remove"; the other
  folders are indexed. It stays in the marker with the root the index
  had for it, so a folder that is away for a while does not rebuild the
  index of the others; its notes leave the graph until it is back. The
  scan and the background check take that root from the index's marker.
  Android keeps each folder's display name when it can read it, so a
  folder that cannot be read keeps its name, prefix and default root.
  Changes to the saved folders on the desktop run one after another and
  replace `folder.json` whole. While an editor has text not saved, no
  folder is added or removed.
- **Duplicate IDs:** an ID found in two parts is reported as before (the
  "duplicates" list names both files); the database keeps the first node,
  as org-roam does. The nodes left out are kept in a table of the app's
  own, `duplicate_nodes`, beside org-roam's (as `note_text`), so the report
  stays after a restart, when unchanged files are not read again.
- **Storage:** desktop `folder.json` keeps `path` (first folder) and gets
  `more` (list); Android's preferences keep `tree_uri` and get
  `more_tree_uris`. An older state has neither and reads as one folder.
  The interface is `MoreFolders`, separate from `FolderAccess`, so a
  platform without it reads one folder.
- **Left for the issues that build on this:** creating notes in a part
  (new notes still go to the first folder), filter by part, links to
  missing notes, and AI visibility per part. An Emacs path of an added
  folder is not carried over when that folder is chosen as the first.
- **Tests:** `test/graph/notes_parts_test.dart`,
  `test/folder/more_folders_test.dart` (also the review of #335),
  `test/settings/more_folders_settings_test.dart`,
  `test/folder/desktop_folder_access_test.dart`.

## 169. The folder access walks only `roam/` and no hidden directory (#338)

- **What:** `listFiles` (the scan and the change check, on the desktop and on
  Android) skips every directory whose name starts with a dot (`.git`,
  `.claude`, `.stfolder`, `.stversions`, …), at any depth. A folder that has
  a `roam/` (and is not called `roam`) lists its own files but enters only
  `roam/`; its other directories are not listed. A folder without `roam/`
  (a further folder, decision 168) is walked whole, as before, minus hidden
  directories. Hidden *files* are still listed; `isRoamFile` filters them.
  Whether the folder has a `roam/` is decided from the names in its listing,
  exactly as `roamPrefix` does, not with `Directory.exists`, which on a disk
  that ignores case also finds `Roam/`. Symbolic links inside `roam/` are
  followed as before (a private part linked in as `roam/private`).
- **Why:** on a measured desktop setup the 30 s check walked about ten times
  as many files as `roam/` holds (agent worktrees in `.claude/`, `.git/`),
  with a `stat` each, keeping a core 15 to 20 % busy for 17 s of 30 s and
  building a new list each time.
- **Consequence:** a change outside `roam/` is not a change. Images that a
  note links outside `roam/`, and conflict copies outside it, are not found
  any more; the graph never read other notes there. Android's
  `FolderAccess.kt` does the same with `skipHidden` and `roamName`.
- **Left:** reacting with `Directory.watch` and the cache limits are steps 2
  and 3 of #338, not done here.
- **Tests:** `test/folder/desktop_folder_access_test.dart` ("what is walked"):
  an unreadable hidden or top-level directory proves it is not entered, a
  symbolic link inside `roam/` is followed, `Roam/` is not taken for `roam/`.
  The Android code has no unit test; the rule is the same.

## 170. Places for new notes, set on each device (#330)

- **What:** the setting "Places for new notes" (`ViewSettings.notePlaces`,
  `lib/capture/note_places.dart`) lists the folders a new note can go to,
  each an app path (empty for `roam/` itself, `private/general` inside it,
  `@private/general` in a further folder, decision 168) with the tags its
  notes get; the first is the default. The capture screen offers them as
  "Place" when there are two or more; a note captured from a note, and a
  new note made for a link, go to the place that holds that note most
  closely (`notePlaceFor`), else the default. The AI's `create_node` gets
  a `place` parameter with the places as its values. A place's tags are
  added to the note's own. `NoteWriter.create` and `createFile` take any
  app path: the note's folder (decision 168) is found from its prefix,
  its write access is checked, missing directories are made, and nothing
  outside its notes is written. Without places nothing changes: new notes
  go to `roam/` without tags of their own.
- **Why:** the notes are split into work, general and private parts in
  two repositories. In Emacs the capture templates `w`, `g` and `p` put a
  new note in its part with its tag (`:internal:`, none, `:private:`); the
  app put every new note in the work part, so a private thought written on
  the phone went to the employer's repository.
- **Per device:** the same part has a different app path on each device:
  `private/general` on the laptop, where the private repository is a
  symbolic link inside `roam/`, and `@private/general` on the phone, where
  it is a further notes folder. So the places are a device setting, set
  once in "Folder and index", not part of the notes.
- **Consequence:** `roam/` holds every note of the first folder but none
  of a further folder (`@…`), so a note made from a note in a further
  folder without a place of its own goes to the default place. Undoing a
  deletion now writes a further folder's note back into its own folder.
- **Tests:** `test/capture/note_places_test.dart` (paths, tags, the place
  of a note, the setting, the capture screen),
  `test/folder/more_folders_test.dart` ("new notes in a place"),
  `test/edit/add_link_test.dart`, `test/ai/agent_tools_test.dart`.

## Recommended, not decided

No recommendation is waiting for a decision. The comparison below is kept
as background for choosing Flutter (#1).

### Flutter or PWA

This comparison is from 2026-10-11, when the graph was planned in a WebView
with Cytoscape.js. Since decision 24, Flutter draws the graph itself; the
reasons for Flutter below still hold.

A PWA was also suggested. Two common objections to it do not hold:

- **Graph size is not a reason against a PWA.** 452 nodes and 2519 edges
  are small for browser graph libraries (Cytoscape.js, Sigma.js with WebGL),
  and the Flutter design runs the graph in a WebView, i.e. the same browser
  engine.
- **Folder access is not a reason either.** Chrome for Android supports
  `showDirectoryPicker` since version 132 (MDN `browser-compat-data`,
  `api/Window.json`), so a PWA can read the Syncthing folder.

The real differences:

| | PWA | Flutter (APK) |
|---|---|---|
| Graph and algorithms | Cytoscape.js or Sigma.js and `graphology` directly in the page | the same libraries, inside a WebView |
| Org parser and renderer | `uniorg` (JS), new to my files | `org_parser` and `org_flutter`, Orgro's own, already proven on my files |
| "Open in Orgro" | hard: a web page cannot hand a local file to another app; the share menu reaches only Orgro's capture | `ACTION_VIEW`, which Orgro accepts (see 6) |
| Folder access | Chrome 132+; unverified whether the permission survives a restart on Android | Android's folder permission is kept permanently |
| AI input via the share menu (#15) | possible (Web Share Target) | possible |
| Distribution | GitHub Pages; no APK, no signing key | APK from GitHub Actions, installed with Obtainium |
| Also runs on the laptop | yes, in the browser | no |

So the Orgro research decides it, not performance: "Open in Orgro" and the
parser Orgro has proven on my files favour Flutter. The PWA's strengths
matter less here, because the laptop has Emacs.

## Open

Nothing at the moment.

## My data, for checks

From the laptop `org-roam.db`, `roam/` only, on 2026-10-11:

| What | Count |
|---|---|
| `.org` files in `roam/` | 485 |
| Files in the database | 457 |
| Nodes | 452 (451 files, 1 heading) |
| `id:` links | 2519 |
| Tags | 192 |
| Refs | 125 |
| Aliases | 2 |
