import{r,fm as pt,o as w,t as a,fh as gt,fi as xt,fj as bt,mE as _t,fk as vt,ba as yt,e0 as J,cc as tt,cB as jt,e8 as St,cC as wt,aq as E,fb as O,P as Ct,km as Nt,cE as kt,fK as Dt,bS as Mt,a8 as At,ej as Rt,eR as Et,eA as Y}from"./index-CA1AhEa-.js";import{m as zt}from"./SpinnerGap.es-BmSYiOBu.js";import{c as V}from"./TrendUp.es-CqQtyrzv.js";import{A as Ft,a as Lt,T as Tt}from"./TodayCommandCenter-Cf1E7Dfq.js";import{i as Z}from"./main-DMhlcn2-.js";import{I as Bt}from"./Image.es-DNzJPEkw.js";import{i as Ht}from"./Pulse.es-JO1VYBGr.js";import{c as Ot}from"./ArrowUpRight.es-D-f7a-oA.js";import{g as It,f as T}from"./useLearningHeatmap-EqT-KehN.js";import{a as F,b as et,c as qt,e as Vt}from"./api--2w1yL31.js";import{R as at,C as st,X as rt,Y as nt,T as ot}from"./CartesianChart-BtpjAB6j.js";import{B as Ut,j as $t}from"./BarChart-B4UY-A4j.js";import{u as Gt}from"./useViewVisibility-HPVr9qSM.js";import{M as Yt}from"./MobileSlidingLayout-BzRrzE3z.js";import"./todayLearning-dq9B2Y5b.js";import"./quickAccessRequest-DF--S0vi.js";import"./WarningDiamond.es-BaT0KDz3.js";import"./ArrowRight.es-T9QleHCU.js";import"./WeeklyReportActions-il6S6br8.js";import"./ChartLineUp.es-DQyTELI1.js";import"./NotePencil.es-DS95GxN9.js";import"./index-Dc_6A7dc.js";import"./Dialog--WYu4bZ2.js";import"./openTodayReview-Qy42g7We.js";import"./Skeleton-DBAm7ODR.js";import"./WeakConceptsStrip-DC-KR-uZ.js";import"./value-DAgQkYWV.js";import"./tiny-invariant-CopsF_GD.js";import"./DeepStudentLogo-pKOvI7Ou.js";const Zt=new Map([["bold",r.createElement(r.Fragment,null,r.createElement("path",{d:"M204,88V192a12,12,0,0,1-12,12H88a12,12,0,0,1,0-24h75L55.51,72.48a12,12,0,0,1,17-17L180,163V88a12,12,0,0,1,24,0Z"}))],["duotone",r.createElement(r.Fragment,null,r.createElement("path",{d:"M192,88V192H88Z",opacity:"0.2"}),r.createElement("path",{d:"M195.06,80.61a8,8,0,0,0-8.72,1.73L140,128.69,69.66,58.34A8,8,0,0,0,58.34,69.66L128.69,140,82.34,186.34A8,8,0,0,0,88,200H192a8,8,0,0,0,8-8V88A8,8,0,0,0,195.06,80.61ZM184,184H107.31l38.34-38.34h0L184,107.31Z"}))],["fill",r.createElement(r.Fragment,null,r.createElement("path",{d:"M200,88V192a8,8,0,0,1-8,8H88a8,8,0,0,1-5.66-13.66L128.69,140,58.34,69.66A8,8,0,0,1,69.66,58.34L140,128.69l46.34-46.35A8,8,0,0,1,200,88Z"}))],["light",r.createElement(r.Fragment,null,r.createElement("path",{d:"M198,88V192a6,6,0,0,1-6,6H88a6,6,0,0,1,0-12h89.52L59.76,68.24a6,6,0,0,1,8.48-8.48L186,177.52V88a6,6,0,0,1,12,0Z"}))],["regular",r.createElement(r.Fragment,null,r.createElement("path",{d:"M200,88V192a8,8,0,0,1-8,8H88a8,8,0,0,1,0-16h84.69L58.34,69.66A8,8,0,0,1,69.66,58.34L184,172.69V88a8,8,0,0,1,16,0Z"}))],["thin",r.createElement(r.Fragment,null,r.createElement("path",{d:"M196,88V192a4,4,0,0,1-4,4H88a4,4,0,0,1,0-8h94.34L61.17,66.83a4,4,0,0,1,5.66-5.66L188,182.34V88a4,4,0,0,1,8,0Z"}))]]),it=r.forwardRef((t,e)=>r.createElement(pt,{ref:e,...t,weights:Zt}));it.displayName="ArrowDownRightIcon";const Kt=it,h={colors:{primary:"hsl(var(--primary))",secondary:"hsl(var(--accent))",success:"hsl(var(--success))",danger:"hsl(var(--danger))",info:"hsl(var(--info))",surfaceMuted:"var(--surface-muted)",textPrimary:"var(--text-primary)",textMuted:"var(--text-muted)",border:"var(--border-default)",gradientBackgrounds:{info:"hsl(var(--info-bg))"}}};function Pt(t){return t>=1e6?`${(t/1e6).toFixed(1)}M`:t>=1e3?`${(t/1e3).toFixed(1)}K`:t.toString()}const L=({title:t,value:e,subtitle:s,icon:n,trend:o,isEstimated:i=!1})=>{const{t:g}=w("data"),f=o!==void 0&&o!==0?o>0?h.colors.success:h.colors.danger:void 0,x=typeof e=="number"?Pt(e):e;return a.jsxs(gt,{className:"overflow-hidden",children:[a.jsxs(xt,{className:"pb-2",children:[a.jsxs("div",{className:"flex items-center justify-between",children:[a.jsxs("div",{className:"flex items-center gap-2",children:[a.jsx(n,{size:18,className:"shrink-0 text-muted-foreground","aria-hidden":"true"}),a.jsxs(bt,{className:"text-base",children:[t,i&&a.jsx("span",{className:"ml-2 text-xs font-normal",style:{color:h.colors.textMuted},children:g("stats_cards.estimated_label")})]})]}),o!==void 0&&o!==0&&a.jsxs("span",{className:"text-xs flex items-center gap-1",style:{color:f},children:[o>0?a.jsx(Ot,{size:14}):a.jsx(Kt,{size:14}),Math.abs(o),"%"]})]}),a.jsx(_t,{children:s})]}),a.jsx(vt,{children:a.jsx("div",{className:"text-2xl font-semibold",style:{color:h.colors.textPrimary},children:x})})]})},Wt=6e4;let B=null,K=0,z=null;const q=new Set;function Qt(){for(const t of[...q])t()}function ct(){return B}function Xt(t){return q.add(t),()=>{q.delete(t)}}const Jt={},P=new WeakMap;function lt(t,e=null){if(!t)return;const s=e??Jt;let n=P.get(t);const o=n?.get(s);if(o)return o;const i=t,g=t.basic_stats??i.basicStats,f=t.image_stats??i.imageStats,x=t.monthly_trend??i.monthlyTrend,v=t.recent_additions??i.recentAdditions,l=t.recent_growth??i.recentGrowth,p=t.quality_score??i.qualityScore,y=g!==void 0||v!==void 0||p!==void 0||x!==void 0,j=y?{total_mistakes:Number(g?.total_mistakes??g?.totalMistakes??0)||0,tag_stats:g?.tag_stats??g?.tagStats??{}}:e?.basic_stats,b={...t,...j?{basic_stats:j}:{},recent_additions:y?Number(v??0)||0:e?.recent_additions??0,recent_growth:y?typeof l=="number"?l:void 0:e?.recent_growth,quality_score:y?Number(p??0)||0:e?.quality_score??0,monthly_trend:y?x:e?.monthly_trend,image_stats:f?{total_files:Number(f.total_files??f.totalFiles??0)||0,total_size_bytes:Number(f.total_size_bytes??f.totalSizeBytes??0)||0}:t.image_stats};return n||(n=new WeakMap,P.set(t,n)),n.set(s,b),b}function te(t){if(!t)return!1;const e=t;return t.basic_stats===void 0&&e.basicStats===void 0&&t.recent_additions===void 0&&e.recentAdditions===void 0&&t.quality_score===void 0&&e.qualityScore===void 0&&t.monthly_trend===void 0&&e.monthlyTrend===void 0}function ee(t,e,s=new Date){if(!t&&!e)return null;const n=Array.isArray(t)?t:[],o=Array.isArray(e)?e:[],i=T(new Date(s.getFullYear(),s.getMonth(),s.getDate()-6)),g=T(new Date(s.getFullYear(),s.getMonth(),s.getDate()-13)),f=T(new Date(s.getFullYear(),s.getMonth(),s.getDate()-7));let x=0,v=0,l=0,p=0;const y=T(new Date(s.getFullYear(),s.getMonth(),s.getDate()-29)),j=new Map;for(const m of n){const c=Number(m?.count??0)||0,d=typeof m?.date=="string"?m.date:"";if(x+=c,d>=i?v+=c:d>=g&&d<=f&&(l+=c),d>=y&&c>0&&(p+=1),/^\d{4}-\d{2}/.test(d)&&c>0){const u=d.slice(0,7);j.set(u,(j.get(u)??0)+c)}}const b={};let C=0,D=0;for(const m of o){const c=typeof m?.tag=="string"?m.tag.trim():"",d=Number(m?.total??0)||0,u=Number(m?.mastery_rate??0)||0;c&&d>0&&(b[c]=(b[c]??0)+d,C+=d,D+=u*d)}const N=l>0?Math.round((v-l)/l*100):v>0?100:void 0,k=C>0?Math.min(100,Math.round(D/C)):p>0?Math.min(100,Math.round(p/30*100)):0,S=[...j.entries()].sort(([m],[c])=>m<c?-1:m>c?1:0).map(([m,c])=>({month:m,count:c}));return{basic_stats:{total_mistakes:Math.max(x,C),tag_stats:b},recent_additions:v,...N!==void 0?{recent_growth:N}:{},quality_score:k,monthly_trend:S}}async function ae(){if(B&&Date.now()-K<Wt)return B;if(z)return z;const{startDate:t,endDate:e}=It(6);return z=Promise.all([Z("get_learning_heatmap",{startDate:t,endDate:e}).catch(()=>null),Z("qbank_get_knowledge_stats",{request:{exam_id:null}}).catch(()=>null)]).then(([s,n])=>{const o=ee(s,n);return o&&(B=o,K=Date.now(),Qt()),o}).finally(()=>{z=null}),z}function M(t){const e=te(t),s=r.useSyncExternalStore(Xt,ct,()=>null);return r.useEffect(()=>{e&&ae()},[e]),r.useMemo(()=>lt(t,e?s:null),[t,e,s])}function se(t){if(typeof t!="number"||Number.isNaN(t)||t<=0)return"0 KB";const e=["B","KB","MB","GB","TB"];let s=t*1024,n=0;for(;s>=1024&&n<e.length-1;)s/=1024,n+=1;const o=n===0?0:1;return`${s.toFixed(o)} ${e[n]}`}const re=({statistics:t})=>{const{t:e}=w("data"),s=M(t);return a.jsx(L,{title:e("stats_cards.learning_records"),value:s?.basic_stats?.total_mistakes||0,subtitle:e("stats_cards.learning_records_subtitle"),icon:yt,variant:"primary",trend:s?.recent_growth})},ne=({statistics:t})=>{const{t:e}=w("data"),s=M(t);return a.jsx(L,{title:e("stats_cards.tags_count"),value:Object.keys(s?.basic_stats?.tag_stats||{}).length,subtitle:e("stats_cards.tags_count_subtitle"),icon:J,variant:"info"})},oe=({statistics:t})=>{const{t:e}=w("data"),s=M(t);return a.jsx(L,{title:e("stats_cards.recent_additions"),value:Number(s?.recent_additions??0),subtitle:e("stats_cards.recent_additions_subtitle"),icon:V,variant:"success"})},ie=({statistics:t})=>{const{t:e}=w("data"),s=M(t);return a.jsx(L,{title:e("stats_cards.data_quality"),value:Number(s?.quality_score??0),subtitle:e("stats_cards.data_quality_subtitle"),icon:Ht,variant:"secondary"})},ce=({statistics:t})=>{const{t:e}=w("data"),s=M(t),n=s?.image_stats?.total_size_bytes,o=r.useMemo(()=>typeof n!="number"||Number.isNaN(n)||n<=0?null:se(n/1024),[n]);return a.jsx(L,{title:e("stats_cards.resource_files"),value:Number(s?.image_stats?.total_files??0),subtitle:o?e("stats_cards.resource_files_subtitle_with_size",{size:o}):e("stats_cards.resource_files_subtitle"),icon:Bt,variant:"info"})};F.announce({id:"learning-records",order:10,value:{component:re}});F.announce({id:"tags-count",order:20,value:{component:ne}});F.announce({id:"recent-additions",order:30,value:{component:oe}});F.announce({id:"data-quality",order:40,value:{component:ie}});F.announce({id:"resource-files",order:50,value:{component:ce}});const W=new WeakMap,Q=new WeakMap;function dt(t){return lt(t,ct())??t}function ut(t){const e=dt(t),s=W.get(e);if(s)return s;const n=Array.isArray(e.monthly_trend)?e.monthly_trend.map(o=>({month:typeof o?.month=="string"?o.month:"—",count:Number(o?.count??0)||0})):[];return W.set(e,n),n}function mt(t){const e=dt(t),s=Q.get(e);if(s)return s;const n=Object.entries(e.basic_stats?.tag_stats||{}).map(([o,i])=>({name:o,value:Number(i)||0})).sort((o,i)=>i.value-o.value).slice(0,8);return Q.set(e,n),n}const le=({statistics:t})=>{const{t:e}=w("data"),s=M(t)??t,n=r.useMemo(()=>ut(s),[s]);return a.jsxs("div",{className:"sota-chart-card",children:[a.jsxs("h3",{children:[a.jsx(V,{size:20}),e("charts.data_trend")]}),a.jsx(at,{width:"100%",height:300,children:a.jsxs(Ft,{data:n,margin:{top:16,right:24,left:0,bottom:8},children:[a.jsx("defs",{children:a.jsxs("linearGradient",{id:"trendGradient",x1:"0",y1:"0",x2:"0",y2:"1",children:[a.jsx("stop",{offset:"5%",stopColor:h.colors.primary,stopOpacity:.45}),a.jsx("stop",{offset:"95%",stopColor:h.colors.primary,stopOpacity:0})]})}),a.jsx(st,{strokeDasharray:"3 3",stroke:h.colors.border}),a.jsx(rt,{dataKey:"month",tick:{fontSize:12}}),a.jsx(nt,{allowDecimals:!1,tick:{fontSize:12},width:40}),a.jsx(ot,{}),a.jsx(Lt,{type:"monotone",dataKey:"count",stroke:h.colors.primary,fill:"url(#trendGradient)",strokeWidth:2})]})})]})},de=({statistics:t})=>{const{t:e}=w("data"),s=M(t)??t,n=r.useMemo(()=>mt(s),[s]);return a.jsxs("div",{className:"sota-chart-card",children:[a.jsxs("h3",{children:[a.jsx(J,{size:20}),e("charts.top_tags")]}),a.jsx(at,{width:"100%",height:300,children:a.jsxs(Ut,{data:n,margin:{top:16,right:24,left:0,bottom:32},children:[a.jsx(st,{vertical:!1,stroke:h.colors.border}),a.jsx(rt,{dataKey:"name",interval:0,angle:-20,textAnchor:"end",height:60,tick:{fontSize:12}}),a.jsx(nt,{allowDecimals:!1,tick:{fontSize:12},width:40}),a.jsx(ot,{}),a.jsx($t,{dataKey:"value",fill:h.colors.secondary,radius:[6,6,0,0]})]})})]})};et.announce({id:"data-trend",order:10,value:{hasData:t=>ut(t).length>0,component:le}});et.announce({id:"top-tags",order:20,value:{hasData:t=>mt(t).length>0,component:de}});const ue=300*1e3,me=60*1e3,X=new Map,I=new Map;function ht(t,e,s={}){const{autoRefresh:n=!0,refreshInterval:o=me,onError:i}=s,[g,f]=r.useState(null),[x,v]=r.useState(!0),[l,p]=r.useState(null),[y,j]=r.useState(!1),b=r.useRef(),C=r.useRef(t);C.current=t;const D=r.useRef(i);D.current=i;const N=r.useCallback(()=>{const c=X.get(e);return c&&Date.now()-c.timestamp<ue?c.data:null},[e]),k=r.useCallback(c=>{X.set(e,{data:c,timestamp:Date.now()})},[e]),S=r.useCallback(async(c=!1)=>{c?j(!0):v(!0),p(null);try{const d=N();if(d&&!c)return f(d),v(!1),d;let u=I.get(e);u||(u=C.current(),I.set(e,u));const R=await u;return f(R),k(R),R}catch(d){const u=d instanceof Error?d:new Error("Unknown error");throw p(u),D.current?.(u),u}finally{I.delete(e),v(!1),j(!1)}},[e,N,k]),m=r.useCallback(()=>S(!0),[S]);return r.useEffect(()=>{if(n)return b.current&&clearInterval(b.current),b.current=setInterval(()=>{S(!0).catch(()=>{})},o),()=>{b.current&&clearInterval(b.current)}},[n,o,S]),r.useEffect(()=>{let c=null,d=null;const u=()=>{S().catch(()=>{})};return typeof requestIdleCallback=="function"?c=requestIdleCallback(u,{timeout:100}):d=setTimeout(u,16),()=>{c!==null&&typeof cancelIdleCallback=="function"&&cancelIdleCallback(c),d!==null&&clearTimeout(d)}},[S]),{data:g,loading:x,error:l,isRefreshing:y,refresh:m}}function he(t){return ht(()=>tt.getEnhancedStatistics(),"enhanced-statistics",t)}function fe(t){return ht(()=>tt.getEnhancedStatistics(),"enhanced-statistics",t)}function pe(t){const e=he(t),s=fe(t),n=e.loading||s.loading,o=e.error||s.error,i=e.isRefreshing||s.isRefreshing,g=r.useCallback(async()=>{await Promise.all([e.refresh(),s.refresh()])},[e,s]);return{data:r.useMemo(()=>({enhanced:e.data,review:s.data}),[e.data,s.data]),loading:n,error:o,isRefreshing:i,refresh:g}}const Ge=({onBack:t,embedded:e=!1,onNavigate:s})=>{const{isActive:n}=Gt("dashboard"),o=e?!0:n,{data:i,loading:g,error:f,isRefreshing:x,refresh:v}=pe({autoRefresh:o,refreshInterval:6e4}),{t:l}=w("data"),{t:p}=w("common"),{isSmallScreen:y}=jt(),j=St()?.platform.kind,b=qt(),C=Vt(),[D,N]=r.useState(!1),k=r.useRef(()=>{});wt("dashboard",{title:p("navigation.dashboard","总览"),showMenu:!e,onMenuClick:()=>N(!0),rightActions:a.jsx(E,{variant:"ghost",size:"sm",iconOnly:!0,"aria-label":l("export_stats_button"),onClick:()=>k.current(),disabled:!i,children:a.jsx(O,{size:18})})},[p,l,e,t,!i],!e);const S=r.useCallback(async()=>{if(!i)return;const _={timestamp:new Date().toISOString(),statistics:i},A=JSON.stringify(_,null,2),U=`statistics-${new Date().toISOString().split("T")[0]}.json`;try{if((await Ct.saveTextFile({title:l("export_stats_title"),defaultFileName:U,filters:[{name:l("file_filter_json"),extensions:["json"]}],content:A})).canceled)return}catch($){console.warn("[SOTADashboard] Export failed, falling back to browser download",$);const ft=new Blob([A],{type:"application/json"}),G=URL.createObjectURL(ft),H=document.createElement("a");H.href=G,H.download=U,H.click(),URL.revokeObjectURL(G)}},[i,l]);k.current=S;const m=Nt(),c=!e&&!y&&m;kt("dashboard",{breadcrumbs:[{id:"dashboard-root",label:p("navigation.dashboard","总览")}],meta:`${l("auto_refresh_label")} ${l(x?"auto_refresh_in_progress":"auto_refresh_interval")}`,actions:a.jsxs(E,{variant:"ghost",size:"sm",onClick:()=>k.current(),disabled:!i,className:Dt,children:[a.jsx(O,{size:14}),a.jsx("span",{children:l("export_stats_button")})]})},[p,l,x,!!i],c);const d=i?.enhanced,u=_=>!j||!_.value.platforms||_.value.platforms.includes(j),R=()=>g&&!i?a.jsxs("div",{className:"sota-loading",children:[a.jsx(zt,{size:48,className:"sota-spinner"}),a.jsx("p",{children:l("loading_stats")})]}):f&&!i?a.jsxs("div",{className:"sota-error",children:[a.jsx(At,{size:48,color:h.colors.danger}),a.jsxs("p",{children:[l("load_failed"),": ",f.message]}),a.jsx(E,{onClick:v,className:"mt-2",children:p("actions.retry")})]}):a.jsxs("div",{className:"sota-unified-content",children:[!c&&!y&&a.jsxs("div",{className:"mb-4 flex items-center gap-2",children:[typeof t=="function"&&a.jsxs(E,{variant:"ghost",size:"sm",onClick:t,className:"flex items-center gap-1 text-muted-foreground",children:[a.jsx(Rt,{size:16})," ",p("actions.back")]}),a.jsx("div",{className:"flex-1"}),a.jsxs("div",{className:"flex items-center gap-2",children:[a.jsxs(Et,{variant:"outline",className:"border",style:x?{background:h.colors.gradientBackgrounds.info,color:h.colors.info,borderColor:h.colors.info}:{background:h.colors.surfaceMuted,color:h.colors.textMuted,borderColor:h.colors.border},children:[l("auto_refresh_label")," ",l(x?"auto_refresh_in_progress":"auto_refresh_interval")]}),a.jsxs(E,{variant:"ghost",size:"sm",onClick:S,disabled:!i,className:"flex items-center gap-1",children:[a.jsx(O,{size:16})," ",l("export_stats_button")]})]})]}),a.jsx(Tt,{onNavigate:s}),a.jsx("div",{className:"sota-stats-grid",children:a.jsx(Y,{name:"dashboard.stats",entries:b,filter:u,render:_=>{const A=_.value.component;return a.jsx(A,{statistics:d})}})}),d?a.jsx("div",{className:"sota-charts",children:a.jsx(Y,{name:"dashboard.charts",entries:C,filter:_=>u(_)&&(_.value.hasData?.(d)??!0),render:_=>{const A=_.value.component;return a.jsx(A,{statistics:d})},empty:a.jsxs("div",{className:"sota-chart-card sota-chart-empty",children:[a.jsx(V,{size:24,className:"sota-chart-empty__icon"}),a.jsx("p",{className:"sota-chart-empty__title",children:l("charts.empty")}),a.jsx("p",{className:"sota-chart-empty__hint",children:l("charts.empty_hint")})]})})}):null]});return a.jsxs(a.Fragment,{children:[a.jsx("style",{children:`
        .sota-dashboard {
          width: 100%;
          background: var(--surface-root);
          color: var(--text-primary);
          font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
        }

        .sota-content {
          padding: 24px;
        }

        .sota-module {
          max-width: 1400px;
          margin: 0 auto;
        }

        .sota-stats-grid {
          display: grid;
          grid-template-columns: repeat(auto-fit, minmax(250px, 1fr));
          gap: 1.5rem;
          margin-bottom: 2rem;
        }

        /* cleaned unused stat-card styles after shadcn refactor */

        .sota-charts {
          display: grid;
          /* min(500px, 100%)：容器窄于 500px（移动端）时轨道收缩到容器宽，避免横向溢出 */
          grid-template-columns: repeat(auto-fit, minmax(min(500px, 100%), 1fr));
          gap: 20px;
        }

        .sota-chart-card {
          background: var(--surface-elevated);
          border-radius: 0.75rem;
          padding: 2rem;
          border: 1px solid var(--border-default);
          box-shadow: var(--shadow-sm);
        }

        .sota-chart-card h3 {
          margin: 0 0 1.5rem 0;
          font-size: 1.125rem;
          font-weight: 600;
          color: var(--text-primary);
          display: flex;
          align-items: center;
          gap: 0.5rem;
        }

        .sota-chart-empty {
          display: flex;
          flex-direction: column;
          align-items: center;
          justify-content: center;
          text-align: center;
          padding: 3rem 2rem;
          gap: 0.5rem;
        }

        .sota-chart-empty__icon {
          color: var(--text-tertiary, var(--text-secondary));
          opacity: 0.6;
          margin-bottom: 0.25rem;
        }

        .sota-chart-empty__title {
          margin: 0;
          font-size: 0.95rem;
          font-weight: 600;
          color: var(--text-secondary);
        }

        .sota-chart-empty__hint {
          margin: 0;
          font-size: 0.8rem;
          color: var(--text-tertiary, var(--text-secondary));
          opacity: 0.8;
        }

        .sota-loading,
        .sota-error {
          display: flex;
          flex-direction: column;
          align-items: center;
          justify-content: center;
          min-height: 400px;
          gap: 16px;
          color: var(--text-muted);
        }

        .sota-error h3 {
          margin: 0;
          font-size: 20px;
          font-weight: 600;
          color: var(--text-primary);
        }

        .sota-error p {
          margin: 0;
          font-size: 14px;
        }

        /* cleaned unused retry button styles */

        .sota-spinner {
          animation: spin 1s linear infinite;
        }

        @keyframes spin {
          from { transform: rotate(0deg); }
          to { transform: rotate(360deg); }
        }

        @media (max-width: 767.98px) {

          .sota-nav {
            padding: 0 16px;
            overflow-x: auto;
          }

          .sota-content {
            /* 底部预留安全区，避免内容被系统手势条/底部指示条遮挡 */
            padding: 16px 16px calc(16px + var(--mobile-safe-area-bottom, env(safe-area-inset-bottom, 0px)));
          }

          .sota-stats-grid {
            grid-template-columns: 1fr;
            gap: 0.75rem;
          }

          .sota-charts {
            grid-template-columns: 1fr;
          }

          /* 小屏图表卡收窄内边距，给 375px 视口下的图表留出绘图宽度 */
          .sota-chart-card {
            padding: 1.25rem 0.75rem 1rem;
          }

          .sota-chart-card h3 {
            padding: 0 0.5rem;
            margin-bottom: 1rem;
            font-size: 1rem;
          }

          /* cleaned: removed .sota-stat-value override */
        }

      `}),(()=>{const _=a.jsx("div",{className:"sota-dashboard",children:a.jsx("div",{className:"sota-content",style:e?{padding:"0"}:void 0,children:R()})});return!e&&y?a.jsx("div",{className:"absolute inset-0 overflow-hidden",children:a.jsx(Yt,{sidebar:a.jsx("div",{"aria-hidden":!0,className:"h-0"}),sidebarOpen:D,onSidebarOpenChange:N,sidebarWidth:"auto",showSidebarAppNavigation:!0,showContentOverlay:!0,className:"flex-1",children:a.jsx(Mt,{className:"h-full",viewportClassName:"h-full",children:_})})}):_})()]})};export{Ge as SOTADashboard};
