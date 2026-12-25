# R3 RoadWatch — v2.1 UI Polish Package

This package applies a **visual-only** refinement to the established `R3-RoadWatch-UI-Prototype-v2.1.html`.

## What changes

- Refined R3 Native dark/graphite surfaces and neon-green accents.
- Clearer typography, hierarchy, spacing and contrast.
- More premium speedometer presentation, stat tiles and primary actions.
- Refined nearest-report card, status list, map frame, legend and report details.
- More consistent report filters/cards, settings rows, switches and bottom navigation.
- More polished report sheet, controls, focus states and hover/press feedback.
- Responsive adjustments for narrow phones, landscape phones and desktop review.

## What does not change

- No new application feature or data integration.
- No new GPS, map, police-feed, camera-feed, radar, navigation or backend behavior.
- No changes to sample values, report behavior, navigation wiring, application state or existing inline JavaScript.
- No remote fonts, scripts, libraries, image URLs or other external runtime dependencies.
- The source prototype is never edited or overwritten.

## Installation on the Chromebook

1. Keep the established file in `~/Downloads/R3-RoadWatch/` unchanged.
2. Extract/copy these two package files into that same folder:
   - `R3-RoadWatch-UI-Polish-v1.css`
   - `apply-roadwatch-polish.sh`
3. Run:

```bash
cd "$HOME/Downloads/R3-RoadWatch"
bash ./apply-roadwatch-polish.sh
```

The script reads the existing v2.1 HTML, inserts the CSS at the end of its single existing `<style>` block, and creates:

`R3-RoadWatch-UI-Prototype-v2.1-POLISHED.html`

It refuses to overwrite an existing output. It checks HTML parsing, duplicate IDs, Node JavaScript syntax, exact byte-for-byte equality of the existing inline JavaScript, and confirms that the source file's SHA-256 did not change.

To use a different source path:

```bash
bash ./apply-roadwatch-polish.sh "/absolute/path/to/R3-RoadWatch-UI-Prototype-v2.1.html"
```

The output is created beside the selected source.

## Important verification boundary

The package was authored against the complete v2.1 source text supplied in the conversation. The original HTML file bytes were not uploaded as a file attachment in this session, so the final merged document must be generated and validated on the Chromebook against the actual local file. The installer performs those checks and prints the generated file's SHA-256.
