import { supabase, escapeHTML, formatDate, stateTag, tableRows, message, ringLabel, pageUrl as url, formatDateSeconds } from '../../../assets/js/shared.js';
import { recentRaces, onlyIds } from '../../../assets/js/recent-races.js';
import { normalizeNfcUid, formatNfcUid, phoneNfcSupported, startPhoneNfc, nfcSetupGuideHtml, listenForReaderKeys, NFC_HELP } from '../../../assets/js/nfc.js';
import { scanBoxHtml, bindScanBox, showScanResult } from '../../../assets/js/sticker-scan-box.js';
import { createRadarScan } from '../../../assets/js/radar-scan.js';
import { loadStickerLog, stickerLogHtml } from '../../../assets/js/sticker-log.js';

// Club clocking: record an arriving pigeon by its NFC tag, its sticker
// reference number or its ring number. Supabase stamps the receipt time.
export async function render(view,identity,setPageCleanup=()=>{}) {
  const [{data:races,error:a},{data:members},{data:allRaces}]=await Promise.all([
    supabase.from('races').select('id,name,status,release_at_utc,release_location').eq('status','open').order('id',{ascending:false}),
    supabase.from('members').select('id,member_no,full_name'),
    supabase.from('races').select('id,name,status,release_at_utc')
  ]);if(a)throw a;
  // Entries of recent races only (open ones, and the latest receipts' races), not every season.
  const {data:entries,error:b}=await onlyIds(supabase.from('race_entries').select('*').order('id'),'race_id',recentRaces(allRaces||[]).map(r=>r.id));if(b)throw b;
  const openIds=new Set(races.map(race=>race.id)),openEntries=entries.filter(entry=>openIds.has(entry.race_id));
  const raceOptions=races.map(race=>`<option value="${race.id}">${escapeHTML(race.name)}${race.release_location?` · ${escapeHTML(race.release_location)}`:''}</option>`).join('');
  const memberName=entry=>members?.find(member=>member.id===entry.member_id)?.full_name||'';
  const entryLabel=entry=>`${ringLabel(entry.pigeon_ring,entry.remarks)}${memberName(entry)?` (${memberName(entry)})`:''}`;

  view.innerHTML=`<div class="split-heading"><div><h2>Record an arrival</h2></div></div>
  ${races.length?'':'<div class="notice error">No race is open right now. Open a race on Race schedules before clocking.</div>'}
  <div class="clock-tabs" data-clock-tabs><div class="clock-tab-bar" role="tablist" aria-label="Ways to clock"><button type="button" role="tab" id="clock-tab-sticker" data-clock-tab="sticker" aria-selected="true"><svg class="clock-tab-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h2v2h-2zM18 18h2v2h-2zM14 18h2M18 14h2"/></svg>Sticker</button><button type="button" role="tab" id="clock-tab-eclock" data-clock-tab="eclock" aria-selected="false" tabindex="-1"><svg class="clock-tab-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M7.5 8.5a5 5 0 0 0 0 7M16.5 8.5a5 5 0 0 1 0 7M4.5 5.5a9 9 0 0 0 0 13M19.5 5.5a9 9 0 0 1 0 13"/><circle cx="12" cy="12" r="1.6" fill="currentColor"/></svg>Eclock</button></div>
  <div role="tabpanel" aria-labelledby="clock-tab-sticker" data-clock-panel="sticker"><section class="panel narrow"><h3>Clock with sticker or ring number</h3>
  <form id="admin-clock-form" class="scan-form"><label class="field"><span>Open race</span><select name="race_id" required><option value="">Choose a race</option>${raceOptions}</select></label>${scanBoxHtml({name:'code',id:'admin-clock-code',label:'Sticker reference or ring number',placeholder:'Scan or type the number',attrs:'autocapitalize="characters" list="admin-clock-rings"'})}<datalist id="admin-clock-rings"></datalist><p class="small sticker-open-races">The receipt time is stamped when the clocking reaches the server. Clockings are provisional until verified.</p></form></section></div>
  <div role="tabpanel" aria-labelledby="clock-tab-eclock" data-clock-panel="eclock" hidden><section class="panel narrow nfc-clock-panel"><div class="nfc-head"><span class="nfc-head-icon"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M7.5 8.5a5 5 0 0 0 0 7M16.5 8.5a5 5 0 0 1 0 7M4.5 5.5a9 9 0 0 0 0 13M19.5 5.5a9 9 0 0 1 0 13"/><circle cx="12" cy="12" r="1.6" fill="currentColor"/></svg></span><div><h3>Clock with NFC tag</h3><p>Scan each arriving pigeon's tag to record its arrival.</p></div></div><div class="callout nfc-callout"><svg class="nfc-callout-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 8h.01"/></svg><span>${phoneNfcSupported()?'Press Start, then hold each arriving pigeon\'s tag against the back of this phone, or tap it on your USB NFC reader. Each tap is sent straight away.':'Click in the USB NFC reader box below, then tap each arriving pigeon\'s tag on the reader. Each tap is sent straight away.'}</span></div>
  <label class="field nfc-race-field"><span>Race</span><select data-nfc-race><option value="">Any open race</option>${raceOptions}</select></label>
  <div class="nfc-start-row"><button class="button primary radar-open nfc-start-big" type="button" data-radar-open><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M7.5 8.5a5 5 0 0 0 0 7M16.5 8.5a5 5 0 0 1 0 7M4.5 5.5a9 9 0 0 0 0 13M19.5 5.5a9 9 0 0 1 0 13"/><circle cx="12" cy="12" r="1.6" fill="currentColor"/></svg> Start scanning</button>${phoneNfcSupported()?'<button class="button secondary" type="button" data-nfc-start aria-pressed="false">Start phone NFC</button>':''}</div>
  <div class="or-divider" aria-hidden="true"><span>OR</span></div>
  <div class="usb-card"><div class="nfc-head nfc-head-small"><span class="nfc-head-icon"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 3h6v5H9zM7 8h10v7a5 5 0 0 1-10 0z"/><path d="M12 13v3"/></svg></span><div><h4>USB NFC reader</h4><p>Use a USB NFC reader to clock pigeons.</p></div></div><label class="usb-input"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 3h6v5H9zM7 8h10v7a5 5 0 0 1-10 0z"/><path d="M12 13v3"/></svg><input data-nfc-input maxlength="40" autocomplete="off" autocapitalize="characters" autocorrect="off" spellcheck="false" placeholder="Click here, then tap the tag on the reader" aria-label="USB NFC reader: click here, then tap the tag on the reader"></label><p class="usb-auto"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="m8 12 3 3 5-6"/></svg> Each tap is sent automatically.</p></div>
  <ol class="nfc-log" data-nfc-log></ol>${nfcSetupGuideHtml()}</section></div></div>
  <section class="panel"><div class="panel-heading"><h3>Recent receipts</h3><a class="quiet-link" href="${url('pages/admin/results/index.html')}">View results ↗</a></div><div data-receipts>Loading…</div></section>
  <section class="panel" data-sticker-log-panel><div class="panel-heading"><div><h3>Members' clock log</h3><p class="small">Every sticker code members sent and NFC tag they tapped, clocked or not. Kept 90 days.</p></div><button class="button secondary" type="button" data-sticker-log-refresh>Refresh</button></div><form class="history-filter" data-sticker-log-filter><label class="field"><span>Day</span><input type="date" name="day"></label><label class="field"><span>Member</span><select name="member"><option value="">All members</option>${(members||[]).slice().sort((x,y)=>String(x.full_name).localeCompare(String(y.full_name))).map(member=>`<option value="${member.id}">${escapeHTML(member.full_name)}</option>`).join('')}</select></label><button class="button secondary" type="button" data-sticker-log-all>All dates</button><span class="small history-count" data-sticker-log-count role="status"></span></form><div data-sticker-log>Loading…</div></section>`;

  // Two tabs, as on the member's Clocking page: Sticker (first) and Eclock (NFC tag).
  // Arrow keys move between them; the last choice is remembered. Tag taps on a
  // reader still clock whichever tab is shown.
  const clockTabs=[...view.querySelectorAll('[data-clock-tab]')];
  const selectClockTab=(name,focus=false)=>{
    clockTabs.forEach(tab=>{const on=tab.dataset.clockTab===name;tab.setAttribute('aria-selected',String(on));tab.tabIndex=on?0:-1;if(on&&focus)tab.focus();});
    view.querySelectorAll('[data-clock-panel]').forEach(panel=>{panel.hidden=panel.dataset.clockPanel!==name;});
    try{localStorage.setItem('avilonx.adminClockTab',name);}catch{/* storage unavailable */}
  };
  clockTabs.forEach((tab,index)=>{
    tab.addEventListener('click',()=>selectClockTab(tab.dataset.clockTab));
    tab.addEventListener('keydown',event=>{const to={ArrowRight:index+1,ArrowLeft:index-1,Home:0,End:clockTabs.length-1}[event.key];if(to===undefined)return;event.preventDefault();selectClockTab(clockTabs[(to+clockTabs.length)%clockTabs.length].dataset.clockTab,true);});
  });
  try{if(localStorage.getItem('avilonx.adminClockTab')==='eclock')selectClockTab('eclock');}catch{/* storage unavailable */}

  const form=view.querySelector('#admin-clock-form'),nfcRace=view.querySelector('[data-nfc-race]'),nfcInput=view.querySelector('[data-nfc-input]'),log=view.querySelector('[data-nfc-log]'),startButton=view.querySelector('[data-nfc-start]'),rings=view.querySelector('#admin-clock-rings');
  const fillRings=()=>{const raceId=Number(form.elements.race_id.value);rings.innerHTML=openEntries.filter(entry=>!raceId||entry.race_id===raceId).map(entry=>`<option value="${escapeHTML(entry.pigeon_ring)}">${escapeHTML(memberName(entry))}</option>`).join('');};
  form.elements.race_id.onchange=fillRings;fillRings();
  const addLog=(text,kind)=>{log.insertAdjacentHTML('afterbegin',`<li class="nfc-log-item ${kind}">${escapeHTML(new Date().toLocaleTimeString('en-PH',{timeZone:'Asia/Manila'}))} · ${escapeHTML(text)}</li>`);while(log.children.length>8)log.lastElementChild.remove();};

  // Records the entry and reports the result. Returns true when a receipt now exists.
  const clockEntry=async entry=>{
    const {data,error}=await supabase.rpc('admin_record_clock',{p_entry_id:entry.id});
    if(error)return {ok:false,text:error.message};
    await loadClocks();
    return {ok:true,duplicate:data?.status==='duplicate',text:`${entryLabel(entry)}: ${data?.message||'Clocking received.'}`,message:data?.message||'',time:data?.received_at_utc||null};
  };

  // Tags are clocked one after another, in the order read (two tags read
  // together by the ACR122U both count; none is dropped while one is sending).
  let nfcQueue=Promise.resolve();
  const clockTag=uid=>(nfcQueue=nfcQueue.then(()=>clockOneTag(uid)).catch(error=>message(error.message,'error')));
  const clockOneTag=async uid=>{
    const raceId=Number(nfcRace.value),matches=openEntries.filter(entry=>entry.nfc_tag===uid&&(!raceId||entry.race_id===raceId));
    if(!matches.length){const text=`Tag ${formatNfcUid(uid)} is not registered to a pigeon in ${raceId?'this race':'an open race'}.`;addLog(text,'error');say(text,'error');radar.report({kind:'error',ring:formatNfcUid(uid),detail:text});return;}
    if(matches.length>1){const text=`Tag ${formatNfcUid(uid)} is entered in more than one open race. Choose the race first.`;addLog(text,'error');say(text,'error');radar.report({kind:'error',ring:formatNfcUid(uid),detail:text});if(!radar.isOpen())nfcRace.focus();return;}
    const entry=matches[0],result=await clockEntry(entry),kind=result.ok?(result.duplicate?'info':'success'):'error';
    addLog(result.text,result.ok&&!result.duplicate?'success':'error');say(result.text,kind);
    radar.report({kind,ring:ringLabel(entry.pigeon_ring,entry.remarks),name:memberName(entry),detail:kind==='error'?result.text:(result.message||''),time:result.time});
  };
  nfcInput.addEventListener('keydown',event=>{if(event.key!=='Enter')return;event.preventDefault();const uid=normalizeNfcUid(nfcInput.value);nfcInput.value='';if(uid)clockTag(uid);else if(uid===null)message(NFC_HELP,'error');});
  // Start scanning: the full-screen radar shows each tag as it is clocked.
  const radar=createRadarScan({title:'Scanning',raceLabel:()=>nfcRace.selectedOptions[0]?.textContent||'',phoneButton:startButton});
  view.querySelector('[data-radar-open]').onclick=()=>radar.open();
  const say=(text,kind)=>{if(!radar.isOpen())message(text,kind);};// the radar shows (and sounds) results itself
  const stopReaderKeys=listenForReaderKeys(clockTag,{helper:true,onBurst:state=>radar.readerState(state)});
  let stopPhoneNfc=()=>{};
  if(startButton)startButton.onclick=async()=>{
    if(startButton.getAttribute('aria-pressed')==='true'){stopPhoneNfc();stopPhoneNfc=()=>{};startButton.setAttribute('aria-pressed','false');startButton.textContent='Start phone NFC';return;}
    try{stopPhoneNfc=await startPhoneNfc(clockTag,error=>message(error.message,'error'));startButton.setAttribute('aria-pressed','true');startButton.textContent='Stop phone NFC';message('Phone NFC is on. Hold each tag against the back of the phone.','info');}
    catch(error){message(error.message,'error');}
  };
  // The camera box: tap to scan the sticker's reference number; filled in, then SEND.
  const stopScanner=bindScanBox(form,{onCode:code=>{form.elements.code.value=code;showScanResult(form,{});form.elements.code.focus();}});
  form.elements.code.addEventListener('input',()=>showScanResult(form,{}));
  setPageCleanup(()=>{stopReaderKeys();stopPhoneNfc();stopScanner?.();radar.destroy();});

  form.onsubmit=async event=>{
    event.preventDefault();
    const raceId=Number(form.elements.race_id.value),code=form.elements.code.value.trim(),key=code.toUpperCase();if(!raceId||!code)return;
    const inRace=openEntries.filter(entry=>entry.race_id===raceId),entry=inRace.find(item=>item.barcode&&String(item.barcode)===code)||inRace.find(item=>String(item.pigeon_ring).toUpperCase()===key);
    if(!entry){showScanResult(form,{status:'rejected',title:'Not clocked',detail:`No pigeon with sticker or ring number ${code} is entered in this race.`});return;}
    const button=form.querySelector('[data-scan-send]');button.disabled=true;
    try{
      const result=await clockEntry(entry);
      showScanResult(form,result.ok?{status:result.duplicate?'duplicate':'accepted',title:result.duplicate?`${entry.pigeon_ring} already has a receipt`:`${entry.pigeon_ring} clocked for ${memberName(entry)}`,
        detail:[result.time&&formatDateSeconds(result.time),!result.duplicate&&'provisional'].filter(Boolean).join(' · ')}:{status:'rejected',title:'Not clocked',detail:result.text});
      if(result.ok&&!result.duplicate){form.elements.code.value='';form.elements.code.focus();}
    }finally{button.disabled=false;}
  };

  async function loadClocks(){const {data,error}=await supabase.from('clock_events').select('*').order('received_at_utc',{ascending:false}).limit(20);if(error){view.querySelector('[data-receipts]').textContent='Could not load receipts.';return;}const mapped=(data||[]).map(c=>{const entry=entries.find(e=>e.id===c.race_entry_id);return {...c,entry,member:memberName(entry||{}),race:(allRaces||races).find(r=>r.id===entry?.race_id)};});view.querySelector('[data-receipts]').innerHTML=tableRows(mapped,[{key:'received_at_utc',label:'Received',render:r=>`${escapeHTML(formatDateSeconds(r.received_at_utc))}${r.time_source==='reader'?'<br><span class="small" title="Tapped on an RFID reader and sent later; this is the time the tag was tapped.">Reader tap time</span>':''}`},{key:'race',label:'Race',render:r=>escapeHTML(r.race?.name||'—')},{key:'member',label:'Member',render:r=>escapeHTML(r.member||'—')},{key:'entry',label:'Ring',render:r=>escapeHTML(r.entry?ringLabel(r.entry.pigeon_ring,r.entry.remarks):(r.pigeon_ring||'—'))},{key:'verification',label:'Status',render:r=>stateTag(r.verification)}],'No arrivals have been recorded.',false);}
  await loadClocks();
  // Members' clock log (sticker-log.sql, nfc-log.sql), opens on today (Philippine date).
  const logPanel=view.querySelector('[data-sticker-log-panel]'),logForm=logPanel.querySelector('[data-sticker-log-filter]');
  const PH_DAY=new Intl.DateTimeFormat('en-CA',{year:'numeric',month:'2-digit',day:'2-digit',timeZone:'Asia/Manila'});
  const logDay=value=>{const d=new Date(value);return Number.isNaN(d.valueOf())?'':PH_DAY.format(d);};
  const logMember=row=>{const member=members?.find(item=>item.id===row.member_id);return member?`${member.full_name} (${member.member_no})`:'—';};
  let stickerLog={rows:[],error:''};
  const drawLog=()=>{
    const day=logForm.elements.day.value,member=logForm.elements.member.value;
    const shown=stickerLog.rows.filter(row=>(!day||logDay(row.created_at)===day)&&(!member||String(row.member_id)===member));
    logPanel.querySelector('[data-sticker-log]').innerHTML=(stickerLog.error?`<p class="notice warning">${escapeHTML(stickerLog.error)}</p>`:'')+stickerLogHtml(shown,{memberName:logMember,empty:day?'Nothing sent on this day.':'Nothing sent yet.'});
    const refused=shown.filter(row=>row.status==='rejected'||row.status==='locked').length;
    logPanel.querySelector('[data-sticker-log-count]').textContent=`${shown.length} sent${refused?` · ${refused} not clocked`:''}`;
  };
  const loadLog=async()=>{stickerLog=await loadStickerLog(1000);drawLog();};
  logForm.elements.day.value=PH_DAY.format(new Date());
  logForm.addEventListener('input',drawLog);logForm.addEventListener('submit',event=>event.preventDefault());
  logPanel.querySelector('[data-sticker-log-all]').onclick=()=>{logForm.elements.day.value='';drawLog();};
  logPanel.querySelector('[data-sticker-log-refresh]').onclick=loadLog;
  await loadLog();
}
