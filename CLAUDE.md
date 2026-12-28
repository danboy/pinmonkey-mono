# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Structure

This is a monorepo containing two separate git repositories:

- `api/` — Node.js/Express REST API backend (port 3013)
- `app/` — React frontend, webpack-based (dev server port 3011)

Each subdirectory has its own `CLAUDE.md` with more specific conventions.

## API (`api/`)

### Commands

```bash
npm start                  # run server
npm run inspect            # run with Node inspector (nodemon)
npm test                   # run vitest suite (uses the pinmonkey_test DB)
npm run test:watch         # watch mode for unit tests

npm run db:migrate         # run pending migrations
npm run db:reset           # drop, create, migrate, seed
npm run db:reset:noseeds   # drop, create, migrate (no seeds)
npm run db:seed:all        # run all seeders
npm run db:backup          # dump and upload to Cloud Storage; server only, see api/docs/backups.md
```

### Architecture

**Request lifecycle:** All routes require `Content-Type: application/json`. Authenticated routes use `Auth.checkToken` (validates `Authorization: JWT <token>` header), then `localActorByJwt` to hydrate `res.locals.actor` from the JWT's `user_id`.

**Route tiers** (`src/routes/`):
- `unauthenticated` — public endpoints (signup, token, guest karaoke, etc.)
- `user/index` — JWT-authenticated (standard user)
- `host/index` — JWT + requires role `admin`, `host:owner`, or `host:manager`
- `admin` — JWT + requires role `admin` only

**Controllers** auto-load from `src/controllers/` (including `admin/` and `host/` subdirs). Filenames are converted to PascalCase keys: `queue_items.js` → `ctrlrs.QueueItems`. All controllers extend `BaseController` (`src/controllers/base.js`), which provides standard `index`, `show`, `create`, `update`, `delete` methods. Override only what differs.

**Models** auto-load from `src/models/` via Sequelize. Each model file exports a function `(sequelize, DataTypes) => Model`. Associations and scopes are wired up in `src/models/index.js` after all models load.

**`DecoratedRouter`** wraps Express Router. Chain `.docs(name, info).route(path)` to annotate endpoints; the `GET /` landing route auto-generates API documentation from these annotations.

**Authentication flow:** JWT is RS256. `src/services/jwt.js` signs/verifies using `PRIVATE_KEY`/`PUBLIC_KEY` env vars. Tokens carry `{ user_id }` in payload. `req.user.payload.user_id` is set after `checkToken`.

**Environment:** Copy `env.sample` to `.env`. Key vars: `PRIVATE_KEY`, `PUBLIC_KEY`, `ALGO=RS256`, `TOKEN_EXP`, `ISSUER`, `DB_*`, `GOOGLE_API_KEY`, `GOOGLE_APPLICATION_CREDENTIALS`.

**Database:** PostgreSQL with PostGIS extension. Sequelize CLI config lives in `db/config.js`. Migrations in `db/migrations/`, seeders in `db/seeders/`. There is no `.sequelizerc`: run sequelize-cli from `api/db/` (the npm scripts already do).

**Real-time:** Socket.io is wired up; controllers can emit on `res.io` after mutations when a `socket` option is set on the controller. Trivia and karaoke have their own helpers, and clients can't broadcast; see `api/AGENTS.md`.

**Caching:** `src/lib/middleware/cache.js` provides in-memory HTTP response caching (e.g., `mw.cache(60)` for 60-second TTL).

**i18n:** `i18n` package with locale files in `config/locales/`. `defaultLocaleInfo` middleware sets locale on the request.

### Testing

Tests use Vitest + Supertest. New migrations must also be applied to the test DB (`cd db && NODE_ENV=test ../node_modules/.bin/sequelize db:migrate`). Run a single test file:
```bash
npm test -- test/integration/blocked_users.test.js
```
`test/helpers.js` provides `generateUserMeta`, `getTokenFor`, `random`, `uuid`. Tests hit a real database — no DB mocking. Runs share it, so a second one waits for the first; pushing `api/` runs the suite too (about 90 seconds). `git push production main` also deploys; see `api/docs/deploy.md`.

---

## App (`app/`)

### Commands

```bash
npm start          # webpack dev server (port 3011)
npm run build      # production build to dist/
npm test           # vitest
npm run test:ui    # vitest with UI
npm run storybook  # Storybook on port 6006
npm run lint       # ESLint, errors only
```

### Architecture

**State management:** No Redux. State lives in React Context providers (`src/providers/`) and local component state. The `actions/` directory contains async functions, not Redux action creators (except for a few thunk-style dispatch wrappers).

