# NMD OS — System Summary

**Technical documentation for the NMD Multi-Tenant Ecosystem**

---

## 1. Architecture Overview

### Multi-Tenancy Implementation

NMD OS uses a **Shared Database** model (single schema, tenant-scoped data via `tenantId` column), **not** schema-per-tenant.

| Aspect | Implementation |
|--------|----------------|
| **Strategy** | Shared DB with `tenantId` foreign key on tenant-scoped entities |
| **Storage driver** | Configurable via `STORAGE_DRIVER`: `json` (default) or `db` |
| **JSON mode** | `apps/mock-api/data.json` + `packages/mock/data/orders.json` |
| **DB mode** | Prisma + SQLite (`apps/mock-api/prisma/db.sqlite`); PostgreSQL supported via `schema.prisma.postgresql` |
| **Tenant isolation** | All queries filter by `tenantId`; RBAC enforces scope per role |

### Backend Stack

- **Runtime:** Node.js (Express)
- **API:** `apps/mock-api` — Express (not NestJS)
- **ORM:** Prisma
- **Auth:** JWT (jsonwebtoken)

### Monorepo Structure

```
nmdnew/
├── apps/
│   ├── storefront/     # Customer-facing store (SPA)
│   ├── admin/          # Tenant/Store Admin panel
│   ├── nmd-mall/       # Public market directory + store listing
│   ├── nmd-admin/      # OS Admin + Market Admin + Tenant portal
│   ├── courier/        # Driver delivery app
│   └── mock-api/       # Backend API (Express)
├── packages/
│   ├── core/           # Types, utils, tenant resolution
│   ├── ui/             # Shared design system
│   └── mock/           # Mock API client, localStorage stores
└── deploy/             # Nginx + deployment scripts
```

---

## 2. App Logic

### App Roles and Responsibilities

| App | Port | Purpose | API Integration |
|-----|------|---------|-----------------|
| **storefront** | 5173 | Customer-facing storefront. Browse catalog, cart, checkout, order success. | `MockApiClient` → `VITE_MOCK_API_URL` (e.g. `https://api.nmd.marketing`). Fetches tenant by slug, catalog, posts orders. |
| **admin** | 5174 | **Tenant Admin** — store management. Catalog, orders, campaigns, branding, delivery, staff. | Same API. `tenantId` from auth token. |
| **nmd-mall** | 5175 | Public market directory. Lists markets, stores per market. Path `/m/:marketSlug` for market home. | Fetches markets, tenants by market, catalog. |
| **nmd-admin** | 5176 | **OS Admin** + **Market Admin** + **Tenant Portal**. Markets CRUD, tenants, orders, dispatch, finance, couriers, plans, audit. | Full API. Role-based routing (`ROOT_ADMIN`, `MARKET_ADMIN`, `TENANT_ADMIN`). |
| **courier** | — | Driver app. View assigned orders, update delivery status, SSE events. | `VITE_API_BASE_URL`. `/courier/*` endpoints. Token: `courier-access-token`. |
| **mock-api** | 5190 | Backend API. Auth, markets, tenants, catalog, orders, delivery, courier. | Express server. Repos layer (JSON or Prisma). |

### Interaction Flow

- **Frontend apps** call `VITE_MOCK_API_URL` (or `VITE_API_BASE_URL` for courier) for all API requests.
- **mock-api** uses `createRepos()` to choose storage: `STORAGE_DRIVER=db` → Prisma; `json` → `store.ts` + JSON files.
- **Tenant resolution:** `?tenant=slug` (dev) or subdomain (prod via `parseSubdomainTenant` in `@nmd/core`).

---

## 3. Data Models

### Core Entities (Prisma)

