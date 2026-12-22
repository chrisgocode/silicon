import { api, got, secret, uid } from './api'
import type { Device } from './world'
import { appleProof, workUntil } from './world'

export async function deletionBody(d: Device, subject?: string) {
  if (!d.session.linked) return { confirm: true, refreshToken: d.session.refreshToken, statusSecret: secret() }
  const proof = got(await d.call('POST', '/v1/apple/reauthenticate', await appleProof(subject ?? d.subject!, 'delete', d)), 200)
  return { confirm: true, deletionProof: proof.deletionProof as string, statusSecret: secret() }
}
export const status = (deletionId: string, statusSecret: string) => api('GET', `/v1/deletions/${deletionId}`, { token: statusSecret, ip: uid('ip') })
export async function removeAccount(d: Device, subject?: string) {
  const body = await deletionBody(d, subject), key = uid('delete-key')
  const accepted = got(await d.call('POST', '/v1/account/deletion', body, { key }), 202)
  const finish = () => workUntil(undefined, () => status(accepted.deletionId, body.statusSecret), r => r.status === 200 && r.body.status === 'complete', 'the deletion finishing', 60)
  return { ...accepted, body, key, finish }
}
