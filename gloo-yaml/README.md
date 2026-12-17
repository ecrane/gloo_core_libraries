# gloo-yaml

A core gloo library for YAML file operations.

## Usage

Load this library in a gloo script:

```gloo
> load lib yaml
```

## Objects

- `yaml` (shortcut `yml`) — a YAML file object, holding a path to a YAML file. `load` and `save` match the children of a container to the file's keys: a container child for a nested block, an `[array]` child for a list. Only the children you declare are loaded, and `save` keeps the rest of the file as it was, value types included.

## Full Reference

The object's children and messages are documented in-app once the library is loaded — `help> object yaml`.
