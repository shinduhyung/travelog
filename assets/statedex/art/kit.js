/* StateLog 자유 배치 뼈대. 화면 짜임은 시안이 전부 정하고, 여기는 상태·지도·상세 창·숫자만 맡는다. 쓰는 법은 BRIEF2.md */
(function(){
var D=window.SL,$=function(i){return document.getElementById(i)};
var esc=function(s){return String(s==null?"":s).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/"/g,"&quot;")};
var qs=new URLSearchParams(location.search),calm=window.matchMedia("(prefers-reduced-motion:reduce)");
/* 앱 안에서 열리면 window.SLapp 이 있다: visited, t(글자), visit(코드,방문), details(코드), back() */
var A=window.SLapp;var T=function(x){return A&&x!=null?A.t(String(x)):x};
var BY={};D.regions.forEach(function(s){BY[s.code]=s});
/* 흩어진 작은 섬(안다만, 오키나와 등)은 가늘어 안 보이므로 섬마다 점으로 그린다. 아니면 null */
function dots(d,k,r){var A=0,x0=1e9,y0=1e9,x1=-1e9,y1=-1e9,P=[];
  d.split("M").slice(1).forEach(function(q){var n=(q.match(/-?[\d.]+/g)||[]).map(Number),a=0,l=1e9,t=1e9,R=-1e9,b=-1e9;
    for(var i=0;i<n.length;i+=2){var j=(i+2)%n.length;a+=n[i]*n[j+1]-n[j]*n[i+1];l=Math.min(l,n[i]);R=Math.max(R,n[i]);t=Math.min(t,n[i+1]);b=Math.max(b,n[i+1])}
    A+=Math.abs(a)/2;P.push({a:Math.abs(a),x:(l+R)/2,y:(t+b)/2});x0=Math.min(x0,l);x1=Math.max(x1,R);y0=Math.min(y0,t);y1=Math.max(y1,b)});
  if(A*k*k>60||A/((x1-x0)*(y1-y0)||1)>.05)return null;
  var o=[];P.sort(function(a,b){return b.a-a.a}).forEach(function(p){if(o.every(function(q){return Math.hypot(q.x-p.x,q.y-p.y)*k>r*2.2}))o.push(p)});return o}
D.shape=function(s,w,h,attr,cls){var k=Math.min(w/s.sw,h/s.sh);
  return '<svg class="'+(cls||"shape")+'" width="'+(s.sw*k).toFixed(1)+'" height="'+(s.sh*k).toFixed(1)+'" viewBox="0 0 '+s.sw+' '+s.sh+'" style="overflow:visible" aria-hidden="true"><path d="'+s.s+'" stroke-linejoin="round" '+(attr||'fill="currentColor"')+'/>'+(dots(s.s,k,4)||[]).map(function(p){return '<circle cx="'+p.x+'" cy="'+p.y+'" r="'+4/k+'" '+(attr||'fill="currentColor"')+'/>'}).join("")+'</svg>'};
D.esc=esc;D.by=BY;
D.num=function(n){return n==null?"":Number(n).toLocaleString("en-US")};
D.hash=function(c){var h=7;for(var i=0;i<c.length;i++)h=(h*31+c.charCodeAt(i))%9973;return h};
/* data-fit(한 줄)·data-wrap(여러 줄, 값=최대 높이px): 칸보다 크면 글자를 줄인다 */
function fit(root){
  root.querySelectorAll("[data-fit]").forEach(function(el){el.style.fontSize="";var kid=el.firstElementChild,cs=getComputedStyle(el),room=el.clientWidth-parseFloat(cs.paddingLeft)-parseFloat(cs.paddingRight);if(room<=0||!kid)return;
    var min=+el.dataset.fit||8,fs=parseFloat(cs.fontSize);for(var i=0;i<60&&kid.offsetWidth>room&&fs>min;i++){fs-=.5;el.style.fontSize=fs+"px"}});
  root.querySelectorAll("[data-wrap]").forEach(function(el){el.style.fontSize="";if(!el.clientWidth)return;var H=+el.dataset.wrap||999,fs=parseFloat(getComputedStyle(el).fontSize);
    for(var i=0;i<30&&fs>8&&(el.scrollWidth>el.clientWidth||el.offsetHeight>H);i++){fs-=.5;el.style.fontSize=fs+"px"}})}
/* 나라 지도. 너무 작은 곳은 점으로 표시 */
function landmap(w,h,cls,sel){var W=D.vb[2],H=D.vb[3],k=Math.min(w/W,h/H),u=1/k;
  var big=D.regions.slice().sort(function(a,b){var f=function(s){return(s.bb[2]-s.bb[0])*(s.bb[3]-s.bb[1])};return (a.code===sel)-(b.code===sel)||f(b)-f(a)});
  return '<svg class="land '+cls+'" width="'+(W*k).toFixed(1)+'" height="'+(H*k).toFixed(1)+'" viewBox="0 0 '+W+' '+H+'" aria-hidden="true">'
   +big.map(function(s){var tiny=Math.max(s.bb[2]-s.bb[0],s.bb[3]-s.bb[1])*k<(h<150?3:7)&&(!sel||s.code===sel);
     var is=!tiny&&(!sel||s.code===sel)&&dots(s.d,k,h<90?1.2:h<150?1.5:2.6);
     if(is)return is.map(function(p){return '<circle data-m="'+s.code+'" cx="'+p.x+'" cy="'+p.y+'" r="'+((h<90?1.2:h<150?1.5:2.6)*u).toFixed(1)+'" stroke-width="0"/>'}).join("");
     return tiny?'<circle data-m="'+s.code+'" cx="'+(s.bb[0]+s.bb[2])/2+'" cy="'+(s.bb[1]+s.bb[3])/2+'" r="'+((h<90?1.6:h<150?2:4)*u).toFixed(1)+'" stroke-width="'+((h<90?.3:1)*u).toFixed(2)+'"/>'
       :'<path data-m="'+s.code+'" d="'+s.d+'" stroke-width="'+((h<90?.35:.9)*u).toFixed(2)+'"/>'}).join("")+(sel&&Math.max(BY[sel].bb[2]-BY[sel].bb[0],BY[sel].bb[3]-BY[sel].bb[1])*k<14?'<circle cx="'+(BY[sel].bb[0]+BY[sel].bb[2])/2+'" cy="'+(BY[sel].bb[1]+BY[sel].bb[3])/2+'" r="'+11*u+'" style="fill:none;stroke:var(--accent)" stroke-width="'+1.6*u+'"/>':"")+'</svg>'}

window.SLkit=function(o){
  var N=D.regions.length,visited=new Set(A?A.visited:D.visited),open=null,root=document.documentElement,cells={},ready=false,un=o.unit;
  D.groups.forEach(function(g){g.codes.forEach(function(k){BY[k].g=g})});
  document.body.insertAdjacentHTML("beforeend",'<header class="bar"><button class="back" aria-label="Back"><svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M14.5 5 7.5 12l7 7"/></svg></button><h1>'+esc(T(D.country))+'</h1><span class="mini"><b data-n></b> / '+N+(A?'':' '+esc(un[1]))+'</span></header><main id="stage"></main><div class="sr" id="say" role="status"></div><div class="scrim" id="scrim"></div><div class="sheet" id="sheet" role="dialog" aria-modal="true" aria-labelledby="shName" tabindex="-1"><div class="grab"></div><div id="shBody"></div><div class="acts"><button class="close" id="shClose">'+esc(T("Close"))+'</button><button class="rm" id="shRemove">'+esc(A?T("Remove"):o.remove||"Remove "+un[0])+'</button></div></div>');
  var stage=$("stage"),sheet=$("sheet"),api={D:D,by:BY,N:N,stage:stage,calm:calm,esc:esc,
    has:function(k){return visited.has(k)},
    map:function(w,h){return landmap(w,h,"mm")},
    shape:D.shape,
    left:function(g){return g.codes.filter(function(k){return!visited.has(k)}).length},
    fit:fit,
    /* 가로로 넘기는 화면: 마우스 끌기와 휠 지원, 끌었을 때는 누름으로 치지 않음 */
    hscroll:function(el){var x0,s0,dn=false,mv=false;
      el.addEventListener("wheel",function(e){if(Math.abs(e.deltaY)>Math.abs(e.deltaX)){el.scrollLeft+=e.deltaY;e.preventDefault()}},{passive:false});
      el.addEventListener("pointerdown",function(e){if(e.pointerType!=="mouse")return;dn=true;mv=false;x0=e.clientX;s0=el.scrollLeft});
      window.addEventListener("pointermove",function(e){if(!dn)return;var d=e.clientX-x0;if(Math.abs(d)>5){mv=true;el.style.scrollSnapType="none"}if(mv)el.scrollLeft=s0-d});
      window.addEventListener("pointerup",function(){if(!dn)return;dn=false;el.style.scrollSnapType=""});
      el.addEventListener("click",function(e){if(mv){e.stopPropagation();e.preventDefault();mv=false}},true)},
    go:function(k){var c=cells[k];if(!c)return;c.scrollIntoView({behavior:calm.matches?"auto":"smooth",block:"center",inline:"center"});c.classList.remove("find");void c.getBoundingClientRect();c.classList.add("find");if(o.onFind)o.onFind(c,BY[k])},
    add:add,del:del,open:show};
  stage.innerHTML=o.html(api);
  stage.querySelectorAll("[data-code]").forEach(function(c){var k=c.dataset.code;if(cells[k])console.error("data-code 중복 "+k);cells[k]=c;c.classList.add("cell");c.classList.toggle("on",visited.has(k));if(c.tagName!=="BUTTON"){c.setAttribute("role","button");c.setAttribute("tabindex","0")}});
  D.regions.forEach(function(s){if(!cells[s.code])console.error("빠진 지역 "+s.code)});
  if(o.ranks&&o.ranks[o.ranks.length-1][0]!==N)console.error("ranks: 마지막 값은 "+N);
  function update(fresh){var n=visited.size,rk="",nx=null;
    (o.ranks||[]).forEach(function(m){if(n>=m[0])rk=m[1];else if(!nx)nx=m});
    var set=function(q,f){document.querySelectorAll(q).forEach(f)};
    set("[data-n]",function(e){e.textContent=n});set("[data-left]",function(e){e.textContent=N-n});set("[data-rank]",function(e){e.textContent=rk});
    set("[data-bar]",function(e){e.style.setProperty("--p",n/N)});
    D.groups.forEach(function(g,i){var c=g.codes.length-api.left(g);set('[data-gn="'+i+'"]',function(e){e.textContent=c+" / "+g.codes.length});set('[data-g="'+i+'"]',function(e){e.classList.toggle("full",c===g.codes.length)})});
    set("#stage .land [data-m]",function(p){var k=p.dataset.m;p.classList.toggle("v",visited.has(k));p.classList.toggle("new",k===fresh)});
    root.classList.toggle("alldone",n===N);
    Object.keys(cells).forEach(function(k){cells[k].setAttribute("aria-label",BY[k].name+(visited.has(k)?", collected. Open details":", not collected yet"))});
    if(o.onUpdate)o.onUpdate(api,n,fresh)}
  function play(c,cls,ms){clearTimeout(c._t);c.classList.remove("in","out");if(calm.matches)return;void c.getBoundingClientRect();c.classList.add(cls);c._t=setTimeout(function(){c.classList.remove(cls)},ms)}
  function add(k){if(visited.has(k))return;visited.add(k);if(A)A.visit(k,true);var c=cells[k];c.classList.add("on");play(c,"in",o.inMs||900);if(o.onAdd)o.onAdd(c,BY[k],api);if(navigator.vibrate)try{navigator.vibrate(18)}catch(_){}
    $("say").textContent=BY[k].name+" collected, "+visited.size+" of "+N;update(k)}
  function del(k){if(!visited.has(k))return;visited.delete(k);if(A)A.visit(k,false);cells[k].classList.remove("on");play(cells[k],"out",o.outMs||400);if(o.onRemove)o.onRemove(cells[k],BY[k],api);update()}
  function show(k){var s=BY[k],f=(o.facts?o.facts(s):[["Capital",s.capital],["Population",D.num(s.pop)],["Area",s.area?D.num(s.area)+" km\u00b2":""]]).filter(function(x){return x[1]!=null&&x[1]!==""}),sub=o.sub?o.sub(s):(s.nickname||s.type);open=k;
    $("shBody").innerHTML='<div class="big">'+o.big(s,api)+'</div><h2 id="shName">'+esc(T(s.name))+'</h2>'+(sub?'<p class="nick">'+esc(sub)+'</p>':'')+'<div class="where">'+landmap(112,112,"m3",k)+'<dl class="facts">'+f.map(function(x){return"<div><dt>"+esc(T(x[0]))+"</dt><dd>"+esc(x[1])+"</dd></div>"}).join("")+'</dl></div>'+(s.top.length?'<p class="see"><b>'+esc(T("Landmarks"))+'</b>'+s.top.slice(0,4).map(esc).join(", ")+'</p>':'');
    sheet.querySelectorAll("[data-m]").forEach(function(p){p.classList.toggle("v",p.dataset.m===k)});
    fit(sheet);sheet.scrollTop=0;root.classList.add("open");sheet.focus({preventScroll:true});if(o.onOpen)o.onOpen($("shBody"),s,api)}
  function hide(){if(!open)return;root.classList.remove("open");cells[open].focus({preventScroll:true});open=null}
  document.querySelector(".bar .back").onclick=function(){if(A)A.back()};if(A){$("shRemove").insertAdjacentHTML("beforebegin",'<button class="rm" id="shMore">'+esc(A.t("Details"))+'</button>');$("shMore").onclick=function(){A.details(open)}}$("scrim").onclick=hide;$("shClose").onclick=hide;$("shRemove").onclick=function(){var k=open;hide();if(!k)return;if(A&&A.remove)A.remove(k);else setTimeout(function(){del(k)},calm.matches?0:260)};
  document.addEventListener("keydown",function(e){if(open){if(e.key==="Escape")hide();if(e.key==="Tab"){e.preventDefault();(document.activeElement===$("shClose")?$("shRemove"):$("shClose")).focus()}}
    else if((e.key==="Enter"||e.key===" ")&&e.target.matches&&e.target.matches('.cell[role="button"]')){e.preventDefault();tapped(e.target)}});
  function tapped(c){var k=c.dataset.code;visited.has(k)?show(k):add(k)}
  stage.addEventListener("click",function(e){var c=e.target.closest("[data-code]");if(c)return tapped(c);var m=e.target.closest(".land [data-m]");if(m)api.go(m.dataset.m)});
  if(o.ready)o.ready(api);update();ready=true;fit(document.body);window.addEventListener("resize",function(){fit(document.body)});
  document.fonts.ready.then(function(){fit(document.body);if(o.fonts)o.fonts(api);document.body.dataset.ready="1"});
  window.SLapi=api;
};
})();
