# NMD System Blueprint

**Generated:** 2026-02-16  
**Repo root:** `/opt/nmd/app/repo` (production); `d:\NMD MARKETING\NMD\nmdnew` (dev workspace)  
**Source:** Actual code inspection (grep, read_file, configs)

---

## A) HIGH-LEVEL PRODUCT MODEL (Hierarchical)

### 1) Hierarchy (as implemented in code)

```
OS Admin (ROOT_ADMIN)
    └── Markets (Market entity)
            └── Market Admin (MARKET_ADMIN) — panel per market
                    └── Tenants/Stores within market
                            └── Store Admin (TENANT_ADMIN) — panel per store
                                    └── Catalog, Orders, Branding, Campaigns, Delivery
    └── Courier/Driver (COURIER role) — separate panel
    └── Public layer — no-auth browsing (storefront, mall)
```

### 2) Layer details

| Layer | Responsibilities | App | API endpoints | Auth | Routes |
|-------|-----------------|-----|---------------|------|--------|
| **OS Admin** | Markets CRUD, tenants CRUD, users, audit, monitoring, plans, modules, system settings, templates | nmd-admin | `/markets`, `/tenants`, `/users`, `/audit-events`, `/monitoring/stats`, `/plans`, `/modules`, `/settings`, `/system/templates` | JWT `nmd-access-token` | `/`, `/markets`, `/tenants`, `/plans`, `/audit`, etc. |
| **Market Admin** | Manage tenants in market, orders, dispatch, finance, couriers | nmd-admin | `/markets/:id`, `/markets/:id/tenants`, `/markets/:id/orders`, `/markets/:id/dispatch`, `/markets/:id/finance`, `/markets/:id/couriers` | JWT (MARKET_ADMIN) | `/markets/:id`, `/markets/:id/tenants`, `/markets/:id/orders`, etc. |
| **Store Admin** | Catalog, orders, campaigns, branding, delivery zones, staff | admin | `/catalog/:tenantId`, `/tenants/:tenantId/orders`, `/campaigns`, `/delivery/:tenantId`, `/tenants/:tenantId/delivery-zones`, `/tenants/:id/branding` | JWT (TENANT_ADMIN) | `/`, `/orders`, `/catalog/*`, `/campaigns`, `/branding`, `/settings/delivery` |
| **Tenant Portal** (nmd-admin) | Products, delivery zones, orders, account/security | nmd-admin | Same as admin + `/tenants/:id` | JWT (TENANT_ADMIN) | `/tenant`, `/tenant/products`, `/tenant/orders`, `/tenant/delivery-zones` |
| **Courier** | View assigned orders, update delivery status, SSE events | courier | `/courier/me`, `/courier/orders`, `/courier/orders/:id/status`, `/courier/events` | JWT `courier-access-token` | `/courier`, `/courier/orders`, `/courier/route` |
| **Public** | Browse markets, stores, catalog, checkout, order status | storefront, nmd-mall | Public endpoints (see E) | None or customer OTP | `/:tenantSlug`, `/order/:id/print`, `/order/:id/success` |

---

## B) ENTITIES + DATABASE/STORE MODEL

### Storage drivers

- **`STORAGE_DRIVER`**: `json` (default) or `db`
- **JSON**: `apps/mock-api/data.json`, `packages/mock/data/orders.json` (orders)
- **DB**: Prisma + SQLite `apps/mock-api/prisma/db.sqlite`

### Entity model (from Prisma + store)

