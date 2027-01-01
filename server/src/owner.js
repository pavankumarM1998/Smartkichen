// The owner's page: look at new dishes, give them a photo, and let everyone have them.
// Dishes come from strangers' phones, so their text is only ever set as text, never as HTML.

const html = (nonce) => `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>CookGenie: new dishes</title>
<style>
:root{color-scheme:light dark;--bg:#f1f4f2;--card:#fff;--ink:#1b2420;--soft:#5a6761;--leaf:#0b7a50;--on:#fff;--red:#b3261e;--line:#d5ddd8}
@media(prefers-color-scheme:dark){:root{--bg:#0e1512;--card:#18211d;--ink:#e8efeb;--soft:#a5b2ab;--leaf:#6fcfa5;--on:#06251a;--red:#ffb4ab;--line:#33403a}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.5 system-ui,sans-serif}
main{max-width:760px;margin:auto;padding:20px 16px 60px}h1{font-size:24px;margin:0 0 4px}h2{font-size:20px;margin:0}
p{margin:6px 0}.soft{color:var(--soft);font-size:14px}
.card{background:var(--card);border-radius:16px;padding:16px;margin-top:14px}
input,textarea{width:100%;font:inherit;color:inherit;background:var(--bg);border:1px solid var(--line);border-radius:10px;padding:10px 12px}
button,.file{font:inherit;font-weight:600;border:1px solid var(--line);border-radius:999px;padding:9px 16px;background:transparent;color:var(--ink);cursor:pointer;min-height:44px}
button.main{background:var(--leaf);border-color:var(--leaf);color:var(--on)}button.red{color:var(--red)}button:disabled{opacity:.5}
button[aria-pressed=true]{background:var(--ink);color:var(--bg)}
button:focus-visible,input:focus-visible,textarea:focus-visible,summary:focus-visible,.file:focus-within{outline:3px solid var(--leaf);outline-offset:2px}
.row{display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin-top:12px}.file{display:inline-flex;align-items:center}.file input{position:absolute;opacity:0;width:1px;height:1px}
[hidden]{display:none!important}
img{width:100%;max-width:420px;aspect-ratio:4/3;object-fit:cover;border-radius:12px;display:block;margin-top:12px}
summary{cursor:pointer;font-weight:600;margin-top:12px;min-height:28px}ol,ul{margin:8px 0;padding-left:24px}#say{min-height:24px}
</style></head><body><main>
<h1>New dishes</h1><p class="soft" id="used"></p><p id="say" role="status"></p>
<form class="card" id="in"><label for="key">Owner key</label><div class="row"><input id="key" type="password" autocomplete="current-password" required></div>
<div class="row"><button class="main">Open</button></div></form>
<div id="all" hidden>
<form class="card" id="make"><label for="wish">Make a new dish</label>
<div class="row"><input id="wish" placeholder="a monsoon snack from Assam" maxlength="300"></div>
<div class="row"><button class="main">Make it</button><span class="soft">Leave it empty for a surprise. It takes about a minute.</span></div></form>
<div class="row" role="group" aria-label="Which dishes"><button data-state="new">Waiting</button><button data-state="ok">In the app</button><button data-state="out">Taken out</button></div>
<div id="list"></div></div></main>
<script nonce="${nonce}">
const $=(s)=>document.querySelector(s),el=(t,p={},...k)=>{const e=Object.assign(document.createElement(t),p);e.append(...k);return e};
let key=sessionStorage.getItem('key')||'',state='new';
const say=(s)=>$('#say').textContent=s;
const WHY={limit:'Today\\'s free units are used up. They start again at 05:30 Indian time.',busy:'The AI is busy. Try again in a minute.','wrong key':'That key is not right.'};
async function call(act,q={}){
  const r=await fetch('/owner/'+act,{method:'POST',headers:{'content-type':'application/json',authorization:'Bearer '+key},body:JSON.stringify(q)});
  const j=await r.json().catch(()=>({error:'no answer'}));
  if(!r.ok)throw new Error(WHY[j.error]||j.error||'Something went wrong');
  return j;
}
async function doing(words,work){
  const all=[...document.querySelectorAll('button')];all.forEach(b=>b.disabled=true);say(words);
  try{await work()}catch(e){say(e.message)}finally{all.forEach(b=>b.disabled=false)}
}
// Every photo leaves here as a small 4:3 JPEG, so phones load it quickly.
async function small(src){
  const i=new Image();i.src=src;await i.decode();
  const c=el('canvas',{width:960,height:720}),k=Math.max(960/i.width,720/i.height);
  c.getContext('2d').drawImage(i,(960-i.width*k)/2,(720-i.height*k)/2,i.width*k,i.height*k);
  return c.toDataURL('image/jpeg',.82).split(',')[1];
}
const type=(b)=>b.startsWith('/9j/')?'jpeg':b.startsWith('iVBOR')?'png':'webp';
function card(d){
  const x=d.dish,img=el('img',{alt:'Photo of '+x.titles.en,hidden:true});let fresh;
  const show=(b)=>{img.src='data:image/'+type(b)+';base64,'+b;img.hidden=false};
  if(d.photo)call('photo',{id:d.id}).then(r=>show(r.image)).catch(()=>{});
  const keep=async(s)=>{await call('save',{id:d.id,...(s?{state:s}:{}),...(fresh?{photo:fresh}:{})});fresh=undefined};
  const looks=el('textarea',{rows:2,value:x.photo||'',maxLength:300});looks.setAttribute('aria-label','How the photo should look');
  const b=(t,cls,f)=>{const e=el('button',{type:'button',textContent:t,className:cls});e.onclick=f;return e};
  const file=el('input',{type:'file',accept:'image/*'});
  file.onchange=()=>doing('Reading the photo…',async()=>{const u=URL.createObjectURL(file.files[0]);fresh=await small(u);URL.revokeObjectURL(u);show(fresh);say('Photo ready. It is kept when you save.')});
  const acts=el('div',{className:'row'});
  if(d.state!=='ok')acts.append(b('Put in the app','main',()=>doing('Translating and saving…',async()=>{await keep('ok');say(x.titles.en+' is now in the app for everyone.');await load()})));
  else acts.append(b('Save photo','main',()=>doing('Saving…',async()=>{await keep();say('Saved.')})));
  acts.append(b('Make a photo','',()=>doing('Making a photo…',async()=>{const r=await call('picture',{id:d.id,looks:looks.value});fresh=await small('data:image/'+type(r.image)+';base64,'+r.image);show(fresh);say('Like it? It is kept when you save. Or make another one.')})),
    el('label',{className:'file'},'Use my photo',file));
  if(d.state==='ok')acts.append(b('Take out','red',()=>doing('Taking it out…',async()=>{await keep('out');say('Taken out. Phones drop it the next time they look.');await load()})));
  if(d.state==='new')acts.append(b('Delete','red',()=>{if(confirm('Delete '+x.titles.en+'?'))doing('Deleting…',async()=>{await call('remove',{id:d.id});say('Deleted.');await load()})}));
  const li=(a)=>a.map(t=>el('li',{textContent:t}));
  return el('article',{className:'card'},el('h2',{textContent:x.titles.en}),
    el('p',{className:'soft',textContent:[Object.entries(x.titles).filter(([l])=>l!=='en').map(([,t])=>t).join(' · '),x.cuisine,x.prep+x.cook+' min',d.asked>1?'sent by '+d.asked+' people':''].filter(Boolean).join('  |  ')}),
    el('p',{textContent:x.why.en||''}),img,
    el('details',{},el('summary',{textContent:'Read the recipe ('+x.ingredients.length+' ingredients, '+x.steps.en.length+' steps)'}),
      el('ul',{},...li(x.ingredients.map(i=>i.name+': '+i.qty+' '+i.unit+(i.optional?' (optional)':'')))),
      el('ol',{},...li(x.steps.en.map(s=>s.text+(s.minutes?' ('+s.minutes+' min)':'')))),
      el('p',{className:'soft',textContent:'For '+x.serves+'. One serving: '+x.kcal+' kcal, '+x.protein+' g protein, about ₹'+x.cost+'. Check amounts, times and food safety before you share it.'})),
    el('details',{},el('summary',{textContent:'How the photo should look'}),looks),acts);
}
async function load(){
  const r=await call('list',{state});
  sessionStorage.setItem('key',key);$('#in').hidden=true;$('#all').hidden=false;
  $('#used').textContent='Free units used today: '+r.used+' of '+r.most;
  document.querySelectorAll('[data-state]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.state===state));
  $('#list').replaceChildren(...(r.dishes.length?r.dishes.map(card):[el('p',{className:'card',textContent:state==='new'?'Nothing is waiting. Make a dish above, or wait until someone shares one.':'Nothing here yet.'})]));
}
$('#in').onsubmit=(e)=>{e.preventDefault();key=$('#key').value.trim();doing('Opening…',async()=>{await load();say('')})};
$('#make').onsubmit=(e)=>{e.preventDefault();doing('Cooking up a new dish…',async()=>{await call('make',{text:$('#wish').value});state='new';await load();say('Done. Read it, give it a photo, then put it in the app.');$('#wish').value=''})};
document.querySelectorAll('[data-state]').forEach(b=>b.onclick=()=>{state=b.dataset.state;doing('Loading…',async()=>{await load();say('')})});
if(key)doing('Opening…',async()=>{await load();say('')});
</script></body></html>`;

export function page() {
  const nonce = crypto.randomUUID();
  return new Response(html(nonce), {
    headers: {
      'content-type': 'text/html; charset=utf-8',
      'cache-control': 'no-store',
      'content-security-policy': `default-src 'none'; script-src 'nonce-${nonce}'; style-src 'unsafe-inline'; img-src data: blob:; connect-src 'self'; form-action 'none'; frame-ancestors 'none'; base-uri 'none'`,
      'referrer-policy': 'no-referrer',
      'x-content-type-options': 'nosniff',
    },
  });
}
