// Runs in the browser for run.mjs: makes test loading forms filled with
// handwritten digits, and reads forms with the website's own reader code.
import { loadingFormHtml, formLayout, rowBoxes, PAPERS, FORM_MARGIN, formCodeCells, readFormCodeBits } from '../../pages/admin/entries/loading-form.js';
import { findFormMarks, orientForm, readFormLayout, readFormHandwriting, formSharpness } from '../../pages/admin/entries/sheet-reader.js';
import { matchFormRows } from '../../pages/admin/entries/form-match.js';

// A 28×28 MNIST digit (white on black, 0..255) as a dark-ink picture.
function digitPicture(pixels,ink){
  const c=document.createElement('canvas');c.width=c.height=28;const g=c.getContext('2d'),img=g.createImageData(28,28);
  for(let i=0;i<784;i++){img.data[i*4]=ink[0];img.data[i*4+1]=ink[1];img.data[i*4+2]=ink[2];img.data[i*4+3]=pixels[i];}
  g.putImageData(img,0,0);return c.toDataURL();
}

// The printable form (HTML) with every row's member ID and ring number written
// in: spec = {settings, paper, rows: [{member:[pixels...], ring:[pixels...]}], seed}.
window.makeForm=spec=>{
  const layout=formLayout(spec.settings||{}),paper=spec.paper||'a4',P=PAPERS[paper],FW=P.width-2*FORM_MARGIN,FH=P.height-2*FORM_MARGIN;
  let seed=spec.seed||1;const random=()=>{seed=(seed*16807)%2147483647;return seed/2147483647;};
  const pens=[[20,30,120],[15,15,20],[30,40,90]];
  let html=loadingFormHtml({clubName:'Accuracy test club',race:{id:spec.raceId||7,name:'Test race',release_location:'Test point'},layout,paper,copies:1});
  const marks=[];
  spec.rows.forEach((row,index)=>{
    const b=rowBoxes(index,layout),pen=pens[index%pens.length];
    const put=(box,pixels)=>{
      if(!pixels)return;
      const w=(box.x1-box.x0)*FW,h=(box.y1-box.y0)*FH,size=Math.min(w,h)*1.25*(0.85+random()*.25);
      const x=FORM_MARGIN+box.x0*FW+(w-size)/2+(random()-.5)*w*.12,y=FORM_MARGIN+box.y0*FH+(h-size)/2+(random()-.5)*h*.12;
      marks.push(`<img src="${digitPicture(pixels,pen)}" style="position:absolute;left:${x.toFixed(2)}mm;top:${y.toFixed(2)}mm;width:${size.toFixed(2)}mm;height:${size.toFixed(2)}mm;transform:rotate(${((random()-.5)*10).toFixed(1)}deg);image-rendering:auto">`);
    };
    row.member.forEach((pixels,k)=>put(b.member[k],pixels));
    row.ring.forEach((pixels,k)=>put(b.number[k],pixels));
  });
  return html.replace('</section>',marks.join('')+'</section>');
};

const loadImage=url=>new Promise((resolve,reject)=>{const img=new Image();img.onload=()=>resolve(img);img.onerror=()=>reject(new Error('Image could not be loaded.'));img.src=url;});

// Makes a scan look like a phone photo: turned a little, seen from a little
// off straight, out of focus, uneven light, a darker desk around, JPEG.
window.photoLike=async(url,seed=1)=>{
  let s=seed;const random=()=>{s=(s*16807)%2147483647;return s/2147483647;};
  const img=await loadImage(url),W=Math.round(img.width*1.15),H=Math.round(img.height*1.12),c=document.createElement('canvas');c.width=W;c.height=H;const g=c.getContext('2d');
  g.fillStyle='#5b4a3a';g.fillRect(0,0,W,H);
  g.save();g.translate(W/2,H/2);g.rotate((random()-.5)*6*Math.PI/180);g.transform(1,(random()-.5)*.03,(random()-.5)*.03,1,0,0);
  g.filter=`blur(${(0.4+random()*0.9).toFixed(2)}px)`;g.drawImage(img,-img.width/2,-img.height/2);g.restore();g.filter='none';
  const light=g.createLinearGradient(0,0,W*(0.5+random()),H);light.addColorStop(0,'rgba(255,255,240,0)');light.addColorStop(1,`rgba(0,0,20,${(0.15+random()*.2).toFixed(2)})`);
  g.fillStyle=light;g.fillRect(0,0,W,H);
  return c.toDataURL('image/jpeg',.82);
};

// Reads a form picture the way Scan race sheet does (digits only; letters need
// Tesseract and are left out). Returns each row's boxes as read, and after
// matching to the members given.
window.readForm=async(url,{settings={},members=[],pastRings=[]}={})=>{
  const img=await loadImage(url),canvas=document.createElement('canvas');canvas.width=img.width;canvas.height=img.height;canvas.getContext('2d',{willReadFrequently:true}).drawImage(img,0,0);
  const marks=findFormMarks(canvas);if(!marks)return {error:'The 4 corner squares were not found.'};
  let layout=formLayout(settings);const boxesOf=index=>rowBoxes(index,layout);
  const {corners,page,code}=orientForm(canvas,marks,{layout,boxesOf,codeCells:formCodeCells(),decode:readFormCodeBits});
  if(code)layout=formLayout({memberBoxes:code.memberBoxes,prefixBoxes:code.prefixBoxes,numberBoxes:code.numberBoxes});
  const form=readFormLayout(canvas,corners,layout,index=>rowBoxes(index,layout),page);
  await readFormHandwriting(null,form.page,form.rows);
  const raw=form.rows.map(row=>({row:Number(row.sheetRow),member:row.member_no,ring:row.ring_number||'',memberDigits:(row.member_no_digits||[]).map(d=>({digit:d.digit,confidence:d.confidence})),ringDigits:(row.ring_number_digits||[]).map(d=>({digit:d.digit,confidence:d.confidence}))}));
  const past=new Map();pastRings.forEach(({member_id,ring})=>{const list=past.get(member_id)||[];list.push(ring);past.set(member_id,list);});
  matchFormRows(form.rows,members,null,past);
  form.rows.forEach((row,i)=>{raw[i].memberMatched=row.member_no;raw[i].ringMatched=String(row.pigeon_ring||'').replace(/\D/g,'');});
  return {sharpness:formSharpness(form.page),code:Boolean(code),rows:raw};
};
window.harnessReady=true;
