/* 캐나다·호주 공용 동작. 나라 HTML은 SLcore({...})만 부른다.
 필수: unit:["province or territory","provinces and territories"](실제 행정 단위)  blank(s)  item(s)   (좌표계 173 x --ch)
 선택: sort(a,b) bigScale:1.6 sub(s)(그림의 실제 이름) facts(s)->[[제목,값],...](최대 3줄) mapH:230 allTitle
 SL.curve("x,y x,yc ...", 열림) 점을 부드럽게 잇는 길. 뒤에 c 를 붙인 점은 모서리
 지도는 core 가 그린다(맨 위 큰 지도, 스크롤하면 상단 작은 지도, 상세 창 위치 지도). */
(function(){
var D=window.SL,$=function(i){return document.getElementById(i)};
var esc=function(s){return String(s==null?"":s).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/"/g,"&quot;")};
var qs=new URLSearchParams(location.search),calm=window.matchMedia("(prefers-reduced-motion:reduce)");
/* 앱 안에서 열리면 window.SLapp 이 있다. kit.js 와 같다 */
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
D.curve=function(t,open){var p=t.trim().split(/\s+/).map(function(q){var a=q.replace("c","").split(",").map(Number);a.k=/c$/.test(q)?0:1/6;return a}),n=p.length,at=function(i){return open?p[Math.max(0,Math.min(n-1,i))]:p[(i+n)%n]},f=function(v){return +v.toFixed(1)},d="M"+p[0][0]+" "+p[0][1];
  for(var i=0;i<(open?n-1:n);i++){var a=at(i-1),b=at(i),c=at(i+1),e=at(i+2);d+="C"+[b[0]+(c[0]-a[0])*b.k,b[1]+(c[1]-a[1])*b.k,c[0]-(e[0]-b[0])*c.k,c[1]-(e[1]-b[1])*c.k,c[0],c[1]].map(f).join(" ")}return d+(open?"":"Z")};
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
window.SLcore=function(o){
  var N=D.regions.length,visited=new Set(A?A.visited:D.visited),unit=o.unit,open=null,filter=-1;
  var sort=o.sort||function(a,b){return a.name.localeCompare(b.name,"en")},one=!D.groups.length;
  var G=one?[{name:o.allTitle||"All "+unit[1],codes:D.regions.map(function(s){return s.code})}]:D.groups,gi={};
  G.forEach(function(g,i){g.list=g.codes.map(function(c){return BY[c]}).sort(sort);g.codes.forEach(function(c){gi[c]=i})});
  D.regions.slice().sort(sort).forEach(function(s,i){s.i=i+1});
  
  document.body.insertAdjacentHTML("beforeend",
  '<header class="bar" id="bar"><button class="back" aria-label="Back"><svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M14.5 5 7.5 12l7 7"/></svg></button><h1>'+esc(T(D.country))+'</h1><div class="now"><span class="mini" id="mini"></span>'+landmap(52,34,"m2")+'</div></header>'
  +'<div class="hero" id="hero"><div class="count"><b id="n"></b><span>of '+N+" "+esc(unit[1])+'</span></div><div class="map">'+landmap(350,o.mapH||230,"m1")+'</div><div class="track"><i id="done"></i></div>'+'</div>'
  +'<div class="tabs" id="racks"'+(one?" hidden":"")+'></div><main id="wall"></main><div class="foot"></div><div class="sr" id="say" role="status"></div>'
  +'<div class="scrim" id="scrim"></div><div class="sheet" id="sheet" role="dialog" aria-modal="true" aria-labelledby="shName" tabindex="-1"><div class="grab"></div><div id="shBody"></div><div class="acts"><button class="close" id="shClose">'+esc(T("Close"))+'</button><button class="rm" id="shRemove">'+esc(T("Remove"))+'</button></div></div>');
  var wall=$("wall"),racks=$("racks"),cells={},rail=[],secs=[],root=document.documentElement,sheet=$("sheet");
  racks.innerHTML='<button class="rk sel" data-g="-1">All</button>';
  G.forEach(function(g,i){
    var sec=document.createElement("section");
    sec.innerHTML='<div class="rail"><h2>'+esc(g.name)+'</h2><span class="ok"><svg width="12" height="12" viewBox="0 0 12 12" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M2.500 6.300 5 8.700l4.500-5.200"/></svg></span><span class="cnt"></span></div><div class="grid">'
      +g.list.map(function(s){return '<button class="cell'+(visited.has(s.code)?" on":"")+'" data-code="'+s.code+'"><div class="art"><div class="blank">'+o.blank(s)+'</div><div class="item">'+o.item(s)+'</div></div></button>'}).join("")+'</div>';
    wall.appendChild(sec);secs[i]=sec;rail[i]=sec.querySelector(".rail");
    racks.insertAdjacentHTML("beforeend",'<button class="rk" data-g="'+i+'">'+esc(g.short||g.name)+'</button>')});
  document.querySelectorAll(".cell").forEach(function(c){cells[c.dataset.code]=c});
  function size(){var c=wall.querySelector("section:not([hidden]) .cell");if(c)root.style.setProperty("--k",(c.offsetWidth/173).toFixed(4))}
  function got(g){return g.list.filter(function(s){return visited.has(s.code)}).length}
  function update(fresh){
    var n=visited.size;$("n").textContent=n;$("mini").innerHTML="<b data-n>"+n+"</b> / "+N;root.classList.toggle("alldone",n===N);$("done").style.width=n/N*100+"%";
    
    document.querySelectorAll(".bar [data-m],.hero [data-m]").forEach(function(p){var c=p.dataset.m;p.classList.toggle("v",visited.has(c));p.classList.toggle("new",c===fresh);p.classList.toggle("dim",filter>=0&&gi[c]!==filter)});
    Object.keys(cells).forEach(function(k){cells[k].setAttribute("aria-label",BY[k].name+(visited.has(k)?", collected. Open details":", not collected"))});
        G.forEach(function(g,i){var c=got(g),t=g.list.length,left=t-c,rl=rail[i];
      rl.querySelector(".cnt").textContent=c+" of "+t;rl.classList.toggle("full",!left);});}
  function play(c,cls,ms){clearTimeout(c._t);c.classList.remove("in","out");if(calm.matches)return;void c.offsetWidth;c.classList.add(cls);c._t=setTimeout(function(){c.classList.remove(cls)},ms)}
  function add(code){if(visited.has(code))return;var c=cells[code];visited.add(code);if(A)A.visit(code,true);c.classList.add("on");play(c,"in",o.inMs||400);
    if(navigator.vibrate)try{navigator.vibrate(18)}catch(_){}
    $("say").textContent=BY[code].name+" collected, "+visited.size+" of "+N;update(code)}
  function del(code){if(!visited.has(code))return;visited.delete(code);if(A)A.visit(code,false);cells[code].classList.remove("on");play(cells[code],"out",o.outMs||400);$("say").textContent=BY[code].name+" removed";update()}
  function show(code){
    var s=BY[code],k=o.bigScale||1.6,f=(o.facts?o.facts(s):[["Capital",s.capital],["Population",D.num(s.pop)],["Area",s.area?D.num(s.area)+" km²":""]]).filter(function(x){return x[1]!=null&&x[1]!==""}),sub=o.sub?o.sub(s):"";open=code;
    $("shBody").innerHTML='<div class="big" style="width:'+173*k+'px;height:calc(var(--ch)*'+k+');--bk:'+k+'"><div class="art"><div class="item">'+o.item(s)+'</div></div></div><h2 id="shName">'+esc(T(s.name))+'</h2>'+(sub?'<p class="nick">'+esc(sub)+'</p>':'')
      +'<div class="where">'+landmap(112,112,"m3",code)+'<dl class="facts">'+f.map(function(x){return"<div><dt>"+esc(T(x[0]))+"</dt><dd>"+esc(x[1])+"</dd></div>"}).join("")+'</dl></div>'
      +(s.top.length?'<p class="see"><b>'+esc(T("Landmarks"))+'</b>'+s.top.slice(0,4).map(esc).join(", ")+'</p>':'');
    sheet.querySelectorAll("[data-m]").forEach(function(p){p.classList.toggle("v",p.dataset.m===code)});
    fit(sheet);sheet.scrollTop=0;root.classList.add("open");sheet.focus({preventScroll:true})}
  function hide(){if(!open)return;root.classList.remove("open");cells[open].focus({preventScroll:true});open=null}
  document.querySelector(".bar .back").onclick=function(){if(A)A.back()};if(A){$("shRemove").insertAdjacentHTML("beforebegin",'<button class="rm" id="shMore">'+esc(A.t("Details"))+'</button>');$("shMore").onclick=function(){A.details(open)}}$("scrim").onclick=hide;$("shClose").onclick=hide;
  $("shRemove").onclick=function(){var c=open;hide();if(!c)return;if(A&&A.remove)A.remove(c);else setTimeout(function(){del(c)},calm.matches?0:260)};
  document.addEventListener("keydown",function(e){if(!open)return;if(e.key==="Escape")hide();if(e.key==="Tab"){e.preventDefault();(document.activeElement===$("shClose")?$("shRemove"):$("shClose")).focus()}});
  wall.addEventListener("click",function(e){var c=e.target.closest(".cell");if(c)visited.has(c.dataset.code)?show(c.dataset.code):add(c.dataset.code)});
  function setFilter(i){filter=i;secs.forEach(function(s,j){s.hidden=i>=0&&i!==j});[].forEach.call(racks.children,function(k){k.classList.toggle("sel",+k.dataset.g===i)});size();fit(wall);update()}
  racks.addEventListener("click",function(e){var k=e.target.closest(".rk");if(k)setFilter(+k.dataset.g)});
  function go(el,pad){window.scrollTo({top:el.getBoundingClientRect().top+window.scrollY-pad,behavior:calm.matches?"auto":"smooth"})}
  /* 지도에서 누르면 그 물건으로 이동 */
  $("hero").addEventListener("click",function(e){var p=e.target.closest("[data-m]");if(!p)return;var c=cells[p.dataset.m];if(filter>=0&&filter!==gi[p.dataset.m])setFilter(-1);go(c,220);c.classList.remove("find");void c.offsetWidth;c.classList.add("find")});
  var stick=function(){$("bar").classList.toggle("stuck",window.scrollY>$("hero").offsetHeight*.72)};window.addEventListener("scroll",stick,{passive:true});
  size();window.addEventListener("resize",size);update();fit(document.body);stick();
  if(document.fonts&&document.fonts.ready)document.fonts.ready.then(function(){size();fit(document.body);document.body.dataset.ready="1"});
  function find(k){var c=cells[k];if(!c)return;if(filter>=0&&filter!==gi[k])setFilter(-1);go(c,220);c.classList.remove("find");void c.offsetWidth;c.classList.add("find")}
  window.SLapi={N:N,add:add,del:del,go:find,has:function(k){return visited.has(k)}};
  var tap=(qs.get("tap")||"").toUpperCase(),op=(qs.get("open")||"").toUpperCase();   /* 검수용 */
  if(tap)setTimeout(function(){(tap==="ALL"?Object.keys(cells):tap.split(",")).forEach(function(k){if(cells[k])add(k)})},400);
  if(cells[op])setTimeout(function(){show(op)},400);
};
})();
