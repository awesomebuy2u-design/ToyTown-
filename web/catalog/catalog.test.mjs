import test from 'node:test';
import assert from 'node:assert/strict';
import {createCatalogue,createRepository} from './catalog.mjs';

const id = 'e0471926-7ae0-4f2a-82c9-18fe014eb427';
const item = {id, title:'Дерев’яний потяг', price:'350', condition:'used',
  seller:'private-seller', description:'private-description', city:'private-city'};
const origin = 'https://catalog.example';
const get = (path, init) => new Request('https://unexpected-host.example'+path, init);

function app(opts={}) {
  const repo = opts.repository ?? {all:async()=>[item], one:async()=>item};
  return createCatalogue({origin, installUrl:'https://download.example/install',
    indexable:true, ...opts, repository:repo});
}

test('anonymous HTML has price, used status, canonical URL and on-app handoff only',async()=>{
  const r = await app()(get('/toys/'+id));
  const body = await r.text();
  assert.equal(r.status,200);
  assert.equal(r.headers.get('Cache-Control'),'no-store');
  assert.match(body,/Дерев’яний потяг/);
  assert.match(body,/350 грн/);
  assert.match(body,/Б\/у · вживана/);
  assert.match(body,/https:\/\/schema.org\/UsedCondition/);
  assert.match(body,/"priceCurrency":"UAH"/);
  assert.ok(body.includes(origin+'/toys/'+id));
  assert.ok(body.includes('toytown://listing/'+id));
  assert.ok(body.includes('https://download.example/install'));
  assert.doesNotMatch(body,/private-|unexpected-host/);
});

test('revoked listings disappear on next request without exposing old data',async()=>{
  let live=true;
  const handler=app({repository:{all:async()=>live?[item]:[],one:async()=>live?item:null}});
  assert.ok((await (await handler(get('/sitemap.xml'))).text()).includes(id));
  assert.equal((await handler(get('/toys/'+id))).status,200);
  live=false;
  const missing=await handler(get('/toys/'+id));
  assert.equal(missing.status,404);
  assert.match(missing.headers.get('x-robots-tag'),/noindex/);
  assert.ok(!(await (await handler(get('/sitemap.xml'))).text()).includes(id));
});

test('preview cannot be indexed; failure and invalid records fail closed',async()=>{
  const preview=app({indexable:false});
  const detail=await preview(get('/toys/'+id));
  assert.match(detail.headers.get('x-robots-tag'),/noindex/);
  assert.doesNotMatch(await (await preview(get('/sitemap.xml'))).text(),new RegExp(id));
  assert.equal((await app({repository:{one:async()=>({...item,condition:'new'})}})(get('/toys/'+id))).status,404);
  assert.equal((await app({repository:{one:async()=>{throw Error('private')}}})(get('/toys/'+id))).status,503);
  assert.throws(()=>createCatalogue({origin, indexable:true}),/install/);
});

test('escapes seller-written title both in visible HTML and the JSON-LD script', async()=>{
  const provided={...item,title:'Потяг </script><img src=x>'};
  const r=await app({repository:{one:async()=>provided}})(get('/toys/'+id));
  const body=await r.text();
  assert.ok(body.includes('&lt;/script&gt;&lt;img'));
  assert.ok(!body.includes('</script><img'));
  const json=body.match(/<script type="application\/ld\+json">(.*?)<\/script>/)[1];
  assert.equal(JSON.parse(json).name,provided.title);
});

test('web server queries only anonymous constrained RPCs and refuses a secret key',async()=>{
  const calls=[];
  const repo=createRepository({supabaseOrigin:'https://db.example',anonKey:'sb_publishable_test',fetcher:async (url,opts)=>{
    calls.push([url.pathname,opts]);
    return Response.json([item]);
  }});
  await repo.all();
  await repo.one(id);
  assert.deepEqual(calls.map(x=>x[0]),['/rest/v1/rpc/search_engine_toys','/rest/v1/rpc/search_engine_toy']);
  assert.deepEqual(JSON.parse(calls[1][1].body),{listing_id:id});
  assert.equal(calls[0][1].headers.Authorization,undefined);
  assert.throws(()=>createRepository({supabaseOrigin:'https://db.example',anonKey:'sb_secret_test'}),/public Supabase key/);
});
