# NMD Multi-Tenant Ecosystem — VPS Deployment Guide

This guide prepares the project for deployment to a VPS (e.g. nmd.marketing).

---

## ⚠️ Important: Do NOT Run These Commands

**Never delete these on your development machine or before deployment:**

- `.git` — destroys version control
- `.gitignore` — needed for clean deployments
- `node_modules` — will be reinstalled on the server
- `.env*` — keep `.env.production`; create it on the VPS from `.env.production.example`

---

## 1. Pre-Deployment Checklist

| Step | Action |
|------|--------|
| 1 | Create `.env.production` from `.env.production.example` in each app |
| 2 | Set `JWT_SECRET` to a strong random value (mock-api) |
| 3 | Set `DATABASE_URL` for PostgreSQL (if using DB storage) |
| 4 | Set `STORAGE_DRIVER=db` for production (recommended) or `json` |
| 5 | Build all apps and verify output |

---

## 2. Environment Files for Production

Each app needs a `.env.production` (or `.env.production.local`) with production values. Copy from the example files:

| App | Example File | Required Variables |
|-----|--------------|-------------------|
| storefront | `apps/storefront/.env.production.example` | `VITE_MOCK_API_URL`, `VITE_STOREFRONT_URL` |
| admin | `apps/admin/.env.production.example` | `VITE_MOCK_API_URL`, `VITE_NMD_ADMIN_URL` |
| nmd-mall | `apps/nmd-mall/.env.production.example` | `VITE_MOCK_API_URL`, `VITE_STOREFRONT_URL` |
| nmd-admin | `apps/nmd-admin/.env.production.example` | `VITE_MOCK_API_URL` |
| courier | `apps/courier/.env.production.example` | `VITE_API_BASE_URL` |
| mock-api | `apps/mock-api/.env.production.example` | `NODE_ENV`, `PORT`, `JWT_SECRET`, `STORAGE_DRIVER`, `DATABASE_URL` |

---

## 3. Build Process

```bash
# Install dependencies
pnpm install --frozen-lockfile

# Build shared packages first
pnpm --filter @nmd/core build
pnpm --filter @nmd/mock build
pnpm --filter @nmd/ui build

# Build all apps
pnpm build

# Or build individually:
pnpm build:storefront
pnpm build:admin
pnpm build:mall
pnpm build:superadmin
```

---

## 4. Build Output Locations

| App | Build Output |
|-----|--------------|
| storefront | `apps/storefront/dist/` |
| admin | `apps/admin/dist/` |
| nmd-mall | `apps/nmd-mall/dist/` |
| nmd-admin | `apps/nmd-admin/dist/` |
| courier | `apps/courier/dist/` |
| mock-api | `apps/mock-api/dist/` (Node.js server) |

---

## 5. Database Configuration

### Option A: JSON Storage (simplest)

- Set `STORAGE_DRIVER=json` in mock-api `.env.production`
- No database setup required
- Data stored in `apps/mock-api/data.json` and `packages/mock/data/orders.json`

### Option B: PostgreSQL (recommended for production)

1. Install PostgreSQL on the VPS
2. Create a database and user
3. Copy `apps/mock-api/prisma/schema.prisma.postgresql` to `schema.prisma` (or update schema to use PostgreSQL)
4. Set `DATABASE_URL=postgresql://user:password@localhost:5432/nmd` in `.env.production`
5. Set `STORAGE_DRIVER=db`
6. Run schema sync (first-time PostgreSQL setup):
   ```bash
   cd apps/mock-api
   cp prisma/schema.prisma.postgresql prisma/schema.prisma
   pnpm prisma db push   # Creates tables from schema (or use migrate deploy with PostgreSQL migrations)
   pnpm prisma db seed  # optional: seed initial data
   ```

---

## 6. Running on VPS

### mock-api (backend)

```bash
cd apps/mock-api
NODE_ENV=production pnpm start
# Or use PM2:
pm2 start dist/index.js --name nmd-api
```

**Note:** mock-api uses `cors()` (allows all origins). For stricter security, configure `CORS_ORIGIN` in `.env.production` and update the CORS middleware in `apps/mock-api/src/index.ts`.

### Static frontends (served by Nginx)

Nginx serves the built static files from each app's `dist/` directory. See `deploy/nginx.conf.example`.

---

## 7. Upload to VPS

```bash
# From your local machine (replace with your VPS details)
rsync -avz --exclude 'node_modules' --exclude '.git' \
  ./ username@your_vps_ip:/var/www/nmd-os/

# On VPS: install and build
ssh username@your_vps_ip
cd /var/www/nmd-os
pnpm install --frozen-lockfile
pnpm build
```

---

## 8. Dev-Only Features (Auto-Hidden in Production)

These are already configured to hide in production builds:

- **TenantSwitcher** — `visible={import.meta.env.DEV}` (hidden when built with `vite build`)
- **OTP logging** — Only logs in dev (`NODE_ENV !== 'production'`)
- **Error stack traces** — Only in dev responses
- **API fallback URLs** — Use `VITE_*` env vars in production

---

## 9. Ports Reference

| Service | Default Port | Production |
|---------|--------------|------------|
| storefront | 5173 | Nginx (80/443) |
| admin | 5174 | Nginx (80/443) |
| nmd-mall | 5175 | Nginx (80/443) |
| nmd-admin | 5176 | Nginx (80/443) |
| courier | — | Nginx (80/443) |
| mock-api | 5190 | Reverse proxy to 5190 or PM2 |

---

## 10. Quick Deploy Scripts

- **Build only:** `pnpm prepare:deploy` — installs deps and builds all apps
- **Full validation (Linux/Mac):** `bash deploy/prepare.sh` — checks env files, builds, verifies output
- **Full validation (Windows):** `powershell -File deploy/prepare.ps1` — same as above

These scripts do **not** delete any files (unlike the dangerous `rm -rf .git` commands).