| Entity | Fields | Relationships | Identifiers | Public vs private |
|--------|--------|---------------|-------------|-------------------|
| **Market** | id, name, slug, branding?, isActive, sortOrder?, paymentCapabilities? | — | id (string), slug (unique) | Public: GET /markets, /markets/by-slug/:slug |
| **Tenant** | id, slug, name, logoUrl, primaryColor, secondaryColor, fontFamily, radiusScale, layoutStyle, enabled, createdAt, templateId?, hero?, banners?, whatsappPhone?, type?, businessType?, marketCategory?, marketId?, isListedInMarket?, marketSortOrder?, tenantType?, deliveryProviderMode?, allowMarketCourierFallback?, defaultPrepTimeMin?, financialConfig?, paymentCapabilities? | marketId → Market | id, slug (unique) | Public: by-slug, by-id, catalog, delivery |
| **User** | id, email, role, marketId?, tenantId?, courierId?, password? | marketId, tenantId, courierId | id, email (unique) | Private |
| **Courier** | id, scopeType, scopeId, marketId?, name, phone?, isActive, isOnline, capacity, isAvailable?, deliveryCount? | marketId → Market | id | Private (market-scoped) |
| **Customer** | id, phone, createdAt? | — | id, phone (unique) | OTP auth for storefront |
| **Order** | id, tenantId?, courierId?, marketId?, status?, fulfillmentType?, orderType?, total?, createdAt?, payment?, deliveryTimeline?, payload? | tenantId, courierId, marketId | id | Public: GET /public/orders/:id |
| **Payment** | id, orderId, method, status, amount, currency, provider?, providerRef?, createdAt, updatedAt | orderId → Order (Cascade) | id = `pay-{orderId}` | Private |
| **CatalogCategory** | id, tenantId, name, slug, description?, imageUrl?, sortOrder, parentId?, isVisible? | tenantId | id | Public: GET /catalog/:tenantId |
| **CatalogProduct** | id, tenantId, categoryId, name, slug, description?, type, basePrice, currency, imageUrl?, images?, optionGroups?, variants?, stock?, isAvailable, createdAt?, isFeatured? | tenantId, categoryId | id | Public |
| **CatalogOptionGroup** | id, tenantId, name, type?, required, minSelected, maxSelected, selectionType, scope?, scopeId?, allowHalfPlacement?, items? | tenantId | id | Public |
| **TenantDeliverySettings** | tenantId, modes?, minimumOrder, deliveryFee, payload? | tenantId | tenantId (PK) | Public: GET /delivery/:tenantId |
| **DeliveryZone** | id, tenantId, name, fee, etaMinutes?, minimumOrder?, geo?, isActive, sortOrder? | tenantId | id | Public: GET /tenants/:tenantId/delivery-zones |

### File paths (JSON driver)

| Data | Path |
|------|------|
| Markets, tenants, users, couriers, customers, catalog, delivery, deliveryZones | `apps/mock-api/data.json` |
| Orders | `packages/mock/data/orders.json` |

---

## C) AUTH & RBAC (Roles/Permissions)

### 1) Roles (exact strings from code)

| Role | String | Scope |
|------|--------|-------|
| OS Admin | `ROOT_ADMIN` | Full access; writes require emergency mode + reason |
| Market Admin | `MARKET_ADMIN` | Scoped to `marketId` |
| Store Admin | `TENANT_ADMIN` | Scoped to `tenantId` |
| Courier | `COURIER` | Requires `courierId` + `marketId` |
| Customer | `CUSTOMER` | OTP auth; phone-based |

### 2) Permissions by feature

| Feature | ROOT_ADMIN | MARKET_ADMIN | TENANT_ADMIN | COURIER |
|---------|------------|--------------|--------------|---------|
| Markets CRUD | ✓ | ✗ | ✗ | ✗ |
| Tenants (global) | ✓ | ✗ | ✗ | ✗ |
| Tenants (in market) | ✓ | ✓ (own market) | ✗ | ✗ |
| Catalog/products | ✓ | ✓ (market tenants) | ✓ (own tenant) | ✗ |
| Orders | ✓ | ✓ (market) | ✓ (own tenant) | ✓ (assigned) |
| Branding | ✓ | ✓ (market tenants) | ✓ (own) | ✗ |
| Campaigns | ✓ | ✓ (market tenants) | ✓ (own) | ✗ |
| Delivery/courier | ✓ | ✓ (market) | ✓ (own zones) | ✓ (own orders) |
| Finance | ✓ | ✓ (market) | ✗ | ✗ |
| Audit/monitoring | ✓ | ✗ | ✗ | ✗ |

### 3) Auth enforcement

- **Middleware**: `apps/mock-api/src/index.ts` lines 271–279
- **Public routes**: `isPublicRoute(method, path)` — see PUBLIC_ROUTES array
- **Protected**: All other routes require `req.user` (admin) or `req.customer` (customer routes)
- **JWT**: `Authorization: Bearer <token>`; `/courier/events` also accepts `?token=`
- **Emergency mode** (ROOT_ADMIN writes): `X-Emergency-Mode: true` + `_meta.emergencyReason`

