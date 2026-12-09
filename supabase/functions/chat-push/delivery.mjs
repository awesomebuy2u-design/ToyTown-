// FCM data-only: Android can check local consent before displaying. No content,
// sender name, listing or conversation ID leaves ToyTown.
export function makeChatPushPayload({device_id, registration}, exchange = false) {
  return {
    message: {
      token: registration,
      data: {kind: exchange ? 'exchange_notice' : 'chat_notice', device: device_id},
      android: {priority: 'HIGH', ttl: '900s', collapse_key: exchange ? 'toytown_exchange' : 'toytown_chat',
        restricted_package_name: 'ua.toytown.app'},
    },
  };
}

export async function fcmOutcome(response) {
  if (response.ok) return 'sent';
  const body = await response.json().catch(() => null);
  if (body?.error?.details?.some?.(detail =>
    detail?.['@type'] === 'type.googleapis.com/google.firebase.fcm.v1.FcmError' &&
    detail?.errorCode === 'UNREGISTERED')) return 'invalid_token';
  // Keep credential/config/transient errors retryable until the queue TTL.
  return 'retry';
}

export function makeDispatcher({rpc, send, batchSize = 10, exchange = false}) {
  return async () => {
    const jobs = await rpc(exchange ? 'claim_exchange_push' : 'claim_chat_push', {});
    let sent = 0;
    let retry = 0;
    for (let i = 0; i < jobs.length; i += batchSize) {
      await Promise.all(jobs.slice(i, i + batchSize).map(async job => {
        let outcome = 'retry';
        try {
          outcome = await fcmOutcome(await send(makeChatPushPayload(job, exchange)));
        } catch (_) {
          // Do not log HTTP error bodies or registration tokens.
        }
        if (outcome === 'sent') ++sent;
        if (outcome === 'retry') {
          ++retry;
          return; // Leave the lease to expire for retry.
        }
        await rpc(exchange ? 'finish_exchange_push' : 'finish_chat_push', {
          device: job.device_id, event: job.event_id, lease: job.lease_id,
          outcome, registration: job.registration,
        });
      }));
    }
    return {claimed: jobs.length, sent, retry};
  };
}
