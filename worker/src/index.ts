import { DurableObject } from 'cloudflare:workers'

export interface Env {
  ENVIRONMENT: 'development' | 'staging' | 'production'
  PLAYER: DurableObjectNamespace<Player>
  DB: D1Database
  ARCHIVE: R2Bucket
  WORK: Queue
  PLAYER_HOST: string
  STAFF_HOST: string
  APPROVALS_REQUIRED: string
  RELEASED_BUILD: string
  PLAYER_STORAGE_BYTES: string
  APPLE_BUNDLE_ID: string
  APPLE_APP_ID: string
  APPLE_ROOT_CERTIFICATE: string
  ACCESS_TEAM: string
  ACCESS_AUDIENCE: string
  SIGNING_KEYS: string
  ENCRYPTION_KEY: string
  APPLE_CLIENT_SECRET: string
}

/** Phase 5 placeholder. One object per profile, named by its profile ID. */
export class Player extends DurableObject<Env> {}

const notBuilt = () => Response.json({ title: 'Not built yet' }, { status: 501 })

/** Phase 5 placeholder. Phase 6 replaces every body below. */
export default {
  fetch: notBuilt,
  async queue() {},
  async scheduled() {}
} satisfies ExportedHandler<Env>
