# gloo-desktop

A core gloo library for native desktop apps, drawn with wxRuby3.

## Usage

Load this library in a gloo script:

```gloo
> load lib desktop
```

A desktop app runs in App mode (`gloo --app {folder}`). Its `start.gloo` loads the library at the top (before any object of its types), and its `on_load` starts the desktop:

```gloo
load lib desktop

app [can] :
  on_load [script] :
    tell app.desktop to start
  desktop [desktop] :
    code [string] : hello
    name [string] : Hello
    first_window [alias] : hello
    on_last_window [script] :
      tell app.desktop to stop

hello [window] :
  title [string] : Hello
  width [int] : 300
  height [int] : 150
  content [panel] :
    elements [can] :
      greeting [label] :
        text [string] : Hello from gloo
      greet [button] :
        label [string] : Say hello
        on_click [script] :
          show 'hello'
```

The desktop opens its first window, and runs until it's stopped; then gloo quits. Without `on_last_window`, it keeps running with no window open.

gloo-desktop is a presenter: an app uses only one of `web`, `cli` and `desktop`.

## Objects

- `desktop` — the desktop app: started, it's the running app and runs the desktop loop
- `window` (shortcut `win`) — a window: `open`, `close`, and `on_open`, `on_shown`, `on_closing`, `on_closed`. It opens where it was left (see Window Positions)
- `document` (shortcut `doc`) — data and the window that shows it. `open` makes a copy for its `params` (or brings the one already open to the front), runs `on_read` to fill its `data`, and opens its window. `save`, `revert`, `dirty?` and `close` (see Documents)
- `panel` — a panel of controls, laid out vertically, horizontally or as a `form` (labels on the left), with `spacing`, `padding`, `align`, `valign` and an optional `frame`; panels nest. A window's controls are in its `content` panel. `hide` / `show`, `enable` / `disable`
- `label` — text in a window, optionally wrapped
- `button` (shortcut `btn`) — a button that runs `on_click`; `tell … to click` clicks it from a script. `enable` / `disable`. With `default : true`, Enter clicks it. With `look : link` it looks like a link but still runs `on_click`
- `image` (shortcut `img`) — a picture from a file, fitted to a box (`contain`, `cover` or `stretch`); can run `on_click`
- `link` — a link to a web page: `text` and `url`; clicked, it opens the browser. It has no script: buttons do things in the app, links go to the web
- `field` — a box to type text in, of one line or several (`multiline`). What's typed goes into `value`. `on_change`, `on_submit` (Enter), `on_gain_focus`, `on_lose_focus`; `type`, `press_enter` and `focus` do what a person would
- `checkbox` (shortcut `chk`) — a box to tick, with its `caption` beside it (or its name, made readable). Ticked, `value` is true. `on_change`; `click` and `focus` do what a person would
- `choice` — a drop-down for a short list: `options`, each child's name shown and its value stored (or an alias to such a container, or to an array); `value` is the one picked. `on_change`; `pick` and `focus` do what a person would
- `date_picker` (shortcut `datep`) — a date to type or pick from a calendar, with a checkbox in front for no date (`allow_blank`, on unless it's false; then a blank value is set to today). `on_change`; `pick` and `focus` do what a person would
- `picker` — picks one or several (`multiple`) from a long list: a box showing what's picked, and a button that opens the list with a search box. `options` as for a choice. `on_change`; `pick`, `open` and `focus` do what a person would
- `table_view` (shortcut `tblv`) — rows of data in columns, with an optional search box; click a heading to sort, double-click or Enter to open a row (`on_open`). `selected` follows the selected row, `on_select` runs when it changes, and `shown_count` is how many rows show. `reload`, `sort`, `open`

- `menu_bar` — the app's menu bar, on the desktop: the app's own menus, plus About, Quit, Close, Edit and Window, each switched off with an `include_…` setting
- `menu` — a menu: a `title` and `items`; a menu among the items is a sub-menu
- `menu_item` (shortcut `mitem`) — runs `do` when chosen, or by its `shortcut`
- `divider` — a line between items

Any control can `stretch` to take its panel's leftover space, and be hidden and shown again (`tell … to hide` / `show`, or `put` into its `visible`); a hidden control takes no space, and a hidden panel hides everything in it. Labels, buttons and links take a text style: `style [alias]` to a container of `font` (a typeface's name, like `Georgia`), `size`, `weight`, `italic`, `underline`, `color` (a name like `gray`, or `#rrggbb`) and `align`, so a look is set in one place:

