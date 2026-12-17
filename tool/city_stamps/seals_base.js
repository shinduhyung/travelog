/* 직접 그린 도시 도장 (200x200, 흑백 잉크) */
const INK='#1D2127', PAPER='#FCFBF7';
let SID=0;
const R=n=>Array.from({length:n},(_,i)=>i);
const L=(d,w=1.6,fill='none')=>`<path d="${d}" fill="${fill}" stroke="${INK}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`;
const F=d=>`<path d="${d}" fill="${INK}"/>`;
const T=(t,x,y,size,o={})=>`<text x="${x}" y="${y}" text-anchor="middle" font-family="${o.f||'Georgia,serif'}" font-size="${size}" font-weight="${o.w||900}" letter-spacing="${o.ls||0}" fill="${o.c||INK}">${t}</text>`;
const arcText=(id,d,t,size,ls)=>`<path id="${id}" d="${d}" fill="none"/><text font-family="Georgia,serif" font-size="${size}" font-weight="900" letter-spacing="${ls}" fill="${INK}"><textPath href="#${id}" startOffset="50%" text-anchor="middle">${t}</textPath></text>`;
const star=(x,y,r)=>F('M'+R(10).map(i=>{const a=-Math.PI/2+i*Math.PI/5,k=i%2?r*.42:r;return (x+k*Math.cos(a)).toFixed(1)+' '+(y+k*Math.sin(a)).toFixed(1)}).join('L')+'Z');

function london(u){
  const win=(x,y,h)=>L(`M${x} ${y+h}V${y+2}q2 -3 4 0V${y+h}`,1);
  const scene=
   // 하늘
   L('M40 76q6-7 13-2q6-8 15-1q7-1 7 4H40z',1.1)+L('M128 62q5-6 11-2q5-6 12 0q6 0 6 4h-30z',1.1)+
   L('M58 54l4 3l4-3M70 62l3 2.5l3-2.5',1.2)+
   // 타워 브리지 (왼쪽)
   [44,68].map(x=>L(`M${x} 142V108h11v34`,1.5,PAPER)+L(`M${x-1} 108l6.5-13l6.5 13z`,1.3,PAPER)+L(`M${x+5.5} 95v-5`,1.2)+win(x+3.5,113,9)+win(x+3.5,127,9)).join('')+
   L('M55 112h13M55 117h13',1.2)+L('M32 132q8-2 12-18M79 114q4 16 12 18',1.3)+L('M30 134h62',2.2)+
   // 의사당 (오른쪽)
   L('M112 142v-30h54v30',1.5,PAPER)+R(9).map(i=>L(`M${116+i*6} 112v-${i%2?7:12}l1.5-4l1.5 4v${i%2?7:12}`,.9)).join('')+R(8).map(i=>win(116+i*6.3,118,9)+win(116+i*6.3,131,8)).join('')+L('M112 129h54',1)+
   // 엘리자베스 타워 (가운데)
   L('M87 148V106h26v42',1.8,PAPER)+R(3).map(i=>L(`M${93+i*7} 108v38`,.9)).join('')+R(4).map(i=>L(`M87 ${114+i*9}h26`,.8)).join('')+
   L('M83 106V82h34v24z',2,PAPER)+`<circle cx="100" cy="94" r="10" fill="${PAPER}" stroke="${INK}" stroke-width="1.8"/>`+R(12).map(i=>L(`M${100+8.3*Math.cos(i*Math.PI/6)} ${94+8.3*Math.sin(i*Math.PI/6)}L${100+6.6*Math.cos(i*Math.PI/6)} ${94+6.6*Math.sin(i*Math.PI/6)}`,.8)).join('')+L('M100 88v6l5 3',1.6)+
   L('M85 82l2-10h26l2 10z',1.6,PAPER)+R(5).map(i=>win(89+i*4.8,73,8)).join('')+
   F('M87 72L96 54h8l9 18z')+L('M91 68h18M93 63h14',.8).replace(INK,PAPER)+L('M96 54l4-16l4 16z',1.4,PAPER)+L('M100 38v-7M97 34h6',1.4)+
   // 템스강
   R(4).map(i=>L(`M${34+i*5} ${149+i*5.5}`+R(Math.floor((132-i*10)/12)).map(()=>'q3-3 6 0t6 0').join(''),i?1:1.8)).join('');
  return `<circle cx="100" cy="100" r="96" fill="none" stroke="${INK}" stroke-width="5"/><circle cx="100" cy="100" r="90" fill="none" stroke="${INK}" stroke-width="1.2"/><circle cx="100" cy="100" r="70" fill="none" stroke="${INK}" stroke-width="2"/>`+
   arcText(u+'a','M22 100A78 78 0 0 1 178 100','LONDON',20,6)+arcText(u+'b','M15 100A85 85 0 0 0 185 100','UNITED KINGDOM',11.5,2.5)+star(21,100,6)+star(179,100,6)+
   `<clipPath id="${u}c"><circle cx="100" cy="100" r="68.5"/></clipPath><g clip-path="url(#${u}c)">${scene}</g>`;
}

