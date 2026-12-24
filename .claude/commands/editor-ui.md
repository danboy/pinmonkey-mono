# Dungeon Editor UI Component

Build a new UI component for the dungeon editor: $ARGUMENTS

## Design tokens

The editor derives all colors from the dark theme via `useTheme()`. Always use these — never hardcode colors.

```js
import styled, { useTheme } from 'styled-components'

// Inside the component:
const { colors } = useTheme()

// Or in styled-components:
border: 1px solid ${({ theme: { colors } }) => colors('highlight', 0.3)};
```

| Token | Value | Use |
|-------|-------|-----|
| `colors('background')` | `rgb(17,18,24)` — near-black | panel/canvas bg |
| `colors('chrome')` | `rgb(47,48,64)` — dark navy | button bg, inputs |
| `colors('highlight')` | `rgb(220,193,40)` — gold | text, active state, accents |
| `colors('highlight', 0.55)` | dim gold | muted labels, placeholders |
| `colors('highlight', 0.3)` | dim border | default borders |
| `colors('highlight', 0.2)` | very dim | hover bg, inner borders |
| `colors('danger')` | red | destructive actions |

## Typography

Font is always `'Silkscreen', monospace` (all pinmonkey game/editor text — loaded in `public/index.ejs`). Labels are `text-transform: uppercase`, small sizes (`0.6rem`–`0.75rem`).

## Shared primitives — import, don't redefine

`app/src/pages/games/pinmonkey/editor/ui.js` exports the editor's styled primitives:

```js
import { ModeButton, SidebarLabel } from './ui'
// ModeButton: takes $active prop — chrome bg, gold text/border when active
// SidebarLabel: dim gold uppercase 0.6rem label
```

`editor/paint-controls.js` exports:
- `<PaintControls>` — shared tiles/decoration/overlay paint sidebar. Sections render only when their props are passed (`onSolidChange` → solid checkbox, `onEraseChange` → erase, `onOpacityChange` → opacity row). Call sites in `main.js` spread a shared `brush` object for the common props, including `selectedBrush`/`setSelectedBrush` (`{ kind: 'flat', sheet, tx, ty }` or `{ kind: 'stamp', stampId }`).
- Tile art comes from `lib/tilesets.js` (`SHEETS`, `STAMPS`, `FLOOR_TILES`, `WALL_TILES` — Medieval Tavern 48px sheets under `public/Sprites/Medieval Tavern/`) and is drawn via `lib/tile-renderer.js`'s `drawTileCellRect`, shared with the live game canvas so the editor preview matches gameplay exactly.

Only define a new styled component when nothing in `ui.js` fits — and if it's reusable, add it to `ui.js`.

## Editor state patterns (main.js)

- `commitPlacementPatch(placementId, patch)` — updates NPC placement local state AND persists via `dungeonNpcUpdate` when the dungeon is saved. Use this for any placement mutation; never inline the update+persist pair.
- NPC placements' pickable tiles live in the `interaction_areas` array field (not top-level scalars) — `updateArea`/`addArea`/`removeArea` helpers wrap `commitPlacementPatch` for per-entry mutation, `renderAreaTilePicker(p, areaIndex, key, label, hint)` renders one entry's tile picker. See the npc-placement-field skill's "Array-shaped placement fields" section for the full pattern (this is the template to follow for any future list-of-objects placement field, not just NPCs).
- `pickingTileFor` — single pick-mode state, shaped `{ id, areaIndex, key }` for area-entry tile fields. Don't add parallel picking states.
- Extract a form/editor piece into its own module under `editor/` (e.g. `dialog-editor.js`, `dockable-panel.js`, `toast.js`) once it's needed in more than one place, or once it's a self-contained enough unit — import it back into `main.js` (and `admin/npcs/form.js` where relevant) rather than duplicating. `DialogEditor` is the precedent: originally local to `admin/npcs/form.js`, pulled out to `editor/dialog-editor.js` so both the admin NPC form and the dungeon editor's per-area dialog UI share one implementation.
- `editor/components/` holds pieces split out of `main.js` purely for size/readability (no sharing requirement, unlike the above) once a section is cleanly prop-driven and not entangled with the rest of the file's state: `JsonPanel.js` (raw map_data JSON view/editor) and `PublishPanel.js` (dungeon name/slug/radius/location/publish form) are the precedent, split out 2026-12-22. Only extract a section this way if it doesn't require threading a large number of props — the ~2000-line Inspector/entity-editing block (monster/npc/item/ladder/exit forms) was deliberately left inline in that same pass because it shares `editingMonsterId`/`editingNpcId`/`editingLadderId`/`editingItemId`, `levels`/`setLevels`, `dbNpcs`, and click-to-select handlers with the rest of the canvas logic — extracting it would need 25+ threaded props, a forced refactor, not a clean one.

## Dockable / floating panels

`editor/dockable-panel.js` exports `<DockablePanel id title edge>children</DockablePanel>` — wraps an existing panel (e.g. `<Sidebar>`, the Publish panel) with a drag-handle title bar so the user can pop it into a freely-draggable floating window, then drag it back near its `edge` (`'right'` or `'bottom'`) to snap back docked. Floating/docked state + position persists per `id` to `localStorage`. No new dependency — plain pointer events, matches the manual drag-tracking pattern already used for boundary drawing/resizing and entity drag-to-move in `main.js`.

