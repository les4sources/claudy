// Tests des écrans React (Vitest + Testing Library, 2026-12-15).
// Config à part de vite.config.ts : celle-ci charge vite-plugin-rails, inutile
// (et lié à Vite 3) pour des tests de composants en jsdom.
import { defineConfig } from 'vitest/config'

export default defineConfig({
  test: {
    environment: 'jsdom',
    globals: true,
    include: ['app/frontend/**/*.test.{ts,tsx}'],
    setupFiles: ['app/frontend/test/setup.ts'],
  },
})