**Two-layer actions pattern:**
- `src/actions/api/*.js` — raw `apiFetch` calls that return API response data
- `src/actions/*.js` — higher-level functions that call the API layer and return/dispatch typed action objects (`{ type: 'ACTION_TYPE', data: ... }`)

**`apiFetch`** (`src/actions/apiFetch.js`) is the core HTTP utility. It wraps `fetch` with JSON headers and `credentials: 'include'` (cookie-based auth).

**Webpack aliases** (importable without relative paths):
- `actions` → `src/actions/`
- `components` → `src/components/`
- `containers` → `src/pages/` (legacy alias name; same target as `pages`)
- `pages` → `src/pages/`
- `hooks` → `src/hooks/`
- `providers` → `src/providers/`
- `reducers` → `src/reducers/`
- `utils` → `src/utils/`

**Environment:** Uses `dotenv-webpack`. Default `.env` for local dev; `.env.prd` for production builds. Key var: `API_URL` (base URL for API calls).

**Styling:** `styled-components` v6.

**Component library:** Shared UI in `src/components/`, with Storybook stories (`*.stories.js`) for isolated development. Forms are in `src/components/forms/`.

**Deployment:** `npm run deploy` builds and uploads to Google Cloud Storage (`gs://www.pinmonkey.com/`). Everything in `public/` is published, so keep source archives out of it.

---

## Key Subsystems

### Posts, Comments & Voting (`app/src/components/Post/`)

- `ShowPosts` fetches posts with votes, media, and nested comments in one SQL query (raw SQL in `PostController.index`). Each of those is its own subquery: joining them together multiplies the counts.
- Comments support replies via `parent_id` (self-referential `Comment` model). Top-level vs reply is determined by `parent_id IS NULL` in the SQL.
- `PostComments` sends replies with `{ parent_id }` to `POST /posts/:id/comments`.
- Post bodies, comments, and replies render via `react-markdown` (v9, no remark-gfm). The `Markdown` styled wrapper collapses paragraph margins for inline contexts.
- Voting: `PUT /votes` with `{ post_id, value }`. The server finds your own vote for that post, so there is one per person. Toggle off by sending `value: 'removed'`.
- What a post or comment is attached to is checked by `findSubject` (`api/src/controllers/helpers/subjects.js`).

### Place Page (`app/src/pages/place/`)

- `DetailsPanel` is one column on phones and two from `md` up, placed with grid areas. The section links are tabs from `md` up and a menu below.
- Presentational parts (`PlaceHeader`, `VisitInfo`, `EventList`, `CommentBox`, `PlaceTags`) have stories; sample data is in `components/fixtures.js`.
- Editing a place: hosts may change name and description, admins also slug, status and approval (`updateLocation` in `api/src/controllers/helpers/hosts.js`).
- The host (`/host/places/:slug`) and admin (`/admin/places/:slug`) pages share `pages/place/manage/`: `ManageHeader` and `PlaceEditor`, where `isAdmin` adds the listing controls and new tags. The API allows only admins those, so hide or explain them elsewhere. Hosts and admins can both add and delete photos (`canDeleteAsset` in the same helper).
- Admins can edit many places at once from `/admin/places` (`pages/admin/places/bulk-edit.js`): `PUT /admin/locations` with `ids` and the changes (`helpers/bulk_locations.js`), all saved or none. It skips the `Location` hooks, which would overwrite every slug.
- Photos and map open in the shared `Lightbox`. `photosOf(media)` (`components/gallery.js`) turns a place's `media` into `{ id, src }`.
- `Camera` (`components/Camera.js`) needs https (or localhost). Toasts are hidden behind it, so errors show inside it.
- Place statuses are labelled in one spot, `manage/statuses.js` (`PLACE_STATUSES`, `PlaceStatusTag`).

### Events (`app/src/pages/events/`)

- Events can repeat, and can set up fresh trivia or karaoke for each date. How that works is in `api/AGENTS.md`.
- `ActivitySettings` (`components/Activities/`) holds the trivia/karaoke options, including "Start automatically". Both the "New activity" form and the event form use it.
- Show `nextStart(event)` and `repeatText(event)` (`utils/schedule.js`), not `start_time` and `recurrance_rule`.

### User Profile (`app/src/pages/profile/show.js` + `api/src/controllers/users.js`)

- `PUT /account/:slug/edit` updates user profile. The controller whitelists only `username`, `full_name`, `common_name` — all other fields are stripped.
- Username has a DB-level UNIQUE constraint (migration `20200519220713`). The controller catches `SequelizeUniqueConstraintError` and returns HTTP 422.
- The Profile page (`/profile`; the API path is still `/account/:slug`) uses an edit-mode toggle: clicking Edit makes the username table cell an inline input; Save/Cancel control the transition.

### Map Tag Filtering (`app/src/components/Map/MapFilters.js`)

