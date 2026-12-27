import { fileURLToPath } from 'node:url'
import { defineConfig } from 'vitest/config'

export default defineConfig({
    resolve: {
        // Même alias que tsconfig.json.
        alias: { '@': fileURLToPath(new URL('.', import.meta.url)) },
    },
    test: {
        environment: 'jsdom',
        include: ['**/*.test.{ts,tsx}'],
        exclude: ['node_modules/**', '.next/**'],
        setupFiles: ['./testing/setup.ts'],
        restoreMocks: true,
    },
})
