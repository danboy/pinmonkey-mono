# New Dungeon NPC Placement Field

Add a new per-placement field to dungeon NPC placements: $ARGUMENTS

Placement fields live on `dungeon_npcs` (per dungeon+NPC pair, e.g. `boundary`, `interaction_areas`). Per-NPC fields (sprite, inventory, wander `dialogs`) live on `npcs` instead — this recipe is for placement fields.

This recipe covers a single scalar field. For a **list-of-objects** field (an NPC placement needing N of something, each with its own sub-fields) see "Array-shaped placement fields" at the bottom instead — same API infra, different editor pattern.

## API (`api/`)

1. **Migration** — `npx sequelize-cli migration:generate --name add-<field>-to-dungeon-npcs`. Note: the file lands in `api/migrations/` (no `.sequelizerc`); move it to `api/db/migrations/`. CJS format, JSONB nullable for structured fields:

```js
'use strict';
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.addColumn('dungeon_npcs', '<field>', {
      type: Sequelize.JSONB, allowNull: true, defaultValue: null,
    });
  },
  async down(queryInterface) {
    await queryInterface.removeColumn('dungeon_npcs', '<field>');
  },
};
```

2. **Model** — add the field to `src/models/dungeon_npc.js`.

3. **Admin controller** — `src/controllers/admin/dungeon_npcs.js`, TWO places:
   - `create`: add `<field> = null` to the req.body destructure AND the `DungeonNpc.create({...})` call
   - `update`: add `"<field>"` to the `allowed` array (explicit whitelist — keep it explicit, it's the security boundary)

4. **Dungeon show SQL** — `src/controllers/dungeon.js`, the `npc_placements` `json_build_object`: add `'<field>', dn.<field>,`. Without this the game never sees the field.

5. Run `npm run db:migrate` in `api/`.

## App (`app/`)

6. **Placement mapping** — `src/pages/games/pinmonkey/main.js`, `npcPlacementEntities`: add `<camelField>: p.<field>`. EntityRenderer rest-spreads entities into actor config, so no other passthrough edit is needed.

7. **Actor** — read `cfg.<camelField>` in `actors/npc.js`. Tile-coordinate fields must be scaled: `{ x: cfg.f.x * GRID_SIZE, y: cfg.f.y * GRID_SIZE }` (stored as tile coords, game runs in pixels).

## Editor (`app/src/pages/games/pinmonkey/editor/main.js`)

8. If the field is a **pickable tile**: use `renderAreaTilePicker` / `TileMarker` (see "Array-shaped placement fields" below — as of 2026-09 all pickable-tile fields on NPC placements live inside `interaction_areas` entries, not as top-level scalars).
9. Any other mutation UI: call `commitPlacementPatch(p.id, { <field>: value })` — never inline the `updateNpcPlacement` + `dungeonNpcUpdate` pair.

## Gotchas

- Field names snake_case in API/DB, camelCase in app config — conversion happens once in the `npcPlacementEntities` mapping.
- Tile-coord fields are NOT scaled by the `posScale` legacy-grid logic (only entity pixel `x`/`y` are) — store them in tile coords, they survive grid changes.
- Test flow: editor → npcs mode → expand a placement → set field → reload dungeon in game.

## Array-shaped placement fields (e.g. `interaction_areas`)

Worked example: `dungeon_npcs.interaction_areas` — a JSONB array, one entry per NPC trigger point (`{ id, tile: {x,y}, npc_position: {x,y}|null, dialogs: [...] }`). Same API steps 1-5 above (one JSONB column, whitelisted in the admin controller, selected in the dungeon-show SQL), but the editor side differs:

- No `PLACEMENT_TILE_FIELDS`-style static config — the field itself is the list. Add three small helpers next to `commitPlacementPatch`:
  ```js
  const updateArea  = (p, i, patch) => commitPlacementPatch(p.id, { interaction_areas: p.interaction_areas.map((a, ai) => ai === i ? { ...a, ...patch } : a) })
  const addArea     = (p) => commitPlacementPatch(p.id, { interaction_areas: [...(p.interaction_areas || []), { id: crypto.randomUUID(), tile: null, npc_position: null, dialogs: [] }] })
  const removeArea  = (p, i) => commitPlacementPatch(p.id, { interaction_areas: p.interaction_areas.filter((_, ai) => ai !== i) })
  ```
- `pickingTileFor` gains `areaIndex` + `key` instead of a bare `field`: `{ id, areaIndex, key: 'tile' | 'npc_position' }`. The tile-pick click handler in `handleEntityClick` writes into that array index, not a top-level key.
- `renderAreaTilePicker(p, areaIndex, key, label, hint)` is the per-array-entry version of the old `renderTilePicker` — reads/writes `p.interaction_areas[areaIndex][key]`.
- Map markers: `flatMap` placements → their array entries → one `TileMarker` per pickable tile in each entry (not a static field list).
- If entries need their own dialogs/nested editors, embed the reusable `<DialogEditor>` (`editor/dialog-editor.js`) per entry — it's already shared with `admin/npcs/form.js`, don't fork it.
- On the game-logic side (`actors/npc.js`), derive a plain array from `cfg.<camelField>` once at the top of the actor (scale tile coords, fall back sub-fields), rather than threading multiple parallel single-value configs through — see `areas` in `npc.js` for the pattern.
