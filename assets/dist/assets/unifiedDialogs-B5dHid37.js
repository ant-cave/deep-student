import{az as a,O as c}from"./index-CA1AhEa-.js";const e=new Map;function w(i,n={}){const o=n.windowMs??8e3,s=Date.now(),t=n.key??i;if((e.get(t)??0)>s)return e.delete(t),!0;e.set(t,s+o);const r=n.hint??a("utils.dialogs.confirm_hint",{seconds:Math.max(1,Math.floor(o/1e3))});return c(n.level??"warning",`${i}
${r}`),!1}export{w as u};
