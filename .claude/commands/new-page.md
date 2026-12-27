# New Page

Scaffold a new frontend page for: $ARGUMENTS

## File location

Pages live in `app/src/pages/` with kebab-case filenames and directories.

```
app/src/pages/
  $ARGUMENTS/
    index.js     ← re-exports
    list.js
    show.js
    edit.js
```

## Webpack aliases

Import using aliases — never relative paths across feature boundaries:

```js
import { useGetQuery, usePostQuery } from 'hooks'
import { Button, Card, Input } from 'components'
import { useStateValue } from 'providers'
import { SomeOtherPage } from 'pages'
```

## Minimal page scaffold

```js
import { useGetQuery } from 'hooks'
import { useParams } from 'react-router-dom'
import { Card, Title } from 'components'

export const $ARGUMENTSShow = () => {
  const { id } = useParams()
  const { data } = useGetQuery({ url: `/$ARGUMENTS/${id}` })

  if (!data) return null
  // The API answers 200 with a null record when nothing matches.
  if (!data.$ARGUMENTS) return <Title level={4}>This page isn't here anymore</Title>

  return (
    <Card>
      <Title level={2}>{data.$ARGUMENTS.name}</Title>
    </Card>
  )
}
```

## Register the page

1. **Export** — add to `app/src/pages/$ARGUMENTS/index.js`:
   ```js
   export * from './show'
   export * from './list'
   ```

2. **Add to pages index** — add to `app/src/pages/index.js`:
   ```js
   export * from './$ARGUMENTS'
   ```

3. **Route** — add to `app/src/routes/` (create a new router file or add to an existing one):
   ```jsx
   import { $ARGUMENTSShow } from 'pages'

   <Route path="/$ARGUMENTS/:id" element={<$ARGUMENTSShow />} />
   ```

4. **Register router** — wire the router into `app/src/routes/index.js` under `<PrivateRoute>` if auth-required.

**Gotcha — route param value must match the API controller's `instanceSearchAttribute`** (see `new-api-route` skill): if the controller resolves by `id` but a link/kebab-menu action on another page builds the URL with `.slug` (or vice versa), nothing errors — the fetch just finds nothing and the page renders blank. Check the controller before wiring up links, not after a bug report.

## Layout

- Phones first: one column in reading order; move side information next to it from `breakpoint('md')` up with grid areas, so the markup order stays the reading order.
- Split what draws from what fetches. The drawing part gets stories; components that fetch don't.
- Give empty lists and failed saves a sentence of their own.
- Host and admin versions of one page: share the view and pass `isAdmin`, as `pages/place/manage/` does. Check what the API allows each role before showing a control.

## Private vs public

- **Private** (requires login): nest under `<PrivateRoute />` in `app/src/routes/index.js`
- **Public**: add path prefix to `PUBLIC_PATHS` in `app/src/routes/Routes.js`

## Auth check

`session.user` is the auth signal — not `session.token`:

```js
const [{ session: { user } }] = useStateValue()
```

## Font

The app-wide font is set once via `theme.monoFont` (`app/src/theme/defaults/index.js`) and applied to `body` in `GlobalStyle` — everything inherits it for free. Don't hardcode `font-family` in a new page/component. The only place you'd ever need it explicitly is a native `button`/`input`/`select`/`textarea` element, which doesn't inherit font from `body` per browser default — in that case reference the shared constant (`${({ theme }) => theme.monoFont}` in a styled-component, or `theme.monoFont` in a plain inline-style object), never a literal string. Several admin pages had raw `style={{ fontFamily: 'monospace' }}` (generic, not even the right font) — that's the bug pattern to avoid.