| Entity | Key Fields | Relations |
|--------|------------|-----------|
| **Market** | id, name, slug, branding?, isActive, sortOrder | — |
| **Tenant** (Store) | id, slug, name, branding (logoUrl, primaryColor, …), marketId?, type?, businessType?, marketCategory?, enabled | marketId → Market |
| **User** | id, email, role, marketId?, tenantId?, courierId?, password? | Scoped by marketId/tenantId/courierId |
| **CatalogProduct** | id, tenantId, categoryId, name, slug, basePrice, optionGroups?, variants?, stock? | tenantId → Tenant |
| **Order** | id, tenantId?, courierId?, marketId?, status?, fulfillmentType?, total?, payload? | tenantId, courierId, marketId |
| **Courier** | id, scopeType, scopeId, marketId?, name, phone?, isOnline, capacity | marketId → Market |
| **Payment** | id, orderId, method, status, amount | orderId → Order |
| **CatalogCategory** | id, tenantId, name, slug | tenantId → Tenant |
| **DeliveryZone** | id, tenantId, name, fee, etaMinutes? | tenantId → Tenant |
| **TenantDeliverySettings** | tenantId, modes?, minimumOrder, deliveryFee | tenantId (PK) |
| **Customer** | id, phone | — |
| **CatalogOptionGroup** | id, tenantId, name, type?, required, minSelected, maxSelected | tenantId → Tenant |

### Hierarchy

```
Market (1) ──┬── Tenant (N) ──┬── CatalogCategory
             │                ├── CatalogProduct
             │                ├── CatalogOptionGroup
             │                ├── Order
             │                ├── DeliveryZone
             │                └── TenantDeliverySettings
             │
             └── Courier (N) ──── Order (assigned)
```

---

## 4. Infrastructure & Routing

### Config Location

There is **no `config/` folder**. Deployment and routing configs live in:

- `deploy/nginx.conf.example` — Nginx reverse proxy
- `deploy/prepare.sh`, `deploy/prepare.ps1` — Build scripts
- `.env.production.example` per app (e.g. `apps/storefront/.env.production.example`)

### Nginx Reverse Proxy

Nginx uses **subdomain-based routing** (not slug-based in Nginx). Each app is served from its own subdomain:

| Subdomain | App | Root | Purpose |
|-----------|-----|------|---------|
| nmd.marketing | storefront | `apps/storefront/dist` | Customer storefront |
| admin.nmd.marketing | admin | `apps/admin/dist` | Tenant Admin |
| mall.nmd.marketing | nmd-mall | `apps/nmd-mall/dist` | Market directory |
| iksal.nmd.marketing, daburiyya.nmd.marketing | nmd-mall | Same dist | Market subdomains (same SPA) |
| superadmin.nmd.marketing | nmd-admin | `apps/nmd-admin/dist` | OS Admin |
| courier.nmd.marketing | courier | `apps/courier/dist` | Courier app |
| api.nmd.marketing | — | Proxy to `127.0.0.1:5190` | API backend |

### Slug-Based Routing (Frontend)

Slug routing is handled by **React Router** inside each SPA:

- **storefront:** `/:tenantSlug`, `/:tenantSlug/p/:productId`, `/:tenantSlug/c/:categoryId`, `/:tenantSlug/cart`, etc.
- **nmd-mall:** `/markets`, `/m/:marketSlug` (market home), `/legacy/stores/store/:slug`
- **admin:** `/?tenant=slug` (query param for tenant selection)
- **nmd-admin:** `/markets/:id`, `/markets/:id/tenants`, `/tenants/:id`, etc.

All SPAs use `try_files $uri $uri/ /index.html` so client-side routing works.

---

## 5. Authentication Flow

### JWT Integration

| App | Token Key | Storage | Endpoints |
|-----|-----------|---------|-----------|
| admin, nmd-admin | `nmd-access-token` | localStorage | `POST /auth/login`, `GET /auth/me` |
| courier | `courier-access-token` | localStorage | Same login; `/courier/*` routes |
| storefront (customer) | `customer-token` (or similar) | localStorage | `POST /customer/auth/start`, `POST /customer/auth/verify` |

### Auth Flow

1. **Admin/Courier:** `POST /auth/login` with `{ email, password }` → `{ accessToken }` → stored in localStorage.
2. **Protected requests:** `Authorization: Bearer <token>`.
3. **mock-api:** `jwt.verify(token, JWT_SECRET)` → `decoded.sub` = user id → `req.user` populated from `repos.users`.
4. **Customer:** `POST /customer/auth/start` (phone) → OTP sent; `POST /customer/auth/verify` (phone, code) → `{ token }` for customer-scoped routes.
5. **Courier SSE:** `/courier/events` accepts `?token=` (EventSource cannot set headers).

### Auth Middleware (mock-api)

