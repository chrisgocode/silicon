import type { Player } from './player'

export interface Env {
  ENVIRONMENT: 'development' | 'staging' | 'production'
  PLAYER: DurableObjectNamespace<Player>
  DB: D1Database
  ARCHIVE: R2Bucket
  WORK: Queue
  PLAYER_HOST: string
  STAFF_HOST: string
  /** How many people must approve a staff change. One lets the proposer confirm their own proposal. */
  APPROVALS_REQUIRED: string
  /** The newest app build that players can install. */
  RELEASED_BUILD: string
  PLAYER_STORAGE_BYTES: string
  /** How long an open app collects decisions before it sends them, from 0 to 600 seconds. */
  SYNC_SECONDS: string
  APPLE_BUNDLE_ID: string
  APPLE_APP_ID: string
  /** Apple's root certificate, base64 DER. */
  APPLE_ROOT_CERTIFICATE: string
  ACCESS_TEAM: string
  ACCESS_AUDIENCE: string
  /** JSON {active, keys: {id: secret}, retired: {id: secret}}. Retired keys still verify old proofs. */
  SIGNING_KEYS: string
  /** One base64 key, or JSON {active, keys} while a key is being replaced. */
  ENCRYPTION_KEY: string
  /** A ready client secret, or JSON {teamId, keyId, privateKey} from which short-lived ones are made. */
  APPLE_CLIENT_SECRET: string
}
