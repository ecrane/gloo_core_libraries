@/Users/ecrane/dev/gloo_meta/CLAUDE.md

# Gloo Core Libraries

Standard library gems for the gloo interpreter, loaded in a script with `load lib <name>`. Each folder is an independent gem with its own `lib/`, `test/` and gemspec.

How to build a library and work on one (layout, gemspec, entry point, object types, verbs, errors, `doc_data`, both kinds of tests) is in `/Users/ecrane/dev/gloo_meta/docs/core_library_guide.md`. Read it before changing a gem.

## Libraries

| Gem | Adds |
|-----|------|
| `gloo-cli` | CLI apps: `shell`, `command`, `menu`, `menu_item`, `prompt`, `confirm`, `select`, `colorize` |
| `gloo-db` | Database layer: `query`, `table` (needs one of the drivers below) |
| `gloo-mysql` | MySQL driver: `mysql` |
| `gloo-pg` | PostgreSQL driver: `postgres` |
| `gloo-sqlite` | SQLite driver: `sqlite` |
| `gloo-desktop` | Native desktop apps (wxRuby3): `desktop`, `window`, `panel`, `label`, `button`, `image`, `link`, `menu_bar`, `menu`, `menu_item`, `divider` |
| `gloo-email` | Send (SMTP) and fetch (IMAP) email: `email`, `email_smtp`, `email_imap` |
| `gloo-md` | Markdown, and Markdown files with frontmatter: `markdown`, `md_doc` |
| `gloo-test` | The test runner (`gloo --test`): `test`, and the verbs `assert`, `refute` |
| `gloo-web` | Web server and pages: `server`, `page`, `partial`, `element`, `form`, `field` |
| `gloo-yaml` | YAML files: `yaml` |
| `gloo-beep` | Old test library, to be removed (Backlog story `🗣️ Retire gloo-beep`) |

## Running Tests

```bash
cd gloo-<name>
rake test                                                          # unit tests
RUBYLIB="$(pwd)/lib" ruby ~/dev/gloo/lib/run.rb --test --quiet ./test/   # gloo tests
```

`rake test` in this root folder runs every gem's unit tests. Use plain `rake` and `ruby`, not `bundle exec`, and keep `RUBYLIB` on the gloo tests, or they test the installed gem instead of your edits. Details are in the guide, Running the Tests.
