// Run with Node.js. Independent exhaustive oracle for small inputs.
const {presets,solve}=require('./engine'),assert=require('node:assert/strict');
let seed=20261220;
function random(n){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return Math.floor(seed/4294967296*n)}
function generate(n,m){
  return Array.from({length:n},(_,i)=>{
    let layers='';
    while(layers.length<m)layers+='BWX'[random(3)].repeat(1+random(5));
    return {id:String.fromCharCode(65+i),layers:layers.slice(0,m)};
  });
}
function cost(a,b){
  let all=[''];
  for(let i=0;i<Math.max(a.length,b.length);i++){
    const c=[a[i],b[i]].filter(Boolean).join('');
    const choices=/X|BW|WB/.test(c)?['BW','WB']:[c[0]];
    all=all.flatMap(prefix=>choices.map(x=>prefix+x));
  }
  return Math.min(...all.map(s=>(s.match(/BW/g)||[]).length*150+(s.match(/WB/g)||[]).length*50));
}
function exhaustive([first,...rest]){
  if(!first)return 0;
  return Math.min(cost(first.layers,'')+exhaustive(rest),...rest.map((j,i)=>cost(first.layers,j.layers)+exhaustive(rest.filter((_,k)=>i!==k))));
}
for(let i=0;i<100;i++){
  const jobs=generate(1+random(6),1+random(5));
  assert.equal(solve(jobs).optimal.volume,exhaustive(jobs));
}
assert.equal(solve(presets[2].jobs).optimal.plates.length,2);
assert.equal(solve([{id:'A',layers:'WB'}],120,14).optimal.volume,14);
assert.equal(solve([{id:'A',layers:'X'}],120,14).optimal.volume,14);
for(const input of [[],[{id:'A',layers:'Q'}],Array(2).fill({id:'A',layers:'W'})])assert.throws(()=>solve(input));
assert.throws(()=>solve(presets[0].jobs,0,50));
const keys=['queue','separate','greedy','optimal'], totals=Object.fromEntries(keys.map(k=>[k,0]));
let wins=0;
for(let i=0;i<500;i++){
  const jobs=generate(8,20),plans=solve(jobs);
  for(const k of keys){
    const p=plans[k];
    assert.deepEqual(p.plates.flatMap(x=>x.ids).sort(),jobs.map(j=>j.id));
    assert(p.volume>=plans.optimal.volume);
    totals[k]+=p.volume;
  }
  if(plans.greedy.volume>plans.optimal.volume)wins++;
}
console.log('100 exhaustive checks, 7 edge checks, 500 synthetic queues passed');
console.log({totals,wins,greedyReduction:100*(1-totals.optimal/totals.greedy)});
