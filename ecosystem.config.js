/**
 * PM2 Ecosystem Configuration for NMD OS
 *
 * Note: storefront, admin, nmd-mall, nmd-admin, courier are static React builds
 * served by Nginx. Only mock-api (Node.js backend) is managed by PM2.
 *
 * Usage:
 *   pm2 start ecosystem.config.js
 *   pm2 restart ecosystem.config.js
 *   pm2 stop ecosystem.config.js
 */

module.exports = {
  apps: [
    {
      name: 'nmd-api',
      cwd: './apps/mock-api',
      script: 'dist/index.js',
      interpreter: 'node',
      interpreter_args: '-r dotenv/config',
      instances: 1,
      exec_mode: 'fork',
      autorestart: true,
      watch: false,
      max_memory_restart: '512M',
      env: {
        NODE_ENV: 'production',
        DOTENV_CONFIG_PATH: '.env.production',
      },
      merge_logs: true,
      time: true,
    },
  ],
};
