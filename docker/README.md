# NMD OS — Docker Deployment

## Quick Start

```bash
# 1. Copy and configure environment
cp .env.example .env
# Edit .env and set JWT_SECRET (required!)
# JWT_SECRET=$(openssl rand -base64 32)

# 2. Build and run
docker-compose up -d --build

# 3. Seed database (optional - run once)
docker-compose exec api npx prisma db seed
```

## DNS Setup

Point these to your VPS IP:

- `nmd.marketing`, `www.nmd.marketing`
- `api.nmd.marketing`
- `admin.nmd.marketing`
- `mall.nmd.marketing`
- `superadmin.nmd.marketing`
- `courier.nmd.marketing`
- `*.nmd.marketing` (wildcard for store subdomains)

## Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| JWT_SECRET | **Required.** JWT signing secret | — |
| POSTGRES_PASSWORD | PostgreSQL password | nmd_secret_change_me |
| VITE_MOCK_API_URL | API URL (build-time) | https://api.nmd.marketing |
| VITE_STOREFRONT_URL | Storefront URL (build-time) | https://nmd.marketing |
| VITE_NMD_ADMIN_URL | Super Admin URL (build-time) | https://superadmin.nmd.marketing |
| VITE_API_BASE_URL | API URL for courier (build-time) | https://api.nmd.marketing |

## Services

| Service | Port | Description |
|---------|------|-------------|
| nginx | 80, 443 | Reverse proxy |
| api | 5190 (internal) | Node.js backend |
| postgres | 5432 (internal) | PostgreSQL |
| storefront, admin, mall, superadmin, courier | 80 (internal) | React SPAs |

## Useful Commands

```bash
# View logs
docker-compose logs -f api

# Restart a service
docker-compose restart api

# Rebuild after code changes
docker-compose up -d --build

# Run Prisma migrations manually
docker-compose exec api npx prisma db push
```
