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
- `panel` — a panel of controls, laid out top to bottom; a window's controls are in its `content` panel
- `label` — text in a window
- `button` (shortcut `btn`) — a button that runs `on_click`; `tell … to click` clicks it from a script

## Requirements

wxRuby3 (installed with this gem). `gem install wxruby3` uses a ready-built package when one matches the Ruby and platform (Ruby 4 on macOS, Windows and Linux); with no match, `wxruby setup` builds wxWidgets from source. On a newer macOS than the packages cover, a package can be named explicitly instead, eg. on macOS 27 (ARM) the macOS 26 one:

```
gem install wxruby3 -- package=https://github.com/mcorino/wxRuby3/releases/download/v2.0.0/wxruby3_macosx_26_ruby40-2.0.0-arm64-darwin.pkg
```

## Full Reference

Each object's children and messages are documented in-app once the library is loaded — eg. `help> object window`.