```gloo
styles [can] :
  title [can] :
    size [int] : 16
    weight [string] : bold

name [label] :
  text [string] : Scriptorium
  style [alias] : styles.title
```

A button that looks like a link, for something in the app, and a link to the web. A style's `align` places either one in a vertical panel:

```gloo
book [button] :
  label [string] : Clean Code
  look [string] : link
  on_click [script] :
    tell book_window to open

site [link] :
  text [string] : Ruby's home page
  url [string] : https://www.ruby-lang.org
```

Shortcuts are written as on a Mac, and gloo-desktop translates them: `Cmd` is ⌘ on a Mac and Ctrl on Windows and Linux; `Ctrl` is the real Control key. A menu bar, with a script that acts on the window in front through the desktop's `front_window`:

```gloo
app [can] :
  desktop [desktop] :
    menu_bar [menu_bar] :
      items [can] :
        view [menu] :
          title [string] : View
          items [can] :
            info [mitem] :
              label [string] : Info
              shortcut [string] : Cmd+I
              do [script] :
                tell info to open
            div1 [divider] :
            close_front [mitem] :
              label [string] : Close This Window
              do [script] :
                tell app.desktop.front_window to close
```

While a window is open, its controls follow their own settings: `put` a new `text` into a label, or a new `path` into an image, and the window shows it at once.

A setting a control follows (a label's `text`, a button's `enabled`, `visible`), or a window's `title`, can be an alias to another object. It shows that object's value, and follows it while the window is open, including when the alias is pointed somewhere new. So a control can show data kept elsewhere:

```gloo
count [label] :
  text [alias] : books.count
```

An alias whose object isn't found shows blank, with a warning.

A table's `data` is an alias to its rows: an array (or a container) of containers, in order. `headers` names the columns shown and their headings; `widths` is optional, and the last column fills the rest. A `filter` puts a search box above the table: a row shows if any shown column contains the `criteria`, ignoring case. In a `catalog` window, a count label beside the table is bound to its `shown_count`, so it follows the search:

```gloo
table [table_view] :
  data [alias] : books.all
  stretch [bool] : true
  filter [can] :
    criteria [string] :
    placeholder [string] : Search…
  selected [alias] :
  headers [can] :
    title : Title
    author : Author
  widths [can] :
    title [int] : 320
  on_open [script] :
    show catalog.content.elements.table.selected.title

count [label] :
  text [alias] : catalog.content.elements.table.shown_count
```

With `data` an array, the table follows its adds and removes (`tell books.all to add_new 'can'`) without being told. A change inside a row isn't followed: `tell … to reload` after one. Sorting is the table's own order, never the data's; blanks go last both ways. The selection stays on the same row across a reload, sort or search, with `selected` pointed at its new path; when its row is removed or hidden by the search, it's cleared. The table never moves the selection by itself: a script points `selected` at a row to select it.

A field's `value` is set as the person types, converted by its type, and anything else bound to it follows. The value can be an alias to data elsewhere, which typing then changes. `on_change` runs when a person changes the value, not when a script does. Text that doesn't suit the value's type (letters in a decimal) is warned about only once it's finished: when the focus leaves, on Enter, when a button is clicked, or as the window closes. Then the field shows the value it was made into. Enter runs the field's `on_submit`; without one, it clicks the window's default button:

