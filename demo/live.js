'use strict';
const $ = id => document.getElementById(id);
const esc = x => String(x).replace(/[&<>"']/g, c =>
    ({'&':'&amp;', '<':'&lt;', '>':'&gt;', '"':'&quot;', "'":'&#39;'}[c]));
const icon = name => '<svg><use href="#'+name+'"/></svg>';
const api = new Map();
let serial = 0;
function rpc(action, data={}) {
    return new Promise((resolve,reject)=>{
        const id = ++serial;
        api.set(id, {resolve,reject});
        window.webkit.messageHandlers.gitgen.postMessage({...data,action,id});
    });
}
window.receive = (id, encoded) => {
    const promise=api.get(id);
    if (!promise) return;
    api.delete(id);
    try {
        const value=JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(encoded),c=>c.charCodeAt(0))));
        if(value.error) throw Error(value.error);
        promise.resolve(value);
    } catch(e) { promise.reject(e); }
};
function message(s='') {
    $('status').textContent=s;
    $('status').hidden=!s;
}
const art = '<svg viewBox="0 0 296 116" aria-hidden="true">'+
 '<path d="M80 57h48m40 0h20q12 0 12-12V32h26m-38 25q12 0 12 12v15h26" stroke="#a7b0d2" stroke-width="2" fill="none"/>'+
 '<rect x="4" y="23" width="84" height="68" rx="10" fill="#15213a"/>'+
 '<path d="M17 37h48m-48 40h33" stroke="#7489a4" stroke-width="4"/>'+
 '<path d="M17 49h8m9 0h30" stroke="#ff9b96" stroke-width="4"/>'+
 '<path d="M17 64h8m-4-4v8m13-4h40" stroke="#62e4bc" stroke-width="4"/>'+
 '<circle cx="148" cy="57" r="26" fill="#4845ce"/><path d="M146 39Q146 57 129 57Q146 57 146 75Q146 57 163 57Q146 57 146 39" fill="white"/>'+
 '<path d="M158 40v8m-4-4h8" stroke="white" stroke-width="2"/>'+
 '<rect x="222" y="9" width="69" height="44" rx="8" fill="#e9e8ff"/><rect x="222" y="62" width="69" height="45" rx="8" fill="#d9f6ed"/>'+
 '<path d="M235 23h41m-41 9h29m-29 9h37" stroke="#6c61d7" stroke-width="4"/>'+
 '<path d="M235 75h34m-34 10h41m-41 10h28" stroke="#15977c" stroke-width="4"/></svg>';
