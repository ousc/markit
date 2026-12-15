const get = s => document.querySelector(s);
const menu = get('.menu');
function toggleMenu(open) {
  get('.links').classList.toggle('open',open);
  menu.setAttribute('aria-expanded',String(open));
}
menu.onclick = () => toggleMenu(menu.getAttribute('aria-expanded') !== 'true');
document.addEventListener('click',e => {if (!menu.contains(e.target)) toggleMenu(false)});
document.addEventListener('keydown',e => {if(e.key === 'Escape') toggleMenu(false)});

const source = get('#source code');
const result = get('#result');
const desc = get('#description');
const examples = [
  [source.textContent, result.innerHTML, desc.textContent],
  ['$$\n\\sum_{k=1}^{n} k = \\frac{n(n+1)}{2}\n$$',
   '<math display="block"><munderover><mo>∑</mo><mrow><mi>k</mi><mo>=</mo><mn>1</mn></mrow><mi>n</mi></munderover><mi>k</mi><mo>=</mo><mfrac><mrow><mi>n</mi><mo>(</mo><mi>n</mi><mo>+</mo><mn>1</mn><mo>)</mo></mrow><mn>2</mn></mfrac></math>',
   '用 TeX 语法输入公式，Markit 可将公式转换为 HTML、MathML 或 Typst。'],
  ['```mermaid\nflowchart LR\n    A[Markdown] --> B[Markit]\n    B --> C[网站]\n    B --> D[PDF]\n```',
   '<svg role="img" aria-label="Markdown 经 Markit 生成网站和 PDF" viewBox="0 0 460 160"><defs><marker id="arr" markerWidth="7" markerHeight="7" refX="6" refY="3.5" orient="auto"><path fill="#7288ae" d="M0 0 7 3.5 0 7Z"/></marker></defs><g fill="none" stroke-width="2" stroke="#7288ae" marker-end="url(#arr)"><path d="M125 80H181"/><path d="M277 80C323 80 309 35 355 35"/><path d="M277 80C323 80 309 125 355 125"/></g><g fill="#142d52" stroke="#368cff"><rect x="4" y="55" width="121" height="50" rx="9"/><rect x="184" y="55" width="93" height="50" fill="#105ff4" rx="9"/><rect x="358" y="10" width="98" height="50" rx="9"/><rect x="358" y="100" width="98" height="50" rx="9"/></g><g text-anchor="middle" fill="#d3efff" font-size="18"><text x="65" y="86">Markdown</text><text x="230" y="86" fill="white">Markit</text><text x="407" y="41">网站</text><text x="407" y="131">PDF</text></g></svg>',
   '在代码围栏中写 Mermaid，构建时直接生成可缩放的 SVG 图表。']
];
examples.push([
  '# :zh{安装}: :en{Install}:\n\n:::zh\n下载 Markit。\n:::\n:::en\nDownload Markit.\n:::',
  '<div class="bilingual"><div><small>ZH</small><h3>安装</h3>下载 Markit。</div><div><small>EN</small><h3>Install</h3>Download Markit.</div></div>',
  '在标题和正文中维护对应译文。为每种语言指定 i18n.target，分别构建导航和内容。'
]);
const buttons = document.querySelectorAll('[data-tab]');
let timer;
document.querySelectorAll('.copy').forEach(button => {
  button.onclick=async () => {
    const target = button.closest('.pane,.cmd,.streamviz').querySelector('code');
    const text = target.textContent;
    let copied = false;
    try {
      await navigator.clipboard.writeText(text);
      copied = true;
    } catch {
      const range = document.createRange();
      range.selectNodeContents(target);
      const selection = window.getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      try { copied = document.execCommand('copy') } catch {}
      if (copied) selection.removeAllRanges();
    }
    const notice = get('.notice');
    notice.textContent = copied ? '已复制到剪贴板' : '内容已选中，请手动复制';
    if(copied) button.querySelector('use').setAttribute('href','#done');
    clearTimeout(timer);
    timer=setTimeout(() => notice.textContent='',2100);
    setTimeout(() => button.querySelector('use').setAttribute('href','#copy'),1900);
  };
});
const formats=document.querySelectorAll('[data-format]');
formats.forEach(b=>b.onclick=()=>{
  formats.forEach(t=>t.setAttribute('aria-pressed',String(b===t)));
  get('#config').textContent='"format": "'+b.dataset.format+'"';
});
let runTimers=[];
function runChunks(){
  runTimers.forEach(clearTimeout);
  const phases=['缓存中  →  # 标','<h1>标题</h1>  <p>段落</p>','<h1>标题</h1>  <p>段落</p>  ✓'];
  runTimers=phases.map((text,i)=>setTimeout(()=>{
    get('#streamout').textContent=text;
    document.querySelectorAll('#steps span').forEach((step,n)=>step.classList.toggle('active',n<=i));
  },i*970));
}
get('#replay').onclick=runChunks;
if ('IntersectionObserver' in window && !matchMedia('(prefers-reduced-motion: reduce)').matches){
  const observer=new IntersectionObserver(([e])=>{if(e.isIntersecting){runChunks();observer.disconnect()}});
  observer.observe(get('#steps'));
}
// Trigger the transition only on entry. Content stays readable without scripts.
if ('IntersectionObserver' in window && !matchMedia('(prefers-reduced-motion: reduce)').matches) {
  const reveal = new IntersectionObserver(entries=>{
    for (const {target,isIntersecting} of entries) {
      if (!isIntersecting) continue;
      reveal.unobserve(target);
      target.animate([
        {transform:'perspective(900px) translateY(26px) rotateX(7deg)',opacity:.45},
        {transform:'perspective(900px) translateY(0) rotateX(0)',opacity:1}
      ],{duration:670,easing:'cubic-bezier(.22,.8,.2,1)'});
    }
  },{threshold:.08});
  for (const node of document.querySelectorAll('.streamviz, .formats-list, .files')) reveal.observe(node);
}