function paris(u){
  // 우표 톱니 테두리
  const side=(x,y,dx,dy,n)=>R(n).map(i=>`A5 5 0 0 0 ${x+dx*(i+1)} ${y+dy*(i+1)}`).join('');
  const frame=L('M26 6'+side(26,6,12.33,0,12)+side(174,6,0,12.53,15)+side(174,194,-12.33,0,12)+side(26,194,0,-12.53,15)+'Z',2.2)+L('M34 15h132v170H34z',2.6)+L('M38 19h124v162H38z',.9);
  const lx=y=>{const t=[[34,97],[60,94],[82,90],[104,84],[128,73],[150,58]];for(let i=1;i<t.length;i++)if(y<=t[i][0]){const[a,b]=t[i-1],[c,d]=t[i];return b+(d-b)*(y-a)/(c-a)}return 58};
  const lattice=[[40,52],[52,64],[64,76],[88,100],[100,112],[116,128]].map(([a,b])=>L(`M${lx(a)} ${a}L${200-lx(b)} ${b}M${200-lx(a)} ${a}L${lx(b)} ${b}M${lx(b)} ${b}H${200-lx(b)}`,.9)).join('');
  const rays=R(19).map(i=>{const a=Math.PI+(i*Math.PI/18);return L(`M${100+30*Math.cos(a)} ${100+30*Math.sin(a)}L${100+95*Math.cos(a)} ${100+95*Math.sin(a)}`,.55)}).join('');
  const roof=(x,w,h)=>L(`M${x} 150v-${h}h${w}v${h}`,1.3,PAPER)+F(`M${x-1} ${150-h}l3-7h${w-4}l3 7z`)+L(`M${x+4} ${143-h}v-5h3v5`,1)+R(Math.floor(w/7)).map(i=>L(`M${x+4+i*7} ${155-h}v4M${x+4+i*7} ${163-h}v4`,1.3)).join('');
  const scene=rays+
   `<g transform="translate(100 150) scale(.87) translate(-100 -150)"><path d="M97 34L94 60L90 82L84 104L73 128L58 150H76Q100 104 124 150H142L127 128L116 104L110 82L106 60L103 34Z" fill="${PAPER}"/>`+
   L('M97 34C95 70 88 118 58 150M103 34C105 70 112 118 142 150',2.6)+L('M76 150Q100 104 124 150',2.2)+L('M82 150Q100 115 118 150',.9)+lattice+
   F('M86 80h28v5H86z')+F('M70 126h60v6H70z')+F('M94 33h12v4H94z')+L('M100 33V23M97 28h6',1.4)+`</g>`+
   roof(40,19,22)+roof(59,14,15)+roof(127,14,17)+roof(141,19,24)+
   R(9).map(i=>`<circle cx="${77+i*5.8}" cy="${148+(i%2)*2}" r="3.6" fill="${INK}"/>`).join('')+L('M38 151h124',2);
  return frame+T('RÉPUBLIQUE · FRANÇAISE',100,31,6.8,{ls:.7})+`<clipPath id="${u}c"><path d="M40 152V80C40 46 66 36 100 36C134 36 160 46 160 80V152Z"/></clipPath>`+
   `<g clip-path="url(#${u}c)">${rays}</g>${scene.slice(rays.length)}`+
   T('PARIS',103,176,26,{ls:9})+L('M44 167l6 0M150 167l6 0',2);
}

