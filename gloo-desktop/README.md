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
- `window` (shortcut `win`) — a window: `open`, `close`, and `on_open`, `on_shown`, `on_closing`, `on_closed`
- `panel` — a panel of controls, laid out vertically or horizontally, with `spacing`, `padding`, `align`, `valign` and an optional `frame`; panels nest. A window's controls are in its `content` panel. `hide` / `show`, `enable` / `disable`
- `label` — text in a window, optionally wrapped
- `button` (shortcut `btn`) — a button that runs `on_click`; `tell … to click` clicks it from a script. `enable` / `disable`. With `look : link` it looks like a link but still runs `on_click`
- `image` (shortcut `img`) — a picture from a file, fitted to a box (`contain`, `cover` or `stretch`); can run `on_click`
- `link` — a link to a web page: `text` and `url`; clicked, it opens the browser. It has no script: buttons do things in the app, links go to the web
- `table_view` (shortcut `tblv`) — rows of data in columns, with an optional search box; click a heading to sort, double-click or Enter to open a row (`on_open`). `selected` follows the selected row, `on_select` runs when it changes, and `shown_count` is how many rows show. `reload`, `sort`, `open`

- `menu_bar` — the app's menu bar, on the desktop: the app's own menus, plus About, Quit, Close, Edit and Window, each switched off with an `include_…` setting
- `menu` — a menu: a `title` and `items`; a menu among the items is a sub-menu
- `menu_item` (shortcut `mitem`) — runs `do` when chosen, or by its `shortcut`
- `divider` — a line between items

Any control can `stretch` to take its panel's leftover space, and be hidden and shown again (`tell … to hide` / `show`, or `put` into its `visible`); a hidden control takes no space, and a hidden panel hides everything in it. Labels, buttons and links take a text style: `style [alias]` to a container of `size`, `weight`, `italic`, `underline`, `color` (a name like `gray`, or `#rrggbb`) and `align`, so a look is set in one place:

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

With `data` an array, the table follows its adds and removes (`tell books.all to add_new ('can')`) without being told. A change inside a row isn't followed: `tell … to reload` after one. Sorting is the table's own order, never the data's; blanks go last both ways. The selection stays on the same row across a reload, sort or search, with `selected` pointed at its new path; when its row is removed or hidden by the search, it's cleared. The table never moves the selection by itself: a script points `selected` at a row to select it.

## Requirements

wxRuby3 (installed with this gem). `gem install wxruby3` uses a ready-built package when one matches the Ruby and platform (Ruby 4 on macOS, Windows and Linux); with no match, `wxruby setup` builds wxWidgets from source. On a newer macOS than the packages cover, a package can be named explicitly instead, eg. on macOS 27 (ARM) the macOS 26 one:

```
gem install wxruby3 -- package=https://github.com/mcorino/wxRuby3/releases/download/v2.0.0/wxruby3_macosx_26_ruby40-2.0.0-arm64-darwin.pkg
```

## Full Reference

Each object's children and messages are documented in-app once the library is loaded — eg. `help> object window`.
