import { makeDispatcher } from './delivery.mjs';

const encoder = new TextEncoder();
const googleTokenUrl = 'https://oauth2.googleapis.com/token';

const env = (name: string) => {
  const value = Deno.env.get(name);
  if (!value) throw new Error('Missing dispatcher configuration');
  return value;
};

function b64url(bytes: Uint8Array) {
  return btoa(String.fromCharCode(...bytes)).replaceAll('+', '-')
    .replaceAll('/', '_').replace(/=+$/, '');
}

async function verify(expected: string, supplied: string) {
  if (expected.length < 32 || supplied.length !== expected.length) return false;
  const algorithm = {name: 'HMAC', hash: 'SHA-256'};
  const key = await crypto.subtle.importKey(
    'raw', encoder.encode(expected), algorithm, false, ['sign', 'verify'],
  );
  const input = encoder.encode('ToyTown chat push scheduler');
  const secondKey = await crypto.subtle.importKey(
    'raw', encoder.encode(supplied), algorithm, false, ['sign'],
  );
  const candidate = await crypto.subtle.sign(algorithm, secondKey, input);
  return crypto.subtle.verify(algorithm, key, candidate, input);
}

async function rpc(name: string, body: Record<string, unknown>) {
  const key = env('SUPABASE_SERVICE_ROLE_KEY');
  const response = await fetch(`${env('SUPABASE_URL')}/rest/v1/rpc/${name}`, {
    method: 'POST',
    headers: {apikey: key, Authorization: `Bearer ${key}`, 'Content-Type': 'application/json'},
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(8000),
  });
  if (!response.ok) throw new Error('Push database request failed');
  const content = (await response.text()).trim();
  return content ? JSON.parse(content) : null;
}

type ServiceAccount = {client_email: string; private_key: string; project_id: string};
let tokenCache: {token: string; until: number} | undefined;

async function googleAccessToken(account: ServiceAccount) {
  if (tokenCache && Date.now() < tokenCache.until) return tokenCache.token;
  const now = Math.floor(Date.now() / 1000);
  const header = b64url(encoder.encode(JSON.stringify({alg: 'RS256', typ: 'JWT'})));
  const claims = b64url(encoder.encode(JSON.stringify({
    iss: account.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: googleTokenUrl, iat: now, exp: now + 3600,
  })));
  const input = `${header}.${claims}`;
  const pem = account.private_key.replace(/-----[^-]+-----|\s/g, '');
  const privateBytes = Uint8Array.from(atob(pem), char => char.charCodeAt(0));
  const signing = {name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256'};
  const key = await crypto.subtle.importKey('pkcs8', privateBytes, signing, false, ['sign']);
  const signature = new Uint8Array(await crypto.subtle.sign(signing, key, encoder.encode(input)));
  const response = await fetch(googleTokenUrl, {
    method: 'POST', signal: AbortSignal.timeout(8000),
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${input}.${b64url(signature)}`,
    }),
  });
  if (!response.ok) throw new Error('FCM authentication failed');
  const result = await response.json();
  if (typeof result?.access_token !== 'string' || !Number.isFinite(result?.expires_in)) {
    throw new Error('FCM authentication response invalid');
  }
  tokenCache = {token: result.access_token, until: Date.now() + (result.expires_in - 60) * 1000};
  return tokenCache.token;
}

Deno.serve(async request => {
  if (request.method !== 'POST') return new Response(null, {status: 405});
  try {
    if (!await verify(env('TOYTOWN_PUSH_JOB_SECRET'), request.headers.get('x-toytown-push-job') ?? '')) {
      return new Response(null, {status: 401});
    }
    const account = JSON.parse(env('TOYTOWN_FCM_SERVICE_ACCOUNT')) as ServiceAccount;
    if (!/^[a-z0-9-]{3,63}$/.test(account.project_id)) throw new Error('Invalid FCM project');
    // Authenticate before leasing any events. Never accept scheduling payload.
    const token = await googleAccessToken(account);
    const send = (body: unknown) => fetch(
      `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`, {
        method: 'POST',
        headers: {Authorization: `Bearer ${token}`, 'Content-Type': 'application/json'},
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(6000),
      },
    );
    // The lanes have independent leases and results. One failure does not
    // prevent the other from delivering. Keep existing chat metrics at root.
    const [chat, exchange] = await Promise.allSettled([
      makeDispatcher({rpc, send})(),
      makeDispatcher({rpc, send, exchange: true})(),
    ]);
    if (chat.status !== 'fulfilled') return new Response(null, {status: 503});
    return Response.json({
      ...chat.value,
      exchange: exchange.status === 'fulfilled' ? exchange.value : {unavailable: true},
    });
  } catch (_) {
    // Responses deliberately exclude URLs, keys, service credentials and bodies.
    return new Response(null, {status: 503});
  }
});