function tokyo(u){
  const scallop='M'+R(17).map(i=>{const a=i*Math.PI/8;return (100+89*Math.cos(a)).toFixed(1)+' '+(100+89*Math.sin(a)).toFixed(1)}).map((p,i)=>i?`A19 19 0 0 1 ${p}`:p).join('')+'Z';
  const blossom=(x,y,r)=>R(5).map(i=>`<ellipse cx="${x}" cy="${y-r*.62}" rx="${r*.44}" ry="${r*.62}" fill="${PAPER}" stroke="${INK}" stroke-width="1.3" transform="rotate(${i*72} ${x} ${y})"/>`).join('')+`<circle cx="${x}" cy="${y}" r="${r*.22}" fill="${INK}"/>`;
  const sun=`<circle cx="100" cy="78" r="35" fill="none" stroke="${INK}" stroke-width="1.6"/>`+R(9).map(i=>{const y=50+i*7,h=Math.sqrt(Math.max(0,35*35-(y-78)**2));return L(`M${100-h} ${y}H${100+h}`,.7)}).join('');
  const fuji=`<path d="M22 142Q60 128 86 82Q92 78 97 81Q103 76 108 81L113 80Q140 128 178 142Z" fill="${PAPER}"/>`+L('M22 142Q60 128 86 82Q92 78 97 81Q103 76 108 81L113 80Q140 128 178 142',2.4)+
   F('M86 82Q92 78 97 81Q103 76 108 81L113 80L124 100L116 96L112 108L105 97L99 112L93 99L86 107L84 97L75 100Z');
  const tower=L('M46 144Q56 120 58 84M74 144Q64 120 62 84',2)+[96,108,120,132].map((y,i)=>L(`M${56-i*1.9} ${y}L${65+i*2.2} ${y+11}M${64+i*1.9} ${y}L${55-i*2.2} ${y+11}`,.8)).join('')+F('M54 108h12v5H54z')+F('M57 90h6v4h-6z')+L('M60 84V60M58 70h4',1.6);
  const pagoda=R(5).map(i=>{const y=92+i*11,w=9+i*2.6;return F(`M${142-w-4} ${y+2}Q142 ${y-1} ${142} ${y-6}Q142 ${y-1} ${142+w+4} ${y+2}L${142+w} ${y+4}H${142-w}Z`)+L(`M${142-w*.55} ${y+4}v6M${142+w*.55} ${y+4}v6M142 ${y+4}v6`,1.1)}).join('')+L('M142 86V68M139 72h6M139 77h6M139 82h6',1.3);
  const waves=R(3).map(row=>R(12).map(i=>{const x=24+i*15+(row%2)*7.5,y=146+row*6.5;return [7.5,5,2.5].map(r=>`<path d="M${x-r} ${y}A${r} ${r} 0 0 1 ${x+r} ${y}" fill="${r===7.5?PAPER:'none'}" stroke="${INK}" stroke-width="1"/>`).join('')}).join('')).join('');
  return L(scallop,3.4)+`<circle cx="100" cy="100" r="82" fill="none" stroke="${INK}" stroke-width="1.6"/><clipPath id="${u}c"><circle cx="100" cy="100" r="80"/></clipPath><g clip-path="url(#${u}c)">${sun}${fuji}${tower}${pagoda}${waves}<path d="M0 160H200V200H0Z" fill="${PAPER}"/>${L('M26 160H174',2)}</g>`+
   T('東',100,37,19,{f:"'Yu Mincho','MS Mincho',serif"})+T('京',100,56,19,{f:"'Yu Mincho','MS Mincho',serif",c:INK})+
   T('TOKYO',100,175,12.5,{ls:4})+blossom(37,62,11)+blossom(52,46,7)+blossom(163,60,9);
}
const SEAL={London:london,Paris:paris,Tokyo:tokyo};
/* 고무도장 질감: 선을 살짝 흔들고 잉크가 덜 묻은 점을 만든다 */
function seal(city,size,rot=0){
  const u='k'+(SID++);
  return `<svg width="${size}" height="${size}" viewBox="0 0 200 200" style="transform:rotate(${rot}deg);flex:none;overflow:visible"><defs><filter id="${u}f" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".55" numOctaves="2" seed="${city.length}" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="1.6" result="d"/><feTurbulence type="fractalNoise" baseFrequency=".09" numOctaves="3" seed="${city.length+4}" result="m"/><feColorMatrix in="m" type="matrix" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -1.3 1.72" result="a"/><feComposite in="d" in2="a" operator="in"/></filter></defs><g filter="url(#${u}f)">${SEAL[city](u)}</g></svg>`;
}
