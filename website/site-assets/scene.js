// Build from website/ with esbuild site-assets/scene.js --bundle --minify --outfile=site-assets/scene.min.js (three@0.187.0).
// Three.js is distributed under the MIT license. See THREE-LICENSE.txt.
import * as T from 'three';

function mount() {
  const original=document.getElementById('engine');
  const stage=original.parentElement;
  const canvas=original.cloneNode();
  if (!canvas.getContext('webgl2',{alpha:true,antialias:true})) return;
  const renderer=new T.WebGLRenderer({canvas,antialias:true,alpha:true,powerPreference:'low-power'});
  renderer.setClearColor(0,0);
  const scene=new T.Scene();
  const camera=new T.PerspectiveCamera(37,740/570,.1,100);
  const clock=performance.now();
  const quiet=matchMedia('(prefers-reduced-motion: reduce)');
  const TAU=Math.PI*2, {sin,cos,abs,min,max,pow}=Math;
  const v=(x,y,z)=>new T.Vector3(x,y,z);
  const root=new T.Group(); scene.add(root);
  let seed=92;
  const rand=()=>((seed=(seed*1664525+1013904223)>>>0)/4294967296);
  const metallic=hex=>new T.MeshStandardMaterial({color:hex,metalness:.48,roughness:.39});
  const mat=(color,opacity=1)=>new T.MeshBasicMaterial({color,transparent:opacity!==1,opacity,depthWrite:opacity===1});
  function mesh(geo,material,parent,pos=[0,0,0]) {
    const m=new T.Mesh(geo,material);
    m.position.set(...pos);parent.add(m);return m;
  }
  function strokes(parent,pairs,color,opacity=1){
    const lines=new T.LineSegments(new T.BufferGeometry().setFromPoints(pairs),new T.LineBasicMaterial({color,transparent:true,opacity,depthWrite:false}));
    parent.add(lines);
    return lines;
  }
  function dots(parent,pts,color,size=.02,opacity=1) {
    const particles=new T.Points(new T.BufferGeometry().setFromPoints(pts),new T.PointsMaterial({color,size,transparent:true,opacity,depthWrite:false,blending:T.AdditiveBlending}));
    parent.add(particles);return particles;
  }
  function image(size,paint){
    const can=document.createElement('canvas');can.width=can.height=size;
    const c=can.getContext('2d');
    paint(c,size);
    const texture=new T.CanvasTexture(can);
    texture.colorSpace=T.SRGBColorSpace;texture.anisotropy=min(8,renderer.capabilities.getMaxAnisotropy());
    return texture;
  }
  const haze=image(128,(c,n)=>{
    const grad=c.createRadialGradient(64,64,0,64,64,64);
    grad.addColorStop(0,'#fff');grad.addColorStop(.15,'#ffffff9e');grad.addColorStop(.52,'#ffffff2a');grad.addColorStop(1,'#ffffff00');
    c.fillStyle=grad;c.fillRect(0,0,n,n);
  });
  function glow(parent,at,color,size,opacity=1) {
    const sprite=new T.Sprite(new T.SpriteMaterial({map:haze,color,opacity,depthWrite:false,transparent:true,blending:T.AdditiveBlending}));
    sprite.position.copy(at);sprite.scale.setScalar(size);parent.add(sprite);return sprite;
  }
  const key=new T.DirectionalLight(0x9ec9ff,3.6);key.position.set(-4,8,4);scene.add(key);
  const rim=new T.DirectionalLight(0x2cdbec,3);rim.position.set(8,1,-5);scene.add(rim);
  scene.add(new T.HemisphereLight(0xc8dcff,0x193e9c,1.8));
  const pulse=new T.PointLight(0x00ffc9,5,5);pulse.position.set(0,.6,1);scene.add(pulse);
  const group=(parent,y=0)=>{const g=new T.Group();parent.add(g);g.position.y=y;return g};
  const upper=group(root,1.5),kernel=group(root,.08),base=group(root,-1),ground=group(root,-1.64);
  const oct=[[-1,-.88],[-.88,-1],[.88,-1],[1,-.88],[1,.88],[.88,1],[-.88,1],[-1,.88]];
  const corners=(r,h)=>oct.map(([a,b])=>v(a*r,h,b*r));
  const edge=(r,h)=>{const p=corners(r,h);return p.flatMap((a,i)=>[a,p[(i+1)%8]])};
  const sprites=[];
  function wafer(parent,y,r,d,color,trim) {
    const plate=group(parent,y);
    const path=new T.Shape(oct.map(([a,b])=>new T.Vector2(a*r,b*r)));
    const slab=new T.ExtrudeGeometry(path,{depth:d,bevelEnabled:true,bevelSize:.024,bevelThickness:.016,bevelSegments:2});
    slab.rotateX(-Math.PI/2);slab.translate(0,-d-.016,0);
    mesh(slab,metallic(color),plate);
    strokes(plate,[...edge(r+.02,0),...edge(r-.05,.004),...edge(r+.02,-d)],trim,.89);
    strokes(plate,[...edge(r+.026,-d*.31),...edge(r+.026,-d*.66)],0x070d1c,.75);
    for(const p of corners(r-.06,.028)){
      mesh(new T.SphereGeometry(.024,8,5),mat(trim),plate,p.toArray());
      sprites.push(glow(plate,p,trim,.28,.7));
    }
    return plate;
  }
  wafer(base,-.34,2.05,.085,0x0b1834,0x337cff);
  wafer(base,-.155,2.09,.13,0x162750,0x43aaff);
  wafer(base,0,2.05,.106,0x091634,0x61bdeb);
  wafer(kernel,-.16,1.79,.08,0x0c377b,0x199bff);
  wafer(kernel,0,1.79,.13,0x0c67fa,0x5fffe3);
  wafer(upper,0,1.78,.09,0x07142e,0x549fff);
  function circuit(plate,r,color){
    const traces=[],lights=[];
    for(let k=0;k<4;k++)for(let i=-10;i<=10;i++){
      const p=(a,b)=>v(a,.018,b).applyAxisAngle(v(0,1,0),k*Math.PI/2);
      const u=i*.115;
      const a=p(.56,u*.42),b=p(.82+abs(u)*.18,u*.42),c=p(r-.36,u),d=p(r-.12,u);
      traces.push(a,b,b,c,c,d);
      if(i%2===0)lights.push(d);
    }
    strokes(plate,traces,color,.75);
    dots(plate,lights,0x75fff8,.046);
  }
  circuit(base,2.04,0x5198ff);circuit(kernel,1.8,0x97ffec);
  const topDots=[];
  for(let i=-18;i<=18;i++)for(let j=-18;j<=18;j++)topDots.push(v(i*.09,.01,j*.09));
  dots(upper,topDots,0x68baff,.017,.54);
  const logo=image(1024,(c)=>{
    c.scale(7,7);c.translate(1,17);
    c.shadowBlur=52;c.shadowColor='#00afda66';
    c.fillStyle='#00E7B8';c.fill(new Path2D('M119 13c7 8 10 17 10 28v35h14l-28 34-29-34h15V42z'));
    c.fillStyle='#0884FF';c.fill(new Path2D('M1 80V42C1 19 18 3 39 3c11 0 20 4 26 12C72 7 81 3 92 3c11 0 20 4 27 10a54 54 0 0 1 4 21v42h-22V42c0-8-4-13-11-13S79 34 79 42v38a4 4 0 0 1-4 4H55a4 4 0 0 1-4-4V42c0-8-4-13-11-13S29 34 29 42v38a4 4 0 0 1-4 4H5a4 4 0 0 1-4-4Z'));
  });
  const decal=mesh(new T.PlaneGeometry(2.35,2.35),new T.MeshBasicMaterial({map:logo,transparent:true,depthWrite:false}),upper,[0,.04,0]);
  decal.rotation.x=-Math.PI/2;
  const scan=mesh(new T.BoxGeometry(3.27,.012,.022),mat(0x83fff1,.94),upper,[0,.059,0]);
  const strip=mesh(new T.BoxGeometry(3.25,.012,.2),mat(0x22c1ff,.19),scan,[0,-.008,.1]);
  const glowCore=glow(kernel,v(0,.18,0),0x00c5ff,6.4,.56);
  for(let i=0;i<4;i++){
    const points=[];
    const holder=group(kernel);
    holder.rotation.y=i*TAU/4;
    for(let j=-21;j<=21;j++) {
      const h=.12+rand()*.7;
      points.push(v(1.56,.03,j*.068),v(1.56,h,j*.068));
    }
    strokes(holder,points,0x3afbe2,.35);
    glow(holder,v(1.56,.15,0),0x1bfed2,1.74,.41);
  }
  const grid=[];
  for(let i=-18;i<=18;i++)grid.push(v(i*.55,0,-10),v(i*.55,0,10),v(-10,0,i*.55),v(10,0,i*.55));
  strokes(ground,grid,0x2977bf,.18);
  function arc(parent,r,start,end,color,opacity){
    const pts=[];
    for(let i=0;i<=128;i++){
      const a=start+(end-start)*i/128;
      pts.push(v(r*cos(a),.01,r*sin(a)));
    }
    parent.add(new T.Line(new T.BufferGeometry().setFromPoints(pts),new T.LineBasicMaterial({color,opacity,transparent:true,depthWrite:false})));
  }
  const orbital=group(ground);
  arc(ground,3.32,0,TAU,0x1b88e8,.67);arc(ground,3.72,0,TAU,0x419bff,.49);
  const tickMarks=[];
  for(let j=0;j<160;j++){
    const a=TAU*j/160,r=j%8?3.48:3.57;
    tickMarks.push(v(3.43*cos(a),0,3.43*sin(a)),v(r*cos(a),0,r*sin(a)));
  }
  strokes(ground,tickMarks,0x50d0fe,.6);
  for(let j=0;j<4;j++){
    const a=TAU*j/4;
    arc(orbital,3.32,a,a+.45,0x57ffcc,1);
    glow(orbital,v(3.32*cos(a),.02,3.32*sin(a)),0x42ffcb,.36,.95);
  }
  const paths=[],wire=[];
  for(let i=0;i<4;i++)for(let j=-7;j<=7;j++){
    const f=(x,z)=>v(x,.012,z).applyAxisAngle(v(0,1,0),TAU*i/4);
    const s=j*.13;
    const route=[f(1.3,s),f(2.5+abs(s)*.45,s),f(3.34+abs(s)*.45,s*1.8),f(4.6+abs(s)*.5,s*1.8),f(5.48,s*2.44),f(8,s*2.44)];
    if(i>=2)route.reverse();
    route.slice(1).forEach((pt,n)=>wire.push(route[n],pt));
    const path=new T.CurvePath();
    route.slice(1).forEach((pt,n)=>path.add(new T.LineCurve3(route[n],pt)));
    paths.push({path,r:rand(),speed:.17+rand()*.16});
  }
  strokes(ground,wire,0x1278ea,.51);
  const pulses=dots(ground,paths.map(()=>v(0,0,0)),0x6cffee,.046);
  const litTrails=strokes(ground,paths.flatMap(()=>[v(0,0,0),v(0,0,0)]),0x54e6ff,.84);
  const lights=paths.map((_,i)=>i%5===0?glow(ground,v(0,0,0),0x00ffb7,.43):null);
  const rising=dots(root,Array.from({length:135},()=>v(0,0,0)),0x76fff0,.026,.94);
  const stars=dots(root,Array.from({length:350},()=>v(rand()*13-6.5,rand()*6-3,rand()*11-5.5)),0x70cbff,.018,.58);
  const tags=[['.md',upper,-1.45,1.42,10,19],['PARSE',upper,1.4,-1.6,88,17],['AST',kernel,-1.55,1.4,7,58],['HTML',base,1.56,-1.5,90,67]];
  const overlay=document.createElement('div');overlay.className='paths';
  const marker=tags.map(([text])=>{
    const el=document.createElement('span');el.innerText=text;overlay.append(el);return el;
  });
  const segments=document.createElementNS('http://www.w3.org/2000/svg','svg');
  segments.setAttribute('viewBox','0 0 740 570');
  overlay.append(segments);
  const mask=tags.map((_,i)=>{
    const l=document.createElementNS(segments.namespaceURI,'path');
    l.setAttribute('stroke',i===0||i===3?'#46eace':'#558ec5');
    l.setAttribute('stroke-width','1');l.setAttribute('fill','none');segments.append(l);return l;
  });
  function place(){
    tags.forEach(([,layer,a,b,u,w],i)=>{
      const p=layer.localToWorld(v(a,.05,b)).project(camera);
      const x=(p.x+1)*370,y=(1-p.y)*285;
      const stem=u*7.4+(u<50?25:-25),h=w*5.7;
      mask[i].setAttribute('d','M'+x+' '+y+' L'+(stem+x)*.5+' '+h+' H'+stem);
      marker[i].style.left=u+'%';marker[i].style.top=w+'%';
    });
  }
  let playing=!quiet.matches, visible=true, last=clock, elapsed=0, id=0, spinning=0, distance=0, rotation=0, height=0, mx=0,my=0,scroll=0,spinFrom=0,spinTo=0,mode=0;
  const pause=document.querySelector('#pause');
  const options=[...document.querySelectorAll('#targets button')];
  function frame(t,delta){
    const blend=1-Math.exp(-5.5*delta);
    rotation+=(mx-rotation)*blend;
    height+=(my-height)*blend;
    distance+=(scroll-distance)*blend;
    const phase=1-min(1,spinning/1.4),ease=phase*phase*(3-2*phase);
    const burst=sin(phase*Math.PI);
    const yaw=.708+sin(t*.32)*.095+rotation*.28+distance*.82+(spinFrom+(spinTo-spinFrom)*ease);
    const elev=.515+.042*sin(t*.55)+height*.12+burst*.26+distance*.2;
    const radius=11.05+burst*.5-distance*2.9;
    camera.position.set(radius*cos(elev)*sin(yaw),radius*sin(elev),radius*cos(elev)*cos(yaw));
    camera.lookAt(0,-.21,0);
    upper.position.y=1.42+sin(t*1.55+.4)*.102+burst*.72+distance*.88;
    upper.rotation.y=-burst*.86;
    kernel.position.y=.05+sin(t*1.55)*.06;
    kernel.rotation.y=burst*.62;
    base.position.y=-.94-sin(t*1.55)*.04-burst*.35;
    orbital.rotation.y=t*.34;
    scan.position.z=sin(t*1.45)*1.52;
    strip.position.z=cos(t*1.45)>0?-.1:.1;
    glowCore.material.opacity=.49+.14*cos(t*2.8)+burst*.37;
    pulse.intensity=2+cos(t*2)+burst*6;
    stars.rotation.y=.021*t;
    sprites.forEach((s,i)=>s.material.opacity=.55+.35*sin(i+t*3));
    const pos=pulses.geometry.attributes.position,trails=litTrails.geometry.attributes.position;
    paths.forEach(({path,r,speed},i)=>{
      const progress=(r+t*speed)%1;
      const pt=path.getPoint(progress),prev=path.getPoint(max(0,progress-.041));
      pos.setXYZ(i,pt.x,pt.y,pt.z);
      trails.setXYZ(i*2,pt.x,pt.y,pt.z);trails.setXYZ(i*2+1,prev.x,prev.y,prev.z);
      if(lights[i])lights[i].position.copy(pt);
    });
    trails.needsUpdate=pos.needsUpdate=true;
    const up=rising.geometry.attributes.position;
    for(let i=0;i<up.count;i++){
      const k=(t*.36+i*.467)%1;
      const a=i*57.71+t*.065;
      const radius=1.68+.18*sin(i*13);
      up.setXYZ(i,cos(a)*radius,k*2.84-1.24,sin(a)*radius);
    }
    up.needsUpdate=true;
    spinning=max(0,spinning-delta);
    renderer.render(scene,camera);
    place();
    overlay.style.opacity=String(1-burst*.97);
  }
  function resize(){
    const w=original.parentElement?original.clientWidth:canvas.clientWidth;
    renderer.setPixelRatio(min(1.65,devicePixelRatio||1));
    renderer.setSize(w,Math.round(w*570/740),false);
    frame(elapsed,0);
  }
  function cycle(now){
    id=0;
    if(!playing||!visible||document.hidden)return;
    if(now-last>=1000/32-1){
      const dt=min(.065,(now-last)/1000);last=now;elapsed+=dt;
      frame(elapsed,dt);
    }
    id=requestAnimationFrame(cycle);
  }
  function sync(){
    pause.textContent=playing?'Ⅱ':'▶';
    pause.setAttribute('aria-label',playing?'暂停动画':'播放动画');
    if(!id&&visible&&playing&&!document.hidden)id=requestAnimationFrame(cycle);
    if(!playing)frame(elapsed,0);
  }
  resize();
  original.replaceWith(canvas);
  canvas.dataset.renderer='three';
  canvas.after(overlay);
  pause.onclick=()=>{playing=!playing;sync()};
  function spin(){
    if(!playing)return;
    const p=1-min(1,spinning/1.4);
    spinFrom=spinFrom+(spinTo-spinFrom)*p*p*(3-2*p);
    spinTo=Math.ceil((spinFrom+.01)/TAU)*TAU;
    spinning=1.4;
  }
  canvas.onclick=spin;
  canvas.onpointermove=e=>{
    if(e.pointerType==='touch')return;
    const rect=canvas.getBoundingClientRect();
    mx=(e.clientX-rect.left)/rect.width*2-1;my=(e.clientY-rect.top)/rect.height*2-1;
  };
  canvas.onpointerleave=()=>{mx=my=0};
  options.forEach((b,i)=>b.onclick=()=>{
    mode=i;
    marker[3].textContent=['HTML','PDF','TYPST'][i];
    document.getElementById('output').textContent=['index.html','merged.pdf','merged.typ'][i];
    options.forEach(btn=>btn.setAttribute('aria-pressed',String(btn===b)));
    const color=[0x00c5ff,0x107dff,0x04ebaa][mode];
    glowCore.material.color.setHex(color);pulse.color.setHex(color);
    spin();sync();
  });
  const observer=new IntersectionObserver(([e])=>{visible=e.isIntersecting;sync()});
  observer.observe(canvas);
  window.addEventListener('resize',resize);
  window.addEventListener('scroll',()=>{scroll=min(1,max(0,scrollY/(canvas.clientHeight*1.1)))},{passive:true});
  document.addEventListener('visibilitychange',sync);
  quiet.addEventListener?.('change',()=>{playing=!quiet.matches;sync()});
  sync();
}
try {mount()} catch(error){console.warn('Markit: using the 2D renderer.',error.message)}
