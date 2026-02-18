# Disk Visualizer (macOS)

A native macOS disk usage visualizer with an interactive treemap, filter controls, and Finder integration.

## Features

- Folder scanning with recursive size calculation
- Treemap view of folder contents
- Click to select items, double-click folders to zoom in
- Breadcrumb navigation + Zoom Out
- Reveal/Open/Copy Path actions for selected items
- Filter views by:
  - text search (name/path)
  - minimum size (MB)
  - item kind (all/files/folders)
- Optional scan modes:
  - include hidden files
  - include package contents
- Filtered item list with context menu actions

## Build and Package as `.app`

From project root:

```bash
./scripts/build_app.sh
```

Bundle output:

```text
build/Disk Visualizer.app
```

Launch:

```bash
open "build/Disk Visualizer.app"
```

## Optional Install to Applications

```bash
cp -R "build/Disk Visualizer.app" /Applications/
```

If macOS asks for confirmation on first launch, open it once via Finder and allow it.