const empty=(title,hint,image='')=>'<div class="empty">'+image+'<strong>'+esc(title)+'</strong>'+esc(hint)+'</div>';
let source='lab',page='live',variable='temperature',example='',start=0,hasKey=false;
let report={}, pending=false, previewing=false, dirty=true, revision=0, autoTimer, editTimer;
let stagedCode=null;
let single=null, pair=null, attempts=0;
const fieldNames={temperature:'temperature',tokens:'max-tokens'};
const snippets = {
    live:'1-1~5 · 1-7　변경 → 커밋 / PR',
    compare:'1-6 · 3-1~2　같은 입력 · 한 변수씩 비교',
    map:'2 · 3 · 4　입력 선별 → 요청 → 검토'
};
function requestData(){
    return {source,stage:source==='lab'?stagedCode:null,code:source==='lab'?$('editor').value:'',command:$('command').value,
            convention:$('convention').value};
}
function setChoice(id,attr,choice){
    for(const button of $(id).querySelectorAll('button')){
        const on=button.dataset[attr]===choice;
        button.classList.toggle('on',on);
        button.setAttribute('aria-pressed',String(on));
    }
}
function stopAuto(){
    clearTimeout(autoTimer);
    $('auto').checked=false;
}
function drawCode(){
    const text=$('editor').value;
    const tokens=/(#[^\n]*|"[^"\n]*"|'[^'\n]*'|\b(?:def|try|if|else|return|except|raise|finally|as|from|None|in|and|or)\b|\b\d+\b)/g;
    $('highlight').innerHTML=text.split(tokens).map((s,i)=>{
        if(i%2===0)return esc(s);
        const type=s.startsWith('#')?'comment':/^['"]/.test(s)?'str':/^\d/.test(s)?'num':'kw';
        return '<span class="'+type+'">'+esc(s)+'</span>';
    }).join('')+'\n';
    $('numbers').textContent=text.split('\n').map((_,i)=>start+i).join('\n');
}
function edit(code){
    if(typeof code==='string'){
        $('editor').value=code;
        $('edit').scrollTop=0;
        $('edit').scrollLeft=0;
    }
    drawCode();
    invalidate();
    clearTimeout(editTimer);
    editTimer=setTimeout(()=>preview(true),260);
}
function invalidate(){
    revision++; dirty=true; report={}; single=pair=null;
    clearTimeout(autoTimer); message(); draw();
}
function configureSource(){
    $('origin').hidden=source!=='lab';
    $('folder').hidden=source==='lab';
    $('sandbox').hidden=source!=='lab';
    $('autoLabel').hidden=source!=='lab';
    $('repoHint').hidden=source==='lab';
    setChoice('sources','source',source);
}
function nativeState(state){
    hasKey=state.key;
    $('keyText').textContent=hasKey?'키 설정됨':'API 키 입력';
    $('keyBtn').classList.toggle('good',hasKey);
    $('folder').textContent=state.repo+'  ▾';
}
async function preview(edited=false){
    if(pending)return;
    if(previewing){if(dirty){clearTimeout(editTimer);editTimer=setTimeout(()=>preview(edited),300)}return}
    const rev=revision;
    previewing=true;
    try{
        const next=await rpc('preview',requestData());
        if(rev!==revision)return;
        if(report.fingerprint!==next.fingerprint) {
            single=pair=null;
            message();
        }
        const updated=dirty||JSON.stringify(next)!==JSON.stringify(report);
        report=next; dirty=false;
        if(updated)draw();
        if(edited && $('auto').checked && source==='lab' && page==='live' && report.fingerprint){
            clearTimeout(autoTimer);
            autoTimer=setTimeout(()=>{if(rev===revision && $('auto').checked)generate(false)},2000);
        }
    }catch(e){
        if(rev===revision){stopAuto();invalidate();message(e.message)}
    }finally{previewing=false}
}
function pipeline(){
    const r=report,ok=!!r.fingerprint, runs=page==='compare'?pair:single;
    const result=runs?.runs.filter(x=>!x.error).length||0;
    const nodes=[
      ['code',source==='lab'?'직접 편집':'로컬 파일',dirty?'읽는 중':(r.changed||0)+'개 변경','ready'],
      ['branch','Git diff',r.selected?(r.staged?'스테이징':'미스테이징'):'선택 전',r.selected?'active':''],
      ['filter','안전 검사',r.selected?(r.masks||0)+'건 가림 · '+(r.lines||0)+'줄':'로컬 처리',ok?'active':''],
      ['ai','OpenAI',pending?'생성 중':runs?runs.runs.length+'회 시도':ok?'전송 대기':'미전송',pending?'busy':runs?'active':ok?'ready':''],
      ['doc',{both:'커밋 + PR',commit:'커밋',pr:'PR'}[$('command').value],runs?(result?'검토 가능':'응답 확인'):'초안 대기',result?'active':'']
    ];
    $('flow').innerHTML=nodes.map(([img,name,sub,cls],i)=>
        (i?'<div class="arrow '+(cls==='active'?'done':'')+'"></div>':'')+
        '<div class="node '+cls+'"><i>'+icon(img)+'</i><div><b>'+name+'</b><span>'+sub+'</span></div></div>').join('');
}
let context=false;
function patch(){
    const r=report;
    $('context').hidden=!r.fingerprint;
    $('context').textContent=context?'변경만 보기':'문맥 보기';
    $('scope').textContent=r.selected?(r.staged?'git diff --cached':'git diff'):'Git diff';
    if(!r.fingerprint){
        const hint=dirty?'변경분을 확인하고 있습니다.':r.selected?'보호 대상과 분석 불가 파일을 제외했습니다.':
          r.untracked?'미추적 파일은 git add 후 포함됩니다.':source==='repo'?'편집기에서 추적 중인 파일을 수정하고 저장하세요.':'위 코드의 timeout 값을 바꿔 보세요.';
        $('patch').innerHTML=empty(dirty?'분석 중':r.changed?'전송 대상 없음':'변경 사항이 없습니다',hint);
    } else {
        $('patch').innerHTML=r.files.map(f=>'<div class="path">'+esc(f.status+'  '+f.path)+'</div>'+
           f.diff.filter(l=>context||l[0]!==' ').map(l=>'<pre class="line '+(l[0]==='+'?'add':l[0]==='-'?'del':'')+'">'+esc(l)+'</pre>').join('')).join('');
    }
    const parts=[];
    if(r.fingerprint)parts.push(r.files.length+'파일'+(context?'':' · 문맥 포함'));
    if(r.staged&&r.unstaged)parts.push('추가 수정 제외 · 인덱스 우선');
    if(r.untracked)parts.push('미추적 '+r.untracked+'개 제외');
    for(const [k,v] of Object.entries(r.excluded||{}))parts.push(k+' '+v+'개 제외');
    if(r.partial)parts.push('부분 요약 '+r.lines+'/'+r.total+'줄');
    $('safe').textContent=parts.join(' · ')||'외부 전송 없음';
}
function resultHTML(run){
    if(run.error)return '<div class="warn">'+esc(run.error)+'</div>';
    const chunks=run.text.split('\n\n--------------------\n\n');
    let html='<div class="summary">'+esc(chunks.shift().replace(/^변경 요약\n/,''))+'</div>';
    for(const [idx,chunk] of chunks.entries()){
        const [heading,...lines]=chunk.split('\n');
        html+='<div class="draft"><div class="row">'+esc(heading)+'<button class="plain" data-copy="'+idx+'">'+icon('copy')+'복사</button></div>';
        for(const [j,line] of lines.entries()){
            if(!line)continue;
            if(line.startsWith('## '))html+='<h4>'+esc(line.slice(3))+'</h4>';
            else if(!j)html+='<h3>'+esc(line)+'</h3>';
            else html+='<p>'+esc(line)+'</p>';
        }
        html+='</div>';
    }
    return html;
}
function showOutput(el,run){
    el.innerHTML=resultHTML(run);
    el.scrollTop=0;
    for(const b of el.querySelectorAll('button[data-copy]'))b.onclick=async()=>{
        const chunk=run.text.split('\n\n--------------------\n\n')[Number(b.dataset.copy)+1];
        await rpc('copy',{text:chunk.slice(chunk.indexOf('\n')+1)});
        b.textContent='복사됨';
        setTimeout(()=>b.textContent='복사',1400);
    };
}
function drawLive(){
    const run=single?.runs[0];
    $('sourceMark').textContent=run?'실제 요청 · '+(run.tokens??'–')+' 토큰 · '+run.seconds+'초':'gpt-5.4-mini';
    if(run)showOutput($('single'),run);
    else $('single').innerHTML=empty(pending?'응답을 기다리고 있습니다':report.fingerprint?'변경분을 확인하고 생성하세요':'코드를 고치면 여기에 초안이 나옵니다',
        pending?'전송한 입력은 고정됩니다.':hasKey?'왼쪽의 정제된 변경분만 사용합니다.':'오른쪽 위에서 API 키를 입력하세요.',art);
}
function comparisonForm(){
    $('twins').innerHTML=['A','B'].map((side,i)=>
      '<div class="panel ab"><div class="row"><i>'+side+'</i><div class="group">'+
      '<label>temperature <input id="t'+i+'" type="number" min="0" max="2" step="0.1" value="0.2"></label>'+
      '<label>max-tokens <input id="n'+i+'" type="number" min="1" max="4096" value="800"></label></div></div>'+
      '<div class="metrics" id="metrics'+i+'"></div><div class="body" id="out'+i+'"></div></div>').join('');
    for(const el of $('twins').querySelectorAll('input'))el.oninput=()=>{
        if(variable==='temperature')$('n1').value=$('n0').value;
        else $('t1').value=$('t0').value;
        pair=null;message();drawCompare();pipeline();
    };
}
function changeVariable(field){
    variable=field;pair=null;
    setChoice('variables','field',field);
    $('t0').value='0.2';$('n0').value='800';
    $('t1').value=field==='temperature'?'0.9':'0.2';
    $('n1').value=field==='tokens'?'250':'800';
    draw();
}
function drawCompare(){
    $('copyPair').hidden=!pair;
    $('stamp').textContent=report.fingerprint?.slice(0,9)||'입력 없음';
    $('abInfo').textContent=!report.fingerprint?'라이브에서 코드 한 줄을 수정하세요.':
     (report.partial?'부분 요약 · ':'')+report.files.length+'파일 / '+report.lines+'줄 · '+report.model+' · '+fieldNames[variable]+'만 변경 · 실제 요청 2회';
    $('t1').disabled=pending||variable==='tokens';
    $('n1').disabled=pending||variable==='temperature';
    const runs=pair?.runs||[];
    for(const i of [0,1]){
        const run=runs[i];
        $('metrics'+i).innerHTML=[['tokens','출력 토큰'],['chars','초안 글자'],['bullets','불릿'],['seconds','초']].map(([k,label])=>{
            const max=Math.max(...runs.map(r=>r[k]||0),0.01);
            return '<span>'+label+'<strong>'+(run?.[k]??'–')+'</strong><div class="meter"><div style="width:'+100*(run?.[k]||0)/max+'%"></div></div></span>';
        }).join('');
        if(run)showOutput($('out'+i),run);
        else $('out'+i).innerHTML=empty(pending?'비교 생성 중':i?'B · 변경 조건':'A · 기준 조건',
          i?'같은 입력으로 표현과 분량을 비교합니다.':'측정값은 응답을 받은 후 표시됩니다.');
    }
}
const block=(a,b,cls='')=>'<div class="block '+cls+'">'+esc(a)+'<span>'+esc(b)+'</span></div>';
const route=(...parts)=>'<div class="route">'+parts.join('<div class="arrow done"></div>')+'</div>';
function diagram(center, top, bottom, first, second, selection, merge){
    // One decision with two paths, or two message roles joining a single request.
    let svg='<svg class="fork" viewBox="0 0 454 96" role="img" aria-label="'+center+'">';
    for(const [i,y] of [23,73].entries()){
        const active=selection===i+1||selection===3;
        const stroke=active?'#008469':'#9ba9bc';
        const edge=merge?'M198 '+y+' H268 Q286 '+y+' 286 48 H321':
          'M133 48 H154 Q171 48 171 '+y+' H255';
        const x=merge?321:255, left=merge?1:257;
        svg+='<path d="'+edge+'" fill="none" stroke="'+stroke+'" stroke-width="2"/>'+
        '<path d="M'+x+' '+(merge?48:y)+'l-7 -4v8Z" fill="'+stroke+'"/>'+
        '<text x="'+(merge?232:210)+'" y="'+(y-6)+'" fill="'+stroke+'" font-size="12">'+(i?bottom:top)+'</text>'+
        '<rect x="'+left+'" y="'+(y-19)+'" width="196" height="38" rx="10" fill="'+(active?'#def6ec':'#f0f3f9')+'"/>'+
        '<text x="'+(left+98)+'" y="'+(y+5)+'" fill="'+(active?'#006850':'#53657f')+'">'+(i?second:first)+'</text>';
    }
    svg+=(merge?'<rect x="322" y="22" width="130" height="52" rx="15" fill="#edeaff"/>':
        '<path d="M67 2 133 48 67 94 1 48Z" fill="#edeaff"/>')+
        '<text x="'+(merge?387:67)+'" y="53" fill="#423abc">'+center+'</text></svg>';
    return svg;
}
function drawMap(){
    const r=report, data=r.files&&{why:'',files:r.files,partial:r.partial};
    $('gitGraph').innerHTML=diagram('준비한 변경', '있음', '없음',
        'HEAD ↔ 인덱스', '인덱스 ↔ 작업 파일',r.selected?(r.staged?1:2):0, false)+
        '<div class="foot">'+(r.staged?'git diff --cached'+(r.unstaged?'　·　추가 수정 제외':''):r.selected?'git diff　·　작업 파일 선택':'대기　·　미추적 제외')+'</div>';
    const rate=r.changed?Math.round(100*(r.files?.length||0)/r.changed):0;
    $('filterGraph').innerHTML=route(block('변경',(r.changed||0)+'파일'),block('선택',(r.selected||0)+'파일'),
        block('정제',(r.files?.length||0)+'파일','hit'))+
        '<div class="meter" aria-label="파일 포함 비율"><div style="background:#189d83;width:'+rate+'%"></div></div><div class="foot">가림 '+(r.masks||0)+'건　·　'+
        (r.lines||0)+' / 200줄　·　최대 10파일 / 24,000자</div>';
    $('requestGraph').innerHTML=diagram('OpenAI', '규칙', '자료', 'developer', 'user · Git diff',data?3:0,true)+
      '<div class="foot">HTTPS POST　·　키는 헤더에만　·　30초 제한</div>';
    const verified=(pair||single)?.runs.filter(x=>x.text).length||0;
    $('outputGraph').innerHTML=route(block('AI','JSON Schema'),block('Python',verified?'통과 '+verified+'건':'72 / 80자',verified?'hit':'purple'),block('사람','사실 검토'))+
      '<div class="foot">Why　→　What　→　How to Test</div>';
    $('payload').textContent=data?r.prompt+'\n\n'+JSON.stringify(data,null,2):'변경 사항 없음';
}
function draw(){
    for(const el of document.querySelectorAll('button,input,select,textarea'))el.disabled=pending;
    $('stage').disabled=pending||(stagedCode===null&&$('editor').value===example);
    $('stage').textContent=stagedCode===null?'git add':'스테이징 해제';
    $('stage').classList.toggle('set',stagedCode!==null);
    $('run').disabled=$('pair').disabled=pending||!report.fingerprint;
    $('run').textContent=pending?'생성 중…':'AI 초안 생성 · 1회';
    $('auto').disabled=pending||!hasKey;
    $('count').textContent='API 시도 '+attempts+'회　·　OpenAI 전송 시 비용 발생';
    $('rubric').textContent=snippets[page];
    pipeline();patch();drawLive();drawCompare();drawMap();
}
function config(t,n){
    const temperature=$(t).valueAsNumber, tokens=$(n).valueAsNumber;
    if(!(temperature>=0&&temperature<=2&&Number.isInteger(tokens)&&tokens>=1&&tokens<=4096))
        throw Error('temperature는 0~2, max-tokens는 1~4096 정수로 입력하세요.');
    return {temperature,tokens};
}
async function generate(compare){
    clearTimeout(autoTimer);
    if(pending||dirty||!report.fingerprint)return;
    if(!hasKey){message('오른쪽 위에서 OpenAI API 키를 먼저 입력하세요. 전송 0회');return}
    message();
    try{
        const configs=compare?[config('t0','n0'),config('t1','n1')]:[config('temp','max')];
        if(compare&&configs[0][variable]===configs[1][variable])throw Error('A와 B의 값을 다르게 설정하세요.');
        pending=true;
        if(compare)pair=null;else single=null;
        draw();
        const result=await rpc('generate',{...requestData(),fingerprint:report.fingerprint,configs});
        attempts+=result.runs.length;
        if(result.runs.some(x=>x.error))stopAuto();
        if(compare)pair={...result,configs,when:new Date().toISOString()};else single=result;
    }catch(e){stopAuto();message(e.message)}
    finally{pending=false;draw()}
}
async function boot(){
    const info=await rpc('init');
    nativeState(await rpc('status'));
    example=info.example;start=info.start;
    $('editor').value=example;
    $('editor').oninput=()=>edit();
    $('editor').onkeydown=e=>{
        if(e.key==='Tab'){
            e.preventDefault();
            const target=e.currentTarget;
            target.setRangeText('    ',target.selectionStart,target.selectionEnd,'end');edit();
        }
    };
    $('quick').onclick=()=>{
        const next=$('editor').value.replace(/timeout\s*=\s*\d+/,'timeout=60');
        if(next!==$('editor').value)edit(next);
    };
    $('stage').onclick=()=>{
        stopAuto();
        stagedCode=stagedCode===null?$('editor').value:null;
        invalidate();preview();
    };
    $('restore').onclick=()=>{stopAuto();stagedCode=null;edit(example)};
    $('refresh').onclick=()=>preview();
    $('context').onclick=()=>{context=!context;patch()};
    $('copyPair').onclick=async()=>{
        if(!pair)return;
        const text=['# B3-2 · 1-6', pair.when, report.model+' / '+$('command').value+' / '+$('convention').value,
            '입력 ID '+pair.fingerprint, report.files.length+'파일 · '+report.lines+'줄'+(report.partial?' (부분 요약)':'')];
        pair.runs.forEach((run,i)=>{
            const conf=pair.configs[i];
            text.push('',(i?'B':'A')+' · temperature '+conf.temperature+' · max-tokens '+conf.tokens,
                (run.tokens??'–')+' 토큰 · '+(run.chars??'–')+'자 · '+run.seconds+'초',run.text||run.error);
        });
        await rpc('copy',{text:text.join('\n')});
        $('copyPair').textContent='복사됨';
        setTimeout(()=>$('copyPair').textContent='비교 기록 복사',1500);
    };
    $('keyBtn').onclick=async()=>{stopAuto();nativeState(await rpc('key'));invalidate();await preview()};
    $('folder').onclick=async()=>{nativeState(await rpc('folder'));invalidate();await preview()};
    for(const b of $('tabs').querySelectorAll('button'))b.onclick=()=>{
        stopAuto();page=b.dataset.page;setChoice('tabs','page',page);
        for(const el of document.querySelectorAll('section'))el.hidden=el.id!==page;
        message();draw();
    };
    for(const b of $('sources').querySelectorAll('button'))b.onclick=()=>{
        stopAuto();source=b.dataset.source;context=source==='repo';configureSource();invalidate();preview();
    };
    for(const b of $('variables').querySelectorAll('button'))b.onclick=()=>{message();changeVariable(b.dataset.field)};
    for(const id of ['command','convention'])$(id).onchange=()=>{stopAuto();invalidate();preview()};
    for(const id of ['temp','max'])$(id).oninput=()=>{clearTimeout(autoTimer);single=null;message();drawLive();pipeline()};
    $('auto').onchange=()=>{clearTimeout(autoTimer);message($('auto').checked?'실습 편집을 멈추면 2초 뒤 1회 전송합니다. 비용이 발생합니다.':'')};
    $('run').onclick=()=>generate(false);
    $('pair').onclick=()=>generate(true);
    drawCode();comparisonForm();configureSource();changeVariable('temperature');
    await preview();
    setInterval(()=>{if(source==='repo'&&!document.hidden&&!pending&&!previewing)preview()},1800);
    window.addEventListener('focus',()=>{if(source==='repo'&&!pending)preview()});
}
boot().catch(()=>message('Demo.command로 실행하고 Python 경로를 확인하세요.'));
