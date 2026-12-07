# gloo-desktop

A core gloo library for native desktop apps, drawn with wxRuby3.

## Usage

Load this library in a gloo script:

```gloo
> load lib desktop
```

A desktop app runs in App mode (`gloo --app {folder}`). Its `start.gloo` loads the library and the app, then starts the desktop:

```gloo
load lib desktop

app [can] :
  desktop [desktop] :
    code [string] : hello
    name [string] : Hello
    on_start [script] :
      log 'Hello started' (info)

tell app.desktop to start
```

The desktop runs until it's stopped; then gloo quits.

gloo-desktop is a presenter: an app uses only one of `web`, `cli` and `desktop`.

## Objects

- `desktop` — the desktop app: started, it's the running app and runs the desktop loop

## Requirements

wxRuby3 (installed with this gem). `gem install wxruby3` uses a ready-built package when one matches the Ruby and platform (Ruby 4 on macOS, Windows and Linux); with no match, `wxruby setup` builds wxWidgets from source.

## Full Reference

The object's children and messages are documented in-app once the library is loaded — `help> object desktop`.
