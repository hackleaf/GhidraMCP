# Nintendo DS (NDS) ROM Loading with GhidraMCP

This document describes how to load and analyze Nintendo DS ROMs (`.nds` files)
using Ghidra + GhidraMCP, including a workaround for headless/automated usage.

## Components

- **Ghidra 12.0.4** — NSA's reverse engineering suite
- **NTRGhidra v1.5.1** — Third-party NDS loader extension by pedro-javierf
  (https://github.com/pedro-javierf/NTRGhidra). Handles ARM9/ARM7 processor
  selection, BLZ-decompressed ARM9 binary, overlay loading, NDS memory layout,
  and hundreds of hardware-register labels sourced from GBATEK.
- **GhidraMCP** — This project. Exposes Ghidra via HTTP/MCP. The existing
  `/import_file` endpoint uses `AutoImporter.importByUsingBestGuess()`, which
  picks NTRGhidra automatically for `.nds` files once installed.

## Installation

1. Download Ghidra 12.0.4 and extract it.
2. Download NTRGhidra v1.5.1 from
   https://github.com/pedro-javierf/NTRGhidra/releases/download/v1.5.1/NTRGhidra-build.zip
3. The download contains an inner zip — extract that inner zip into
   `$GHIDRA_INSTALL_DIR/Ghidra/Extensions/`.

## Headless Mode Patch

**Problem:** NTRGhidra's loader (`ntrghidra.NTRGhidraLoader`) shows three
blocking GUI dialogs during `findSupportedLoadSpecs`:

1. **"Commercial ROM or Homebrew?"** — picks the decompression path.
2. **"ARM7 or ARM9?"** — picks the processor/language ID.
3. **Overlay selection** — asks which overlays to map into memory.

In Ghidra headless mode (and in any MCP-driven workflow where we call the
loader programmatically), these dialogs throw `HeadlessException` or hang.

**Fix:** Detect `SystemUtilities.isInHeadlessMode()` at each prompt and return
sensible defaults:

| Prompt | Default in headless |
|--------|---------------------|
| Commercial vs Homebrew | YES (commercial) |
| ARM7 vs ARM9 | ARM9 (main CPU for game code) |
| Overlay selection | all overlays enabled |

The patched source lives at `ntrghidra-patch/NTRGhidraLoader.java` and the
one-shot install script at `scripts/install-nds-loader.sh` downloads the
upstream release, applies the patch by recompiling `NTRGhidraLoader`, swaps
the class in `NTRGhidra.jar`, and installs the extension into
`$GHIDRA_INSTALL_DIR/Ghidra/Extensions/`.

## End-to-end workflow

With Ghidra running and the GhidraMCP plugin loaded, from the MCP side:

```python
# 1. Import the NDS ROM (auto-detects NTRGhidra as the loader)
import_file(file_path="/path/to/game.nds", auto_analyze=True)
# → {"success": true, "language": "ARM:LE:32:v5t", "analyzing": true, ...}

# 2. Wait for analysis (the bridge polls /analysis_status automatically)

# 3. Find the entry point
get_entry_points()
# → "_entry_arm9 @ 02004800 [external entry]"

# 4. Disassemble it
disassemble_function(address="0x02004800")
# → 02004800: mov r12,#0x4000000
#   02004804: str r12,[r12,#0x208]
#   02004808: bl  0x02004a5c
#   ...
```

## Verified with

- ROM: Metroid Prime Hunters (AMHE01, 64 MB)
- Ghidra: 12.0.4
- NTRGhidra: 1.5.1 (patched)
- Result: 8,114 functions discovered; entry at `0x02004800`; 18 ARM9 overlays
  mapped; NDS memory regions (ARM9_Main_Memory, ARM9_IO_Ports, Shared_WRAM,
  VRAM banks, etc.) labeled.

## Upstreaming

The patch is small (~15 lines) and should be submitted to
pedro-javierf/NTRGhidra. It only changes behavior when `isInHeadlessMode()` is
true — interactive GUI use is unaffected.
