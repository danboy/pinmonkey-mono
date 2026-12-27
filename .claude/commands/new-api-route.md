# New API Route

Scaffold a new API endpoint for: $ARGUMENTS

## 1. Controller

Create `api/src/controllers/$ARGUMENTS.js` (or `admin/$ARGUMENTS.js` for admin routes):

```js
import BaseController from './base.js'
import models from '../models/index.js'
import { pick } from './helpers/pick.js'

class $ARGUMENTSController extends BaseController {
  constructor() {
    super('$ARGUMENTSModel', {
      exclude: ['password', 'member_id', 'owner_id'],
      instanceSearchAttribute: 'slug',  // or 'id'
      fields: ['field1', 'field2'],  // what create/update may save; 405 without it
    })
    // Bind custom methods
    this.customAction = this.customAction.bind(this)
  }

  customAction(req, res, next) {
    // Only listed columns — never pass or spread req.body
    const body = pick(req.body, ['field1', 'field2'])

    models.$ARGUMENTSModel.create(body)
      .then((item) => res.status(201).send({ item }))
      .catch(next)
  }
}

export default $ARGUMENTSController
```

`BaseController` auto-provides: `index`, `show`, `create`, `update`, `delete`.
Override only what differs.

**Gotcha — `instanceSearchAttribute` must match every frontend link to this resource:** whichever value you pick (`'id'` or `'slug'`, default `'id'` if omitted) is what `show`/`update`/`delete` filter on. A frontend page that builds a link/fetch URL with the *other* one (e.g. passing `queue.slug` into a route whose controller resolves by `id`) doesn't error loudly — it just finds nothing, so the page renders blank or the fetch silently 404s. This has bitten real pages twice (admin and host activity-edit links both used `.slug` against an `id`-keyed controller). When scaffolding a page that links to `$ARGUMENTS/:param`, check the controller's `instanceSearchAttribute` first and use that exact field everywhere you build the URL.

**Gotcha — method binding:** `BaseController`'s constructor only auto-binds `index`/`show`/`create`/`update`/`delete`. Any custom method you add (like `customAction` above) is registered directly as an Express handler (`ctrlrs.Foo.customAction`), which strips its `this`. Either bind it yourself in the constructor, or — simpler, and the pattern already used for `AddressController.randomLocation` and `LocationController.search` — just use the module-level `models` import directly instead of `this.model`/`this.pluralizedModel`, so binding never matters.

**Gotcha — `RoleAssignment.create()` silently fails:** calling `models.RoleAssignment.create({ role_id, user_id, actor_id })` inserts `role_id` as `NULL` (a Sequelize association naming collision on that table) with no thrown error — the row just ends up broken. Use a raw insert instead, same as `User`'s `afterCreate` hook and `RoleAssignmentsController` already do:
```js
await models.sequelize.query(
  "INSERT INTO role_assignments (role_id, user_id, actor_id) VALUES (:role_id, :user_id, :actor_id)",
  { replacements: { role_id, user_id, actor_id } }
)
```

**Gotcha — `row.update(values)` leaves out earlier changes:** a field set as `row.field = x` before `row.update({ other })` is not saved, without any error. Put everything in `values`, or set the fields and call `row.save()`.

## 2. Route registration

**Unauthenticated** (`api/src/routes/unauthenticated.js`):
```js
router.route('/$ARGUMENTS').get(ctrlrs.$ARGUMENTSController.index)
```

**User-authenticated** (`api/src/routes/user/index.js`):
```js
router.route('/$ARGUMENTS').get(ctrlrs.$ARGUMENTSController.index).post(ctrlrs.$ARGUMENTSController.create)
router.route('/$ARGUMENTS/:id').get(ctrlrs.$ARGUMENTSController.show).put(ctrlrs.$ARGUMENTSController.update).delete(ctrlrs.$ARGUMENTSController.delete)
```

**Admin-only** (`api/src/routes/admin.js`):
```js
router.route('/$ARGUMENTS').get(ctrlrs.Admin$ARGUMENTSController.index)
```

Controllers auto-load from `src/controllers/` — filename to PascalCase: `queue_items.js` → `ctrlrs.QueueItems`.

## 3. Rate limiting (unauthenticated write routes)

```js
import rateLimit from 'express-rate-limit'
const limiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 20,
  skip: () => process.env.NODE_ENV === 'test',
})
router.route('/$ARGUMENTS').post(limiter, ctrlrs.$ARGUMENTSController.create)
```

## 4. Integration test

Create `api/test/integration/$ARGUMENTS.test.js`:

```js
import request from 'supertest'
import assert from 'assert'
import m from '../../src/models/index.js'
import { app } from '../../index.js'
import * as h from '../helpers.js'
import Auth from '../../src/services/auth.js'

describe('GET /$ARGUMENTS', () => {
  let user, cookie

  beforeEach(async () => {
    user = await m.User.create(h.generateUserMeta())
    const tokens = await Auth.getToken({
      user_id: user.id,
      issuer: process.env.ISSUER,
      subject: user.email,
      audience: 'app',
    })
    cookie = `access_token=${tokens.token}`
  })

  afterEach(async () => {
    await m.User.destroy({ where: {} })
  })

  it('returns 200', async () => {
    const res = await request(app)
      .get('/$ARGUMENTS')
      .set('Cookie', cookie)
      .set('Content-Type', 'application/json')
    assert.strictEqual(res.status, 200)
  })
})
```

Run: `npm test -- test/integration/$ARGUMENTS.test.js`. If another run has the test database, it waits for that one first.

## Security checklist

- [ ] Auth: unauthenticated routes intentional? Otherwise use `user/index.js`
- [ ] Mass assignment: `fields` option or `pick(req.body, FIELDS)`, never `req.body` itself, also not spread
- [ ] Ownership: `canManageLocation`/`canManageAddress`/`canManageItem` for anything at a place; `user_id`/`actor_id` from `res.locals.actor`
- [ ] SQL injection: named `replacements:` + `QueryTypes.SELECT` for raw queries
- [ ] Polymorphic types: allowlist before `models[type]` lookup
- [ ] Response leakage: exclude `password`, `member_id`, `owner_id`
- [ ] Rate limiting: add `authLimiter` or `signupLimiter` on unauthenticated write routes
