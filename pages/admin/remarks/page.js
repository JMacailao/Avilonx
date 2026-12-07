import { supabase, escapeHTML, message, dbError } from '../../../assets/js/shared.js';

const missingSql=error=>/entry_remark_options|relation|schema cache/i.test(error?.message||'');

// The club administrator builds the list of remarks that appear as tick boxes
// when registering a pigeon on Race entries. A remark can be linked to an overall
// category (SS → SUPERSET): birds entered with it count in that category's laps.
export async function render(view,identity) {
  const isAdmin=identity?.profile?.role==='admin';
  const heading='<div class="split-heading"><div><h2>Entry remarks</h2></div></div>';
  const {data,error}=await supabase.from('entry_remark_options').select('id,label,sort_order,is_active').order('sort_order').order('label');
  if(error){if(missingSql(error)){view.innerHTML=`${heading}<div class="notice error">Remarks are not set up yet. Run entry-remarks.sql in the Supabase SQL Editor, then reload this page.</div>`;return;}throw error;}
  const remarks=data||[];
  // Overall categories (made on Overall results) and the remark each is linked to.
  let categories=[];
  const loadCategories=async()=>{try{const {data:cats,error:catError}=await supabase.rpc('admin_overall_categories');categories=catError?[]:(cats||[]);}catch{categories=[];}};
  await loadCategories();
  const linkOf=remark=>categories.find(c=>c.remark_id===remark.id)||null;
  const minText=c=>{const v=[...new Set((c.laps||[]).map(l=>Number(l.cutoff)))].sort((a,b)=>a-b);return v.length?(v.length===1?`min ${v[0].toLocaleString('en-US')} m/min`:`min ${v[0].toLocaleString('en-US')}–${v.at(-1).toLocaleString('en-US')} m/min`):'';};
  const linkText=c=>[`🏆 ${c.name}`,`${(c.laps||[]).length} lap${(c.laps||[]).length===1?'':'s'}`,minText(c),c.kind==='knockout'?'knockout':''].filter(Boolean).join(' · ');
  const OVERALL_PAGE='../overall/index.html';

  const draw=()=>{
    view.innerHTML=`${heading}
    ${isAdmin?`<section class="panel narrow"><h3>Add a remark</h3><form id="remark-form" class="remark-add"><label class="field"><span>Remark</span><input name="label" required maxlength="60" placeholder="e.g. Vaccinated, Fee paid, Late entry"></label><button class="button primary">Add remark</button></form><p class="small">Suggestions: <span class="remark-suggestions">${['Vaccinated','Fee paid','Pooling paid','Late entry','Young bird','Re-ring','Needs checking'].filter(label=>!remarks.some(item=>item.label.toLowerCase()===label.toLowerCase())).map(label=>`<button class="text-button" type="button" data-suggest="${escapeHTML(label)}">+ ${escapeHTML(label)}</button>`).join('')}</span></p></section>`:'<div class="notice">Only the club administrator can change the remarks list.</div>'}
    <section class="panel narrow"><div class="panel-heading"><h3>Club remarks</h3><span class="count-pill">${remarks.length} remark${remarks.length===1?'':'s'}</span></div>
    ${remarks.length?`<ul class="remark-list">${remarks.map((remark,index)=>`<li class="${remark.is_active?'':'is-hidden'}${linkOf(remark)?' is-linked':''}" data-remark="${remark.id}"><span class="remark-label">${escapeHTML(remark.label)}${remark.is_active?'':' <span class="tag closed">Hidden</span>'}${linkOf(remark)?`<a class="remark-overall" href="${OVERALL_PAGE}" data-remark-link-text>${escapeHTML(linkText(linkOf(remark)))}</a>`:''}</span>${isAdmin&&categories.length?`<label class="remark-overall-pick"><span>Overall category</span><select data-overall-link aria-label="Overall category for ${escapeHTML(remark.label)}"><option value="">None</option>${categories.map(c=>`<option value="${c.id}" ${c.remark_id===remark.id?'selected':''}>${escapeHTML(c.name)}${c.remark_id&&c.remark_id!==remark.id?` (now ${escapeHTML(c.remark_label||'')})`:''}</option>`).join('')}</select></label>`:''}${isAdmin?`<span class="remark-actions"><button class="text-button" type="button" data-move="-1" ${index===0?'disabled':''} aria-label="Move ${escapeHTML(remark.label)} up">↑</button><button class="text-button" type="button" data-move="1" ${index===remarks.length-1?'disabled':''} aria-label="Move ${escapeHTML(remark.label)} down">↓</button><button class="text-button" type="button" data-rename>Rename</button><button class="text-button" type="button" data-toggle>${remark.is_active?'Hide':'Show'}</button><button class="text-button danger-text" type="button" data-delete ${linkOf(remark)?`disabled title="Linked to ${escapeHTML(linkOf(remark).name)}: unlink it first"`:''}>Delete</button></span>`:''}</li>`).join('')}</ul><p class="small">Hidden remarks aren't offered for new entries. ${categories.length?'Link a remark to an overall category: birds entered with it count in that category.':`To use a remark for overall results (SUPERSET, knockouts…), first make the category on <a href="${OVERALL_PAGE}">Overall results</a>, then link it here.`}</p>`:'<p class="small">No remarks yet.</p>'}</section>`;
    bind();
  };
  const reload=async()=>{const {data:fresh,error:reloadError}=await supabase.from('entry_remark_options').select('id,label,sort_order,is_active').order('sort_order').order('label');if(reloadError){message(dbError(reloadError),'error');return;}remarks.splice(0,remarks.length,...(fresh||[]));draw();};
  const duplicate=error=>error?.code==='23505'?'That remark is already on the list.':dbError(error);
  const add=async label=>{
    const clean=String(label||'').trim();if(!clean)return;
    const {error:addError}=await supabase.from('entry_remark_options').insert({label:clean,sort_order:(remarks.at(-1)?.sort_order??0)+1});
    if(addError){message(duplicate(addError),'error');return;}
    message(`Remark "${clean}" added.`,'success');await reload();view.querySelector('#remark-form [name=label]')?.focus();
  };
  function bind(){
    const form=view.querySelector('#remark-form');
    if(form)form.onsubmit=event=>{event.preventDefault();add(form.elements.label.value);};
    view.querySelectorAll('[data-suggest]').forEach(button=>button.onclick=()=>add(button.dataset.suggest));
    view.querySelectorAll('[data-remark]').forEach(row=>{
      const remark=remarks.find(item=>item.id===Number(row.dataset.remark)),index=remarks.indexOf(remark);
      row.querySelectorAll('[data-move]').forEach(button=>button.onclick=async()=>{
        const other=remarks[index+Number(button.dataset.move)];if(!other)return;
        // Swap positions; give distinct numbers first in case two share one.
        const order=remarks.map((item,position)=>({item,position}));
        const updates=order.map(({item,position})=>({id:item.id,sort_order:item===remark?index+Number(button.dataset.move):item===other?index:position}));
        for(const update of updates){const {error:moveError}=await supabase.from('entry_remark_options').update({sort_order:update.sort_order}).eq('id',update.id);if(moveError){message(dbError(moveError),'error');break;}}
        await reload();
      });
      const rename=row.querySelector('[data-rename]');
      if(rename)rename.onclick=async()=>{
        const label=prompt('Rename the remark:',remark.label);if(label===null||!label.trim()||label.trim()===remark.label)return;
        const {error:renameError}=await supabase.from('entry_remark_options').update({label:label.trim()}).eq('id',remark.id);
        if(renameError){message(duplicate(renameError),'error');return;}
        const linked=linkOf(remark);
        message(linked?`Remark renamed. ${linked.name} and the race entries with "${remark.label}" now use "${label.trim()}".`:'Remark renamed. Entries saved before keep the old name.','success');await loadCategories();await reload();
      };
      const toggle=row.querySelector('[data-toggle]');
      if(toggle)toggle.onclick=async()=>{
        if(remark.is_active&&linkOf(remark)&&!confirm(`"${remark.label}" is linked to ${linkOf(remark).name}. Hidden, it can't be ticked on new race entries, so new birds can't join ${linkOf(remark).name}. Hide it?`))return;
        const {error:toggleError}=await supabase.from('entry_remark_options').update({is_active:!remark.is_active}).eq('id',remark.id);
        if(toggleError){message(dbError(toggleError),'error');return;}
        message(remark.is_active?`"${remark.label}" is hidden from new entries.`:`"${remark.label}" is offered again.`,'success');await reload();
      };
      // Link the remark to an overall category (None: unlink). Replacing or moving a link asks first.
      const pick=row.querySelector('[data-overall-link]');
      if(pick)pick.onchange=async()=>{
        const categoryId=pick.value?Number(pick.value):null;
        const send=replace=>supabase.rpc('admin_link_remark_overall',{p_remark_id:remark.id,p_category_id:categoryId,p_replace:replace});
        let {error:linkError}=await send(false);
        if(linkError?.code==='P0010'){if(!confirm(linkError.message)){draw();return;}({error:linkError}=await send(true));}
        if(linkError){message(dbError(linkError),'error');draw();return;}
        await loadCategories();
        const now=linkOf(remark);
        message(now?`"${remark.label}" is linked to ${now.name}: birds entered with ${remark.label} count there.`:`"${remark.label}" is no longer linked to an overall category.`,'success');draw();
      };
      const remove=row.querySelector('[data-delete]');
      if(remove)remove.onclick=async()=>{
        if(!confirm(`Delete the remark "${remark.label}"? Entries that already have it keep it.`))return;
        const {error:deleteError}=await supabase.from('entry_remark_options').delete().eq('id',remark.id);
        if(deleteError){message(dbError(deleteError),'error');return;}
        message(`Remark "${remark.label}" deleted.`,'success');await reload();
      };
    });
  }
  draw();
}
