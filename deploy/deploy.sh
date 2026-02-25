#!/bin/bash
# NMD OS — Production Deployment Script
# Run from project root: bash deploy/deploy.sh
#
# Prerequisites:
#   - pnpm installed (npm i -g pnpm)
#   - PM2 installed (npm i -g pm2)
#   - Git repo cloned to /var/www/nmd-os (or your deploy path)
#   - .env.production files created (run deploy/env.production.template.sh first)

set -e

DEPLOY_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$DEPLOY_ROOT"

echo "=====> NMD OS Deployment <====="
echo "Root: $DEPLOY_ROOT"
echo ""

# -----------------------------------------------------------------------------
# 1. Pull latest code
# -----------------------------------------------------------------------------
echo "=====> Pulling latest code <====="
if [ -d .git ]; then
  git pull origin main || git pull origin master || true
else
  echo "Not a git repo, skipping pull."
fi
echo ""

# -----------------------------------------------------------------------------
# 2. Install dependencies
# -----------------------------------------------------------------------------
echo "=====> Installing dependencies <====="
if command -v pnpm &> /dev/null; then
  pnpm install --frozen-lockfile
else
  echo "pnpm not found, using npm..."
  npm ci || npm install
fi
echo ""

# -----------------------------------------------------------------------------
# 3. Build shared packages
# -----------------------------------------------------------------------------
echo "=====> Building shared packages <====="
if command -v pnpm &> /dev/null; then
  pnpm --filter @nmd/core build
  pnpm --filter @nmd/mock build
  pnpm --filter @nmd/ui build
else
  npm run build --workspace=@nmd/core 2>/dev/null || true
  npm run build --workspace=@nmd/mock 2>/dev/null || true
  npm run build --workspace=@nmd/ui 2>/dev/null || true
fi
echo ""

# -----------------------------------------------------------------------------
# 4. Build all apps
# -----------------------------------------------------------------------------
echo "=====> Building apps <====="
if command -v pnpm &> /dev/null; then
  pnpm build
else
  npm run build
fi
echo ""

# -----------------------------------------------------------------------------
# 5. Restart PM2 (mock-api backend)
# -----------------------------------------------------------------------------
echo "=====> Restarting PM2 (nmd-api) <====="
if command -v pm2 &> /dev/null; then
  pm2 restart ecosystem.config.js --update-env 2>/dev/null || pm2 start ecosystem.config.js
  pm2 save
  echo "PM2 status:"
  pm2 list
else
  echo "PM2 not found. Start mock-api manually:"
  echo "  cd apps/mock-api && NODE_ENV=production node dist/index.js"
fi
echo ""

echo "=====> Deployment complete <====="
echo ""
echo "Next steps:"
echo "  1. Ensure Nginx is configured: sudo cp deploy/nmd-os.conf /etc/nginx/sites-available/ && sudo ln -sf /etc/nginx/sites-available/nmd-os.conf /etc/nginx/sites-enabled/"
echo "  2. Test Nginx: sudo nginx -t && sudo systemctl reload nginx"
echo "  3. SSL: sudo certbot --nginx -d nmd.marketing -d api.nmd.marketing -d admin.nmd.marketing -d mall.nmd.marketing -d superadmin.nmd.marketing -d courier.nmd.marketing"
