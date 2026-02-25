# NMD OS — Hostinger VPS Deployment Guide

**Domain:** nmd.marketing

## Quick Start

```bash
# 1. Clone repo to VPS
git clone <repo-url> /var/www/nmd-os
cd /var/www/nmd-os

# 2. Generate .env.production files
bash deploy/env.production.template.sh

# 3. Set JWT_SECRET (required!)
# Edit apps/mock-api/.env.production and set:
# JWT_SECRET=$(openssl rand -base64 32)

# 4. Build and deploy
bash deploy/deploy.sh

# 5. Configure Nginx
sudo cp deploy/nmd-os.conf /etc/nginx/sites-available/nmd-os
sudo ln -sf /etc/nginx/sites-available/nmd-os /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx

# 6. SSL (Let's Encrypt)
sudo certbot --nginx -d nmd.marketing -d api.nmd.marketing -d admin.nmd.marketing -d mall.nmd.marketing -d superadmin.nmd.marketing -d courier.nmd.marketing
# For wildcard *.nmd.marketing: use DNS challenge (certbot --nginx -d "*.nmd.marketing" -d nmd.marketing)
```

## DNS Setup (Hostinger)

Add A records for `nmd.marketing` to your VPS IP:

| Type | Name | Value | TTL |
|------|------|-------|-----|
| A | @ | YOUR_VPS_IP | 3600 |
| A | www | YOUR_VPS_IP | 3600 |
| A | api | YOUR_VPS_IP | 3600 |
| A | admin | YOUR_VPS_IP | 3600 |
| A | mall | YOUR_VPS_IP | 3600 |
| A | superadmin | YOUR_VPS_IP | 3600 |
| A | courier | YOUR_VPS_IP | 3600 |
| A | * | YOUR_VPS_IP | 3600 |

*(Wildcard `*` enables buffalo28.nmd.marketing, pizza.nmd.marketing, etc.)*

## Nginx Path Verification

| App | Nginx root | Build output |
|-----|------------|--------------|
| storefront | /var/www/nmd-os/apps/storefront/dist | apps/storefront/dist/ |
| admin | /var/www/nmd-os/apps/admin/dist | apps/admin/dist/ |
| nmd-mall | /var/www/nmd-os/apps/nmd-mall/dist | apps/nmd-mall/dist/ |
| nmd-admin | /var/www/nmd-os/apps/nmd-admin/dist | apps/nmd-admin/dist/ |
| courier | /var/www/nmd-os/apps/courier/dist | apps/courier/dist/ |
| api | proxy to 127.0.0.1:5190 | PM2 |

## PM2

Only `nmd-api` (mock-api) is managed by PM2. React apps are static and served by Nginx.

```bash
pm2 list
pm2 logs nmd-api
pm2 restart nmd-api
```

## Troubleshooting

- **404 on refresh:** Ensure `try_files $uri $uri/ /index.html` in each SPA block.
- **API 502:** Check PM2: `pm2 status`; ensure mock-api is running on port 5190.
- **CORS:** mock-api uses `cors()` (all origins). For production, consider restricting in `apps/mock-api/src/index.ts`.
- **Store subdomain not resolving:** Ensure `*.nmd.marketing` DNS points to VPS; storefront uses `parseSubdomainTenant(hostname)`.
