// Original vector illustrations for the three landscape types
import {writeFileSync} from "node:fs"
let s=54664
const random=()=>(s=s*16807%2147483647)/2147483647
const range=(n,fn)=>Array.from({length:n},(_,i)=>fn(i)).join("")
function peaks(y,h,color,shade,lit){
  let x=-80,p=''
  while(x<420){
    let height=h*(.55+random()*.6),w=height*1.5
    let a=x+w*.56,b=y-height
    p+='<g transform="translate('+a+' '+b+') scale('+height/100+')">'
    p+='<path fill="'+color+'" d="M-108 105L-64 66-52 63-31 30-20 27 0 0 20 21 27 19 48 50 61 55 111 105Z"/>'
    p+='<path fill="'+shade+'" d="M0 0L20 21 27 19 48 50 61 55 111 105H56L18 61 32 84-3 40 8 43-7 20Z"/>'
    p+='<path fill="'+lit+'" d="M0 0L21 26 10 21 20 41 1 18-8 29-6 17-18 34-28 35-49 55-30 30-21 28ZM27 19L45 47 32 35 35 43 22 29Z"/>'
    p+='<path fill="'+shade+'" d="M-20 40l-9 23-41 35 32-39-8 16zM-3 56l19 35-23-24-19 9z"/>'
    p+='</g>'
    x+=w*.74
  }
  return p
}
function yurt(x,y,k){
  return `<g transform="translate(${x} ${y}) scale(${k})">
  <ellipse cx="-14" cy="0" rx="65" ry="4" fill="#563b2a" opacity=".72"/>
  <path d="M-51-26Q-42-39-9-47V-51h18v4q32 7 42 21L49 0Q0 6-49 0Z" fill="#fbe4ad" stroke="#5b402b"/>
  <path d="M-8-47Q-42-30-22 2L-49 0-51-26Q-35-42-8-47" fill="#af8054"/>
  <path d="M-3-46Q-14-38-14-25M-9-46Q-38-35-40-26M6-47Q25-37 30-25M9-47Q37-39 43-25" fill="none" stroke="#78563e" stroke-width=".8"/>
  <path d="M-52-26Q0-21 52-26M-49-6Q0-2 49-6" fill="none" stroke="#8b3924" stroke-width="4"/>
  <path d="M-51-26Q0-21 51-26M-49-6Q0-2 49-6" fill="none" stroke="#f2cc8a" stroke-width="2" stroke-dasharray="2 3"/>
  <path d="M-51-18Q0-15 51-18M-51-10Q0-6 51-10M-10-49h20" fill="none" stroke="#503327" stroke-width="1.5"/>
  <path fill="#322925" stroke="#b44623" stroke-width="3" d="M7 2v-21h15V2z"/><path fill="#985227" d="M10 1v-18l4 2V1z"/>
  </g>`
}
function town(x,y,k){
  return `<g transform="translate(${x} ${y}) scale(${k})">
  <path fill="#c7884f" d="M-58 2v-28h10v-6h38v-10h32v13h38V2z"/>
  <path fill="#286467" d="M-28-29Q-34-50-10-64 11-50 7-29Z"/><path fill="#64a69c" d="M-16-29Q-27-47-10-64Q11-50 7-29Z"/>
  <path fill="#f1c07d" d="M-24 0v-39h41V0M-57 0l3-56h9l3 56M44 0l3-66h9l3 66"/>
  <path fill="#285051" d="M-57-55l7-13 8 13M44-65l8-13 7 13M-23-30h40v5h-40"/>
  <path fill="#482e23" d="M-15 0v-14Q-5-31 7-14V0M-58-47h16v3h-16m86-10h16v3H44"/>
  ${range(4,i=>'<path fill="#713f2c" d="M'+(21+i*5)+' 0v-18h3V0Z"/>')}
  </g>`
}
for(let type=0;type<3;type++){
let svg=`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 164" width="1200" height="492">
<defs><linearGradient id="sky" x2="0" y2="1"><stop stop-color="#49858b"/><stop offset=".32" stop-color="#edbc76"/><stop offset=".69" stop-color="#ffe29a"/><stop offset="1" stop-color="#de9150"/></linearGradient><linearGradient id="grass" x2=".1" y2="1"><stop stop-color="#f6be52"/><stop offset="1" stop-color="#744526"/></linearGradient></defs>
<path fill="url(#sky)" d="M0 0h400v164H0z"/><circle fill="#ffe7a1" cx="94" cy="54" r="32"/>
${range(16,()=>'<path fill="#ffe6aa" opacity=".48" transform="translate('+random()*410+' '+random()*55+')" d="M-60 2l39-2 9-4 15 1 9-3 13 6 44 1z"/>')}
${peaks(103,60,'#998473','#796f67','#ffe6b6')}
${peaks(112,type==2?91:48,'#687b74','#3e6268','#f9d697')}
<path fill="#435957" d="M0 68q55 5 94 26 80-5 140 12l166-37v95H0Z"/>
<path fill="#be8441" d="M0 87q65 2 174 20l226-19v76H0Z"/>
<path fill="#ffda6b" d="M0 100l130 3 129 12 141-5v54H0Z"/>
<path fill="#678082" d="M37 106q100-4 140 4t-55 12l-104 24-41-14q216-23 60-26"/>
<path fill="url(#grass)" d="M0 113q77-10 148 4Q287 90 400 95v69H0Z"/>
${range(95,()=>'<path fill="#542f21" opacity=".38" transform="translate('+random()*400+' '+(113+random()*53)+')" d="M-19 0l28-1 9 1z"/>')}
${type!=2 ? yurt(151,113,.32)+yurt(350,120,.6) : ''}
${type==1 ? town(267,128,1.1):yurt(264,131,type==2?.7:1.18)}
<path stroke="#292d29" stroke-width="1.6" d="M322 137L317 50"/><path fill="#b43420" d="M317 52q18 8 45-1l-19 10 10 4-35 2Z"/>
<path stroke="#5d4a36" d="M317 59l-17 37"/>
${range(6,i=>'<path fill="#3a3830" transform="translate('+(120+i*9)+' '+(22+random()*17)+')" d="M-5-2l5 1 5-3-5 5z"/>')}
<path fill="#382e22" d="M0 126q30-1 94 14t145 13l161-28v39H0Z"/>
${range(520,()=>{let x=random()*400,y=130+Math.sin(x*Math.PI/400)*22+random()*22;return '<path fill="'+(random()<.75?'#322e20':'#ae6c26')+'" d="M'+x+' '+y+'l-4 -'+(4+random()*12)+' 7 15Z"/>'})}
<g fill="#30251f" stroke="#30251f" stroke-linejoin="round">
${[0,1,2].map(i=>'<g transform="translate('+(41+i*37)+' '+(132+6*i)+') scale('+[1.15,.85,.75][i]+')"><path d="M-17-6q3-15 7-12 8 3 15 0L10-29l2-5 1 4 7 6-2 2-5-2-4 13-3 1 3 11H7L3-9h-9l-4 10h-2l2-12-2-6z"/><path fill="none" stroke-width="1.4" d="M-6-10l3 10M6-11L3 0"/></g>').join("")}
</g></svg>`
writeFileSync('art/'+['steppe','city','mountains'][type]+'.svg',svg)
}
