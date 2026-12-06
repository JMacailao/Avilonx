// Handwriting samples (Scan race sheet → digit reader training): how many were
// collected, and a download of all of them as one JSON file for
// tools/digit-model/samples_to_npy.py.
import { supabase, message } from '../../../assets/js/shared.js';

export async function mountHandwritingSamples(panel){
  panel.innerHTML='<h3>Handwriting samples</h3><p class="small">Each digit box of the race sheets your clubs saved, with the digit that was saved after checking. Download them to train the digit reader on your members\' own handwriting (tools/digit-model/README.md).</p><p data-hw-count class="small">Counting…</p><div class="form-actions"><button class="button secondary" type="button" data-hw-download disabled>Download samples (JSON)</button></div>';
  const count=panel.querySelector('[data-hw-count]'),button=panel.querySelector('[data-hw-download]');
  const {data,error}=await supabase.rpc('handwriting_samples_export',{p_after_id:2**52});
  if(error){count.textContent=`Not available: ${error.message}`;return;}
  const total=Number(data?.total)||0,misread=Number(data?.misread)||0;
  count.innerHTML=total?`<strong>${total.toLocaleString('en-PH')}</strong> digit boxes collected · ${misread.toLocaleString('en-PH')} were read wrong and fixed (${Math.round(misread/total*100)}%).`:'None yet. They are collected when a club saves rows read from a scanned AvilonX loading form.';
  button.disabled=!total;
  button.onclick=async()=>{
    button.disabled=true;button.textContent='Downloading…';
    try{
      const all=[];let after=0;
      for(;;){const {data:page,error:e}=await supabase.rpc('handwriting_samples_export',{p_after_id:after});if(e)throw e;const got=page?.samples||[];all.push(...got);if(got.length<5000)break;after=got[got.length-1].id;button.textContent=`Downloading… ${all.length.toLocaleString('en-PH')}`;}
      const blob=new Blob([JSON.stringify({format:'avilonx-handwriting-1',size:28,samples:all})],{type:'application/json'});
      const link=document.createElement('a');link.href=URL.createObjectURL(blob);link.download=`avilonx-handwriting-${new Date().toISOString().slice(0,10)}.json`;document.body.append(link);link.click();link.remove();setTimeout(()=>URL.revokeObjectURL(link.href),5000);
      message(`Downloaded ${all.length.toLocaleString('en-PH')} samples.`,'success');
    }catch(error){message(error.message||'Download failed.','error');}
    finally{button.disabled=false;button.textContent='Download samples (JSON)';}
  };
}
