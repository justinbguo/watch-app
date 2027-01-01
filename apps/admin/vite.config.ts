import react from '@vitejs/plugin-react'
import type { IncomingMessage, ServerResponse } from 'node:http'
import { defineConfig, type Plugin } from 'vitest/config'
import { publicSupabaseConfig } from './server/public-config.js'

function adminConfigPlugin(): Plugin {
  const serveConfig = (_req: IncomingMessage, res: ServerResponse) => {
    const config = publicSupabaseConfig()
    res.setHeader('content-type', 'application/json')
    res.setHeader('cache-control', 'no-store')
    if ('error' in config) {
      res.statusCode = 500
      res.end(JSON.stringify({ error: config.error }))
      return
    }
    res.end(JSON.stringify({ url: config.url, anonKey: config.anonKey }))
  }

  return {
    name: 'timebox-admin-config',
    configureServer(server) {
      server.middlewares.use('/api/config', serveConfig)
    },
    configurePreviewServer(server) {
      server.middlewares.use('/api/config', serveConfig)
    },
  }
}

export default defineConfig({
  plugins: [react(), adminConfigPlugin()],
  test: {
    environment: 'jsdom',
    globals: false,
  },
})