- **Public routes:** `/auth/login`, `/health`, `/markets`, `/tenants/by-slug/*`, `/catalog/*`, `/customer/auth/*`, `/public/orders/*`, etc.
- **Protected:** All other routes require `req.user` (admin) or `req.customer` (customer routes).
- **Role checks:** `ROOT_ADMIN`, `MARKET_ADMIN`, `TENANT_ADMIN`, `COURIER` enforced per route.

---

## 6. Deployment State

### PM2 Setup

- **No PM2 ecosystem config file** exists in the repo.
- PM2 is mentioned in `DEPLOYMENT.md` as a manual command:

  ```bash
  pm2 start dist/index.js --name nmd-api
  ```

- **Recommendation:** Add `ecosystem.config.js` for mock-api with env vars.

### Hardcoded Configurations (Require Environment Variables)

| Location | Hardcoded Value | Recommended Env |
|----------|-----------------|-----------------|
| `apps/mock-api/src/index.ts` | `JWT_SECRET` default `'nmd-dev-secret-change-in-production'` | `JWT_SECRET` |
| `apps/mock-api/src/index.ts` | `PORT` default `5190` | `PORT` |
| `apps/courier/src/api.ts` | API base `http://localhost:5190` when `import.meta.env.DEV` | `VITE_API_BASE_URL` |
| `apps/admin/src/pages/LoginPage.tsx` | `MARKET_ADMIN_LOGIN_URL = 'http://localhost:5176/login'` | `VITE_NMD_ADMIN_URL` |
| `apps/nmd-admin/src/pages/TenantDetailPage.tsx` | `ADMIN_PORT = 5174`, `STOREFRONT_PORT = 5173` | `VITE_ADMIN_URL`, `VITE_STOREFRONT_URL` |
| `apps/nmd-mall/*`, `apps/admin/*` | `STOREFRONT_URL` fallback `http://localhost:5173` | `VITE_STOREFRONT_URL` |
| `apps/nmd-admin/src/pages/TenantsPage.tsx` | `ADMIN_URL`, `STOREFRONT_URL` with localhost in dev | `VITE_ADMIN_URL`, `VITE_STOREFRONT_URL` |
| `apps/mock-api/scripts/verify-storage-drivers.ts` | `BASE_URL = 'http://localhost:5199'` | `TEST_API_URL` |

### Existing Environment Variables

| Variable | Purpose |
|----------|---------|
| `VITE_MOCK_API_URL` | API base URL for storefront, admin, nmd-mall, nmd-admin |
| `VITE_API_BASE_URL` | API base URL for courier |
| `VITE_STOREFRONT_URL` | Storefront URL for links from mall/admin |
| `VITE_NMD_ADMIN_URL` | Super Admin URL for redirects |
| `NODE_ENV` | Production vs dev |
| `STORAGE_DRIVER` | `json` or `db` |
| `DATABASE_URL` | PostgreSQL connection (when using `schema.prisma.postgresql`) |
| `PORT` | mock-api port |
| `JWT_SECRET` | JWT signing secret |

---

## 7. Summary Diagram

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           NMD OS Architecture                            │
├─────────────────────────────────────────────────────────────────────────┤
│  Nginx (subdomain routing)                                               │
│  ├── nmd.marketing        → storefront/dist                              │
│  ├── admin.nmd.marketing  → admin/dist                                  │
│  ├── mall.nmd.marketing   → nmd-mall/dist                               │
│  ├── superadmin.nmd.marketing → nmd-admin/dist                           │
│  ├── courier.nmd.marketing → courier/dist                               │
│  └── api.nmd.marketing    → proxy → 127.0.0.1:5190 (mock-api)           │
├─────────────────────────────────────────────────────────────────────────┤
│  mock-api (Express)                                                      │
│  ├── Repos (STORAGE_DRIVER: json | db)                                  │
│  ├── JWT auth (nmd-access-token, courier-access-token)                  │
│  ├── Customer OTP (customer/auth)                                        │
│  └── RBAC (ROOT_ADMIN, MARKET_ADMIN, TENANT_ADMIN, COURIER)             │
├─────────────────────────────────────────────────────────────────────────┤
│  Storage                                                                │
│  ├── json: data.json + orders.json                                      │
│  └── db: Prisma + SQLite/PostgreSQL (shared schema, tenantId column)   │
└─────────────────────────────────────────────────────────────────────────┘
```

---

*Generated from codebase analysis. Last updated: 2026-02-25.*
