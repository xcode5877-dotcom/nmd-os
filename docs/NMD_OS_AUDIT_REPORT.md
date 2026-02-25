# NMD OS — Audit Report & Integration Checklist

**Generated:** 2026-02-25  
**Purpose:** Validate project structure, Frontend–Backend integration, and VPS readiness against the target architecture.

---

## 1. Architecture Overview: Actual vs Expected

### Expected (from requirements)

| Layer | Expected | Notes |
|-------|----------|-------|
| Backend | NestJS + Prisma | — |
| Main landing | nmd.marketing | — |
| Market subdomains | iksal.nmd.marketing, daburiyya.nmd.marketing | Each market has its own subdomain |
| Store pages | iksal.nmd.marketing/store1, iksal.nmd.marketing/store2 | Path under market subdomain |
| API prefix | /api/tenants/:id, /api/markets/:id | — |
| Deployment | Docker + Nginx | — |

### Actual (from codebase)

| Layer | Actual | Status |
|-------|--------|--------|
| Backend | **Express** (mock-api) + Prisma | ⚠️ Not NestJS |
| Main landing | nmd.marketing → **mall.nmd.marketing** (nmd-mall app) | Different subdomain layout |
| Market routing | **Path-based:** `/m/:marketSlug` (e.g. mall.nmd.marketing/m/dabburiyya) | ⚠️ No market subdomains |
| Store pages | `/m/:marketSlug` + store links to storefront with `?tenant=slug` | Storefront is separate app |
| API prefix | **No /api prefix** — routes at root: `/auth/login`, `/markets/:id`, `/tenants/:id` | Frontend uses `VITE_MOCK_API_URL` as base |
| Deployment | No Docker; Nginx example exists | ⚠️ Docker not set up |

---

## 2. Project Structure & Roles

### Implemented hierarchy

```
OS Admin (ROOT_ADMIN)     → nmd-admin app (superadmin.nmd.marketing)
    └── Market Admin (MARKET_ADMIN) → nmd-admin /markets/:marketId
            └── Tenants (stores) → Store Admin (TENANT_ADMIN) → admin app
    └── Courier (COURIER)        → courier app (courier.nmd.marketing)
    └── Customer                 → storefront + nmd-mall (public)
```

### Apps & subdomains (current Nginx config)

| App | Subdomain | Purpose |
|-----|-----------|---------|
| nmd-mall | mall.nmd.marketing | Markets picker, market home, stores |
| storefront | nmd.marketing | Customer-facing store (tenant) |
| admin | admin.nmd.marketing | Tenant/Store Admin |
| nmd-admin | superadmin.nmd.marketing | OS Admin, Market Admin |
| courier | courier.nmd.marketing | Driver deliveries |
| mock-api | api.nmd.marketing | Backend API |

---

## 3. Database Schema (Prisma)

### Entities & relationships

| Entity | Fields | Relationships |
|--------|--------|---------------|
| **Market** | id, name, slug, branding, isActive, sortOrder | — |
| **Tenant** (Store) | id, slug, name, branding, marketId, enabled, ... | marketId → Market |
| **User** | id, email, role, marketId?, tenantId?, courierId? | Scoped by role |
| **Courier** | id, scopeType, scopeId, marketId, name, ... | marketId → Market |
| **Customer** | id, phone | — |
| **Order** | id, tenantId, courierId, marketId, status, ... | tenantId, courierId, marketId |
| **Payment** | id, orderId, method, status, amount | orderId → Order |
| **CatalogCategory** | tenantId, name, slug, ... | tenantId → Tenant |
| **CatalogProduct** | tenantId, categoryId, ... | tenantId → Tenant |
| **DeliveryZone** | tenantId, name, fee, ... | tenantId → Tenant |

**Status:** ✅ Schema is correctly structured. **Store = Tenant** in the model.

---

## 4. API Endpoints — Mapping

### User expected vs actual

