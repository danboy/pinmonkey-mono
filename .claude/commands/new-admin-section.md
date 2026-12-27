# New Admin Section

Scaffold a complete new admin section for the resource named: $ARGUMENTS

## API side (`api/`)

1. **Controller** — create `api/src/controllers/admin/$ARGUMENTS.js` extending `BaseController`, with a `fields` list of the columns it may save (without it, create and update answer 405). Bind any custom methods in the constructor. Use `models` from `../models/index.js`. Exclude sensitive fields.

2. **Route** — add to `api/src/routes/admin.js`:
   ```js
   router.route("/$ARGUMENTS").get(ctrlrs.AdminResource.index);
   router.route("/$ARGUMENTS/:id").get(ctrlrs.AdminResource.show).put(ctrlrs.AdminResource.update).delete(ctrlrs.AdminResource.delete);
   ```

3. **Restart API** to pick up new controller (auto-loads from `src/controllers/admin/`).

## App side (`app/`)

4. **Page files** — create under `app/src/pages/admin/$ARGUMENTS/` (kebab-case):
   - `list.js` — `usePagedTable` + `<TableFilters>` + `PaginateTable` with `addItem` for the red "+" (see `pages/admin/places/list.js`)
   - `show.js` — `useGetQuery({ url: '/admin/$ARGUMENTS/${id}' })`
   - `new.js` — `usePostQuery({ url: '/admin/$ARGUMENTS' })`; navigate on success
   - `edit.js` — `useGetQuery` + `usePostQuery({ method: 'PUT' })`. Few fields? Edit them on `show.js` instead, with Save disabled until something changed (see `pages/place/manage/details-form.js`)
   - `index.js` — re-export all

5. **Register exports** — add to `app/src/pages/admin/index.js`:
   ```js
   export * from './$ARGUMENTS'
   ```

6. **Register route** — add to the admin route tree:
   ```jsx
   <Route path="/admin/$ARGUMENTS" element={<AdminResourceList />} />
   <Route path="/admin/$ARGUMENTS/:id" element={<AdminResourceShow />} />
   <Route path="/admin/$ARGUMENTS/new" element={<AdminResourceNew />} />
   <Route path="/admin/$ARGUMENTS/:id/edit" element={<AdminResourceEdit />} />
   ```

7. **Nav link** — add to the Admin nav/sidebar component.

**Gotcha — route param value must match the controller's `instanceSearchAttribute`:** a table row's `onRowClick`/kebab "Edit" action that navigates with `.slug` against a controller keyed on `id` (or vice versa) doesn't error — it 404s silently and the target page just renders blank. Confirmed real bug in both an admin and a host activities table this way. Check the controller's `instanceSearchAttribute` before wiring any link, not after.

## Hooks pattern reminder

All data fetching uses `useGetQuery` / `usePostQuery` from `hooks` — no global state, no dispatch, no token:

```js
const { data, refetch } = useGetQuery({ url: '/admin/$ARGUMENTS' })
const { post } = usePostQuery({ url: '/admin/$ARGUMENTS', method: 'POST' })

// after mutation:
await post(payload)
refetch(true)
```

## Styling reminder

Admin pages have a history of hand-rolled raw HTML (`<button>`/`<select>`/`<input>` with inline `style={{...}}`) instead of the shared `components/forms` + `Table`/`Button` components. If you do reach for a raw form element, don't hardcode `fontFamily` — native form controls don't inherit `body`'s font, so they need `theme.monoFont` explicitly (see `new-page` skill's Font section) or, better, just use the shared components, which already handle it.

## Security checklist for new admin routes

- Controller actions only reachable via `api/src/routes/admin.js` (JWT + admin role required by middleware)
- Whitelist columns — the `fields` option, or `pick(req.body, FIELDS)` from `controllers/helpers/pick.js`; never save `req.body`
- Reusing the controller on a host route? Add a check that the host manages that place
- Never interpolate `req.query`/`req.params` into raw SQL — use `replacements:`
- Validate any polymorphic type params against an allowlist before `models[type]` lookup
