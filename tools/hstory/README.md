# HStory

HStory is a small source language above Dialogue Manager 3. It keeps story text in `.hstory` files, compiles to `.dialogue`, and writes a stable CSV translation table.

## Commands

```powershell
npm install
npm test
node dist/src/cli.js compile ..\..\story_src\hstory_demo.hstory
node dist/src/cli.js compile --workspace ..\..
node dist/src/cli.js check ..\..\story_src\hstory_demo.hstory
```

Outputs:

- `.dialogue`: `addons/dialogue_manager/dialogue_file/generated/`
- CSV and manifest: `assets/i18n/`

Runtime notes:

- `toast` and `hint` compile to Dialogue Manager `do!` mutations.
- `popup` commands compile to blocking `do` mutations.
- UI runtime surfaces use fixed Godot scene templates; do not build UI node trees in scripts.