### 4) Public endpoint audit

**Public endpoints** (no auth):

- POST /auth/login, GET /health
- GET /storefront/tenants, GET /markets, GET /markets/by-slug/:slug, GET /markets/:id/tenants
- GET /tenants/by-slug/:slug, GET /tenants/by-id/:id
- GET /catalog/:tenantId, POST /orders
- POST /customer/auth/start, POST /customer/auth/verify
- GET /campaigns, GET /delivery/:tenantId, GET /tenants/:tenantId/delivery-zones
- GET /public/orders/:orderId

**Potential bug**: GET /campaigns is public but may return tenant-scoped data when `?tenantId=` is passed; caller can access any tenant's campaigns. Documented for review.

---

## D) ROUTING BLUEPRINT (Frontends)

### admin (Store Admin panel)

| Base | Router | Routes |
|------|--------|--------|
| `/` | BrowserRouter | `/login`, `/*` → AuthGuard → AdminApp |
| | | Nested: `/` (dashboard), `/orders`, `/orders/board`, `/catalog/categories`, `/catalog/products`, `/catalog/options`, `/campaigns`, `/campaigns/new`, `/campaigns/:id/edit`, `/settings/delivery`, `/settings/staff`, `/branding` |

**Vite**: port 5174, no `base` → root `/`  
**Auth**: JWT in `nmd-access-token`; tenant from `?tenant=` or token's tenantId

### nmd-admin (OS + Market + Tenant portal)

| Base | Router | Routes |
|------|--------|-------|
| `/` | BrowserRouter | `/login`, `/` → AuthGuard → AdminLayout |
| | | `/markets`, `/markets/:id`, `/markets/:id/tenants`, `/markets/:id/orders`, `/markets/:id/dispatch`, `/markets/:id/finance`, `/markets/:id/couriers` |
| | | `/tenants`, `/tenants/:id`, `/tenants/:id/settings/delivery` |
| | | `/markets/:id/tenants/:tenantId`, `/markets/:id/tenants/:tenantId/settings/delivery` |
| | | `/plans`, `/modules`, `/api`, `/settings`, `/settings/payments`, `/system/templates`, `/monitoring`, `/audit` |
| | | `/tenant` → RequireTenant → TenantLayout: `/`, `/products`, `/delivery-zones`, `/orders`, `/account/security`, `/settings/delivery` |

**Vite**: port 5176, no `base`  
**Auth**: JWT `nmd-access-token`

### storefront (Public storefront)

| Base | Router | Routes |
|------|--------|-------|
| `/` | BrowserRouter | `/order/:orderId/print`, `/order/:orderId/success` |
| | | `/` → RootRedirect (tenant select or redirect to `/:tenantSlug`) |
| | | `/p/:productId` → LegacyProductRedirect |
| | | `/:tenantSlug/*` → TenantGate: `/`, `/p/:productId`, `/c/:categoryId`, `/cart`, `/checkout`, `/order/:orderId/success` |

**Vite**: default port (5173), no `base`  
**Auth**: Customer OTP → `nmd-customer-token`; admin link uses `nmd-access-token`

### nmd-mall (Markets landing + choose store)

| Base | Router | Routes |
|------|--------|-------|
| `/` | BrowserRouter | `/` → redirect `/markets` |
| | | `/markets` → MarketsPickerPage |

| | | `/m/:marketSlug` → MarketLayout: `/` (MarketHomePage), `/market` (MarketPage) |
| | | `/legacy` → LandingLayout: `/stores`, `/stores/store/:slug`, `/search`, `/offers`, `/categories`, `/contact`, `/about`, `/join` |

**Vite**: port 5175, no `base`  
**Auth**: None (public)

**nmd-mall flow**:
1. MarketsPickerPage: `GET /markets` → list markets
2. Click market → `navigate(\`/m/${m.slug}\`)`
3. MarketHomePage: `GET /markets/by-slug/:slug`, `GET /markets/:id/tenants`
4. Store cards link to: `href={STOREFRONT_URL}/${t.slug}` (e.g. `http://localhost:5173/ms-brands`) — opens storefront in new tab

### courier

