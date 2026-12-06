import {createServer} from 'node:http';
import {createCatalogue} from './catalog.mjs';
const id = 'e0471926-7ae0-4f2a-82c9-18fe014eb427';
const item = {id, title:'Дерев’яний потяг (приклад)', price:350, condition:'used'};
const port = Number(process.env.PORT || 8787);
const origin = 'http://127.0.0.1:' + port;
const handle = createCatalogue({origin, indexable:false, repository:{
  all:async()=>[item], one:async key=>key===id?item:null,
}});
createServer(async (req,res)=>{
  const r=await handle(new Request(new URL(req.url,origin),{method:req.method}));
  res.writeHead(r.status,Object.fromEntries(r.headers));
  res.end(Buffer.from(await r.arrayBuffer()));
}).listen(port,'127.0.0.1',()=>console.log('Local, non-indexable preview: '+origin));
