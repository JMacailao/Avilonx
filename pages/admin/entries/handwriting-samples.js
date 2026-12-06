// Handwriting samples: after Scan race sheet rows are saved, each member ID and
// ring number box is sent as its 28×28 picture with the digit that was saved
// (after the admin's checks and fixes). They teach the digit reader the club's
// own handwriting: tools/digit-model/README.md.
import { supabase } from '../../../assets/js/shared.js';

const digitsOf=value=>String(value??'').replace(/[^0-9]/g,'');
// 784 values 0..1 → base64 of 784 bytes (0..255).
export function pictureBase64(picture){
  let text='';for(let i=0;i<784;i++)text+=String.fromCharCode(Math.max(0,Math.min(255,Math.round((picture[i]||0)*255))));
  return btoa(text);
}
// The samples of saved form rows. A field is used only when the digits saved
// line up one for one with the boxes read (same count).
export function handwritingSamples(rows){
  const out=[];
  for(const row of rows){
    if(!row?.form)continue;
    for(const [field,read,saved] of [['member',row.member_no_digits,row.member?.member_no??row.member_no],['ring',row.ring_number_digits,row.bondedRing||row.pigeon_ring]]){
      const digits=digitsOf(saved);
      if(!Array.isArray(read)||!read.length||read.length!==digits.length)continue;
      read.forEach((box,i)=>{if(box?.picture)out.push({field,digit:digits[i],read:String(box.digit),confidence:Math.round(Number(box.confidence)*1e4)/1e4,pixels:pictureBase64(box.picture)});});
    }
  }
  return out;
}
// Sends them in the background; a failure never stops the saving of entries.
export async function sendHandwritingSamples(rows){
  const samples=handwritingSamples(rows);
  for(let i=0;i<samples.length;i+=500){
    const {error}=await supabase.rpc('save_handwriting_samples',{p_samples:samples.slice(i,i+500)});
    if(error){console.warn('Handwriting samples were not saved:',error.message||error);return 0;}
  }
  return samples.length;
}
