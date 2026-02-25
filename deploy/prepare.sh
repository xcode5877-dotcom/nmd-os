#!/bin/bash
# NMD VPS Deployment Preparation Script
# Safe validation script - does NOT delete any files

set -e

echo "=====> NMD VPS Deployment Preparation <====="

# 1. Check for .env.production (optional - examples exist)
echo ""
echo "=====> Checking .env.production files <====="
MISSING=0
for app in storefront admin nmd-mall nmd-admin courier mock-api; do
  if [ -f "apps/$app/.env.production" ] || [ -f "apps/$app/.env.production.local" ]; then
    echo "  [OK] apps/$app has .env.production"
  else
    if [ -f "apps/$app/.env.production.example" ]; then
      echo "  [--] apps/$app: Copy .env.production.example to .env.production"
      MISSING=1
    fi
  fi
done
if [ $MISSING -eq 1 ]; then
  echo "  Note: Create .env.production from .env.production.example before deployment."
fi

# 2. Install dependencies
echo ""
echo "=====> Installing dependencies <====="
pnpm install --frozen-lockfile

# 3. Build shared packages
echo ""
echo "=====> Building shared packages <====="
pnpm --filter @nmd/core build
pnpm --filter @nmd/mock build
pnpm --filter @nmd/ui build

# 4. Build all apps
echo ""
echo "=====> Building project for production <====="
pnpm build

# 5. Verify build output
echo ""
echo "=====> Verifying build output <====="
for app in storefront admin nmd-mall nmd-admin courier; do
  if [ -d "apps/$app/dist" ]; then
    COUNT=$(find "apps/$app/dist" -type f | wc -l)
    echo "  [OK] apps/$app/dist ($COUNT files)"
  else
    echo "  [!!] apps/$app/dist missing"
    exit 1
  fi
done
if [ -d "apps/mock-api/dist" ]; then
  echo "  [OK] apps/mock-api/dist (API server)"
else
  echo "  [!!] apps/mock-api/dist missing"
  exit 1
fi

# 6. Check Prisma
echo ""
echo "=====> Prisma configuration <====="
if [ -f "apps/mock-api/prisma/schema.prisma" ]; then
  echo "  [OK] Prisma schema found"
  if [ -f "apps/mock-api/.env.production" ] && grep -q "DATABASE_URL" apps/mock-api/.env.production 2>/dev/null; then
    echo "  [OK] DATABASE_URL set (PostgreSQL)"
  else
    echo "  [--] Using SQLite or JSON storage (set STORAGE_DRIVER and DATABASE_URL for PostgreSQL)"
  fi
else
  echo "  [!!] Prisma schema not found"
  exit 1
fi

echo ""
echo "=====> Preparation complete. Ready for VPS deployment. <====="
echo ""
echo "Upload with: rsync -avz --exclude 'node_modules' --exclude '.git' ./ user@vps:/var/www/nmd-os/"
