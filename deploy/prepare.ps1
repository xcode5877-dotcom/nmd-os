# NMD VPS Deployment Preparation Script (PowerShell)
# Safe validation script - does NOT delete any files

$ErrorActionPreference = "Stop"

Write-Host "=====> NMD VPS Deployment Preparation <=====" -ForegroundColor Cyan

# 1. Check for .env.production
Write-Host ""
Write-Host "=====> Checking .env.production files <=====" -ForegroundColor Yellow
$apps = @("storefront", "admin", "nmd-mall", "nmd-admin", "courier", "mock-api")
foreach ($app in $apps) {
    $path = "apps/$app"
    $hasEnv = Test-Path "$path/.env.production" -ErrorAction SilentlyContinue
    $hasEnvLocal = Test-Path "$path/.env.production.local" -ErrorAction SilentlyContinue
    $hasExample = Test-Path "$path/.env.production.example" -ErrorAction SilentlyContinue
    if ($hasEnv -or $hasEnvLocal) {
        Write-Host "  [OK] $path has .env.production" -ForegroundColor Green
    } elseif ($hasExample) {
        Write-Host "  [--] $path : Copy .env.production.example to .env.production" -ForegroundColor Yellow
    }
}

# 2. Install dependencies
Write-Host ""
Write-Host "=====> Installing dependencies <=====" -ForegroundColor Yellow
pnpm install --frozen-lockfile

# 3. Build shared packages
Write-Host ""
Write-Host "=====> Building shared packages <=====" -ForegroundColor Yellow
pnpm --filter @nmd/core build
pnpm --filter @nmd/mock build
pnpm --filter @nmd/ui build

# 4. Build all apps
Write-Host ""
Write-Host "=====> Building project for production <=====" -ForegroundColor Yellow
pnpm build

# 5. Verify build output
Write-Host ""
Write-Host "=====> Verifying build output <=====" -ForegroundColor Yellow
$frontendApps = @("storefront", "admin", "nmd-mall", "nmd-admin", "courier")
foreach ($app in $frontendApps) {
    $distPath = "apps/$app/dist"
    if (Test-Path $distPath) {
        $count = (Get-ChildItem -Path $distPath -Recurse -File).Count
        Write-Host "  [OK] $distPath ($count files)" -ForegroundColor Green
    } else {
        Write-Host "  [!!] $distPath missing" -ForegroundColor Red
        exit 1
    }
}
if (Test-Path "apps/mock-api/dist") {
    Write-Host "  [OK] apps/mock-api/dist (API server)" -ForegroundColor Green
} else {
    Write-Host "  [!!] apps/mock-api/dist missing" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "=====> Preparation complete. Ready for VPS deployment. <=====" -ForegroundColor Green
Write-Host ""
Write-Host "Upload with: rsync -avz --exclude 'node_modules' --exclude '.git' ./ user@vps:/var/www/nmd-os/"