| Base | Router | Routes |
|------|--------|-------|
| `/` | BrowserRouter | `/login`, `/courier`, `/courier/orders`, `/courier/route` |
| | | `/` → redirect `/login`, `*` → redirect `/login` |

**Vite**: port 5177, no `base`  
**Auth**: JWT `courier-access-token`

### Route conflicts

| Path | Apps | Conflict? |
|------|------|-----------|
| `/` | admin, nmd-admin, storefront, nmd-mall, courier | **Yes** — all use root `/`; different apps must be deployed on different hostnames or paths |
| `/login` | admin, nmd-admin, courier | All use `/login` |
| `/:tenantSlug` | storefront | Catches any single segment; `/markets`, `/order`, `/p` are defined before it |

### What SHOULD "/" be?

- **storefront**: Tenant select or redirect to `/:tenantSlug` (from `RootRedirect`)
- **nmd-mall**: Redirects to `/markets`
- **admin**: Dashboard (after login)
- **nmd-admin**: IndexOrRedirect (role-based)
- **courier**: Redirects to `/login`

**nmd-mall "choose market"**: Yes. MarketsPickerPage calls `GET /markets`, displays markets, navigates to `/m/:marketSlug`. MarketHomePage shows tenants; store links open storefront at `/{tenantSlug}` in new tab.

---

## E) API CONTRACT (mock-api)

### 1) All endpoints (from code)

| Method | Path | Public? | Role |
|--------|------|---------|------|
| POST | /auth/login | ✓ | — |
| GET | /auth/me | | Admin |
| POST | /auth/change-password | | Admin |
| POST | /customer/auth/start | ✓ | — |
| POST | /customer/auth/verify | ✓ | — |
| GET | /customer/me | | Customer |
| GET | /courier/me | | COURIER |
| GET | /courier/orders | | COURIER |
| GET | /courier/stats | | COURIER |
| POST | /courier/orders/:orderId/status | | COURIER |
| GET | /courier/events | | COURIER |
| GET | /audit-events | | ROOT_ADMIN |
| GET | /monitoring/stats | | Admin |
| GET | /users | | ROOT_ADMIN |
| GET | /markets | ✓ | — |
| POST | /markets | | ROOT_ADMIN |
| PUT | /markets/:id | | ROOT_ADMIN |
| GET | /markets/by-slug/:slug | ✓ | — |
| GET | /markets/:id | | Admin |
| GET | /markets/:marketId/admins | | Admin |
| POST | /markets/:marketId/admins | | ROOT_ADMIN |
| GET | /markets/:marketId/tenants | ✓ | — |
| POST | /markets/:marketId/tenants | | ROOT/MARKET_ADMIN |
| GET | /tenants | | Admin |
| GET | /storefront/tenants | ✓ | — |
| POST | /tenants | | ROOT_ADMIN |
| PUT | /tenants/:id | | Admin |
| PATCH | /tenants/:id | | Admin |
| POST | /tenants/:id/toggle | | Admin |
| GET | /tenants/by-id/:id | ✓ | — |
| GET | /tenants/by-slug/:slug | ✓ | — |
| PUT | /tenants/:id/branding | | TENANT_ADMIN |
| POST | /upload | | Admin |
| GET | /catalog/:tenantId | ✓ | — |
| PUT | /catalog/:tenantId | | TENANT_ADMIN |
| GET | /orders | | Admin |
| GET | /tenants/:tenantId/orders | | Admin |
| POST | /orders | ✓ | — |
| GET | /orders/:orderId | | Admin |
| GET | /public/orders/:orderId | ✓ | — |
| PATCH | /orders/:orderId/status | | Admin |
| GET | /campaigns | ✓ | — |
| POST | /campaigns | | TENANT_ADMIN |
| PUT | /campaigns/:id | | TENANT_ADMIN |
| DELETE | /campaigns/:id | | TENANT_ADMIN |
| GET | /delivery/:tenantId | ✓ | — |
| PUT | /delivery/:tenantId | | TENANT_ADMIN |
| GET | /tenants/:tenantId/delivery-zones | ✓ | — |
| POST | /tenants/:tenantId/delivery-zones | | TENANT_ADMIN |
| PUT | /tenants/:tenantId/delivery-zones/:zoneId | | TENANT_ADMIN |
| PATCH | /tenants/:tenantId/delivery-zones/:zoneId | | TENANT_ADMIN |
| DELETE | /tenants/:tenantId/delivery-zones/:zoneId | | TENANT_ADMIN |
| PATCH | /tenants/:tenantId/settings/delivery | | TENANT_ADMIN |
| POST | /tenants/:tenantId/orders/:orderId/ready | | TENANT_ADMIN |
| GET | /markets/:marketId/couriers | | MARKET_ADMIN |
| GET | /markets/:marketId/couriers/stats | | MARKET_ADMIN |
| GET | /markets/:marketId/leaderboard | | MARKET_ADMIN/COURIER |
| POST | /markets/:marketId/couriers | | MARKET_ADMIN |
| PATCH | /markets/:marketId/couriers/:courierId | | MARKET_ADMIN |
| DELETE | /markets/:marketId/couriers/:courierId | | MARKET_ADMIN |
| GET | /tenants/:tenantId/couriers | | TENANT_ADMIN |
| POST | /tenants/:tenantId/couriers | | TENANT_ADMIN |
| PATCH | /tenants/:tenantId/couriers/:courierId | | TENANT_ADMIN |
| GET | /markets/:marketId/orders | | MARKET_ADMIN |
| GET | /markets/:marketId/finance/summary | | MARKET_ADMIN |
| GET | /markets/:marketId/finance/tenants | | MARKET_ADMIN |
| GET | /markets/:marketId/finance/couriers | | MARKET_ADMIN |
| POST | /markets/:marketId/orders/:orderId/assign-courier | | MARKET_ADMIN |
| POST | /markets/:marketId/orders/:orderId/contact | | MARKET_ADMIN |
| DELETE | /markets/:marketId/orders/:orderId/assign-courier | | MARKET_ADMIN |
| GET | /markets/:marketId/dispatch/queue | | MARKET_ADMIN |
| GET | /markets/:marketId/delivery-jobs | | MARKET_ADMIN |
| POST | /markets/:marketId/delivery-jobs | | MARKET_ADMIN |
| PATCH | /markets/:marketId/delivery-jobs/:jobId/assign | | MARKET_ADMIN |
| GET | /templates | | Admin |
| GET | /staff | | Admin |
| POST | /staff | | Admin |
| GET | /health | ✓ | — |