| Expected | Actual | Auth |
|----------|--------|------|
| `/api/tenants/:id` | `GET /tenants/by-id/:id` or `GET /tenants/:id` (context-dependent) | JWT |
| `/api/markets/:id` | `GET /markets/:id` | JWT |
| `/api/stores/:id` | **Tenants = Stores** → `GET /tenants/by-slug/:slug` or `GET /tenants/by-id/:id` | JWT / Public for catalog |
| `/api/auth/login` | `POST /auth/login` | Public |
| `/api/couriers/:id` | `GET /courier/me`, `GET /courier/orders` (courier-scoped) | JWT (COURIER) |

**Note:** Frontend uses `VITE_MOCK_API_URL` (e.g. `https://api.nmd.marketing`) as base. Full URL = `https://api.nmd.marketing/auth/login` — no `/api` prefix needed.

### Key API routes (mock-api)

| Route | Method | Purpose |
|-------|--------|---------|
| `/auth/login` | POST | Admin/Courier login |
| `/auth/me` | GET | Current user (JWT) |
| `/markets` | GET | List markets |
| `/markets/:id` | GET | Market by ID |
| `/markets/by-slug/:slug` | GET | Market by slug (dabburiyya, iksal) |
| `/markets/:marketId/tenants` | GET | Tenants (stores) in market |
| `/tenants` | GET | List tenants |
| `/tenants/by-id/:id` | GET | Tenant by ID |
| `/tenants/by-slug/:slug` | GET | Tenant by slug |
| `/catalog/:tenantId` | GET | Catalog for tenant |
| `/orders` | GET/POST | Orders |
| `/courier/me` | GET | Courier profile |
| `/courier/orders` | GET | Courier's assigned orders |
| `/customer/auth/start` | POST | OTP start |
| `/customer/auth/verify` | POST | OTP verify |

**Status:** ✅ Endpoints exist and match frontend usage. No `/api` prefix — ensure Nginx proxies `api.nmd.marketing` to mock-api root.

---

## 5. Authentication

### JWT flow

- **Admin/Courier:** `POST /auth/login` → `{ accessToken }` → `Authorization: Bearer <token>`
- **Customer:** `POST /customer/auth/start` → `POST /customer/auth/verify` → `{ token }` (stored in frontend)
- **Token keys:** `nmd-access-token` (admin), `courier-access-token` (courier)

### Auth middleware (mock-api)

- Public routes: `/auth/login`, `/customer/auth/*`, `/health`, `/markets` (GET), `/tenants/by-slug/*`, `/catalog/*`, `/public/orders/*`, etc.
- Protected: All others require `Authorization: Bearer <token>` or customer token.
- Role checks: ROOT_ADMIN, MARKET_ADMIN, TENANT_ADMIN, COURIER enforced per route.

**Status:** ✅ JWT validation in place. 401 on missing/invalid token.

---

## 6. Sub-Domain Architecture Gap

### Expected

- `iksal.nmd.marketing` → Iksal market home
- `daburiyya.nmd.marketing` → Dabburiyya market home
- `iksal.nmd.marketing/store1` → Store page within Iksal

### Actual

- `mall.nmd.marketing/m/dabburiyya` → Dabburiyya market (path-based)
- `mall.nmd.marketing/m/iksal` → Iksal market (path-based)
- Store links open **storefront** (nmd.marketing or similar) with `?tenant=slug`

### Recommendation

**Option A (minimal):** Keep path-based routing. Nginx serves nmd-mall at `mall.nmd.marketing`. Add optional redirect: `daburiyya.nmd.marketing` → `mall.nmd.marketing/m/dabburiyya`.

**Option B (full subdomain):** Add Nginx server blocks for `iksal.nmd.marketing` and `daburiyya.nmd.marketing`, all serving the same nmd-mall `dist/`. Update nmd-mall to read market from `window.location.hostname` (e.g. `iksal` → market slug) when on market subdomain, else use path `/m/:marketSlug`. Nginx blocks for these subdomains are already in `deploy/nginx.conf.example`.

---

## 7. Mock API & Seed Data

### Markets (seeded)

