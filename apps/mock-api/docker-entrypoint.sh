#!/bin/sh
set -e

cd /workspace/apps/mock-api

# Run Prisma schema sync (db push for PostgreSQL - no migration files needed)
if [ -n "$DATABASE_URL" ]; then
  echo "Syncing Prisma schema to PostgreSQL..."
  npx prisma db push --accept-data-loss
  echo "Prisma schema sync complete."
fi

exec "$@"
