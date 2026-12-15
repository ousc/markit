if (!document.querySelector("#engine").dataset.renderer)
/* Project each layer, trace and light into a shared perspective camera. */
(() => {
  const canvas = document.querySelector('#engine');
  const ctx = canvas.getContext('2d', {alpha:true});
  if (!ctx) return;
  canvas.dataset.renderer='canvas';
  const logo = document.querySelector('header .brand img');
  logo.addEventListener('load',()=>draw(clock),{once:true});
  const pause = document.querySelector('#pause');
  const modeButtons = [...document.querySelectorAll('#targets button')];
  const quiet = window.matchMedia('(prefers-reduced-motion: reduce)');
  let autoplay = !quiet.matches, frame, present = true;
  let clock = 0, previous = 0, target = 0, zoom = 0, x = 0, y = 0, mx = 0, my = 0;
  const tau = Math.PI * 2, sin = Math.sin, cos = Math.cos;
  const {min,max,abs} = Math;
  const viewW = 740, viewH = 570;
  const mint = '#71ffd8', lime = '#3a9fff';
  const ctxFont = 'Menlo,Consolas,monospace';
  let seed = 139;
  const rnd = () => ((seed = (1664525*seed+1013904223)>>>0)/4294967296);
  const dust = Array.from({length:180},()=>[rnd()*740,rnd()*570,rnd(),rnd()]);
  const pads = Array.from({length:32},()=>[rnd(),rnd(),rnd()]);
  const coords = [[-1,-1],[1,-1],[1,1],[-1,1]];
  const facet = [[-1,-.88],[-.88,-1],[.88,-1],[1,-.88],[1,.88],[.88,1],[-.88,1],[-1,.88]];
  const clamp = (v,a=0,b=1) => max(a,min(v,b));
  let ca, sa, ce, se;
  function project(a,h,b) {
    const lateral = ca*a - sa*b;
    const depth = sa*a + ca*b;
    const d = 1130/(1130-depth*ce-h*se);
    return [370 + lateral*d,266 + (depth*se - h*ce)*d];
  }
  function poly(points,fill,stroke,width=1,closed=true) {
    ctx.beginPath();
    ctx.moveTo(...points[0]);
    for(let i=1;i<points.length;i++) ctx.lineTo(...points[i]);
    if (closed) ctx.closePath();
    if (fill) {ctx.fillStyle = fill;ctx.fill()}
    if (stroke) {ctx.strokeStyle=stroke;ctx.lineWidth=width;ctx.stroke()}
  }
  function line(points,color,width=1){poly(points,null,color,width,false)}
  function glow(a,b,r,color) {
    const gradient=ctx.createRadialGradient(a,b,0,a,b,r);
    gradient.addColorStop(0,color);gradient.addColorStop(1,'transparent');
    ctx.fillStyle=gradient;ctx.fillRect(a-r,b-r,r*2,r*2);
  }
  function pixel(a,b,r,c){ctx.fillStyle=c;ctx.fillRect(a-r*.5,b-r*.5,r,r)}
  function gradient(a,b,c,d,...colors){
    const g=ctx.createLinearGradient(a,b,c,d);
    colors.forEach((v,i)=>g.addColorStop(i/(colors.length-1),v));
    return g;
  }
  function loop(r,h) {return facet.map(([a,b])=>project(a*r,h,b*r))}
  function ring(r,h,from=0,length=1) {
    const points=[];
    for(let n=0;n<=90*length;n++) points.push(project(r*cos(tau*(from+n/90)),h,r*sin(tau*(from+n/90))));
    return points;
  }
  function node(at,r,bright=mint){glow(...at,r*6,'#4affc565');pixel(...at,r,bright)}
  function trace(points,phase,color,energy,weight=1) {
    line(points,color,weight);
    const n=points.length-1;
    for(let i=0;i<9;i++){
      const p=((phase+99-i*.012)%1)*n,j=Math.floor(p);
      const f=p-j,a=points[j],b=points[j+1];
      const pos=[a[0]+(b[0]-a[0])*f,a[1]+(b[1]-a[1])*f];
      if(i===0 && energy>.55)glow(...pos,9,'#68ffcb68');
      pixel(...pos,1.4+energy*1.4,'rgba(146,255,223,'+(1-i/9)*energy+')');
    }
  }
  function base(t){
    const h=-132;
    for(let i=-11;i<=11;i++){
      const c='rgba(84,172,156,'+(.105-.006*abs(i))+')';
      line([project(i*37,h,-410),project(i*37,h,410)],c,.8);
      line([project(-410,h,i*37),project(410,h,i*37)],c,.8);
    }
    ctx.setLineDash([3,6]);line(ring(260,h), '#4477ff88');ctx.setLineDash([]);
    line(ring(238,h), '#2279e977');
    for(let i=0;i<100;i++){
      const a=tau*i/100;
      const r=i%5?244:251;
      line([project(240*cos(a),h,240*sin(a)),project(r*cos(a),h,r*sin(a))],i%5?'#38625aab':'#60b1ffaa',1);
    }
    for(let j=0;j<4;j++) {
      const phi = t*.046+j/4;
      line(ring(238,h,phi,.08),'#57ffb7cc',2);
      node(project(238*cos(tau*phi),h,238*sin(tau*phi)),3);
    }
    for(let k=0;k<4;k++) {
      const f=k%2===0?1:-1;
      const v=(a,b)=>k<2?project(a*f,h,b):project(b,h,a*f);
      for(let j=0;j<13;j++){
        const s=(j-6)*14;
        const offset=(j-6)*8-5;
        const points=[v(127,s),v(163+abs(offset),s),v(200+abs(offset),s+offset),v(294+abs(offset),s+offset),v(400,s+offset*2)];
        if(k===0||k===2)points.reverse();
        trace(points,(t*.24+j*.18+k*.41)%1,'#2874da91',j%3===0?.9:.28,.9);
      }
    }
  }
  function wafer(r,h,thick,core,lit) {
    const top=loop(r,h),bot=loop(r,h-thick);
    const edge=core?'#aeffe6':'#418cfa';
    for(let i=3;i<7;i++){
      const wall=[top[i],top[i+1],bot[i+1],bot[i]];
      const face=core?gradient(...top[i],...top[i+1],'#2c78ff','#024aca','#0aadff','#42ffea'):
        gradient(...top[i],...top[i+1],'#2362ab','#091939','#123669','#589eff','#14305a');
      poly(wall,face,edge,.85);
      for(let j=0;j<3;j++) {
        const l=loop(r,h-(thick*(j+1)/4));
        line([l[i],l[i+1]],core?'#072e2977':'#040c11a0',.8);
      }
    }
    const fill=core?gradient(215,170,467,300,'#092172','#1254ed','#10a5ff','#021f56'):
      gradient(170,190,520,330,'#132d58ee','#08132af9','#112758fb','#184387');
    poly(top,fill,edge,1.3);
    poly(loop(r-4,h),null,core?'#b9ffca':'#a1cdffaf',.8);
    poly(loop(r-10,h),null,core?'#086455':'#68e6b54f');
    if(lit) {
      ctx.save();ctx.globalCompositeOperation='lighter';
      const arc=[...loop(r,h),top[0]];
      trace(arc,(clock*.14+h/200+10)%1,'#5bfbaf61',1,1.3);
      ctx.restore();
    }
    for(const [a,b] of coords) {
      const pin=project(a*(r-15),h+.4,b*(r-15));
      pixel(...pin,4,core?'#031b20':'#7caa9e');
    }
  }
  function circuit(h) {
    for(let k=0;k<4;k++){
      const side=(a,b)=>k===0?project(a,h,b):k===1?project(-a,h,b):k===2?project(b,h,a):project(b,h,-a);
      for(let i=-8;i<=8;i++){
        const f=i*9;
        line([side(56,f*.61),side(79+abs(i),f*.61),side(101+abs(i),f),side(132,f)],i%4?'#77b7fa93':'#99ffcee0',i%4?1:1.6);
        pixel(...side(132,f),2,'#93bbff');
      }
    }
  }
  function core(t,h) {
    ctx.save();ctx.globalCompositeOperation='lighter';
    glow(...project(0,h,0),175,'#1fac7455');
    for(let j=0;j<4;j++){
      for(let i=0;i<46;i++){
        const s=(i-23)*5;
        const p=(k)=>j<2?project((j?1:-1)*120,h+k,s):project(s,h+k,(j===2?1:-1)*120);
        const power=(.5+.5*sin(i*.26+t*3+j*5))**2;
        const beam=gradient(...p(0),...p(65),'#49ffb655','#12db8918','#00000000');
        line([p(0),p(65)],beam,1.4+power*3);
        if(i%3===0)pixel(...p(((t*.56+i*.847+j*.61)%1)*58),2,'#9affceaa');
      }
    }
    ctx.restore();
  }
  function documentLayer(h,t) {
    wafer(126,h,6,false,true);
    const p=(a,b)=>project(a,h+.7,b);
    for(let j=-12;j<=12;j++){
      for(let k=-12;k<=12;k++) pixel(...p(j*8.7,k*8.7),1.45,'#80eed262');
    }
    if(logo.complete && logo.naturalWidth){
      const origin=p(-85,-66), u=p(85,-66), v=p(-85,66);
      ctx.save();
      ctx.transform((u[0]-origin[0])/144,(u[1]-origin[1])/144,
        (v[0]-origin[0])/112,(v[1]-origin[1])/112,origin[0],origin[1]);
      ctx.drawImage(logo,0,0,144,112);
      ctx.restore();
    }
    const s=((t*.22)%1)*235-117;
    ctx.save();ctx.globalCompositeOperation='lighter';
    poly([p(-112,s),p(112,s),p(112,s+7),p(-112,s+7)],'#48ffc933');
    line([p(-112,s),p(112,s)],'#98ffd5',1.5);
    ctx.restore();
    const corners=loop(143,h);
    ctx.setLineDash([2,5]);poly(corners,null,'#79f9c98c',.7);ctx.setLineDash([]);
    for(let i=0;i<4;i++) node(corners[i*2],3);
  }
  function label(point,end,words,hot=false) {
    const left=end[0]<370;
    const terminal=[end[0]+(left?69:-69),end[1]];
    line([point,[(point[0]+terminal[0])/2,end[1]],terminal],hot?'#94fbd6':'#599589',1);
    pixel(...point,4,hot?mint:'#a3c1ee');
    ctx.font='600 13px '+ctxFont;ctx.textAlign=left?'left':'right';
    ctx.fillStyle=hot?mint:'#b6cac8';ctx.fillText(words,...[end[0],end[1]+4]);
  }
  function draw(t) {
    ctx.clearRect(0,0,viewW,viewH);
    const a=.705+sin(t*.39)*.085+x*.215;
    const e=.465+cos(t*.48)*.042+y*.094;
    ca=cos(a);sa=sin(a);ce=cos(e);se=sin(e);
    for(const [u,v,r,p] of dust) pixel(u,v,1+r*1.3,'rgba(127,227,196,'+(.18+.16*sin(t*1.6+p*9))+')');
    glow(370,271,316,'#035be56b');
    base(t);
    const h1=-64-sin(t*1.4)*3-zoom*14;
    const h2=9+sin(t*1.6)*5;
    const h3=112+sin(t*1.6+.45)*9+zoom*31;
    wafer(153,h1-23,9,false,false);
    wafer(153,h1-8,11,false,true);
    wafer(148,h1,5,false,true);
    circuit(h1+1);
    for(const [a,b] of coords){
      const start=project(a*128,h1,b*128),end=project(a*128,h3,b*128);
      ctx.setLineDash([2,4]);line([start,end],'#69e2b87e');ctx.setLineDash([]);
      node(start,3);
    }
    for(let i=0;i<12;i++){
      const r=91+i*3;
      const angle=(i*.09+t*.035)*tau;
      const p=k=>project(r*cos(angle),k,r*sin(angle));
      const ph=(t*.49+i*.133)%1;
      line([p(h1),p(h2)],'#78ffcf42');
      node(p(h1+(h2-h1)*ph),2.5);
    }
    wafer(126,h2-12,5,false,false);
    wafer(126,h2,10,true,true);
    circuit(h2+1);
    core(t,h2);
    documentLayer(h3,t);
    label(project(-114,h3,60),[62,103],'[ .md ]',true);
    label(project(40,h2,126),[46,323],'AST');
    label(project(114,h3,-58),[687,92],'PARSE');
    label(project(148,h1,42),[685,379],['HTML','PDF','TYPST'][target],true);
    ctx.save();ctx.globalCompositeOperation='lighter';
    for(const [u,v,f] of pads){
      const ang=u*tau+t*.12;
      const r=170+v*135;
      const pt=project(r*cos(ang),((f+t*.13)%1)*330-164,r*sin(ang));
      pixel(...pt,1.6+u*1.6,'#6adab6ba');
    }
    ctx.restore();
  }
  function resize(){
    const dpr=min(2,devicePixelRatio||1);
    const scale=canvas.clientWidth*dpr/viewW;
    canvas.width=Math.round(viewW*scale);canvas.height=Math.round(viewH*scale);
    ctx.setTransform(scale,0,0,scale,0,0);
    draw(clock);
  }
  function animate(now){
    frame=0;
    if(!present||document.hidden||!autoplay)return;
    if(now-previous>=1000/30-1){
      const delta=min(.05,(now-previous)/1000);
      previous=now;
      clock+=delta;
      x+=(mx-x)*.08;y+=(my-y)*.08;zoom*=.95;
      draw(clock);
    }
    frame=requestAnimationFrame(animate);
  }
  function run(){
    pause.setAttribute('aria-label',autoplay?'暂停动画':'播放动画');
    pause.textContent=autoplay?'Ⅱ':'▶';
    if(autoplay&&present&&!document.hidden&&!frame)frame=requestAnimationFrame(animate);
    if(!autoplay)draw(clock);
  }
  pause.onclick=()=>{autoplay=!autoplay;run()};
  canvas.onpointermove=e=>{
    if(e.pointerType==='touch')return;
    const r=canvas.getBoundingClientRect();
    mx=(e.clientX-r.left)/r.width*2-1;
    my=(e.clientY-r.top)/r.height*2-1;
  };
  canvas.onpointerleave=()=>{mx=0;my=0};
  canvas.onclick=()=>{if(autoplay)zoom=1};
  const output=document.querySelector('#output');
  modeButtons.forEach((button,i)=>{
    button.onclick=()=>{
      target=i;zoom=autoplay?1:0;
      modeButtons.forEach(b=>b.setAttribute('aria-pressed',String(button===b)));
      output.textContent=['index.html','merged.pdf','merged.typ'][i];
      draw(clock);
    };
  });
  if(window.IntersectionObserver)new IntersectionObserver(([entry])=>{present=entry.isIntersecting;run()}).observe(canvas);
  window.addEventListener('resize',resize);
  document.addEventListener('visibilitychange',run);
  quiet.addEventListener?.('change',()=>{autoplay=!quiet.matches;run()});
  resize();run();
})();
