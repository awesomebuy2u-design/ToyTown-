const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const HEADERS = {
  'Cache-Control': 'no-store',
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'no-referrer',
  'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'",
};
const money = new Intl.NumberFormat('uk-UA', {
  minimumFractionDigits: 0, maximumFractionDigits: 2,
});
const escape = (v) => String(v).replace(/[&<>"']/g, c =>
  ({'&':'&amp;', '<':'&lt;', '>':'&gt;', '"':'&quot;', "'":'&#39;'})[c]);
const scriptJson = (value) => JSON.stringify(value)
  .replaceAll('<', '\\u003c').replaceAll('>', '\\u003e').replaceAll('&', '\\u0026');

const styles = `
  :root{font-family:system-ui,sans-serif;color:#282d38;background:#fcf8ef;font-size:17px}
  *{box-sizing:border-box}body{margin:0}a{color:#2f5c4d}a:focus-visible{outline:3px solid #6a50b3;outline-offset:5px}
  header,main,footer{width:min(100% - 2rem,49rem);margin-inline:auto}
  header{padding-block:1.3rem;font-weight:800;letter-spacing:.02em}header a{text-decoration:none}
  main{padding:1rem 0 2rem}h1{line-height:1.1;overflow-wrap:anywhere;font-size:clamp(2rem, 6vw, 3.75rem);margin:.55rem 0 1rem}
  p{line-height:1.5}.eyebrow{font-weight:700;color:#4b3a6b;margin:0}.card{padding:clamp(1.1rem,4vw,2.1rem);border-radius:1.6rem;background:#fff;border:1px solid #e5ddd1;box-shadow:0 5px 15px #48302012}
  .condition{display:inline-block;background:#f0e5ff;color:#4b3a6b;border-radius:999px;padding:.38rem .7rem;font-weight:650}
  .price{font-size:1.65rem;font-weight:800;margin:.9rem 0}.cta{display:inline-block;background:#2f5c4d;color:#fff;text-decoration:none;padding:.75rem 1rem;border-radius:.8rem;font-weight:700}
  .secondary{display:block;margin:.9rem 0 0}.subtle,footer{color:#50545b;font-size:.92rem}.cards{list-style:none;display:grid;gap:1rem;padding:0;grid-template-columns:repeat(auto-fit,minmax(min(100%,17rem),1fr))}
  .cards h2{font-size:1.2rem;margin:.55rem 0;overflow-wrap:anywhere}
`;

function project(row) {
  if (!row || typeof row.id !== 'string' || !UUID.test(row.id) ||
      typeof row.title !== 'string' || !row.title.trim() ||
      row.title.trim().length > 100 || row.condition !== 'used') return null;
  if (typeof row.price !== 'number' && typeof row.price !== 'string') return null;
  if (!/^\d+(\.\d{1,2})?$/.test(String(row.price))) return null;
  const price = Number(row.price);
  if (!Number.isFinite(price) || price <= 0 || price > 2147483647) return null;
  return { id: row.id.toLowerCase(), title: row.title.trim(), price };
}

export function createRepository({supabaseOrigin, anonKey, fetcher = fetch}) {
  const prefix = new URL(supabaseOrigin);
  if (prefix.protocol !== 'https:' || prefix.username || prefix.password ||
      prefix.pathname !== '/' || prefix.search || prefix.hash) {
    throw new Error('SUPABASE_URL must be an HTTPS project origin.');
  }
  let anonymous = anonKey?.startsWith('sb_publishable_');
  if (!anonymous) {
    try { anonymous = JSON.parse(atob(anonKey.split('.')[1].replaceAll('-', '+').replaceAll('_', '/'))).role === 'anon'; }
    catch { anonymous = false; }
  }
  if (!anonymous) throw new Error('Use only the public Supabase key.');
  async function rpc(name, args = {}, range) {
    const r = await fetcher(new URL('/rest/v1/rpc/' + name, prefix), {
      method: 'POST', redirect: 'error', signal: AbortSignal.timeout(4000),
      headers: {apikey: anonKey, 'Content-Type': 'application/json',
        ...(anonKey.startsWith('sb_publishable_') ? {} : {Authorization: 'Bearer ' + anonKey}),
        ...(range ? {'Range-Unit': 'items', 'Range': range} : {})},
      body: JSON.stringify(args),
    });
    if (!r.ok) throw new Error('Public catalogue unavailable.');
    const rows = await r.json();
    if (!Array.isArray(rows)) throw new Error('Unexpected catalogue response.');
    return rows;
  }
  return {
    async all() {
      const all = [];
      for (let i = 0; i < 10; i++) {
        const rows = await rpc('search_engine_toys', {}, `${i*500}-${i*500+499}`);
        all.push(...rows);
        if (rows.length < 500) break;
      }
      return all;
    },
    async one(id) {
      const rows = await rpc('search_engine_toy', {listing_id: id});
      return rows.length === 1 ? rows[0] : null;
    },
  };
}

function html({title, description, canonical, body, index, data}) {
  return `<!doctype html><html lang="uk"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${escape(title)}</title><meta name="description" content="${escape(description)}">
<meta name="robots" content="${index ? 'index,follow' : 'noindex,follow'}">
${canonical ? `<link rel="canonical" href="${escape(canonical)}">` : ''}
${data ? `<script type="application/ld+json">${scriptJson(data)}</script>` : ''}
<style>${styles}</style></head><body><header><a href="/">ToyTown</a></header><main>${body}</main>
<footer>Домовляйтеся про покупку в ToyTown після входу. Дані продавця на цій сторінці не публікуються.</footer></body></html>`;
}
const toyPath = (id) => '/toys/' + id;

export function createCatalogue({origin, indexable = false, installUrl, repository}) {
  const base = new URL(origin);
  if (base.username || base.password || base.pathname !== '/' || base.search || base.hash ||
      (base.protocol !== 'https:' && !(base.protocol === 'http:' && ['localhost','127.0.0.1'].includes(base.hostname)))) {
    throw new Error('TOYTOWN_PUBLIC_ORIGIN must be the catalogue origin.');
  }
  const install = installUrl ? new URL(installUrl) : null;
  if (install && (install.protocol !== 'https:' || install.username || install.password)) {
    throw new Error('Use a trusted HTTPS download destination.');
  }
  if (indexable && (base.protocol !== 'https:' || !install)) {
    throw new Error('Indexing requires a public HTTPS site and install link.');
  }
  const absolute = (path) => new URL(path, base).href;
  return async function handle(request) {
    const path = new URL(request.url).pathname;
    const reply = (data, status, mime, visible = false) => new Response(
      request.method === 'HEAD' ? null : data, {
        status, headers: {...HEADERS, 'Content-Type': mime,
          ...(!visible ? {'X-Robots-Tag': 'noindex, follow'} : {}),
        },
      });
    const page = (options, status = 200) => reply(html(options), status,
      'text/html; charset=utf-8', options.index);
    const missing = () => page({title:'Оголошення недоступне | ToyTown',
      description:'Це оголошення більше не доступне для перегляду.',
      body:'<h1>Оголошення недоступне</h1><p>Його прибрали або іграшку вже забронювали.</p><a href="/">До каталогу</a>'}, 404);
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return new Response(null, {status: 405, headers: {...HEADERS, Allow:'GET, HEAD'}});
    }
    try {
      if (path === '/robots.txt') return reply(
        `User-agent: *\nAllow: /\n${indexable ? 'Sitemap: ' + absolute('/sitemap.xml') + '\n' : ''}`,
        200, 'text/plain; charset=utf-8', true);
      if (path === '/sitemap.xml') {
        const rows = indexable ? (await repository.all()).map(project).filter(Boolean) : [];
        const urls = [...new Set(rows.map(row => absolute(toyPath(row.id))))];
        return reply(`<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${urls.map(url => `<url><loc>${escape(url)}</loc></url>`).join('')}</urlset>`, 200, 'application/xml; charset=utf-8', indexable);
      }
      if (path === '/') {
        const rows = (await repository.all()).map(project).filter(Boolean);
        return page({title:'Вживані іграшки | ToyTown', description:'Іграшки з других рук. Перегляд назв і цін без реєстрації.', canonical:absolute('/'), index:indexable && rows.length > 0,
          body:`<p class="eyebrow">ДИТЯЧИМ ІГРАШКАМ — ДРУГЕ ЖИТТЯ</p><h1>Вживані іграшки</h1><p>Ціни й стан видно без входу.</p>${rows.length ? `<ul class="cards">${rows.slice(0,100).map(toy => `<li class="card"><span class="condition">Б/у</span><h2><a href="${toyPath(toy.id)}">${escape(toy.title)}</a></h2><span>${money.format(toy.price)} грн</span></li>`).join('')}</ul>` : '<p>Публічних оголошень поки немає.</p>'}`});
      }
      if (!path.startsWith('/toys/')) return missing();
      const id = path.slice('/toys/'.length).toLowerCase();
      if (!UUID.test(id)) return missing();
      const toy = project(await repository.one(id));
      if (!toy || toy.id !== id) return missing();
      const canonical = absolute(toyPath(id));
      const price = money.format(toy.price) + ' грн';
      const description = `${toy.title}. Іграшка б/у. Ціна: ${price}. Домовитися можна після входу в ToyTown.`;
      return page({title:`${toy.title} б/у, ${price} | ToyTown`, description, canonical, index:indexable,
        data: {'@context':'https://schema.org','@type':'Product',name:toy.title,
          offers:{'@type':'Offer',url:canonical,price:toy.price,priceCurrency:'UAH',
            itemCondition:'https://schema.org/UsedCondition',availability:'https://schema.org/InStock'}},
        body:`<p class="eyebrow">ОГОЛОШЕННЯ TOYTOWN</p><article class="card"><span class="condition">Б/у · вживана</span><h1>${escape(toy.title)}</h1><p class="price">${price}</p><p>Відкрий у застосунку, увійди або зареєструйся, щоб домовитися про покупку.</p><a class="cta" href="toytown://listing/${id}">Відкрити в ToyTown</a>${install ? `<a class="secondary" href="${escape(install.href)}">Завантажити ToyTown для Android</a>` : ''}</article>`});
    } catch {
      return page({title:'Каталог тимчасово недоступний | ToyTown',
        description:'Спробуйте пізніше.',body:'<h1>Каталог тимчасово недоступний</h1><p>Спробуй відкрити сторінку трохи пізніше.</p>'}, 503);
    }
  };
}

export default {
  fetch(request, env) {
    const repository = createRepository({
      supabaseOrigin:env.SUPABASE_URL, anonKey:env.SUPABASE_PUBLISHABLE_KEY,
    });
    return createCatalogue({
      origin:env.TOYTOWN_PUBLIC_ORIGIN, indexable:env.TOYTOWN_INDEXABLE === '1',
      installUrl:env.TOYTOWN_APP_INSTALL_URL, repository,
    })(request);
  },
};
