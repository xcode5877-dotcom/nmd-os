#!/bin/bash
# NMD OS — Production Environment Variables Template
# Domain: nmd.marketing
# Run from project root: bash deploy/env.production.template.sh
# Then edit apps/mock-api/.env.production and set JWT_SECRET

set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR/.."
DOMAIN="nmd.marketing"
API_URL="https://api.${DOMAIN}"
ADMIN_URL="https://admin.${DOMAIN}"
MALL_URL="https://mall.${DOMAIN}"
SUPERADMIN_URL="https://superadmin.${DOMAIN}"
COURIER_URL="https://courier.${DOMAIN}"
STOREFRONT_URL="https://${DOMAIN}"

# -----------------------------------------------------------------------------
# apps/mock-api/.env.production
# -----------------------------------------------------------------------------
cat > apps/mock-api/.env.production << EOF
NODE_ENV=production
PORT=5190
JWT_SECRET=REPLACE_WITH_SECURE_SECRET
STORAGE_DRIVER=json
# For PostgreSQL: STORAGE_DRIVER=db and uncomment:
# DATABASE_URL=postgresql://user:password@localhost:5432/nmd
EOF

# -----------------------------------------------------------------------------
# apps/storefront/.env.production
# -----------------------------------------------------------------------------
cat > apps/storefront/.env.production << EOF
VITE_MOCK_API_URL=${API_URL}
VITE_STOREFRONT_URL=${STOREFRONT_URL}
EOF

# -----------------------------------------------------------------------------
# apps/admin/.env.production
# -----------------------------------------------------------------------------
cat > apps/admin/.env.production << EOF
VITE_MOCK_API_URL=${API_URL}
VITE_NMD_ADMIN_URL=${SUPERADMIN_URL}
EOF

# -----------------------------------------------------------------------------
# apps/nmd-mall/.env.production
# -----------------------------------------------------------------------------
cat > apps/nmd-mall/.env.production << EOF
VITE_MOCK_API_URL=${API_URL}
VITE_STOREFRONT_URL=${STOREFRONT_URL}
EOF

# -----------------------------------------------------------------------------
# apps/nmd-admin/.env.production
# -----------------------------------------------------------------------------
cat > apps/nmd-admin/.env.production << EOF
VITE_MOCK_API_URL=${API_URL}
EOF

# -----------------------------------------------------------------------------
# apps/courier/.env.production
# -----------------------------------------------------------------------------
cat > apps/courier/.env.production << EOF
VITE_API_BASE_URL=${API_URL}
EOF

echo "Generated .env.production for all apps."
echo "IMPORTANT: Edit apps/mock-api/.env.production and set JWT_SECRET to a secure value."
echo "Run: openssl rand -base64 32"