```gloo
elements [can] :
  user_name [field] :
    value [alias] : app.settings.user_name
  notes [field] :
    value [text] :
    multiline [bool] : true
    stretch [bool] : true
  done [button] :
    label [string] : Done
    default [bool] : true
    on_click [script] :
      tell settings_window to close
```

`tell … to type 'text'`, `press_enter` and `focus` act as a person would, so a test can fill in a form. To put the cursor in the first field when a form opens, `focus` it in the window's `on_shown`.

A choice's options are written out, or kept elsewhere and pointed to. An underscore in an option's name shows as a space:

```gloo
medium [choice] :
  value [string] : Book
  options [can] :
    Book : Book
    iBook : iBook
    Audio_book : audio
```

A value that isn't one of the options shows as nothing picked, with a warning, and stays as it is until a person picks.

For a long list, use a picker. Its list opens in a sheet attached to the window (or, with `window : true`, in a window of its own), with a search box. Type to narrow it, Down and Up to move, and Enter or a double-click to pick. With `multiple`, Enter ticks or unticks, OK or Cmd+Return finishes, and `value` is an array:

```gloo
author [picker] :
  multiple [bool] : true
  value [array] :
  options [alias] : authors.names
  separator [string] : ' - '
```

The box shows several with a comma between, or the `separator` (in quotes, so it can have spaces at its ends), or each on its own line with `one_per_line : true`. Esc or Cancel changes nothing. A value that isn't one of the options is still shown, with a warning, until a person removes it.

With `layout : form`, a panel lines its controls up in two columns, each input control labelled with its name made readable, or its `caption`. Anything else (a button, a panel of buttons) sits in the right column, with a label only if it has a `caption`:

```gloo
details [panel] :
  layout [string] : form
  elements [can] :
    title [field] :
      value [string] :
    favorite [checkbox] :
      value [bool] :
    last_read_at [date_picker] :
      caption [string] : Last read
      value [date] :
    save [button] :
      label [string] : Save
      default [bool] : true
```

---
## Starting an App without a Terminal

On a Mac, a gloo-desktop app can have a small Mac app that starts it from Spotlight, the Dock or Finder. It's a folder named `{Name}.app`, holding:

- `Contents/Info.plist` — its name, its icon (`CFBundleIconFile`) and what to run (`CFBundleExecutable`)
- `Contents/MacOS/launch` — a shell script that runs `gloo --app {folder}`
- `Contents/MacOS/{Name}` — a link to Ruby, which the script runs gloo with. macOS then shows the app's name in the menu bar, not "ruby". (Link to Ruby, don't copy it: a copy can't find its libraries.)

The script gets none of your shell's settings, so it uses full paths (to Ruby and to `gloo`), sets `LANG=en_US.UTF-8` so files are read as UTF-8, and sends its output to a log file. With no terminal, there's no debugging prompt.

It uses the Ruby and gems on the computer, so it isn't an app to give to someone else, and it's made again when Ruby changes version.

## Documents

A `[document]` is for something an app opens several of: books, quotes, contacts. Declare it once; each `open` makes its own copy, with its own data and window.

```gloo
books [can] :
  book [document] :
    params [can] :
      path [string] :
    data [can] :
      title [string] :
      favorite [bool] :
    on_read [script] :
      # Fill ^.data from the file at ^.params.path.
    on_validate [script] :
      if ^.data.title = 'Untitled' then return 'Give the book a title.'
    on_write [script] :
      # Write ^.data to the file at ^.params.path.
    window [window] :
      title [string] : Book
      bind_title [string] : title
      content [panel] :
        layout [string] : form
        elements [can] :
          title [field] :
            bind [string] : title
            required [bool] : true
          favorite [checkbox] :
            bind [string] : favorite
```

`tell books.book to open 'emma.md'` opens it. The same path again brings that window to the front; another path opens another window. When a window closes, its copy goes.