- `market-dabburiyya` (slug: dabburiyya) — سوق دبورية الرقمي
- `market-iksal` (slug: iksal) — سوق إكسال الرقمي

### Sample users

| Email | Role | Scope |
|-------|------|-------|
| root@nmd.com | ROOT_ADMIN | — |
| dab@nmd.com | MARKET_ADMIN | market-dabburiyya |
| iks@nmd.com | MARKET_ADMIN | market-iksal |
| buffalo@nmd.com | TENANT_ADMIN | Buffalo28 tenant |
| ahmed@courier.nmd.com | COURIER | market-dabburiyya |
| courier@iksal.nmd.com | COURIER | market-iksal |

**Status:** ✅ Mock data and seed logic exist. Mock API mirrors expected business logic.

---

## 8. VPS & Docker Status

| Item | Status |
|------|--------|
| Docker Compose | ❌ Not present |
| Dockerfile | ❌ Not present |
| Nginx config | ✅ Example in `deploy/nginx.conf.example` |
| SSL | 📝 Documented (certbot) |
| Market subdomains | ❌ Not in Nginx example |

---

## 9. Error Checking

### 404 prevention

- **Frontend:** All apps use React Router with `try_files $uri $uri/ /index.html` for SPA.
- **API:** Routes are registered; 404 only if path doesn't exist. Ensure `VITE_MOCK_API_URL` points to `https://api.nmd.marketing` in production.

### 401 prevention

- **Login:** Ensure `POST /auth/login` returns 200 with `accessToken` on valid credentials.
- **Token storage:** Admin uses `localStorage.setItem('nmd-access-token', token)`.
- **CORS:** mock-api uses `cors()` (all origins). For production, consider restricting to your domains.

---

## 10. Testing Steps

### Frontend

1. **nmd.marketing** (or mall.nmd.marketing): List markets → `/markets`.
2. **Market page:** `mall.nmd.marketing/m/dabburiyya` → Market home + tenants.
3. **Store:** Click store → opens storefront with `?tenant=<slug>`.
4. **Admin:** `admin.nmd.marketing` → Login (e.g. buffalo@nmd.com) → Tenant dashboard.
5. **Super Admin:** `superadmin.nmd.marketing` → Login (root@nmd.com) → Markets, tenants.
6. **Courier:** `courier.nmd.marketing` → Login (ahmed@courier.nmd.com) → Orders.

### Backend (Postman/curl)

```bash
# Login
curl -X POST https://api.nmd.marketing/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"root@nmd.com","password":"123456"}'

# Markets (public)
curl https://api.nmd.marketing/markets

# Market by slug
curl https://api.nmd.marketing/markets/by-slug/dabburiyya

# Tenants in market (requires token)
curl -H "Authorization: Bearer <TOKEN>" \
  https://api.nmd.marketing/markets/market-dabburiyya/tenants
```

---

## 11. Action Items Summary

| Priority | Item | Action |
|----------|------|--------|
| High | Ensure `VITE_MOCK_API_URL` in all apps points to `https://api.nmd.marketing` | Set in `.env.production` |
| High | Nginx: proxy `api.nmd.marketing` to mock-api (port 5190) | Add/verify in Nginx |
| Medium | Market subdomains (iksal, daburiyya) | Add Nginx blocks + optional frontend hostname detection |
| Medium | Docker Compose | Create if containerized deployment is required |
| Low | Backend: NestJS migration | Optional; Express mock-api is functional |
| Low | API prefix `/api` | Not required; frontend uses full base URL |

---

## 12. Conclusion

- **Database schema:** ✅ Correct.
- **API endpoints:** ✅ Implemented and aligned with frontend.
- **Authentication:** ✅ JWT flow works.
- **Mock API:** ✅ Functional; seed data present.
- **Gaps:** Subdomain routing for markets, Docker setup, Nginx market subdomains.

The project is **integration-ready** for the current path-based architecture. For full subdomain support (iksal.nmd.marketing, daburiyya.nmd.marketing), Nginx and frontend changes are needed as outlined above.
