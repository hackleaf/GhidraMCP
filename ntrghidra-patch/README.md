# NTRGhidra headless-mode patch

`NTRGhidraLoader.java` in this directory is a drop-in replacement for the
same-named file in upstream https://github.com/pedro-javierf/NTRGhidra.

The only behavioural change: when `SystemUtilities.isInHeadlessMode()` is
true, the three blocking `OptionDialog`/`OverlaySelectionDialog` prompts
return defaults instead of trying to show a Swing dialog:

- **Commercial vs Homebrew** → YES (commercial, uses Nintendo SDK)
- **ARM7 vs ARM9** → ARM9 (main CPU for game code)
- **Overlay selection** (both ARM9 and ARM7) → all overlays enabled

Interactive GUI behaviour is unchanged.

Apply via `scripts/install-nds-loader.sh` — it downloads upstream v1.5.1,
recompiles just this class against the bundled `NTRGhidra.jar`, and swaps the
`.class` file back into the jar.

See `docs/NDS_LOADER_SETUP.md` for the full story.
