import { createHash, timingSafeEqual } from 'node:crypto';

const allowed = /^\/api\/(?:dashboard|books|members|reports|circulation|health)$/;
const reply = (message, status, headers = {}) =>
  Response.json({ message }, { status, headers: { 'Cache-Control': 'no-store', ...headers } });

function authorized(request, password) {
  const presented = request.headers.get('Authorization') || '';
  const expected = 'Basic ' + Buffer.from('owner:' + password).toString('base64');
  const digest = value => createHash('sha256').update(value).digest();
  return timingSafeEqual(digest(presented), digest(expected));
}

export default {
  async fetch(request) {
    const { APP_ACCESS_PASSWORD, APP_BACKEND_URL, APP_PROXY_TOKEN } = process.env;
    if (!APP_ACCESS_PASSWORD || APP_ACCESS_PASSWORD.length < 16 || !APP_BACKEND_URL || !APP_PROXY_TOKEN || APP_PROXY_TOKEN.length < 32) {
      return reply('The hosted application is awaiting configuration.', 503);
    }
    if (!authorized(request, APP_ACCESS_PASSWORD)) {
      return reply('Sign in to the project to continue.', 401, { 'WWW-Authenticate': 'Basic realm="Project access", charset="UTF-8"' });
    }

    const url = new URL(request.url);
    const route = '/api/' + (url.searchParams.get('route') ?? '');
    if (route === '/api/app-access' && request.method === 'GET') {
      return new Response(null, { status: 303, headers: { Location: '/', 'Cache-Control': 'no-store' } });
    }
    if (!allowed.test(route)) return reply('Endpoint not found.', 404);

    const hasBody = request.method === 'POST';
    if (!['GET', 'POST', 'DELETE'].includes(request.method)) return reply('Method unavailable.', 405);
    if (request.method !== 'GET' &&
        (request.headers.get('Sec-Fetch-Site') === 'cross-site' || request.headers.get('Origin') !== url.origin)) {
      return reply('Submit changes from the project website.', 403);
    }

    const headers = new Headers({ 'X-App-Proxy-Token': APP_PROXY_TOKEN });
    for (const name of ['Content-Type', 'X-Library-Request']) {
      const value = request.headers.get(name);
      if (value) headers.set(name, value);
    }
    try {
      const backend = new URL(route, APP_BACKEND_URL);
      if (backend.protocol !== 'https:') return reply('The backend must use HTTPS.', 503);
      url.searchParams.delete('route');
      backend.search = url.search;
      const upstream = await fetch(backend, {
        method: request.method, headers, redirect: 'error',
        body: hasBody ? await request.arrayBuffer() : undefined,
        signal: AbortSignal.timeout(80_000),
      });
      return new Response(upstream.body, {
        status: upstream.status,
        headers: {
          'Content-Type': upstream.headers.get('Content-Type') || 'application/json',
          'Cache-Control': 'no-store',
        },
      });
    } catch {
      return reply('The application backend is unavailable.', 502);
    }
  },
};
