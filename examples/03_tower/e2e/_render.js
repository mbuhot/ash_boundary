const { chromium } = require('playwright');
const fs=require('fs');
const IMG='/Users/michaelbuhot/src/mbuhot/ash_boundary/examples/03_tower/priv/static/img';
const OUT=process.env.OUT;
fs.mkdirSync(OUT,{recursive:true});
const files=fs.readdirSync(IMG).filter(f=>f.endsWith('.svg'));
const sizes=[56,76,100,119,120,121,140,169,200,208,240,302];
(async()=>{
  const b=await chromium.launch();
  for(const f of files){
    const data='data:image/svg+xml;base64,'+fs.readFileSync(IMG+'/'+f).toString('base64');
    for(const s of sizes){
      const h=Math.round(s*0.75);
      const p=await b.newPage({viewport:{width:s,height:h},deviceScaleFactor:1});
      await p.setContent(`<style>html,body{margin:0;padding:0;background:#fff}img{display:block;width:${s}px;height:${h}px;object-fit:cover}</style><img src="${data}">`);
      await p.waitForFunction(()=>{const i=document.querySelector('img');return i.complete&&i.naturalWidth>0;});
      await p.screenshot({path:`${OUT}/${f.replace('.svg','')}_${s}.png`});
      await p.close();
    }
  }
  await b.close();
})();
