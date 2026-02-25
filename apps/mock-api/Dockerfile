# NMD OS — mock-api (Node.js backend)
# Multi-stage build for minimal image size

FROM node:20-alpine AS base
RUN apk add --no-cache libc6-compat
RUN corepack enable && corepack prepare pnpm@9.14.2 --activate

# -----------------------------------------------------------------------------
# Stage 1: Dependencies
# -----------------------------------------------------------------------------
FROM base AS deps
WORKDIR /app
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
COPY apps ./apps
COPY packages ./packages
RUN pnpm install --frozen-lockfile

# -----------------------------------------------------------------------------
# Stage 2: Build
# -----------------------------------------------------------------------------
FROM base AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY --from=deps /app/package.json ./package.json
COPY --from=deps /app/pnpm-lock.yaml ./pnpm-lock.yaml
COPY --from=deps /app/pnpm-workspace.yaml ./pnpm-workspace.yaml
COPY apps/mock-api ./apps/mock-api
# Use PostgreSQL schema for Docker
RUN cp apps/mock-api/prisma/schema.prisma.postgresql apps/mock-api/prisma/schema.prisma
WORKDIR /app/apps/mock-api
RUN pnpm prisma generate
RUN pnpm build

# -----------------------------------------------------------------------------
# Stage 3: Runner (preserve repo structure for store.ts paths)
# -----------------------------------------------------------------------------
FROM node:20-alpine AS runner
WORKDIR /workspace/apps/mock-api
ENV NODE_ENV=production
RUN apk add --no-cache dumb-init
COPY --from=builder /app/apps/mock-api/dist ./dist
COPY --from=builder /app/apps/mock-api/package.json ./
COPY --from=builder /app/apps/mock-api/prisma ./prisma
COPY --from=builder /app/apps/mock-api/docker-entrypoint.sh ./docker-entrypoint.sh
COPY --from=builder /app/apps/mock-api/data.json ./data.json
COPY --from=builder /app/node_modules /workspace/node_modules
COPY --from=builder /app/package.json /workspace/package.json
COPY --from=builder /app/packages /workspace/packages
RUN chmod +x ./docker-entrypoint.sh
RUN mkdir -p /workspace/packages/mock/uploads /workspace/packages/mock/data
EXPOSE 5190
ENTRYPOINT ["./docker-entrypoint.sh"]
CMD ["node", "dist/index.js"]
