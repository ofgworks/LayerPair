'use strict';
const LP = (() => {
  const presets = [
    ['Inverted bands', ['B'.repeat(10)+'W'.repeat(10),'W'.repeat(10)+'B'.repeat(10),'B'.repeat(10)+'W'.repeat(10),'W'.repeat(10)+'B'.repeat(10)]],
    ['Workshop mix', ['BBBBBBXXWWWW','WWWXXBBBBBBB','BBXXWWWWXXBB','BBBBBXXWWWWW','WWXXBBBBBBBB','BBBBBWWWXXBB']],
    ['Keep apart', ['BBBBBBBBBBBB','WWWWWWWWWWWW']],
    ['Mixed layers', ['BXXBBBBWWXXB','WWWBBBBBWWWW','BWXXBBXXWWWW','WXXBWWBBXXWW','BBWWXXBB']]
  ].map(([name,rows])=>({name,jobs:rows.map((layers,i)=>({id:String.fromCharCode(65+i),layers}))}));
  function better(a,b) {
    return !b || a.volume<b.volume || (a.volume===b.volume && (a.changes<b.changes ||
      (a.changes===b.changes && a.plates?.length<b.plates?.length)));
  }
  function plate(a,b,bw,wb){
    let layers='', states=[{last:'',volume:0,changes:0,sequence:''}];
    for(let i=0;i<Math.max(a.layers.length,b?.layers.length||0);i++){
      const u=a.layers[i],v=b?.layers[i], mask=u&&v&&u!==v?'X':u||v;
      layers+=mask;
      // Keep only the cheapest path ending in each possible final color.
      states=(mask==='X'?['BW','WB']:[mask]).map(order=>{
        let best;
        for(const s of states){
          let {last,volume,changes}=s;
          for(const c of order){
            if(last && last!==c){volume+=last==='B'?bw:wb;changes++}
            last=c;
          }
          const t={last,volume,changes,sequence:s.sequence+order};
          if(better(t,best)) best=t;
        }
        return best;
      });
    }
    return {ids:b?[a.id,b.id]:[a.id],layers,...states.reduce((x,y)=>better(y,x)?y:x)};
  }
  function plan(plates){
    return {plates,volume:plates.reduce((s,p)=>s+p.volume,0),changes:plates.reduce((s,p)=>s+p.changes,0)};
  }
  function solve(jobs,bw=150,wb=50){
    if(![bw,wb].every(n=>Number.isInteger(n)&&n>=1&&n<=9999)) throw Error('Use whole purge volumes from 1 to 9999.');
    if(!Array.isArray(jobs)||!jobs.length||jobs.length>12||jobs.some(j=>!j||typeof j.id!=='string'||!/^[A-L]$/.test(j.id)||typeof j.layers!=='string'||!/^[BWX]{1,200}$/.test(j.layers))||new Set(jobs.map(j=>j.id)).size!==jobs.length) throw Error('Use 1–12 unique jobs A–L with 1–200 B, W or X layers each.');
    const n=jobs.length, singles=jobs.map(j=>plate(j,null,bw,wb)), pairs=[], edges=[];
    for(let i=0;i<n;i++){
      pairs[i]=[];
      for(let j=i+1;j<n;j++){
        const p=pairs[i][j]=plate(jobs[i],jobs[j],bw,wb);
        edges.push({i,j,p,gain:singles[i].volume+singles[j].volume-p.volume});
      }
    }
    const queue=[], greedy=[], used=new Set();
    for(let i=0;i<n;i+=2)queue.push(pairs[i][i+1]||singles[i]);
    for(const {i,j,p,gain} of edges.sort((a,b)=>b.gain-a.gain)){
      if(gain>0&&!used.has(i)&&!used.has(j)){greedy.push(p);used.add(i);used.add(j)}
    }
    singles.forEach((p,i)=>{if(!used.has(i))greedy.push(p)});
    // Partition remaining job IDs exactly into singles and disjoint pairs.
    const memo=new Map([[0,plan([])]]);
    function visit(mask){
      if(memo.has(mask))return memo.get(mask);
      const i=31-Math.clz32(mask&-mask), rest=mask^(1<<i);
      let best=plan([singles[i],...visit(rest).plates]);
      for(let j=i+1;j<n;j++)if(rest&(1<<j)){
        const t=plan([pairs[i][j],...visit(rest^(1<<j)).plates]);
        if(better(t,best))best=t;
      }
      memo.set(mask,best);return best;
    }
    return {queue:plan(queue),separate:plan(singles),greedy:plan(greedy),optimal:visit((1<<n)-1)};
  }
  return {presets,solve};
})();
if(typeof module!=='undefined')module.exports=LP;