To make a new editor panel dockable: wrap its existing JSX in `<DockablePanel id="unique-id" title="Label" edge="right"|"bottom">...</DockablePanel>` — no changes needed inside the wrapped content.

## Toast feedback (editor API errors)

`editor/toast.js` exports `<Toast message kind onDismiss>` — small self-dismissing (4s) fixed bottom-center toast, styled from the `danger`/`highlight` theme tokens. Use this instead of `alert()` or letting a promise rejection go uncaught (uncaught API errors — e.g. a 422 validation error from a create/update call — otherwise surface as a webpack-dev-server "Uncaught runtime errors" overlay, which is a poor user-facing experience).

Pattern: one `const [toastMsg, setToastMsg] = useState(null)` near the top of the component, `<Toast message={toastMsg} onDismiss={() => setToastMsg(null)} />` rendered once near the top of the JSX tree, and any API call site adds `.catch((err) => setToastMsg(err?.message || 'fallback message'))` (rolling back any optimistic local-state update in the same catch). See the NPC-create flow in `main.js` (`handleEntityClick`, npcs mode) for the worked example.

```js
const IconButton = styled.button`
  display: flex;
  align-items: center;
  justify-content: center;
  width: 28px;
  height: 28px;
  background: transparent;
  border: 1px solid ${({ theme: { colors } }) => colors('highlight', 0.2)};
  color: ${({ theme: { colors } }) => colors('highlight', 0.55)};
  cursor: pointer;
  border-radius: 2px;
  &:hover {
    background: ${({ theme: { colors } }) => colors('highlight', 0.08)};
    color: ${({ theme: { colors } }) => colors('highlight')};
    border-color: ${({ theme: { colors } }) => colors('highlight', 0.4)};
  }
`
```

## Canvas-based interactive widgets

Use canvas for any interactive visual widget (color pickers, mini-maps, graph editors). Pattern:

```js
const MyCanvas = styled.canvas`
  border: 1px solid ${({ theme: { colors } }) => colors('highlight', 0.25)};
  cursor: crosshair;
  display: block;
`

export const MyWidget = ({ value, onChange }) => {
  const canvasRef = useRef()
  const draggingRef = useRef(false)

  // Draw on value change
  useEffect(() => {
    const ctx = canvasRef.current?.getContext('2d')
    if (!ctx) return
    // draw here
  }, [value])

  const pick = useCallback((e) => {
    const rect = canvasRef.current.getBoundingClientRect()
    // Scale mouse coords to canvas pixel space:
    const x = (e.clientX - rect.left) * (CANVAS_W / rect.width)
    const y = (e.clientY - rect.top)  * (CANVAS_H / rect.height)
    // compute new value, call onChange
  }, [onChange])

  // Drag tracking via window listeners (not canvas), so drag outside still works
  useEffect(() => {
    const onMove = (e) => { if (draggingRef.current) pick(e) }
    const onUp   = () => { draggingRef.current = false }
    window.addEventListener('mousemove', onMove)
    window.addEventListener('mouseup', onUp)
    return () => {
      window.removeEventListener('mousemove', onMove)
      window.removeEventListener('mouseup', onUp)
    }
  }, [pick])

  return (
    <MyCanvas
      ref={canvasRef}
      width={CANVAS_W}
      height={CANVAS_H}
      onMouseDown={(e) => { draggingRef.current = true; pick(e) }}
    />
  )
}
```

**Key canvas rules:**
- Always scale mouse coords by `canvasSize / rect.size` — canvas pixel space ≠ CSS size
- Attach `mousemove`/`mouseup` to `window`, not the canvas, so drag works outside bounds
- Draw with `ImageData` (not per-pixel `fillRect`) for anything that covers >100 pixels

## Eyedropper API

Available in Chrome/Edge 95+. Gate on feature detection:

```js
const hasEyeDropper = typeof window !== 'undefined' && 'EyeDropper' in window

const pickWithEyeDropper = async () => {
  try {
    const result = await new window.EyeDropper().open()
    onChange(result.sRGBHex)  // returns a 6-digit hex string
  } catch { /* user cancelled — no-op */ }
}

{hasEyeDropper && (
  <IconButton type="button" onClick={pickWithEyeDropper} title="Pick from screen">
    <EyeDropperSVGIcon />
  </IconButton>
)}
```

## Inline SVG icons

Use inline SVG for icons — no icon library installed. Keep `fill="currentColor"` so they inherit button color.

```jsx
const EyeDropperIcon = () => (
  <svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor">
    <path d="M20.71 5.63l-2.34-2.34a1 1 0 0 0-1.41 0l-3.12 3.12-1.41-1.42-1.42 1.42 1.41 1.41-6.6 6.6A2 2 0 0 0 5 16v3h3a2 2 0 0 0 1.42-.59l6.6-6.6 1.41 1.42 1.42-1.42-1.42-1.41 3.12-3.12a1 1 0 0 0 .16-1.65z" />
  </svg>
)
```

## Color math utilities

`palette.js` already exports these — import if needed elsewhere:

```js
// These live in palette.js but are not exported — copy if reusing:
const hsvToRgb = (h, s, v) => { /* ... */ }
const rgbToHex = (r, g, b) => '#' + [r,g,b].map(c => c.toString(16).padStart(2,'0')).join('')
const hexToHsv = (hex) => { /* ... */ }
```
