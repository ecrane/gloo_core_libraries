# gloo-md

A core gloo library for markdown rendering.

## Usage

Load this library in a gloo script:

```gloo
> load lib md
```

## Objects

- `markdown` — markdown data in a text string, with rendering support
- `md_doc` — a markdown file with YAML frontmatter. Each frontmatter value is a child of `frontmatter`: plain values as text, a list as an `[array]` and a nested block as a container. `write` changes only the lines of the fields that changed; the rest of the file stays as it was. `read` and `write` put true in `it`, or false if they couldn't.

## Full Reference

Every object's children and messages are documented in-app once the library is loaded — e.g. `help> object markdown`.
