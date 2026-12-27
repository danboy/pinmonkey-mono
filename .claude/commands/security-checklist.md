# Security Checklist

Review the file or feature named: $ARGUMENTS

Work through each item. Flag any that fail or need attention. For each fix, add a test that tries the attack and checks the database didn't change.

## API endpoints

- [ ] **Auth** — is the route behind `Auth.checkToken` + role check? Unauthenticated routes in `unauthenticated.js` must be intentional.
- [ ] **SQL injection** — no `req.query`/`req.params`/`req.body` interpolated into raw SQL strings. Use `replacements:` with `QueryTypes`.
- [ ] **Mass assignment** — never save `req.body`, also not spread (`{ ...req.body, user_id }` still lets the caller set `id`). `BaseController` needs a `fields` list; custom handlers use `pick(req.body, FIELDS)`. Nested includes count too: `create(body, { include })` creates whatever rows the body nests.
- [ ] **Ownership** — a logged-in user or host may only change their own things. Being a host isn't enough: check the place with `canManageLocation`/`canManageAddress`/`canManageItem`. Check every route tier that exposes the handler, not just one.
- [ ] **Ids in the body** — find "my" record by the signed-in user, never by an id the caller sent. Take `user_id`, `actor_id` and `owner_id` from `res.locals.actor`.
- [ ] **Nested ids** — for `/a/:a_id/b/:id`, look up by both, for the response as well as the write.
- [ ] **Socket messages** — no emails, tokens or answers; assume anyone is listening. Event names and payloads never come from the caller (a public `POST /socket/:id` once let anyone send any event to everyone).
- [ ] **Generic endpoints** — a route that returns or changes any type of a model (`/queue/:id`, `/queue_items`) must not get around the rules of a type with its own endpoints, such as trivia answers.
- [ ] **Unused routes** — before securing an old route, check that the app calls it (`grep` its path in `app/src`). If nothing does, propose removing it.
- [ ] **Polymorphic type injection** — any `models[req.body.someType]` lookup must validate against an allowlist first.
- [ ] **Response leakage** — no `password`, `member_id`, `owner_id` in responses. Use `attributes: { exclude: this.exclude }` or destructure before sending.
- [ ] **Rate limiting** — login, signup, password reset, and any other unauthenticated write routes have `authLimiter` or `signupLimiter` applied.
- [ ] **Guest delete tokens** — unauthenticated DELETE routes (e.g. guest karaoke) must verify a per-item `delete_token` generated with `randomBytes(32).toString('hex')` at creation time. Reject with 403 if token missing or mismatch.
- [ ] **SSRF** — any server-side fetch uses `ALLOWED_HOSTS` allowlist; `https:` protocol enforced.
- [ ] **Token expiry** — password reset tokens checked with `expires: { [Op.gt]: new Date() }`.
- [ ] **User enumeration** — error responses for missing users are identical to success responses (same status, same shape).

## Frontend

- [ ] **Links from saved data** — `href` built from user-submitted values allows only `http:`/`https:` (`javascript:` URLs run code).
- [ ] **credentials: 'include'** — every `fetch` call (including `useGetQuery`, `usePostQuery`, `apiFetch`) sends cookies.
- [ ] **XSS** — no `dangerouslySetInnerHTML`. User content rendered via `react-markdown` or escaped components only.
- [ ] **Open redirect** — `navigate(from, { replace: true })` in Login only uses paths from `location.state.from.pathname` (router-set, not query params).
- [ ] **Auth guard** — private routes nested under `<PrivateRoute>` which checks `session.user` (not `session.token`).

## CORS / transport

- [ ] **CORS origin** — `ALLOWED_ORIGINS` env var set; no `*` with credentials.
- [ ] **Socket.io** — `origin` uses `[...ALLOWED_ORIGINS]`, not `"*"`.
- [ ] **Cookies** — `httpOnly: true`, `sameSite` from env, `secure: true` when sameSite=none.