- **Binding by name.** `bind : title` on a control shows, and changes, that document's own `data.title`. An input binds its `value`, a table its `data` (a container of rows), a label its `text`, an image its `path`, a link its `url`. It takes the place of any the control has. The window's `bind_title` does the same for its title; while that's blank, `title` is shown.
- **In a document's scripts**, `^[document]` is the open one: `tell ^[document] to close`. A full path (`books.book`) is the document as declared, which is what to open.
- **If `on_read` has an error**, the window doesn't open: a message box says why, and `it` is false. A warning doesn't stop it.
- **Where windows open.** The first is centred, and each new one is a little down and right of the last. They all have the size the last one closed had.

**Saving.** `data` is what gets saved. The document is changed (`check ^[document] for dirty?`) while anything in `data` differs from what was last read or saved, whoever changed it, and its window shows it: a dot in the close button on a Mac, a `*` before the title elsewhere. Keep anything only shown, such as a total, beside `data`, and point to it with an alias: `text [alias] : ^[document].total`.

- **Save** (Cmd+S) and **Revert** are added to the app's first menu, just above Close, when the app has a document. They act on the document in front; `include_save : false` on the menu bar takes them away. From a script: `tell ^[document] to save` and `to revert`.
- **Before a save**, inputs with `required : true` can't be blank (in a `form`, a `*` after the label marks them), then `on_validate` runs. It returns what's wrong as text; returning nothing, blank or `true` means it's fine. To report several things, build up the text and return it at the end. One message box lists every problem, and nothing is written.
- **Then `on_write` runs.** If it has an error, a message box says why, and the document stays changed and open. As in any script, the lines after an error still run, so check what matters in `on_validate`.
- **Closing** a changed document asks: Save, Don't Save or Cancel. So does stopping the desktop (Quit, or `tell app.desktop to stop`), one document at a time, and Cancel stops the quit. The `quit` verb and Ctrl-C don't ask: a warning in the log names what was lost.
- **Revert** puts `data` back as it was last read or saved; `on_read` doesn't run again. The menu asks first, a script doesn't.
- With no `on_write`, a document can't be saved, and nothing asks about changes.

In a gloo test, `tell d to answer 'Save'` answers the question that's open.

---
## Window Positions

A window opens centred the first time. After that it opens with the position and size it had when it last closed; quitting closes every window, so that counts too. There's nothing to set up, but the app needs a `code` (or the name of its folder is used).

- `remember_position : false` on a window always opens it centred, with its `width` and `height`.
- A window with `resizable : false` has its position remembered, not its size.
- A window left on a screen that's gone is moved onto one that's there. One left partly off the edge stays there, as long as its title bar can be reached.
- A window can't be made smaller than its controls need, or than its own `width` and `height` if they're less.
- A window closed while it fills the screen keeps the place it had before.

They're kept in `{code}.windows.gloo` in gloo's config folder (`~/gloo/config`), by the window's path, so a renamed window starts centred again. Delete the file (with the app closed) to forget them, for example to see a changed `width` or `height`. The file is for one machine, so if you keep `~/gloo` in git, ignore `config/*.windows.gloo`. In Test mode it goes in gloo's tmp folder, so tests don't change where your windows were.

## Requirements

wxRuby3 (installed with this gem). `gem install wxruby3` uses a ready-built package when one matches the Ruby and platform (Ruby 4 on macOS, Windows and Linux); with no match, `wxruby setup` builds wxWidgets from source. On a newer macOS than the packages cover, a package can be named explicitly instead, eg. on macOS 27 (ARM) the macOS 26 one:

```
gem install wxruby3 -- package=https://github.com/mcorino/wxRuby3/releases/download/v2.0.0/wxruby3_macosx_26_ruby40-2.0.0-arm64-darwin.pkg
```

## Full Reference

Each object's children and messages are documented in-app once the library is loaded — eg. `help> object window`.
