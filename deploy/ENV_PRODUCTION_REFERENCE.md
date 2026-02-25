# NMD OS — Production Environment Variables Reference

**Domain:** nmd.marketing

## Required Variables by App

### apps/mock-api

| Variable | Example | Required |
|----------|---------|----------|
| NODE_ENV | production | Yes |
| PORT | 5190 | No (default 5190) |
| JWT_SECRET | (use `openssl rand -base64 32`) | **Yes** |
| STORAGE_DRIVER | json \| db | No (default json) |
| DATABASE_URL | postgresql://user:pass@localhost:5432/nmd | When STORAGE_DRIVER=db |

### apps/storefront

| Variable | Production Value |
|----------|------------------|
| VITE_MOCK_API_URL | https://api.nmd.marketing |
| VITE_STOREFRONT_URL | https://nmd.marketing |

### apps/admin

| Variable | Production Value |
|----------|------------------|
| VITE_MOCK_API_URL | https://api.nmd.marketing |
| VITE_NMD_ADMIN_URL | https://superadmin.nmd.marketing |

### apps/nmd-mall

| Variable | Production Value |
|----------|------------------|
| VITE_MOCK_API_URL | https://api.nmd.marketing |
| VITE_STOREFRONT_URL | https://nmd.marketing |

### apps/nmd-admin

| Variable | Production Value |
|----------|------------------|
| VITE_MOCK_API_URL | https://api.nmd.marketing |

### apps/courier

| Variable | Production Value |
|----------|------------------|
| VITE_API_BASE_URL | https://api.nmd.marketing |

## Subdomain Mapping

| Subdomain | App | URL |
|-----------|-----|-----|
| nmd.marketing, www.nmd.marketing | storefront | https://nmd.marketing |
| *.nmd.marketing (e.g. buffalo28.nmd.marketing) | storefront | Store subdomains |
| api.nmd.marketing | mock-api (proxy) | https://api.nmd.marketing |
| admin.nmd.marketing | admin | https://admin.nmd.marketing |
| mall.nmd.marketing | nmd-mall | https://mall.nmd.marketing |
| superadmin.nmd.marketing | nmd-admin | https://superadmin.nmd.marketing |
| courier.nmd.marketing | courier | https://courier.nmd.marketing |

## Generate .env.production Files

```bash
cd /var/www/nmd-os  # or your deploy root
bash deploy/env.production.template.sh
# Then edit apps/mock-api/.env.production and set JWT_SECRET
```
