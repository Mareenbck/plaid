import { fileURLToPath } from 'node:url';

import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

// https://vite.dev/config/
export default defineConfig({
  devtools: {
    // Remove this `apply` property to enable devtools for build as well
    apply: 'serve',
  },
  plugins: [react()],
  resolve: {
    // Keep in sync with `paths` in tsconfig.app.json.
    alias: {
      '@components': fileURLToPath(new URL('./src/components', import.meta.url)),
      '@graphql': fileURLToPath(new URL('./src/graphql', import.meta.url)),
      '@scenes': fileURLToPath(new URL('./src/scenes', import.meta.url)),
    },
  },
  server: {
    port: 5180,
    strictPort: true,
    proxy: {
      '/graphql': 'http://localhost:3100',
    },
  },
});
