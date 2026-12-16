// Rebuild the fixed scenario with: node tools/map.mjs
import {writeFileSync} from "node:fs"
const nations = [
  // display name, map caption, dye, AI, label, initial army location, strength
  ["Казахское ханство","КАЗАХСКОЕ\nХАНСТВО","54ada5",2,667,366,26,800],
  ["Ногайская Орда","НОГАЙСКАЯ\nОРДА","d48661",0,206,268,7,700],
  ["Сибирское ханство","СИБИРСКОЕ ХАНСТВО","9fa7c2",3,541,150,3,700],
  ["Ханство Абулхаира","ХАНСТВО\nАБУЛХАИРА","d9ae5b",0,461,301,17,900],
  ["Могулистан","МОГУЛИСТАН","a2b676",3,873,510,30,800],
  ["Держава Тимуридов","ТИМУРИДЫ","c88482",1,525,572,36,900],
  ["Ойратский союз","ОЙРАТЫ","bb99ad",0,922,236,13,700],
  ["Племя аргынов","АРГЫНЫ","cacc87",3,680,253,-1,0],
  ["Племя найманов","НАЙМАНЫ","e4b793",2,815,315,-1,0],
  ["Племя адай","АДАЙ","e6c18c",1,201,458,-1,0],
  ["Племя конырат","КОНЫРАТ","c5a7cf",2,396,442,-1,0],
  ["Племя алшын","АЛШЫН","a4bfae",3,317,268,-1,0],
]
const sites = [
  // x,y, province name, owner, terrain (0 steppe, 1 town, 2 mountains)
  [190,145,"Яик",1],[321,127,"Тобол",2],[455,137,"Ишим",2],[570,104,"Тура",2,1],[715,139,"Кызылжар",2],[844,126,"Иртыш",2],[965,168,"Калба",6,2],
  [126,239,"Сарайчик",1,1],[235,226,"Жем",1],[343,245,"Ыргыз",11],[461,235,"Тургай",3],[569,214,"Кокше",3],[688,252,"Баянаул",7],[826,222,"Аягоз",6],[966,278,"Алтай",6,2],
  [142,334,"Нарын",1],[253,349,"Мугалжар",1],[394,338,"Арал",3],[499,346,"Улытау",3],[601,316,"Сарыарка",0],[742,344,"Каркаралы",0],[851,330,"Тарбагатай",8,2],[989,376,"Имиль",6],
  [204,457,"Мангистау",9],[317,443,"Устюрт",3],[427,440,"Сыгнак",10,1],[551,445,"Шу",0],[675,432,"Бетпак-Дала",0],[792,448,"Жетысу",0],[922,437,"Или",4],[1007,491,"Алмалык",4,1],
  [257,575,"Хорезм",5],[375,559,"Кызылкум",5],[488,531,"Ясы",5,1],[603,539,"Талас",0],[725,560,"Алатау",4,2],[470,625,"Самарканд",5,1],[601,635,"Фергана",5],[842,598,"Тянь-Шань",4,2],[954,590,"Кашгар",4,2]
]
// Off-map sites keep the outer border irregular.
const outside = [[6,275],[25,152],[105,67],[205,12],[338,12],[475,31],[540,-35],[703,7],[832,-1],[961,46],[1070,116],[1092,235],[1124,375],[1110,476],[1103,623],[981,721],[864,703],[725,696],[606,725],[483,729],[343,677],[238,670],[130,573],[77,466],[38,388]]
let seed = 1465
function noise(){ seed = (Math.imul(seed,1664525)+1013904223)>>>0; return seed/4294967296 }
const edges = new Map()
const key = p=>p.join(",")
function polygon([x,y],i){
  let poly = [[-100,-100],[1200,-100],[1200,900],[-100,900]]
  for(const [u,v] of sites.concat(outside)){
    if(x===u && y===v)continue
    const dist = ([a,b])=>(a-(x+u)/2)*(u-x)+(b-(y+v)/2)*(v-y)
    const next = []
    for(let j=0;j<poly.length;j++){
      const a=poly[j],b=poly[(j+1)%poly.length], da=dist(a), db=dist(b)
      if(da<0)next.push(a)
      if((da<0)!=(db<0))next.push(a.map((n,k)=>n+(b[k]-n)*da/(da-db)))
    }
    poly=next
  }
  poly=poly.map(p=>p.map(n=>Math.round(n*10)/10))
  let points=[]
  for(let j=0;j<poly.length;j++){
    const a=poly[j], b=poly[(j+1)%poly.length], id=[key(a),key(b)].sort().join("_")
    if(!edges.has(id)){
      const path=[a], dx=b[0]-a[0],dy=b[1]-a[1], length=Math.hypot(dx,dy)
      const count=Math.max(1,Math.round(length/4))
      for(let k=1;k<count;k++){
        let f=k/count, r=(noise()-0.5)*0.06
        const d=Math.min(1,100/length)*Math.sin(f*Math.PI)*(r+0.062*Math.sin(f*10+i)+0.029*Math.sin(f*22+j))
        path.push([a[0]+dx*f+dy*d,a[1]+dy*f-dx*d].map(n=>Math.round(n*10)/10))
      }
      edges.set(id,{path:[...path,b],left:i,right:-1})
    }else edges.get(id).right=i
    const e=edges.get(id)
    points.push(...(e.left===i ? e.path : [...e.path].reverse()).slice(0,-1))
  }
  return points
}
const provinces=sites.map(([x,y,name,owner,type=0],i)=>({name,owner,type,x,y,neighbors:[],points:polygon([x,y],i)}))
for (const {left,right} of edges.values()) if(right>=0){
  provinces[left].neighbors.push(right)
  provinces[right].neighbors.push(left)
}
writeFileSync("data/world.json",JSON.stringify({nations,provinces,edges:[...edges.values()]}).replaceAll('},{','},\n{')+"\n")
