# Diagrams

Each diagram is a Mermaid source (`<name>.mmd`) rendered to `<name>.svg` and
`<name>.dark.svg`. The docs embed them with a `<picture>` element, so each
diagram follows the reader's light or dark theme. Using images rather than
live Mermaid blocks keeps GitHub's pan/zoom controls off the diagrams.

To change one, edit the `.mmd` file, run `make diagrams` (needs Docker), and
commit the source and both SVGs together.
