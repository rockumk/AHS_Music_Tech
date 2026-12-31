const fs=require('fs'),sharp=require('sharp');
const paths=JSON.parse(fs.readFileSync('../../../Scripts/Notes2Numbers/numbers2notes_chart.lua','utf8').split('glyphs=')[1].split(';\n')[0]);
(async()=>{
 let data='// Generated from Rock Kennedy’s chart rhythm paths by make_symbols.cjs\n', list=[];
 for(const [i,[x,y,w,h,d,t]] of paths.entries()){
  let width=Math.ceil(2*w+4),height=Math.ceil(2*h+4);
  const svg='<svg xmlns="http://www.w3.org/2000/svg" width="'+width+'" height="'+height+'" viewBox="'+[x-1,y-1,w+2,h+2].join(' ')+'"><path transform="'+(t||'')+'" d="'+d+'"/></svg>';
  const mask=await sharp(Buffer.from(svg)).ensureAlpha().extractChannel(3).raw().toBuffer();
  if(!mask.some(v=>v))throw Error(i);
  data+='static const unsigned char note'+i+'[]={'+mask.join(',')+'};\n';
  list.push('{'+[width,height,'note'+i].join(',')+'}');
 }
 fs.writeFileSync('symbols.inc',data+'static const Glyph notes[]={'+list.join(',')+'};\n');
})();
