# How far a change is checked, by place

A file matching any core line is core; one matching only light lines is light; a file no line
covers is judged by whoever builds the change. Core files that run are broken on purpose
(`break-it`); light files are not.

## Core

- `Packages/Sync/**` core — sync, keys, sign-in
- `Server/src/**` core — the server
- `Server/schema.sql` core — the stored format
- `Packages/Modules/Sources/Features/Sync/**` core — sync
- `Packages/Modules/Sources/Features/Account/**` core — the account and sign-in
- `Packages/Modules/Sources/Features/Plans/**` core — money
- `Packages/Modules/Sources/Features/Writing/WritingStore.swift` core — stored writings
- `Packages/Modules/Sources/Features/Writing/WritingLibrary.swift` core — stored writings
- `Packages/Modules/Sources/Features/Writing/PhotoStore.swift` core — stored photos
- `Packages/Modules/Sources/Features/Writing/RecordingStore.swift` core — stored recordings
- `Packages/Modules/Sources/Features/Writing/WritingEditor.swift` core — writing itself
- `Packages/Modules/Sources/Features/Writing/WritingText.swift` core — writing itself
- `Packages/Modules/Sources/Features/Root/RootView.swift` core — moving between pages, and the save on leaving one
- `Packages/Modules/Sources/Features/Root/EdgeSwipeBack.swift` core — moving between pages
- `Packages/Modules/Sources/Features/Settings/ColorTheme.swift` core — the names settings are stored under

## Light

- `Packages/Modules/Sources/Features/Shared/Color/**` light — colors
- `**/__Snapshots__/**` light — recorded pictures
