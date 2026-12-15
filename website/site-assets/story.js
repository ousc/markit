(() => {
  const motion = matchMedia('(prefers-reduced-motion: reduce)');
  const wide = matchMedia('(min-width:940px) and (min-height:680px) and (prefers-reduced-motion:no-preference)');
  const section=get('#examples');
  const marker=get('.track i');
  const titles=[
    ['代码高亮，','随文档一起发布。'],
    ['用 TeX 书写，','在网页中排版。'],
    ['几行文本，','画出完整流程。'],
    ['同一份原稿，','不同语言的站点。']
  ];
  examples[0][2]='用原生仓颉语法或 TextMate 语法高亮代码。样式在构建时生成，打开页面即可阅读。';
  examples[2][2]='把 Mermaid 写在代码围栏中。Markit 将节点和连线绘制为 SVG，放大查看也能保持清晰。';
  const order=[0,2,1,3];
  let current=-1, frame=0;
  const datum=(n)=>String(n+1).padStart(2,'0');
  const play=(node,styles,params)=>{if(!motion.matches&&node?.animate)node.animate(styles,params)};
  function populate(el,raw,numbered=true) {
    const lines=raw.split('\n');
    el.replaceChildren();
    lines.forEach((line,n)=>{
      const span=document.createElement('span');
      span.className='source-code-line';
      if(numbered)span.dataset.line=datum(n);
      span.textContent=line;
      if(n>0)el.append(document.createTextNode('\n'));
      el.append(span);
      play(span,[{opacity:0,transform:'translateX(-12px)'},{opacity:1,transform:'none'}],
        {duration:260,delay:n*65,fill:'backwards',easing:'ease-out'});
    });
  }
  function drawOutput(node,i,delay=0) {
    if(i===2) {
      node.querySelectorAll('svg rect').forEach((rect,j)=>{
        const text=node.querySelectorAll('svg text')[j];
        for(const el of [rect,text])play(el,[{opacity:0,transform:'translateX(-10px)'},{opacity:1,transform:'none'}],
          {delay:delay+j*190,duration:370,fill:'backwards'});
      });
      node.querySelectorAll('svg g path').forEach((path,j)=>{
        const l=path.getTotalLength();
        play(path,[{opacity:0,strokeDasharray:l+'px',strokeDashoffset:l+'px'},{opacity:1,strokeDasharray:l+'px',strokeDashoffset:'0px'}],
          {delay:delay+130+j*165,duration:560,fill:'backwards',easing:'ease-out'});
      });
    }else if(i===1){
      play(node.querySelector('math'),[{opacity:0,clipPath:'inset(0 100% 0 0)',transform:'scale(.86)'},{opacity:1,clipPath:'inset(0)',transform:'scale(1)'}],{delay,duration:870,fill:'backwards',easing:'cubic-bezier(.15,.75,.3,1)'});
    }else if(i===3){
      node.querySelectorAll('.bilingual>div').forEach((el,n)=>play(el,[{opacity:0,transform:'translateX('+(n?1:-1)*30+'px)'},{opacity:1,transform:'none'}],{duration:610,delay:delay+n*160,fill:'backwards',easing:'ease-out'}));
    }else{
      play(node.querySelector('pre'),[{clipPath:'inset(0 0 100% 0)'},{clipPath:'inset(0 0 0 0)'}],
        {duration:630,delay,fill:'backwards',easing:'steps(4,end)'});
    }
  }
  function display(index,force=false){
    if(!force&&index===current)return;
    const dir=index>current?1:-1;
    current=index;
    const i=order[index];
    const [md,html,description]=examples[i];
    const caption=get('#storytitle');
    caption.innerHTML=titles[i][0]+'<br><span>'+titles[i][1]+'</span>';
    desc.textContent=description;
    get('#progress').textContent=datum(index)+' — 04';
    marker.style.width=25*(index+1)+'%';
    get('#module').textContent=['codehl','mathtex','mermaid4cj','i18n'][i];
    buttons.forEach(b=>b.setAttribute('aria-pressed',String(+b.dataset.tab===i)));
    populate(source,md);
    result.innerHTML=html;
    for (const [n,el] of [caption,desc].entries()){
      el.getAnimations().forEach(anim=>anim.cancel());
      play(el,[{opacity:0,transform:'translateY('+dir*18+'px)'},{opacity:1,transform:'none'}],
        {duration:390,delay:n*65,fill:'backwards',easing:'ease-out'});
    }
    const pane=get('.result');
    pane.getAnimations().forEach(anim=>anim.cancel());
    play(pane,[{transform:'perspective(900px) rotateY(-6deg) translate3d(12px,18px,-45px)'},{transform:'none'}],{duration:570,easing:'cubic-bezier(.2,.82,.22,1)'});
    drawOutput(result,i,270);
  }
  const metrics=()=>{
    const box=section.getBoundingClientRect();
    const scrollable=box.height-get('.pin').offsetHeight;
    return {progress:(75-box.top)/scrollable,length:scrollable};
  };
  function scrollStep(){
    frame=0;
    if(!wide.matches)return;
    const p=metrics().progress;
    display(Math.max(0,Math.min(3,Math.floor(p*4))));
    const offset=Math.max(0,Math.min(1,p))*4-current;
    get('.result').style.translate='0 '+(offset-.5)*-20+'px';
    get('.source').style.translate='0 '+(offset-.5)*12+'px';
  }
  function setup() {
    section.classList.toggle('has-story',wide.matches);
    if(wide.matches)scrollStep();
    else{
      get('.result').style.translate=get('.source').style.translate='';
      display(0);
    }
  }
  buttons.forEach((b,n)=>b.onclick=()=>{
    if(wide.matches) {
      const {progress,length}=metrics();
      window.scrollBy({top:((n+.5)/4-progress)*length,behavior:'instant'});
    }
    display(n,true);
  });
  window.addEventListener('scroll',()=>{if(!frame&&wide.matches)frame=requestAnimationFrame(scrollStep)},{passive:true});
  wide.addEventListener('change',setup);
  window.addEventListener('resize',setup);
  setup();

  const editor=get('#editing code');
  const editorial=get('#previewing');
  const toggles=[...document.querySelectorAll('#editorChoices button')];
  let edited=0, timer=0;
  const editorTitles=['生成一张流程图','运行仓颉代码','对自然数求和'];
  function edit(n){
    clearTimeout(timer);
    edited=n;
    const i=order[[1,0,2][n]];
    const title=editorTitles[n];
    const md=examples[i][0];
    toggles.forEach((b,k)=>b.setAttribute('aria-pressed',String(n===k)));
    populate(editor,'# '+title+'\n\n'+md);
    editorial.innerHTML='<h3>'+title+'</h3><div class="rendered"></div>';
    const pane=editorial.querySelector('.rendered');
    const render=()=>{
      pane.innerHTML=examples[i][1].replaceAll('id="arr"','id="editorArr"').replaceAll('url(#arr)','url(#editorArr)');
      drawOutput(pane,i);
    };
    if(motion.matches)render();
    else timer=setTimeout(render,430);
  }
  toggles.forEach((button,n)=>button.onclick=()=>edit(n));
  get('#editorReplay').onclick=()=>edit(edited);
  edit(0);
  if('IntersectionObserver' in window && !motion.matches){
    const watched=new IntersectionObserver(entries=>{
      for(const e of entries)if(e.isIntersecting) {
        watched.unobserve(e.target);
        if(e.target===section)display(current,true);
        else if(e.target===get('.workbench'))edit(edited);
        else if(e.target===get('.terminal'))get('.start').classList.add('working');
      }
    },{rootMargin:'0px 0px -20% 0px'});
    [section,get('.workbench'),get('.terminal')].forEach(el=>watched.observe(el));
  }

  const ua=navigator.userAgentData;
  const native=ua?.platform||navigator.platform||'';
  const links=[...document.querySelectorAll('.files a')];
  const suggest=get('#suggest');
  function highlight(which,title,hint){
    const link=links[which];
    get('#platformTitle').textContent=title;
    get('#platformHint').textContent=hint;
    if(!link)return;
    link.classList.add('suggested');
    suggest.href=link.href;
    suggest.querySelector('span').textContent='下载 '+link.querySelector('small').textContent;
  }
  async function platform(){
    if(ua?.mobile||/iPhone|Android|iPad/i.test(navigator.userAgent)||(/Mac/i.test(native)&&navigator.maxTouchPoints>1))return;
    let arch='';
    try{arch=(await ua?.getHighEntropyValues(['architecture']))?.architecture||''}catch{}
    if(/Mac/i.test(native)){
      if(arch==='arm')highlight(0,'Markit CLI · macOS','Apple Silicon　·　ARM64');
      else if(arch==='x86')highlight(1,'Markit CLI · macOS','Intel　·　x64');
      else{
        highlight(-1,'Markit CLI · macOS','请根据 Mac 芯片选择 Apple Silicon 或 Intel。');
        suggest.querySelector('span').textContent='选择芯片';
      }
    } else if(/Windows|Win32/i.test(native)&&arch!=='arm')highlight(2,'Markit CLI · Windows','适用于 Windows x64');
    else if(/Linux/i.test(native)&&(/x86_64/i.test(navigator.platform)||arch==='x86'))highlight(3,'Markit CLI · Linux','适用于 Linux x64');
  }
  platform();
})();
