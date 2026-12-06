import test from 'node:test';
import assert from 'node:assert/strict';
import { fcmOutcome, makeChatPushPayload, makeDispatcher } from '../../supabase/functions/chat-push/delivery.mjs';

const fixture = {
  device_id: 'opaque-installation', registration: 'test-token',
  event_id: 'event-1', lease_id: 'lease-1',
  body: 'PRIVATE MESSAGE', sender: 'Private Family', conversation_id: 'thread-1',
};

test('FCM payload is data only and exposes no conversation metadata', () => {
  const payload = makeChatPushPayload(fixture);
  assert.deepEqual(payload.message, {
    token: 'test-token',
    data: {kind: 'chat_notice', device: 'opaque-installation'},
    android: {priority: 'HIGH', ttl: '900s', collapse_key: 'toytown_chat',
        restricted_package_name: 'ua.toytown.app'},
  });
});

test('only a typed FCM UNREGISTERED error revokes token', async () => {
  const json = (error, status) => Response.json({error}, {status});
  assert.equal(await fcmOutcome(new Response('{}')), 'sent');
  assert.equal(await fcmOutcome(json({status: 'NOT_FOUND'}, 404)), 'retry');
  assert.equal(await fcmOutcome(new Response('Temporary', {status: 500})), 'retry');
  assert.equal(await fcmOutcome(json({details: [{
    '@type': 'type.googleapis.com/google.firebase.fcm.v1.FcmError',
    errorCode: 'UNREGISTERED',
  }]}, 404)), 'invalid_token');
});

test('dispatcher finishes successful events and leaves transient errors leased', async () => {
  const calls = [];
  const failing = {...fixture, event_id: 'event-2', registration: 'temporary-error'};
  const dispatch = makeDispatcher({
    rpc: async (name, params) => {
      calls.push([name, params]);
      return name === 'claim_chat_push' ? [fixture, failing] : null;
    },
    send: async payload => {
      if (payload.message.token === 'temporary-error') throw new Error('Temporary');
      return new Response('{}');
    },
  });
  assert.deepEqual(await dispatch(), {claimed: 2, sent: 1, retry: 1});
  assert.deepEqual(calls, [
    ['claim_chat_push', {}],
    ['finish_chat_push', {
      device: 'opaque-installation', event: 'event-1', lease: 'lease-1',
      outcome: 'sent', registration: 'test-token',
    }],
  ]);
});
