import { publicSupabaseConfig } from '../server/public-config.js'

export async function GET() {
  const config = publicSupabaseConfig()
  if ('error' in config) {
    return Response.json(
      { error: config.error },
      { status: 500, headers: { 'cache-control': 'no-store' } },
    )
  }
  return Response.json(
    { url: config.url, anonKey: config.anonKey },
    { headers: { 'cache-control': 'private, no-store' } },
  )
}