### 2) Frontend → API mapping

| App | Base URL env | Endpoints used |
|-----|--------------|----------------|
| admin | VITE_MOCK_API_URL | /auth/login, /auth/me, /tenants/by-id/:id, /catalog/:tenantId, /tenants/:tenantId/orders, /orders/:id/status, /delivery/:tenantId, /tenants/:tenantId/delivery-zones, campaigns, branding, upload |
| nmd-admin | VITE_MOCK_API_URL | /auth/login, /auth/me, /markets, /markets/:id, /markets/:id/tenants, /tenants, /tenants/:id, /markets/:id/orders, /markets/:id/dispatch, /markets/:id/delivery-jobs, /markets/:id/couriers, /markets/:id/finance/*, /audit-events, /monitoring/stats, tenant portal endpoints |
| storefront | VITE_MOCK_API_URL | /tenants/by-slug/:slug, /catalog/:tenantId, /campaigns, /delivery/:tenantId, /tenants/:tenantId/delivery-zones, POST /orders, /public/orders/:orderId, /customer/* |
| nmd-mall | VITE_MOCK_API_URL, VITE_STOREFRONT_URL | /markets, /markets/by-slug/:slug, /markets/:id/tenants |
| courier | VITE_API_BASE_URL | /auth/login, /courier/me, /courier/orders, /courier/stats, /courier/orders/:id/status, /courier/events |

---

## F) STATIC FILES / UPLOADS / ASSETS

### Uploads

| Item | Value |
|------|-------|
| **Local path** | `packages/mock/uploads` (from mock-api cwd: `../../packages/mock/uploads`) |
| **URL prefix** | `/uploads/` |
| **Serve** | `app.use('/uploads', express.static(UPLOADS_DIR))` |
| **Upload** | POST /upload (multer, auth required) |
| **Response** | `{ urls: ["${base}/uploads/${filename}"] }` |

**Base URL**: Typically `http://localhost:5190` in dev; production must use API origin.

### SPA fallback / images

- `/uploads/*` is served before SPA; no fallback for static files.
- If nginx serves SPA for `/uploads/*` by mistake, images would return HTML. Ensure nginx location for `/uploads` proxies to API or serves files directly.

---

## G) ENVIRONMENT VARIABLES + BUILD OUTPUTS

### mock-api

| Var | Default | Usage |
|-----|---------|-------|
| PORT | 5190 | Server port |
| JWT_SECRET | nmd-dev-secret-change-in-production | JWT verify |
| STORAGE_DRIVER | json | json \| db |
| NODE_ENV | — | details in error response when !== production |

**Build**: `tsup` → `dist/`

### admin

| Var | Default | Usage |
|-----|---------|-------|
| VITE_MOCK_API_URL | (empty) | API base; if unset, uses legacy localStorage |

**Build**: Vite default → `dist/`  
**Dev port**: 5174

### nmd-admin

| Var | Default | Usage |
|-----|---------|-------|
| VITE_MOCK_API_URL | (empty) | API base; required for API mode |

**Build**: Vite default → `dist/`  
**Dev port**: 5176

### storefront

| Var | Default | Usage |
|-----|---------|-------|
| VITE_MOCK_API_URL | (empty) | API base |

**Build**: Vite default → `dist/`  
**Dev port**: 5173 (default)

### nmd-mall

| Var | Default | Usage |
|-----|---------|-------|
| VITE_MOCK_API_URL | (empty) | API base for /markets, /markets/by-slug, /markets/:id/tenants |
| VITE_STOREFRONT_URL | http://localhost:5173 | Store links: `{STOREFRONT_URL}/{tenantSlug}` |

**Build**: Vite default → `dist/`  
**Dev port**: 5175

### courier

| Var | Default | Usage |
|-----|---------|-------|
| VITE_API_BASE_URL | http://localhost:5190 (dev) | API base |

**Build**: Vite default → `dist/`  
**Dev port**: 5177

### Vite configs

- **base**: Not set in any app → `/`
- **outDir**: Vite default `dist/`
- **No basename** in routers

---

## H) INTENDED PRODUCTION ARCHITECTURE

### Canonical URL scheme (adapted from code)

| Path | App | Purpose |
|------|-----|---------|
| `/` | storefront or nmd-mall | Tenant select / redirect or markets redirect |
| `/markets` | nmd-mall | Markets picker |
| `/m/:marketSlug` | nmd-mall | Market home + stores |
| `/:tenantSlug` | storefront | Storefront (e.g. /ms-brands) |
| `/order/:orderId/print` | storefront | Order print |
| `/order/:orderId/success` | storefront | Order success |
| `/admin` | admin | Store admin (TENANT_ADMIN) |
| `/superadmin` or `/os` | nmd-admin | OS Admin (ROOT_ADMIN) |
| `/m/:marketSlug/admin` | — | Not implemented; market admin uses nmd-admin `/markets/:id` |
| `/courier` | courier | Courier panel |
| `/api/*` | mock-api | Backend (or proxy to mock-api) |
| `/uploads/*` | mock-api | Static uploads |
| `/health` | mock-api | Health check |

### Actual vs canonical

- **admin** and **nmd-admin** both use `/` — must be on different hostnames (e.g. `admin.example.com`, `superadmin.example.com`) or different base paths.
- **storefront** and **nmd-mall** both use `/` — same requirement.
- **nmd-mall** does not use `/market/:slug` at root; it uses `/m/:marketSlug` to avoid collision with `/:tenantSlug`.

### Why this scheme avoids collisions

1. `/m/:marketSlug` — market routes under `/m/` to avoid clashing with tenant slugs.
2. `/order/:id/*` — order routes under `/order/` to avoid tenant slug match.
3. Different hostnames for admin vs storefront vs mall vs courier prevent `/` conflicts.

### Nginx location blocks (high-level)

```
/health          → proxy to mock-api
/uploads/        → proxy to mock-api (or serve static)
/api/            → proxy to mock-api
/admin/          → storefront SPA (admin app with base /admin)
/superadmin/     → nmd-admin SPA (with base /superadmin)
/courier/        → courier SPA (with base /courier)
/m/              → nmd-mall SPA
/order/          → storefront SPA
/markets         → nmd-mall SPA
/                → storefront or nmd-mall (depends on deployment)
```

### What to avoid

1. Do not use `/:storeSlug` at root if it can match `/markets`, `/order`, `/m`, `/admin`, etc.
2. Do not deploy multiple apps on the same hostname with base `/` without path-based routing.
3. Do not proxy `/uploads` to the SPA; it must hit the API or static files.

---

## I) ACTIONABLE OUTPUT

### 1) User flows (text)

**Public**
1. User opens mall → `/markets` (MarketsPickerPage)
2. Chooses market → `/m/:marketSlug` (MarketHomePage)
3. Sees tenants, clicks store → `{STOREFRONT_URL}/{tenantSlug}` (new tab)
4. Storefront loads `/:tenantSlug` → catalog, cart, checkout
5. POST /orders (guest or customer token)
6. Redirect to `/order/:orderId/success` or `/order/:orderId/print`

**OS Admin**
1. Login at nmd-admin `/login`
2. Manage markets, tenants, users, audit, monitoring
3. ROOT_ADMIN only; writes need emergency mode

**Market Admin**
1. Login at nmd-admin
2. Redirect to `/markets` or `/markets/:id`
3. Manage tenants, orders, dispatch, finance, couriers in that market

**Store Admin**
1. Login at admin `/login`
2. Select tenant (or from token)
3. Manage catalog, orders, campaigns, branding, delivery

**Courier**
1. Login at courier `/login`
2. View assigned orders at `/courier/orders`
3. Update status; SSE at `/courier/events` for live updates

### 2) UI App → base path → routes → API

| App | Base path | Main routes | API endpoints |
|-----|-----------|-------------|---------------|
| admin | `/` | /, /orders, /catalog/*, /campaigns, /branding, /settings/* | catalog, orders, delivery, campaigns, branding, upload |
| nmd-admin | `/` | /markets, /markets/:id/*, /tenants, /tenant/*, /audit, /monitoring | markets, tenants, orders, dispatch, finance, couriers, audit |
| storefront | `/` | /:tenantSlug, /:tenantSlug/p/:id, /cart, /checkout, /order/:id/success | tenants, catalog, campaigns, delivery, orders, customer auth |
| nmd-mall | `/` | /markets, /m/:marketSlug, /m/:marketSlug/market | markets, markets/by-slug, markets/:id/tenants |
| courier | `/` | /courier, /courier/orders, /courier/route | courier/* |

### 3) Current breakpoints / risks

| Risk | Description |
|------|-------------|
| **Base path collision** | All apps use base `/`; production needs different hostnames or path prefixes |
| **admin vs nmd-admin** | Both at `/`; admin = store panel, nmd-admin = OS/market panel; need distinct deployment |
| **storefront vs nmd-mall** | Both at `/`; mall = markets landing, storefront = stores; often combined on same domain with different paths |
| **GET /campaigns public** | Returns campaigns; may be tenant-scoped via query; possible info leakage |
| **GET /tenants/:tenantId/delivery-zones public** | Any tenantId accepted; no auth |
| **Hardcoded localhost** | data.json, StorePreviewPage use localhost URLs; production must use env |
| **Upload path** | `packages/mock/uploads` relative to mock-api cwd; production cwd may differ |
| **nmd-mall → storefront** | Links open new tab to `{STOREFRONT_URL}/{slug}`; STOREFRONT_URL must match deployment |

### 4) File references (proof)

- PUBLIC_ROUTES: `apps/mock-api/src/index.ts` lines 201–218
- Auth middleware: `apps/mock-api/src/index.ts` lines 224–279
- storefront routes: `apps/storefront/src/App.tsx` lines 79–88
- nmd-mall routes: `apps/nmd-mall/src/App.tsx` lines 33–51
- admin routes: `apps/admin/src/App.tsx` lines 108–120, 161–173
- nmd-admin routes: `apps/nmd-admin/src/App.tsx` lines 64–90
- courier routes: `apps/courier/src/App.tsx` lines 21–27
- UPLOADS_DIR: `apps/mock-api/src/index.ts` line 167
- Prisma schema: `apps/mock-api/prisma/schema.prisma`
