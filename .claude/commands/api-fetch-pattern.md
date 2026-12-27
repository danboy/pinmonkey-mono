# API Fetch Pattern

Reference for how API calls work in this project after the cookie auth + hooks migration.

## Auth

All requests use HttpOnly cookies — no Authorization header, no token in state.
Every `fetch` call must include `credentials: 'include'`.

Cookies set by API on login/refresh:
- `access_token` — 2-day maxAge, `httpOnly`, `SameSite` from `COOKIE_SAME_SITE` env (dev: `none`, prod: `lax`)
- `refresh_token` — 30-day maxAge, same flags

On 401: hooks automatically call `POST /refresh_token` (sends refresh cookie), then retry. If the session can't be renewed: dispatch `LOGOUT`. A second 401 after a successful renewal is just an error. All of this is in `hooks/fetchWithRefresh.js`; `apiFetch` doesn't do it.

## In React containers — use hooks

```js
import { useGetQuery, usePostQuery } from 'hooks'

// Read
const { data, isFetching, refetch, setPath } = useGetQuery({ url: '/endpoint' })

// Conditional fetch
const { data } = useGetQuery({ url: `/endpoint/${id}`, enabled: !!id })

// Paginate / dynamic URL
setPath(`/endpoint?limit=${limit}&offset=${offset}`)

// Mutation
const { post } = usePostQuery({ url: '/endpoint', method: 'POST' })
const res = await post(payload)

// DELETE / PUT
const { post: deleteItem } = usePostQuery({ url: '/endpoint', method: 'DELETE' })
const { post: updateItem } = usePostQuery({ url: '/endpoint', method: 'PUT' })

// Dynamic URL override
const { post } = usePostQuery({ method: 'DELETE' })
await post(null, `/endpoint/${id}`)

// After mutation, refetch
refetch(true)
```

**Gotcha — `useGetQuery({ url })` with a `url` that starts falsy and resolves later:** the hook has a bare `if (!url) return` in its body (not an effect), so a falsy `url` makes the whole hook return `undefined` — destructuring its result throws. Pass a truthy placeholder instead, gated by `enabled`:
```js
useGetQuery({ url: fetchUrl || '/some/placeholder', enabled: !!fetchUrl })
```
Separately, the hook's internal `path` only seeds from `url` on mount (`useState(url)`) and never reacts to `url` changing afterward — a later-resolving `url` prop is silently ignored. Add an effect that calls `setEnabled`/`setPath`/`reFetch` when the real value arrives (the pattern `Weather`/`Transit`/`useLocationChat` all use):
```js
useEffect(() => {
  if (!fetchUrl) return
  setEnabled(true)
  setPath(fetchUrl)
  reFetch()
}, [fetchUrl])
```
Both bugs are real and already fixed inside `useLocationChat` — hit again by any new caller whose URL starts `null`/empty and fills in once something else (a parent fetch, a picked value) resolves.

**Gotcha — refused requests don't throw:** `post()` resolves to `undefined` and sets the hook's `error` (`error.status`, `error.data` with the parsed body). Check the result before clearing a form:
```js
const res = await post(payload)
if (!res) return // keep the form, show `error`
```

## Outside React (fire-and-forget, callbacks)

```js
import { apiFetch } from 'actions/apiFetch'

await apiFetch({ path: '/endpoint', method: 'POST', payload: { ... } })
```

## File uploads

Use `useFileQuery` (from `hooks`) — don't hand-roll a raw `fetch`+`FormData` call:

```js
import { useFileQuery } from 'hooks'

const { post: upload, data, isFetching } = useFileQuery({ url: '/endpoint' })

const formData = new FormData()
formData.append('file', files[0], files[0].name)
const res = await upload(formData)
if (!res) showToast("Couldn't add the photo. Try again.")
```

Pass a `FormData` with the `File` itself, never a plain object: that arrives as the text `[object Object]`, which is how place photo uploads were broken.

It already handles `credentials: 'include'` and the 401-refresh-retry dance consistently with `useGetQuery`/`usePostQuery`. If you must drop to a raw `fetch` for a file upload (e.g. outside a component), it still only needs `credentials: 'include'` — never a manual `Authorization` header.

**Gotcha (historical, fixed 2026-12-22):** `useFileQuery` itself used to still read the removed `session.token`/`session.refreshToken` fields and call `refreshAccessToken` with its old pre-cookie-migration signature — a real bug affecting every caller (`Avatar.js`, `PostForm.js`, `hooks/api/assets.js`, `pages/posts/create.js`), not just one. A manually set `Authorization: JWT ${token}` header on a raw `fetch` has the same failure mode: `session.token` doesn't exist post-migration, so it silently sends the literal string `"JWT undefined"`, and the API's `checkToken` prioritizes that header over the auth cookie — a bogus header actively shadows a valid cookie and 401s. `Avatar.js`'s upload handler shipped exactly this (leftover pre-migration code) before being migrated onto the now-fixed `useFileQuery`.

Also never set a `Content-Type`/`ContentType` header alongside a `FormData` body — the browser must set it itself (with the multipart boundary). Setting it yourself breaks the boundary and the server can't parse the upload.

## Session state

`session.user` is the login signal — not `session.token` (token no longer in state).

```js
const [{ session: { user } }] = useStateValue()
if (!session.user) // not logged in
```