- `GET /tags` with no params returns only tags linked to locations (queries `ItemTag` where `taggable_type: "location"`).
- `GET /tags?q=term` searches all tags by name (used by the typeahead).
- Active filters are passed as a pipe-separated string: `&filters=tag1|tag2`.

### AddressController — Critical Gotchas (`api/src/controllers/addresses.js`)

- **Never mutate `this.associations` in-place.** Always build include arrays fresh per request using spread. In-place mutation persists across requests (Node module singleton).
- Scope key for polymorphic tag join is `taggable_type: "location"` (not `taggable`).
- Must use `distinct: true` in `findAndCountAll` — JOINs with multiple tags inflate the count otherwise.

### Geolocation

- `GeolocationProvider` (`app/src/providers/geolocationProvider.js`) is the single source. All components read via `useGeolocation` hook — never create independent `watchPosition` calls.
- `source` says how good the position is: `fallback` (hardcoded Chicago) < `ip` < `approximate` (device, worse than 200m) < `gps`.
- To center a Leaflet map on the user, call `useFollowDevice(map, { zoom })`; don't pan once on `!loading`, which locks onto the roughest guess.
- Runs two parallel `watchPosition` calls: one `enableHighAccuracy: false` (fast network fix) and one `enableHighAccuracy: true` (precise GPS). Both funnel through `applyUpdate`, which applies EMA smoothing (α=0.3). Fixes worse than 200m skip the smoothing and are only used until a precise one arrives.
- IP geolocation fallback (`ipapi.co` → `ipinfo.io`) loads alongside the device watches, to have something while GPS warms up. Both services rate-limit (429), so the Chicago fallback is common in development.
- Restarts watches and resets EMA on `visibilitychange` → visible (handles GPS drift after tab backgrounding).

### Pinmonkey Dungeon Game

Located at `app/src/pages/games/pinmonkey/`. Key patterns:

**Game loop (`hooks/use-world.js`, `hooks/use-game-tick.js`)**
- Logic runs in `useGameTick` at a fixed 60 ticks a second on every display; speeds and cooldowns are per tick. Drawing runs in `useGameFrame` and interpolates between ticks.
- Nothing that changes while things move may be React state: it would re-render the whole game. Keep it in a world ref (`spritesRef`, `moveTargetRef`, `effectsRef`, `remotePlayersRef`).
- Several ticks can run before React re-renders, so a tick can't rely on state it just set. That is why `setDialog` and `takeDamage` also update refs.

**Solid tiles (`lib/tile-grid.js`)**
- Kept in `tileGridRef`, not in `spritesRef`. Ladder tiles are left open even when painted solid.

**Art**
- Characters and tile sheets are images in `app/public/Sprites/`; sheets are lossless WebP, registered in `lib/tilesets.js`. Characters are drawn cropped to the middle half of a square image, so center them.
- Items are pixel art kept as code: `lib/item-sprites.js`, shown with `ItemIcon`. A new entry in `ITEM_TYPES` needs art there too (tested).

**Drops between players**
- `pickupDroppedItem` broadcasts; use `removeDroppedItem` for pickups others report, or clients echo each other forever.

**`EntityRenderer` (`main.js`)**
- Rest-spreads each entity into `config` (`const { x, y, _levelIndex, ...config } = entity`), so every entity field forwards to sprite actors automatically. New fields need no EntityRenderer change — just add them to the API payload / placement mapping.

**Ladder system (`actors/player.js`)**
- `activeLadderKeyRef` — key of the ladder currently locking the player out (prevents re-trigger until they step off). Set to the return ladder's key in the `pendingSpawn` effect so the destination ladder doesn't immediately fire back.
- `ladderCooldownRef` — 30-tick grace period after spawning; ladder detection is skipped while > 0.
- `spawnCheckRef` — set to spawn position after a level transition; BFS safety net runs on that position for one tick, then clears to null.
- **Critical:** The `ladderAtSpawn` check in the BFS safety net MUST be gated on `spawnCheckRef.current != null`. Without this gate, the BFS fires every tick the player stands on a ladder tile, ejecting them before ladder detection can run.

**Dungeon editor (`editor/`)**
- Map edits are pure functions in `map-edits.js` (tested); change the map only through `history.edit(...)` so it stays undoable.
- NPC placements are database rows: `use-npc-placements.js` saves them as you edit, outside undo and the Save button.
- Removing a level is blocked while NPCs are on it or a later one, because placements store a level index.
- `JsonPanel`'s `jsonDraft` is a separate copy that re-syncs only when the panel opens, so typing isn't clobbered. Apply needs an object with a non-empty `levels` array.

**Deploy**
- `npm run deploy` — only run when explicitly instructed. It builds and pushes to production GCS.
