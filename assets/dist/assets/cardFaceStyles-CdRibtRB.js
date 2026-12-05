import{t as P,N as R,r as q}from"./index-CA1AhEa-.js";import{H as K}from"./HtmlSandboxPreview-BqkmhGMj.js";const Mo=({htmlContent:r,cssContent:t,compact:e=!1,height:o,fidelity:a="default",darkMode:d=!1,minHeight:n,className:i,onFrameClick:c,onFrameImageClick:l,onFrameSoundClick:m,onFrameWheel:f,trustedCss:s})=>{const p={mode:"template-safe",htmlContent:r,cssContent:t,compact:e,height:o,fidelity:a,darkMode:d,title:"card-preview",minHeight:n,className:i,onFrameClick:c,onFrameImageClick:l,onFrameSoundClick:m,onFrameWheel:f,trustedCss:s};return P.jsx(K,{...p})},B=200,k=new Map;function H(r){return`${R.language??""}\0${r}`}function h(r,t,e={}){const o=R.t(`common:template_render.${r}`,{defaultValue:t,...e});return typeof o=="string"&&o?o:t.replace(/\{\{(\w+)\}\}/g,(a,d)=>e[d]??a)}const V=new Set(["cloze","cloze-only","hint","type","text","furigana","kana","kanji","nc"]),U=/^c\d+::/,W=/\{\{\{([\s\S]*?)\}\}\}|\{\{([\s\S]*?)\}\}/g;function G(r){const t=typeof r=="string"?r:"",e=H(t),o=k.get(e);if(o)return o;const a=[],d=[],n=[],i=()=>n.length>0?n[n.length-1].children:d;let c=0;const l=new RegExp(W.source,"g");let m;for(;(m=l.exec(t))!==null;){m.index>c&&i().push({type:"text",value:t.slice(c,m.index)}),c=l.lastIndex;const s=(m[1]??m[2]??"").trim(),p=m[0];if(!s){a.push({code:"invalid-tag",message:h("empty_tag","空的模板标签"),tag:p});continue}if(U.test(s)){i().push({type:"text",value:p});continue}const g=s[0];if(g==="!")continue;if(g==="="||g===">"){a.push({code:"unsupported-tag",message:h("unsupported_tag","不支持的模板标签 {{tag}}",{tag:`{{${s}}}`}),tag:s});continue}if(g==="#"||g==="^"){const b=s.slice(1).trim();if(!b){a.push({code:"invalid-tag",message:h("section_missing_name","缺少名称的条件段"),tag:s});continue}const _={type:"section",name:b,inverted:g==="^",children:[],raw:s};i().push(_),n.push(_);continue}if(g==="/"){const b=s.slice(1).trim();if(n.length===0){a.push({code:"unbalanced-close",message:h("extra_close","多余的结束标签 {{tag}}",{tag:`{{/${b}}}`}),tag:s});continue}const _=n[n.length-1];if(_.name.toLowerCase()!==b.toLowerCase()){a.push({code:"unbalanced-close",message:h("close_mismatch","结束标签 {{close}} 与开始标签 {{open}} 不匹配",{close:`{{/${b}}}`,open:`{{#${_.name}}}`}),tag:s});const T=n.findIndex(L=>L.name.toLowerCase()===b.toLowerCase());T>=0&&(n.length=T);continue}n.pop();continue}let x=s;g==="&"&&(x=s.slice(1).trim());const y=x.split(":"),E=(y.pop()??"").trim(),z=y.map(b=>b.trim().toLowerCase()).filter(Boolean);if(!E&&z.length>0){a.push({code:"invalid-tag",message:h("filter_missing_field","过滤器缺少字段名 {{tag}}",{tag:`{{${s}}}`}),tag:s});continue}for(const b of z)!V.has(b)&&!b.startsWith("tts")&&a.push({code:"unknown-filter",message:h("unknown_filter","未知的模板过滤器「{{filter}}」，已按普通字段渲染",{filter:b}),tag:s});i().push({type:"var",name:E,filters:z,raw:s})}for(c<t.length&&i().push({type:"text",value:t.slice(c)});n.length>0;){const s=n.pop();a.push({code:"unclosed-section",message:h("unclosed_section","条件段 {{open}} 缺少结束标签 {{close}}",{open:`{{${s.inverted?"^":"#"}${s.name}}}`,close:`{{/${s.name}}}`}),tag:s.raw})}const f={nodes:d,issues:a};if(k.size>=B){const s=k.keys().next().value;s!==void 0&&k.delete(s)}return k.set(e,f),f}const $=r=>r.toLowerCase().replace(/[^a-z0-9\u4e00-\u9fff]/g,""),u={found:!1,value:void 0};function j(r,t){if(Object.prototype.hasOwnProperty.call(r,t))return{found:!0,value:r[t]};const e=t.trim();if(e!==t&&Object.prototype.hasOwnProperty.call(r,e))return{found:!0,value:r[e]};const o=e.toLowerCase();for(const d of Object.keys(r))if(d.toLowerCase()===o)return{found:!0,value:r[d]};const a=$(e);if(a){for(const d of Object.keys(r))if($(d)===a)return{found:!0,value:r[d]}}return u}function I(r){return typeof r=="object"&&r!==null&&!Array.isArray(r)}function O(r,t){for(let e=r.length-1;e>=0;e-=1){const o=r[e];if(I(o)){const a=j(o,t);if(a.found)return a}}return u}function N(r,t){const e=t.trim();if(!e)return u;if(e===".")return{found:!0,value:r[r.length-1]};const o=O(r,e);if(o.found)return o;if(e.includes(".")){const a=e.split(".").map(n=>n.trim()).filter(Boolean);if(a.length<2)return u;let d=O(r,a[0]);if(!d.found)return u;for(let n=1;n<a.length;n+=1)if(!I(d.value)||(d=j(d.value,a[n]),!d.found))return u;return d}return u}function Z(r){if(r==null)return"";if(typeof r=="string")return r;if(typeof r=="number"||typeof r=="boolean"||typeof r=="bigint")return String(r);if(Array.isArray(r))return r.map(t=>{if(t==null)return"";if(typeof t=="string"||typeof t=="number"||typeof t=="boolean"||typeof t=="bigint")return String(t);try{return JSON.stringify(t)}catch{return String(t)}}).join(", ");try{return JSON.stringify(r)}catch{return String(r)}}function J(r){return r==null||r===!1||r===""||r===0?!1:Array.isArray(r)?r.length>0:typeof r=="number"?!Number.isNaN(r):!0}const S=r=>r.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;").replace(/"/g,"&quot;").replace(/'/g,"&#x27;"),w=/\{\{c(\d+)::([\s\S]*?)\}\}/g;function A(r){const t=r.lastIndexOf("::");if(t===-1)return{text:r,hint:null};const e=r.slice(0,t),o=r.slice(t+2);return{text:e,hint:o||null}}function Q(r,t){const{side:e,ordinal:o}=t;return r.replace(w,(a,d,n)=>{const i=Number.parseInt(d,10),{text:c,hint:l}=A(n),m=o==null||i===o;if(e==="back")return m?`<span class="cloze-revealed" data-cloze-ordinal="${i}">${c}</span>`:c;if(!m)return c;const f=l?`<span class="cloze-hint">${l}</span>`:"";return`<span class="cloze" data-cloze-ordinal="${i}">[...]</span>${f}`})}function Y(r){return r.replace(w,(t,e,o)=>A(o).text)}function wo(r){const t=new Set,e=new RegExp(w.source,"g");let o;for(;(o=e.exec(r))!==null;){const a=Number.parseInt(o[1],10);Number.isFinite(a)&&t.add(a)}return[...t].sort((a,d)=>a-d)}const X=/([^\s>[\]]+)\[([^[\]]+)\]/g;function C(r,t){return r.replace(X,(e,o,a)=>t==="kana"?a:t==="kanji"?o:`<ruby>${o}<rt>${a}</rt></ruby>`)}const oo=/\[sound:([^\]]+)\]/gi;function eo(r,t){return t==="keep"?r:r.replace(oo,(e,o)=>{if(t==="strip")return"";const a=S(o.trim());return`<span class="anki-sound" role="img" aria-label="audio" data-sound-file="${a}"><span class="anki-sound-icon" aria-hidden="true">&#9834;</span><span class="anki-sound-name">${a}</span></span>`})}function to(r,t){switch(r.trim().toLowerCase()){case"frontside":return t.side==="front"?(t.issues.push({code:"frontside-on-front",message:h("frontside_on_front","{{tag}} 只能用于背面模板",{tag:"{{FrontSide}}"}),tag:r}),""):t.frontSide;case"tags":{const e=t.special.tags;return e==null?"":Array.isArray(e)?e.join(", "):String(e)}case"deck":return t.special.deck??"";case"subdeck":return t.special.subdeck??t.special.deck??"";case"card":return t.special.cardName??"";case"type":return t.special.noteTypeName??"";default:return null}}function ro(r,t){return t?`<details class="anki-hint"><summary class="anki-hint-summary">${S(r.trim()||"Hint")}</summary><span class="anki-hint-content">${t}</span></details>`:""}function no(r,t,e){const o=S(r.trim());return e==="front"?`<span class="anki-type-input" data-anki-type-field="${o}" role="textbox" aria-label="${o}"></span>`:`<span class="anki-type-answer" data-anki-type-field="${o}">${t}</span>`}function ao(r,t,e){let o=Z(t);for(let a=r.filters.length-1;a>=0;a-=1)switch(r.filters[a]){case"cloze":o=Q(o,{side:e.side,ordinal:e.clozeOrdinal});break;case"cloze-only":{const n=e.clozeOrdinal,i=[],c=new RegExp(w.source,"g");let l;for(;(l=c.exec(o))!==null;){const m=Number.parseInt(l[1],10);(n==null||m===n)&&i.push(A(l[2]).text)}o=i.join(", ");break}case"hint":o=ro(r.name,o);break;case"type":o=no(r.name,o,e.side);break;case"text":o=Y(o);break;case"furigana":o=C(o,"furigana");break;case"kana":o=C(o,"kana");break;case"kanji":o=C(o,"kanji");break}return o}function M(r,t){let e="";for(const o of r){if(o.type==="text"){e+=o.value;continue}if(o.type==="var"){const i=N(t.frames,o.name);let c=i.value;if(!i.found){const l=to(o.name,t);l!==null?c=l:c=void 0}e+=ao(o,c,t);continue}const a=N(t.frames,o.name),d=a.found?a.value:void 0,n=J(d);if(o.inverted){n||(e+=M(o.children,t));continue}if(n){if(Array.isArray(d)){for(const i of d)t.frames.push(i),e+=M(o.children,t),t.frames.pop();continue}t.frames.push(d),e+=M(o.children,t),t.frames.pop()}}return e}function F(r,t,e={}){try{const o=G(r??""),a={frames:[t??{}],side:e.side??"front",frontSide:e.frontSide??"",clozeOrdinal:e.clozeOrdinal??null,special:e.special??{},issues:[...o.issues]};let d=M(o.nodes,a);return d=eo(d,e.soundStrategy??"badge"),{html:d,issues:a.issues,ok:a.issues.length===0}}catch(o){const a=o instanceof Error?o.message:String(o);return{html:"",issues:[{code:"render-exception",message:h("render_exception","模板渲染异常：{{message}}",{message:a})}],ok:!1}}}const io=/\[PDF@[A-Za-z0-9_-]+:\s*(\d+(?:[-,]\d+)*)\]/gi,co=/\[PDF@[A-Za-z0-9_-]+\]/gi,so=/\[(?:思维导图|导图|脑图|MindMap|mindmap):(?:mm_|mv_)[A-Za-z0-9_-]+(?:#[^:\]\n]+)?(?::([^\]]+))?\]/gi,lo=/\[(?:题目集|题库|练习册|QuestionBank|question[_ ]?bank|qbank):[\w-]+(?:#[\w-]+)?(?::([^\]]+))?\]/gi,mo=/\[(?:知识库|knowledge base|knowledge|记忆|memory|搜索|search|web|图片|image|灵感|insight)-\d+\]/gi,bo=/\[(?:PDF@|思维导图:|导图:|脑图:|MindMap:|mindmap:|题目集:|题库:|练习册:|QuestionBank:|question[_ ]?bank:|qbank:|知识库-|knowledge|记忆-|memory-|搜索-|search-|web-|图片-|image-|灵感-|insight-)/i;function go(r){return!r||!bo.test(r)?r:r.replace(io,(t,e)=>`第 ${e.replace(/,/g,"、")} 页`).replace(co,"").replace(so,(t,e)=>e?.trim()??"").replace(lo,(t,e)=>e?.trim()??"").replace(mo,"").replace(/[ \t]{2,}/g," ").replace(/\s+([，。；、,.;)）])/g,"$1").replace(/[ \t]*[；;，,、]?[ \t]*$/gm,t=>/[；;，,、]/.test(t)&&/\S/.test(t)?"":t.trimEnd()).trimEnd()}class zo{static renderCard(t,e){const o=this.renderCardDetailed(t,e);return{front:o.front.html,back:o.back.html}}static renderCardDetailed(t,e,o={}){try{return this.renderCardDetailedUnsafe(t,e,o)}catch(a){const d=a instanceof Error?a.message:String(a),n={html:"",issues:[{code:"render-exception",message:h("card_render_failed","卡片渲染失败：{{message}}",{message:d})}],ok:!1};return{front:n,back:{...n,issues:[...n.issues]}}}}static renderCardDetailedUnsafe(t,e,o={}){const a=this.prepareRenderData(t),d=this.humanizeCitations(this.applyTemplateFieldAliases(a,e));this.emitTemplateMismatchDebug(t,e,d);const n={tags:this.resolveTags(d),noteTypeName:e.note_type,cardName:e.name,...o.special},i=F(e.front_template,d,{side:"front",clozeOrdinal:o.clozeOrdinal??null,special:n,soundStrategy:o.soundStrategy}),c=F(e.back_template,d,{side:"back",frontSide:i.html,clozeOrdinal:o.clozeOrdinal??null,special:n,soundStrategy:o.soundStrategy});return{front:i,back:c}}static batchRender(t,e){return t.map(o=>{const{front:a,back:d}=this.renderCard(o,e);return{...o,front:a||o.front,back:d||o.back,extra_fields:o.extra_fields}})}static humanizeCitations(t){const e={...t};for(const[o,a]of Object.entries(e))typeof a=="string"&&(e[o]=go(a));return e}static resolveTags(t){const e=t.Tags??t.tags;if(e!=null)return Array.isArray(e)?e.map(o=>String(o)):String(e)}static prepareRenderData(t){const e=t,o={...e,Front:e.front||"",Back:e.back||"",Tags:e.tags||[],Text:e.text||""},a=d=>{const n=d.trim(),i=n.match(/^option([a-z])$/i);return i?`Option${i[1].toUpperCase()}`:n.replace(/(^|_|\s)([a-z])/g,(c,l,m)=>m.toUpperCase())};return e.extra_fields&&Object.entries(e.extra_fields).forEach(([d,n])=>{const i=a(d);try{if(typeof n=="string"&&(n.startsWith("[")||n.startsWith("{"))){const c=JSON.parse(n);o[d]=c,o[i]=c}else o[d]=n,o[i]=n}catch{o[d]=n,o[i]=n}}),e.fields&&typeof e.fields=="object"&&Object.entries(e.fields).forEach(([d,n])=>{const i=a(d);if((!(d in o)||!o[d])&&(o[d]=n),!(i in o)||!o[i])try{if(typeof n=="string"&&(n.startsWith("[")||n.startsWith("{"))){const c=JSON.parse(n);o[i]=c}else o[i]=n}catch{o[i]=n}}),Object.keys(e).forEach(d=>{if(!["id","created_at","updated_at","extra_fields"].includes(d)){const n=a(d);n in o||(o[n]=e[d])}}),!o.Tips&&o.tips&&(o.Tips=o.tips),!o.CommonMistakes&&o.commonmistakes&&(o.CommonMistakes=o.commonmistakes),o}static applyTemplateFieldAliases(t,e){const o={...t},a=Array.isArray(e.fields)?e.fields:[],d=new Map,n=l=>l.toLowerCase().replace(/[^a-z0-9]/g,"");Object.keys(o).forEach(l=>{const m=n(l);d.has(m)||d.set(m,l)});const i=o.front??o.Front,c=o.back??o.Back;for(const l of a){if(!l)continue;const m=l.toLowerCase(),f=n(l),s=o[l],p=o[m],g=s!=null&&String(s).trim()!=="",x=p!=null&&String(p).trim()!=="";if(!g&&x){o[l]=p;continue}if(!g){const y=d.get(f);if(y&&y in o){o[l]=o[y],o[m]=o[y];continue}}g||((m==="question"||m==="word"||m==="name")&&i?(o[l]=i,o[m]=i):["back","explanation","definition","desc","expl","backdetail","answer"].includes(m)&&c&&(o[l]=c,o[m]=c))}return o}static emitTemplateMismatchDebug(t,e,o){const a=Object.entries(e.field_extraction_rules??{}).filter(([,n])=>!!n?.is_required).map(([n])=>n);if(a.length===0)return;const d=a.filter(n=>{const i=n.toLowerCase(),c=o[n]??o[i];return c==null?!0:typeof c=="string"?c.trim().length===0:Array.isArray(c)?c.length===0:!1});if(d.length!==0)try{const n=typeof t.id=="string"?t.id:"?";window.dispatchEvent(new CustomEvent("chatanki-debug-lifecycle",{detail:{level:"warn",phase:"render:stack",summary:`template data missing required=${d.join(",")} card=${n.slice(0,8)} template=${e.id}`,detail:{cardId:n==="?"?null:n,templateId:e.id,templateName:e.name,missingRequiredFields:d,availableKeys:Object.keys(o).slice(0,40)}}}))}catch{}}static prerenderForExport(t,e){return t}static needsPrerender(t,e){return!1}}function ho(r){return r?r.replace(/\boverflow(-x|-y)?(\s*:\s*)hidden\b/gi,"overflow$1$2auto"):""}const po=`
:where(img) { max-width: 100%; height: auto; }
:where(img:not([data-anki-media-pending="1"])) { cursor: zoom-in; }
img[data-anki-media-pending="1"] {
  display: inline-block;
  min-width: 160px;
  min-height: 120px;
  border-radius: 8px;
  background: rgba(128, 128, 128, 0.14);
  opacity: 0.65;
  cursor: progress;
}
:where(audio) { display: block; width: 100%; max-width: 320px; margin: 6px auto; }
:where(video) { max-width: 100%; height: auto; }
.anki-hint { display: inline-block; margin: 2px 0; }
.anki-hint > .anki-hint-summary {
  cursor: pointer;
  color: #2563eb;
  text-decoration: underline dotted;
  list-style: none;
  display: inline;
  user-select: none;
}
.anki-hint > .anki-hint-summary::-webkit-details-marker { display: none; }
.anki-hint[open] > .anki-hint-summary { opacity: 0.65; }
.anki-hint > .anki-hint-content { display: inline-block; margin-left: 0.4em; }
.anki-sound-player {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  max-width: 100%;
  margin: 6px auto;
  vertical-align: middle;
}
.anki-sound-player > audio.anki-audio {
  margin: 0;
  flex: 1 1 auto;
  min-width: 180px;
}
.anki-sound,
.anki-sound-play,
.anki-sound-btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 0.35em;
  min-height: 32px;
  padding: 0.25em 0.7em;
  border: 1px solid currentColor;
  border-radius: 999px;
  background: rgba(128, 128, 128, 0.14);
  color: inherit;
  font: inherit;
  font-size: 0.85em;
  line-height: 1.3;
  cursor: pointer;
  vertical-align: baseline;
  flex-shrink: 0;
}
.anki-sound-play {
  min-width: 34px;
  padding: 0.25em 0.55em;
}
.anki-sound-play:hover,
.anki-sound-btn:hover:not(:disabled) {
  background: rgba(128, 128, 128, 0.26);
}
.anki-sound-btn:disabled {
  opacity: 0.72;
  cursor: progress;
}
.anki-sound-name { max-width: 14em; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.anki-type-input {
  display: inline-block;
  min-width: 10em;
  min-height: 1.2em;
  border-bottom: 1.5px dashed currentColor;
  opacity: 0.6;
  vertical-align: baseline;
}
.anki-type-answer { font-weight: 600; border-bottom: 1.5px solid currentColor; }
.arch-card.flipped .arch-content { display: block; }
`,fo=`
:where(html) { color-scheme: dark; }
:where(body) { color: #e5e7eb; }
:where(a) { color: #93c5fd; }
:where(hr) { border-color: rgba(255, 255, 255, 0.18); }
.anki-hint > .anki-hint-summary { color: #93c5fd; }
:where(body.nightMode .cloze, body.night_mode .cloze) {
  background: #1e3a5f;
  color: #bfdbfe;
  border: 1px solid #3b82f6;
  border-radius: 4px;
  padding: 1px 6px;
  font-weight: 600;
}
body.card.nightMode:has(.glass-panel, .lab-card, .redact-card, .exam-paper, .mono-page, .fn-page, .mg-sheet, .sem-sheet, .nom-sheet, .swiss-wrapper, .manuscript-card, .polar-card, .arch-card, .lex-card, .bot-card, .eink-card),
body.card.night_mode:has(.glass-panel, .lab-card, .redact-card, .exam-paper, .mono-page, .fn-page, .mg-sheet, .sem-sheet, .nom-sheet, .swiss-wrapper, .manuscript-card, .polar-card, .arch-card, .lex-card, .bot-card, .eink-card) {
  background: #14161a !important;
  background-color: #14161a !important;
  color: #f3f4f6 !important;
}
body.card.nightMode .glass-panel,
body.card.night_mode .glass-panel,
body.card.nightMode .lab-card,
body.card.night_mode .lab-card {
  background: #1e222a !important;
  color: #f3f4f6 !important;
  border-color: #333a47 !important;
  box-shadow: 0 8px 24px rgba(0, 0, 0, 0.45) !important;
}
body.card.nightMode .glass-sub,
body.card.night_mode .glass-sub,
body.card.nightMode .lab-tag,
body.card.night_mode .lab-tag {
  color: #9ca3af !important;
}
body.card.nightMode .glass-text,
body.card.night_mode .glass-text,
body.card.nightMode .lab-q,
body.card.night_mode .lab-q {
  color: #f3f4f6 !important;
  border-bottom-color: #333a47 !important;
}
body.card.nightMode .glass-extra,
body.card.night_mode .glass-extra {
  color: #9ca3af !important;
  border-top-color: #333a47 !important;
}
body.card.nightMode .glass-panel .cloze,
body.card.night_mode .glass-panel .cloze,
body.card.nightMode .glass-panel .cloze b,
body.card.night_mode .glass-panel .cloze b {
  background: #1e3a5f !important;
  color: #bfdbfe !important;
  border: 1px solid #3b82f6 !important;
  font-weight: 600 !important;
}
body.card.nightMode .glass-panel.revealed .cloze,
body.card.night_mode .glass-panel.revealed .cloze,
body.card.nightMode .glass-panel.revealed .cloze b,
body.card.night_mode .glass-panel.revealed .cloze b {
  background: #14532d !important;
  color: #86efac !important;
  border-color: #22c55e !important;
  font-weight: 600 !important;
}
body.card.nightMode .redact-card,
body.card.night_mode .redact-card {
  background: #1b1f27 !important;
  color: #f3f4f6 !important;
  border-color: #374151 !important;
}
body.card.nightMode .redact-header,
body.card.night_mode .redact-header {
  color: #9ca3af !important;
}
body.card.nightMode .redact-text,
body.card.night_mode .redact-text {
  color: #f3f4f6 !important;
}
body.card.nightMode .redact-card .cloze,
body.card.night_mode .redact-card .cloze,
body.card.nightMode .redact-card .cloze b,
body.card.night_mode .redact-card .cloze b {
  background: #334155 !important;
  color: #f8fafc !important;
  border: 1px solid #64748b !important;
  font-weight: 600 !important;
}
body.card.nightMode .redact-card.revealed .cloze,
body.card.night_mode .redact-card.revealed .cloze,
body.card.nightMode .redact-card.revealed .cloze b,
body.card.night_mode .redact-card.revealed .cloze b {
  background: rgba(248, 113, 113, 0.14) !important;
  color: #fca5a5 !important;
  border-color: transparent !important;
  border-bottom: 2px solid #f87171 !important;
}
body.card.nightMode .exam-paper,
body.card.night_mode .exam-paper {
  background: #211f1c !important;
  color: #edeae2 !important;
  border: 1px solid #38332c !important;
  box-shadow: 0 8px 26px rgba(0, 0, 0, 0.45) !important;
}
body.card.nightMode .exam-head,
body.card.night_mode .exam-head {
  color: #b5aa97 !important;
}
body.card.nightMode .exam-rule,
body.card.night_mode .exam-rule {
  border-color: #6b6356 !important;
}
body.card.nightMode .exam-front .cloze,
body.card.night_mode .exam-front .cloze {
  color: #93c5fd !important;
  background: rgba(59, 130, 246, 0.16) !important;
  border-bottom: 1.5px solid #60a5fa !important;
  border-radius: 3px;
}
body.card.nightMode .exam-front .cloze-hint,
body.card.night_mode .exam-front .cloze-hint {
  color: #cbd5e1 !important;
}
body.card.nightMode .exam-back .cloze,
body.card.night_mode .exam-back .cloze,
body.card.nightMode .exam-back .cloze-revealed,
body.card.night_mode .exam-back .cloze-revealed {
  color: #fda4af !important;
  border-bottom-color: rgba(253, 164, 175, 0.65) !important;
}
body.card.nightMode .exam-remark-sep,
body.card.night_mode .exam-remark-sep {
  border-top-color: #575046 !important;
}
body.card.nightMode .exam-remark-body,
body.card.night_mode .exam-remark-body {
  color: #c7bfb1 !important;
}
body.card.nightMode .exam-remark-body .exam-remark-label,
body.card.night_mode .exam-remark-body .exam-remark-label {
  color: #fda4af !important;
}
body.card.nightMode .lab-opt,
body.card.night_mode .lab-opt {
  color: #e5e7eb !important;
  background: #262b36 !important;
  border-color: #3a4252 !important;
}
body.card.nightMode .lab-opt:hover:not(.answered),
body.card.night_mode .lab-opt:hover:not(.answered) {
  background: #303746 !important;
}
body.card.nightMode .lab-opt.correct,
body.card.night_mode .lab-opt.correct {
  background: #14532d !important;
  border-color: #22c55e !important;
  color: #bbf7d0 !important;
}
body.card.nightMode .lab-opt.wrong,
body.card.night_mode .lab-opt.wrong {
  background: #7f1d1d !important;
  border-color: #f87171 !important;
  color: #fecaca !important;
}
body.card.nightMode .explanation-box,
body.card.night_mode .explanation-box {
  background: #252a34 !important;
  color: #d1d5db !important;
}
body.nightMode .mono-page,
body.night_mode .mono-page,
body.card.nightMode .mono-page,
body.card.night_mode .mono-page,
body.nightMode .fn-page,
body.night_mode .fn-page,
body.card.nightMode .fn-page,
body.card.night_mode .fn-page,
body.nightMode .mg-sheet,
body.night_mode .mg-sheet,
body.card.nightMode .mg-sheet,
body.card.night_mode .mg-sheet,
body.nightMode .sem-sheet,
body.night_mode .sem-sheet,
body.card.nightMode .sem-sheet,
body.card.night_mode .sem-sheet,
body.nightMode .nom-sheet,
body.night_mode .nom-sheet,
body.card.nightMode .nom-sheet,
body.card.night_mode .nom-sheet {
  background: #1f1d1a !important;
  color: #f5f2eb !important;
  border: 1px solid #443e35 !important;
}
/* design-monograph dark contrast */
body.nightMode .mono-q,
body.night_mode .mono-q,
body.card.nightMode .mono-q,
body.card.night_mode .mono-q {
  color: #faf7f0 !important;
}
body.nightMode .mono-series,
body.night_mode .mono-series,
body.card.nightMode .mono-series,
body.card.night_mode .mono-series,
body.nightMode .mono-src,
body.night_mode .mono-src,
body.card.nightMode .mono-src,
body.card.night_mode .mono-src {
  color: #cdc4b4 !important;
}
body.nightMode .mono-rule,
body.night_mode .mono-rule,
body.card.nightMode .mono-rule,
body.card.night_mode .mono-rule {
  border-color: #a39886 !important;
}
body.nightMode .mono-sep,
body.night_mode .mono-sep,
body.card.nightMode .mono-sep,
body.card.night_mode .mono-sep {
  color: #fca5a5 !important;
}
body.nightMode .mono-hint,
body.night_mode .mono-hint,
body.card.nightMode .mono-hint,
body.card.night_mode .mono-hint {
  color: #d6cebe !important;
}
/* design-seminar dark contrast */
body.nightMode .sem-head,
body.night_mode .sem-head,
body.card.nightMode .sem-head,
body.card.night_mode .sem-head {
  color: #d0c7b6 !important;
  border-bottom-color: #6b6356 !important;
}
body.nightMode .sem-q,
body.night_mode .sem-q,
body.card.nightMode .sem-q,
body.card.night_mode .sem-q {
  color: #faf7f0 !important;
}
body.nightMode .sem-step,
body.night_mode .sem-step,
body.card.nightMode .sem-step,
body.card.night_mode .sem-step {
  border-bottom-color: #3f3a32 !important;
}
body.nightMode .sem-num,
body.night_mode .sem-num,
body.card.nightMode .sem-num,
body.card.night_mode .sem-num {
  color: #d9f99d !important;
}
body.nightMode .sem-note,
body.night_mode .sem-note,
body.card.nightMode .sem-note,
body.card.night_mode .sem-note {
  color: #d4cbb9 !important;
}
body.nightMode .sem-note .sem-nb,
body.night_mode .sem-note .sem-nb,
body.card.nightMode .sem-note .sem-nb,
body.card.night_mode .sem-note .sem-nb {
  color: #fda4af !important;
}
body.nightMode .sem-hint,
body.night_mode .sem-hint,
body.card.nightMode .sem-hint,
body.card.night_mode .sem-hint {
  color: #d6cebe !important;
}
body.nightMode .mono-a,
body.night_mode .mono-a,
body.card.nightMode .mono-a,
body.card.night_mode .mono-a,
body.card.nightMode .fn-note,
body.card.night_mode .fn-note,
body.card.nightMode .mg-def,
body.card.night_mode .mg-def,
body.nightMode .sem-text,
body.night_mode .sem-text,
body.card.nightMode .sem-text,
body.card.night_mode .sem-text,
body.card.nightMode .nom-def-body,
body.card.night_mode .nom-def-body,
body.card.nightMode .nom-name,
body.card.night_mode .nom-name {
  color: #ebe5d9 !important;
}
/* design-swiss */
body.nightMode .swiss-shell,
body.night_mode .swiss-shell,
body.card.nightMode .swiss-shell,
body.card.night_mode .swiss-shell {
  background: #1c2028 !important;
  color: #f8fafc !important;
  box-shadow: inset 0 0 0 1px #3b4454 !important;
}
body.nightMode .swiss-h1,
body.night_mode .swiss-h1,
body.nightMode .swiss-front-face .swiss-h1,
body.night_mode .swiss-front-face .swiss-h1,
body.card.nightMode .swiss-front-face .swiss-h1,
body.card.night_mode .swiss-front-face .swiss-h1 {
  color: #f8fafc !important;
}
body.nightMode .swiss-auth,
body.night_mode .swiss-auth,
body.nightMode .swiss-front-face .swiss-auth,
body.night_mode .swiss-front-face .swiss-auth,
body.card.nightMode .swiss-front-face .swiss-auth,
body.card.night_mode .swiss-front-face .swiss-auth {
  color: #cbd5e1 !important;
}
body.nightMode .swiss-def-t,
body.night_mode .swiss-def-t,
body.nightMode .swiss-back-face .swiss-def-t,
body.night_mode .swiss-back-face .swiss-def-t,
body.card.nightMode .swiss-back-face .swiss-def-t,
body.card.night_mode .swiss-back-face .swiss-def-t {
  color: #ff6b63 !important;
}
body.nightMode .swiss-def-p,
body.night_mode .swiss-def-p,
body.nightMode .swiss-back-face .swiss-def-p,
body.night_mode .swiss-back-face .swiss-def-p,
body.card.nightMode .swiss-back-face .swiss-def-p,
body.card.night_mode .swiss-back-face .swiss-def-p,
body.nightMode .swiss-back-face .swiss-auth,
body.night_mode .swiss-back-face .swiss-auth,
body.card.nightMode .swiss-back-face .swiss-auth,
body.card.night_mode .swiss-back-face .swiss-auth {
  color: #f1f5f9 !important;
}
/* design-manuscript */
body.card.nightMode .manuscript-card,
body.card.night_mode .manuscript-card {
  background: #211f1c !important;
  border-color: #3a342c !important;
  color: #edeae2 !important;
  box-shadow: 0 8px 24px rgba(0, 0, 0, 0.45) !important;
}
body.card.nightMode .manuscript-fig,
body.card.night_mode .manuscript-fig {
  color: #b5aa97 !important;
}
body.card.nightMode .manuscript-q,
body.card.night_mode .manuscript-q {
  color: #f3efe6 !important;
}
body.card.nightMode .manuscript-btn,
body.card.night_mode .manuscript-btn {
  color: #d6d0c4 !important;
  border-color: #3e3830 !important;
  background: #2a2621 !important;
}
body.card.nightMode .manuscript-btn:hover:not(.answered),
body.card.night_mode .manuscript-btn:hover:not(.answered) {
  color: #f9f6ef !important;
  border-color: #6b6356 !important;
}
body.card.nightMode .manuscript-btn.correct,
body.card.night_mode .manuscript-btn.correct {
  color: #fca5a5 !important;
  border-color: #f87171 !important;
}
body.card.nightMode .expl-text,
body.card.night_mode .expl-text {
  border-top-color: #3e3830 !important;
  color: #c7bfb1 !important;
}
/* design-polaroid */
body.card.nightMode .polar-card,
body.card.night_mode .polar-card {
  background: #22252c !important;
  color: #f3f4f6 !important;
  box-shadow: 0 10px 26px rgba(0, 0, 0, 0.5) !important;
}
body.card.nightMode .polar-inner,
body.card.night_mode .polar-inner {
  border-color: #363b47 !important;
}
body.card.nightMode .polar-dot,
body.card.night_mode .polar-dot {
  background: #4b5563 !important;
}
body.card.nightMode .polar-icon,
body.card.night_mode .polar-icon {
  color: #6b7280 !important;
}
body.card.nightMode .polar-q,
body.card.night_mode .polar-q,
body.card.nightMode .polar-name,
body.card.night_mode .polar-name {
  color: #f3f4f6 !important;
}
body.card.nightMode .polar-hint,
body.card.night_mode .polar-hint,
body.card.nightMode .polar-source,
body.card.night_mode .polar-source {
  color: #9ca3af !important;
}
body.card.nightMode .polar-avatar,
body.card.night_mode .polar-avatar {
  background: #2f3542 !important;
  color: #e5e7eb !important;
}
/* design-architect */
body.nightMode .arch-card,
body.night_mode .arch-card,
body.card.nightMode .arch-card,
body.card.night_mode .arch-card {
  background-color: #151d2b !important;
  border-color: #3b557a !important;
  background-image: linear-gradient(rgba(147, 197, 253, 0.14) 1px, transparent 1px), linear-gradient(90deg, rgba(147, 197, 253, 0.14) 1px, transparent 1px) !important;
  color: #f1f5f9 !important;
}
body.nightMode .arch-marker,
body.night_mode .arch-marker,
body.card.nightMode .arch-marker,
body.card.night_mode .arch-marker {
  border-color: #93c5fd !important;
}
body.nightMode .arch-idx,
body.night_mode .arch-idx,
body.card.nightMode .arch-idx,
body.card.night_mode .arch-idx {
  background: #1e293b !important;
  border-color: #476894 !important;
  color: #bfdbfe !important;
}
body.nightMode .arch-q,
body.night_mode .arch-q,
body.card.nightMode .arch-q,
body.card.night_mode .arch-q {
  background: #1e293b !important;
  border-color: #60a5fa !important;
  color: #f8fafc !important;
}
body.nightMode .arch-content,
body.night_mode .arch-content,
body.card.nightMode .arch-content,
body.card.night_mode .arch-content {
  background: #1d4ed8 !important;
  border: 1px solid #60a5fa !important;
  color: #ffffff !important;
}
body.nightMode .arch-formula,
body.night_mode .arch-formula,
body.card.nightMode .arch-formula,
body.card.night_mode .arch-formula {
  color: #ffffff !important;
}
body.nightMode .arch-content p,
body.night_mode .arch-content p,
body.card.nightMode .arch-content p,
body.card.night_mode .arch-content p {
  color: #e0f2fe !important;
}
/* design-lexicon */
body.card.nightMode .lex-card,
body.card.night_mode .lex-card {
  background: #201e1a !important;
  border-color: #3a352c !important;
  color: #edeae2 !important;
}
body.card.nightMode .lex-src,
body.card.night_mode .lex-src,
body.card.nightMode .lex-pho,
body.card.night_mode .lex-pho,
body.card.nightMode .lex-pos,
body.card.night_mode .lex-pos {
  color: #a8a093 !important;
}
body.card.nightMode .lex-word,
body.card.night_mode .lex-word,
body.card.nightMode .lex-def,
body.card.night_mode .lex-def {
  color: #f5f2eb !important;
}
body.card.nightMode .lex-back-content,
body.card.night_mode .lex-back-content {
  border-top-color: #3a352c !important;
}
body.card.nightMode .lex-etym,
body.card.night_mode .lex-etym {
  color: #b8b0a2 !important;
  border-left-color: #524b3f !important;
}
/* design-botanical */
body.card.nightMode .bot-card,
body.card.night_mode .bot-card {
  background: #18211b !important;
  border-color: #2b3b30 !important;
  color: #e6efe8 !important;
  box-shadow: 0 8px 24px rgba(0, 0, 0, 0.45) !important;
}
body.card.nightMode .bot-blob1,
body.card.night_mode .bot-blob1 {
  background: #233b2c !important;
  mix-blend-mode: normal !important;
  opacity: 0.45 !important;
}
body.card.nightMode .bot-blob2,
body.card.night_mode .bot-blob2 {
  background: #332e23 !important;
  mix-blend-mode: normal !important;
  opacity: 0.4 !important;
}
body.card.nightMode .bot-spec,
body.card.night_mode .bot-spec,
body.card.nightMode .bot-icon,
body.card.night_mode .bot-icon {
  color: #9cb8a2 !important;
}
body.card.nightMode .bot-h1,
body.card.night_mode .bot-h1,
body.card.nightMode .bot-cn,
body.card.night_mode .bot-cn {
  color: #e8f3ea !important;
}
body.card.nightMode .bot-div,
body.card.night_mode .bot-div {
  background: #4b6452 !important;
}
body.card.nightMode .bot-back-box,
body.card.night_mode .bot-back-box {
  background: rgba(24, 33, 27, 0.88) !important;
  border-color: rgba(156, 184, 162, 0.22) !important;
}
body.card.nightMode .bot-desc,
body.card.night_mode .bot-desc {
  color: #c7d8cb !important;
}
/* design-eink */
body.card.nightMode .eink-card,
body.card.night_mode .eink-card {
  background: #1b1d20 !important;
  border-color: #3f444c !important;
  color: #e5e7eb !important;
}
body.card.nightMode .eink-status,
body.card.night_mode .eink-status {
  color: #9ca3af !important;
  border-bottom-color: rgba(156, 163, 175, 0.2) !important;
}
body.card.nightMode .eink-tag,
body.card.night_mode .eink-tag,
body.card.nightMode .eink-sub,
body.card.night_mode .eink-sub,
body.card.nightMode .eink-footer,
body.card.night_mode .eink-footer {
  color: #9ca3af !important;
}
body.card.nightMode .eink-h1,
body.card.night_mode .eink-h1,
body.card.nightMode .eink-p,
body.card.night_mode .eink-p {
  color: #f3f4f6 !important;
  text-shadow: none !important;
}
`,uo=`
html, body { min-height: 100vh; scrollbar-gutter: auto; }
body { box-sizing: border-box; margin: 0; align-content: center; align-content: safe center; }
`;function Co(r,t={}){const e=[po,ho(r||"")];return t.surfaceColor&&e.push(`html, body { background: ${t.surfaceColor}; }`),t.darkMode&&e.push(fo),t.stage&&e.push(uo),e.join(`
`)}const D=r=>{if(typeof document>"u"||typeof MutationObserver>"u")return()=>{};const t=new MutationObserver(r);return t.observe(document.documentElement,{attributes:!0,attributeFilter:["class","data-theme"]}),()=>t.disconnect()},yo=()=>{if(typeof document>"u")return!1;const r=document.documentElement;return r.classList.contains("dark")||r.getAttribute("data-theme")==="dark"};function vo(){return q.useSyncExternalStore(D,yo,()=>!1)}let v=null;function _o(){if(typeof document>"u")return null;const r=document.documentElement,t=`${r.className}|${r.getAttribute("data-theme")??""}`;if(v?.key===t)return v.value;if(!document.body)return null;const e=document.createElement("div");e.style.cssText="position:absolute;visibility:hidden;pointer-events:none;background:hsl(var(--background))",document.body.appendChild(e);const o=getComputedStyle(e).backgroundColor||null;return e.remove(),v={key:t,value:o},o}function So(){return q.useSyncExternalStore(D,_o,()=>null)}export{Mo as S,zo as T,So as a,Q as b,Co as c,wo as e,go as h,vo as u};
