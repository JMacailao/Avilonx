import { myMemberIds, labelRacesWithClub } from '../../../assets/js/member-clubs.js';
import { supabase, message, escapeHTML, formatDate, formatDateSeconds, number, distanceKm } from '../../../assets/js/shared.js';
import { normalizeNfcUid, readerUid, formatNfcUid, phoneNfcSupported, startPhoneNfc, NFC_HELP, isIos, nfcSetupGuideHtml, listenForReaderKeys } from '../../../assets/js/nfc.js';
import { createRadarScan } from '../../../assets/js/radar-scan.js';
import { addClockVideo } from '../../../assets/js/clock-video.js';
import { raceLiveHtml, bindRaceLive } from '../../../assets/js/race-live.js';
import { scanBoxHtml, bindScanBox, showScanResult, sixDigitCode, scanMoreLines } from '../../../assets/js/sticker-scan-box.js';
import { keepScan, isOffline, pendingScans, sentScans, sendKeptScans, describeScan } from '../../../assets/js/offline-queue.js';

export async function render(view,identity,setPageCleanup) {
 const memberId=identity.profile.member_id;if(!memberId)throw new Error('This account is missing its member record.');
 const memberIds=await myMemberIds(identity),raceColumns='id,name,club_id,release_location,status,release_at_utc';
 const [{data:races,error:a},{data:entries,error:b},{data:upcomingRows},{data:myRecords}]=await Promise.all([supabase.from('races').select(raceColumns).eq('status','open').order('id',{ascending:false}),supabase.from('race_entries').select('id,race_id,pigeon_ring,member_id,distance_m').in('member_id',memberIds),supabase.from('races').select(raceColumns).eq('status','draft').order('id',{ascending:false}),memberIds.length?supabase.from('members').select('id,club_id').in('id',memberIds):Promise.resolve({data:[]})]);if(a||b)throw a||b;
 const upcoming=upcomingRows||[];await labelRacesWithClub([...races,...upcoming]);
 const eligible=races.filter(r=>entries.some(e=>e.race_id===r.id));
 // Club and Race pickers (Sticker and Eclock tabs): the member's clubs, then that club's
 // races: open with your birds (to clock), open without them and not open yet (shown, greyed).
 const clubIds=[...new Set([...(myRecords||[]).map(m=>m.club_id),...races.map(r=>r.club_id),...upcoming.map(r=>r.club_id)].filter(Boolean).map(Number))];
 let clubs=[];if(clubIds.length){try{const {data}=await supabase.from('clubs').select('id,name').in('id',clubIds);clubs=(data||[]).sort((x,y)=>String(x.name).localeCompare(String(y.name)));}catch{/* names unavailable */}}
 const inClub=(r,club)=>!club||Number(r.club_id)===Number(club);
 const raceOption=(r,off=false)=>`<option value="${r.id}"${off?' disabled':''}>${escapeHTML(r.name)} · ${escapeHTML(r.release_location||'')}${off&&r.status==='draft'&&r.release_at_utc?` · ${escapeHTML(formatDateSeconds(r.release_at_utc))}`:''}</option>`;
 const raceOptionsHtml=club=>{const ok=eligible.filter(r=>inClub(r,club)),notEntered=races.filter(r=>inClub(r,club)&&!eligible.includes(r)),later=upcoming.filter(r=>inClub(r,club));
  return `<option value="">Any open race I'm entered in</option>${ok.map(r=>raceOption(r)).join('')}${notEntered.length?`<optgroup label="Open – none of your birds entered">${notEntered.map(r=>raceOption(r,true)).join('')}</optgroup>`:''}${later.length?`<optgroup label="Not open yet">${later.map(r=>raceOption(r,true)).join('')}</optgroup>`:''}`;};
 const raceNote=club=>{const ok=eligible.filter(r=>inClub(r,club)),notEntered=races.filter(r=>inClub(r,club)&&!eligible.includes(r)),later=upcoming.filter(r=>inClub(r,club));
  if(ok.length)return 'Starts on your club\'s latest race. With “Any open race”, the race is found from the sticker.';
  if(notEntered.length)return `No race of yours is open right now. ${notEntered.length===1?`${notEntered[0].name} is open`:`${notEntered.length} races are open`}, but none of your birds is entered: ask your club to enter them.`;
  if(later.length)return `No race of yours is open right now. ${later[0].name} is not open yet: clocking starts when the club opens it.`;
  return 'No race of yours is open right now.';};
 const latestOf=list=>{const now=Date.now(),rel=r=>r.release_at_utc?Date.parse(r.release_at_utc):NaN;return [...list].sort((x,y)=>{const rx=rel(x)<=now,ry=rel(y)<=now;if(rx!==ry)return ry-rx;return (rel(y)||0)-(rel(x)||0)||y.id-x.id;})[0];};
 const firstLatest=latestOf(eligible),startClub=firstLatest?String(firstLatest.club_id):clubs.length===1?String(clubs[0].id):'';
 const clubField=kind=>`<label class="field ${kind}-club-field"><span>Club</span><select data-${kind}-club>${clubs.length>1||!clubs.length?`<option value=""${startClub?'':' selected'}>All my clubs</option>`:''}${clubs.map(c=>`<option value="${c.id}"${String(c.id)===startClub?' selected':''}>${escapeHTML(c.name)}</option>`).join('')}</select></label>`;
 view.innerHTML=`<div class="split-heading"><div><h2>Record your pigeon</h2><p>Choose a way to clock your pigeon in the current race.</p></div></div><div class="clock-tabs" data-clock-tabs><div class="clock-tab-bar" role="tablist" aria-label="Ways to clock"><button type="button" role="tab" id="clock-tab-sticker" data-clock-tab="sticker" aria-selected="true"><svg class="clock-tab-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h2v2h-2zM18 18h2v2h-2zM14 18h2M18 14h2"/></svg>Sticker</button><button type="button" role="tab" id="clock-tab-eclock" data-clock-tab="eclock" aria-selected="false" tabindex="-1"><svg class="clock-tab-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M7.5 8.5a5 5 0 0 0 0 7M16.5 8.5a5 5 0 0 1 0 7M4.5 5.5a9 9 0 0 0 0 13M19.5 5.5a9 9 0 0 1 0 13"/><circle cx="12" cy="12" r="1.6" fill="currentColor"/></svg>Eclock</button></div><div role="tabpanel" aria-labelledby="clock-tab-sticker" data-clock-panel="sticker"><section class="panel narrow"><h3>Clock with sticker scratch code</h3><form id="member-clock-form" class="scan-form">${scanBoxHtml({name:'barcode',id:'member-barcode',maxlength:6,placeholder:'6-digit scratch code',attrs:'autocapitalize="none" inputmode="numeric"',overlay:raceLiveHtml('camera')})}${clubField('sticker')}<label class="field sticker-race-field"><span>Race</span><select data-sticker-race>${raceOptionsHtml(startClub)}</select></label><p class="small sticker-open-races" data-open-races>${escapeHTML(raceNote(startClub))}</p></form></section></div><div role="tabpanel" aria-labelledby="clock-tab-eclock" data-clock-panel="eclock" hidden><section class="panel narrow nfc-clock-panel">${raceLiveHtml('panel')}<div class="nfc-head"><span class="nfc-head-icon"><svg class="" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M7.5 8.5a5 5 0 0 0 0 7M16.5 8.5a5 5 0 0 1 0 7M4.5 5.5a9 9 0 0 0 0 13M19.5 5.5a9 9 0 0 1 0 13"/><circle cx="12" cy="12" r="1.6" fill="currentColor"/></svg></span><div><h3>Clock with NFC tag</h3><p>Use your phone's NFC to scan the pigeon's tag and record its arrival.</p></div></div><div class="callout nfc-callout"><svg class="nfc-callout-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 8h.01"/></svg><span>${phoneNfcSupported()?'Press Start scanning, then hold each arriving pigeon\'s tag against the back of this phone. Each tap is sent straight away.':isIos()?'<strong>On iPhone:</strong> unlock it, hold its top edge near the pigeon\'s tag and tap the notification. This page opens and clocks the pigeon. You can also use a USB NFC reader below.':'Use a USB NFC reader below: click in its box, then tap each arriving pigeon\'s tag. Each tap is sent straight away.'}</span></div>${clubField('nfc')}<label class="field nfc-race-field"><span>Race</span><span class="select-with-icon"><svg class="" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M8 4h8v4a4 4 0 0 1-8 0zM8 6H5a3 3 0 0 0 3 3M16 6h3a3 3 0 0 1-3 3M12 12v4M9 20h6M10 16h4"/></svg><select data-nfc-race>${raceOptionsHtml(startClub)}</select></span></label><div class="nfc-start-row"><button class="button primary radar-open nfc-start-big" type="button" data-radar-open><svg class="" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M7.5 8.5a5 5 0 0 0 0 7M16.5 8.5a5 5 0 0 1 0 7M4.5 5.5a9 9 0 0 0 0 13M19.5 5.5a9 9 0 0 1 0 13"/><circle cx="12" cy="12" r="1.6" fill="currentColor"/></svg> Start scanning</button></div><div class="or-divider" aria-hidden="true"><span>OR</span></div><div class="usb-card"><div class="nfc-head nfc-head-small"><span class="nfc-head-icon"><svg class="" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 3h6v5H9zM7 8h10v7a5 5 0 0 1-10 0z"/><path d="M12 13v3"/></svg></span><div><h4>USB NFC reader</h4><p>Use a USB NFC reader to clock pigeons.</p></div></div><label class="usb-input"><svg class="" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 3h6v5H9zM7 8h10v7a5 5 0 0 1-10 0z"/><path d="M12 13v3"/></svg><input data-nfc-input maxlength="40" autocomplete="off" autocapitalize="characters" autocorrect="off" spellcheck="false" placeholder="Click here, then tap the tag on the reader" aria-label="USB NFC reader: click here, then tap the tag on the reader"></label><p class="usb-auto"><svg class="" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="m8 12 3 3 5-6"/></svg> Each tap is sent automatically.</p></div><p class="nfc-status" data-nfc-status aria-live="polite" hidden></p><ol class="nfc-log" data-nfc-log></ol>${nfcSetupGuideHtml()}</section></div></div><dialog class="clock-receipt-dialog" data-receipt-dialog aria-labelledby="clock-receipt-title"><div class="clock-receipt"><h3 id="clock-receipt-title" data-receipt-title>Clocked</h3><p class="small" data-receipt-subtitle></p><dl class="clock-receipt-list" data-receipt-list></dl><div class="form-actions"><button class="button primary" type="button" data-receipt-close>OK</button><button class="button secondary" type="button" data-receipt-video hidden>＋ Add a short video</button></div></div></dialog>`;
 // Two tabs: Sticker (first) and Eclock (NFC tag / RFID). Arrow keys move between
 // them and selection follows focus; the last choice is remembered. Tag taps on a
 // reader still clock whichever tab is shown.
 const clockTabs=[...view.querySelectorAll('[data-clock-tab]')];
 const selectClockTab=(name,focus=false)=>{
  clockTabs.forEach(tab=>{const on=tab.dataset.clockTab===name;tab.setAttribute('aria-selected',String(on));tab.tabIndex=on?0:-1;if(on&&focus)tab.focus();});
  view.querySelectorAll('[data-clock-panel]').forEach(panel=>{panel.hidden=panel.dataset.clockPanel!==name;});
  try{localStorage.setItem('avilonx.clockTab',name);}catch{/* storage unavailable */}
 };
 clockTabs.forEach((tab,index)=>{
  tab.addEventListener('click',()=>selectClockTab(tab.dataset.clockTab));
  tab.addEventListener('keydown',event=>{
   const to={ArrowRight:index+1,ArrowLeft:index-1,Home:0,End:clockTabs.length-1}[event.key];
   if(to===undefined)return;event.preventDefault();
   selectClockTab(clockTabs[(to+clockTabs.length)%clockTabs.length].dataset.clockTab,true);
  });
 });
 try{const saved=localStorage.getItem('avilonx.clockTab');if(saved==='eclock')selectClockTab('eclock');}catch{/* storage unavailable */}
 // Pop-up after clocking: release point, release date and time, distance,
 // flying time and speed, as worked out by the server.
 const receiptDialog=view.querySelector('[data-receipt-dialog]');
 const flyingTime=seconds=>{if(seconds==null)return '—';const s=Math.round(Number(seconds)),h=Math.floor(s/3600),m=Math.floor(s%3600/60),sec=s%60;return `${h} h ${String(m).padStart(2,'0')} min ${String(sec).padStart(2,'0')} s`;};
 const showReceipt=data=>{
  if(!data||!receiptDialog)return;
  // Tell the result watcher this receipt was already shown here.
  if(data.receipt_id)window.dispatchEvent(new CustomEvent('avilonx:receipt-shown',{detail:{id:data.receipt_id}}));
  // While scanning, the radar's card shows the result instead.
  if(document.documentElement.classList.contains('radar-is-open'))return;
  const accepted=data.status==='accepted';
  receiptDialog.querySelector('[data-receipt-title]').textContent=data.check_sticker?'Clocked – Check sticker':accepted?'Pigeon clocked':'Already clocked';
  receiptDialog.querySelector('[data-receipt-subtitle]').textContent=data.check_sticker?'Saved at the time you sent the code. The club checks the sticker, then accepts it.':accepted?'Provisional until verified by the club.':'This pigeon already had a receipt; here are its details.';
  const distance=distanceKm(data.distance_m);
  const speed=data.speed_m_per_min==null?'—':`${number(data.speed_m_per_min)} m/min`;
  const rows=[['Race',data.race],...(data.club_name?[['Club',data.club_name]]:[]),['Pigeon ring',data.pigeon_ring],['Release point',data.release_location],['Release date & time',formatDateSeconds(data.release_at_utc)],['Arrival time',formatDateSeconds(data.received_at_utc)],...(data.check_sticker?[['Code sent',`${data.code||'—'} (Check sticker)`]]:[]),['Flying time',flyingTime(data.flight_seconds)],['Distance',distance],['Speed',speed]];
  receiptDialog.querySelector('[data-receipt-list]').innerHTML=rows.map(([label,value])=>`<dt>${escapeHTML(label)}</dt><dd>${escapeHTML(value??'—')}</dd>`).join('');
  const videoButton=receiptDialog.querySelector('[data-receipt-video]');videoButton.hidden=!data.receipt_id;videoButton.dataset.clockId=data.receipt_id||'';
  if(receiptDialog.open)receiptDialog.close();receiptDialog.showModal();receiptDialog.querySelector('[data-receipt-close]').focus();
 };
 receiptDialog?.querySelector('[data-receipt-close]').addEventListener('click',()=>receiptDialog.close());
 // A short video of the arrival, saved with this clocking (the club sees it on Show up).
 receiptDialog?.querySelector('[data-receipt-video]').addEventListener('click',async event=>{const button=event.currentTarget;if(await addClockVideo(button,async()=>{const clockId=Number(button.dataset.clockId);const {data:clock}=await supabase.from('clock_events').select('race_entry_id').eq('id',clockId).maybeSingle();const entry=entries.find(e=>e.id===clock?.race_entry_id);const race=races.find(r=>r.id===entry?.race_id);return {clockId,clubId:race?.club_id??identity.profile.club_id,memberId:entry?.member_id??identity.profile.member_id};})){button.hidden=true;receiptDialog.close();}});
 receiptDialog?.addEventListener('click',event=>{if(event.target===receiptDialog)receiptDialog.close();});
 view.querySelector('#member-clock-form').onsubmit=async e=>{e.preventDefault();const f=e.currentTarget;const code=f.barcode.value.trim();if(!code){f.barcode.focus();return;}if(!sixDigitCode(code)){showScanResult(f,{status:'rejected',title:'The scratch code is 6 digits',detail:'Type or scan the 6-digit code under the scratch panel of the sticker.'});f.barcode.select();return;}
  // The server finds the race (and club) where this sticker is entered.
  // A race picked in the Race dropdown limits the search to that race.
  const pickedRace=Number(f.querySelector('[data-sticker-race]')?.value||0);
  let {data,error}=await supabase.rpc('submit_member_sticker_clock',pickedRace?{p_code:code,p_race_id:pickedRace}:{p_code:code});
  // No signal: kept on this device with the scan time, sent by itself when the server answers.
  if(isOffline(error)){keepScan({kind:'sticker',value:code,raceId:pickedRace||null,user:identity.profile.id});showScanResult(f,{status:'saved',title:'Saved on this device – no signal',detail:`Sticker ${code}: the scan time is kept. It is sent by itself as soon as you are online, and marked Offline in the results.`});const raceSel=f.querySelector('[data-sticker-race]'),keepRace=raceSel?.value;const clubSel=f.querySelector('[data-sticker-club]'),keepClub=clubSel?.value;f.reset();if(clubSel)clubSel.value=keepClub;if(raceSel)raceSel.value=keepRace;return;}
  // Before sticker-auto-race.sql is installed: the one open race of the member, if there is only one.
  if(error&&(error.code==='PGRST202'||/submit_member_sticker_clock/.test(error.message||''))){if(pickedRace||eligible.length===1)({data,error}=await supabase.rpc('submit_member_clock',{p_race_id:pickedRace||eligible[0].id,p_barcode:code}));else{message('Clocking without choosing a race is not set up yet. Ask your club to run avilonx-update.sql.','error');return;}}
  if(error){showScanResult(f,{status:'rejected',title:'Not clocked',detail:error.message});return;}
  const ok=data?.status==='accepted',again=data?.status==='duplicate';
  showScanResult(f,ok||again?{status:data.status,title:ok?`Clocked in ${data.race||'the race'}${data.club_name?` (${data.club_name})`:''}`:'Already clocked',
    detail:[data.pigeon_ring&&`Ring ${data.pigeon_ring}`,data.received_at_utc&&formatDateSeconds(data.received_at_utc),ok&&'provisional until the club verifies it'].filter(Boolean).join(' · '),receipt:()=>showReceipt(data),more:scanMoreLines(data)}
    :{status:'rejected',title:'Not clocked',detail:data?.message||'This code could not be clocked.',more:scanMoreLines(data)});
  if(!ok&&!again&&data?.check_sticker?.birds?.length)checkStickerOffer(f,data.check_sticker);
  if(ok||again){const raceSel=f.querySelector('[data-sticker-race]'),keepRace=raceSel?.value;const clubSel=f.querySelector('[data-sticker-club]'),keepClub=clubSel?.value;f.reset();if(clubSel)clubSel.value=keepClub;if(raceSel)raceSel.value=keepRace;if(data.receipt_id)window.dispatchEvent(new CustomEvent('avilonx:receipt-shown',{detail:{id:data.receipt_id}}));}else f.barcode.select();};
 // Check sticker: a code that matched no sticker of yours can still be saved for one
 // of your birds, at the time you sent it. The club checks the sticker, then accepts it.
 function checkStickerOffer(f,offer){
  const box=f.querySelector('[data-scan-result] > div');if(!box)return;
  const label=b=>`${b.pigeon_ring||'Bird'} · ${b.race}${b.club_name?` (${b.club_name})`:''}`;
  box.insertAdjacentHTML('beforeend',`<div class="check-offer" data-check-offer><p>Sure the code is right? Save this clocking for one of your birds: the time you sent the code is kept and the club checks the sticker. Each bird can be saved once per race.</p>
   <button class="button check-offer-open" type="button" data-check-open>Clock anyway – Check sticker</button>
   <div class="check-offer-pick" data-check-pick hidden><label class="field"><span>Bird</span><select data-check-bird>${offer.birds.map(b=>`<option value="${b.entry_id}">${escapeHTML(label(b))}</option>`).join('')}</select></label>
   <button class="button primary" type="button" data-check-save>Save with Check sticker</button><p class="small" data-check-note>Within ${Number(offer.minutes)||15} minutes of sending the code.</p></div></div>`);
  const wrap=box.querySelector('[data-check-offer]');
  wrap.querySelector('[data-check-open]').onclick=e=>{e.currentTarget.hidden=true;wrap.querySelector('[data-check-pick]').hidden=false;wrap.querySelector('[data-check-bird]').focus();};
  wrap.querySelector('[data-check-save]').onclick=async e=>{
   const button=e.currentTarget;button.disabled=true;
   const {data,error}=await supabase.rpc('submit_member_check_sticker',{p_log_id:offer.log_id,p_entry_id:Number(wrap.querySelector('[data-check-bird]').value)});
   button.disabled=false;
   if(error||data?.status!=='accepted'){wrap.querySelector('[data-check-note]').textContent=error?.message||data?.message||'Could not save it.';wrap.querySelector('[data-check-note]').classList.add('error-text');return;}
   showScanResult(f,{status:'accepted',title:`Clocked – Check sticker in ${data.race}${data.club_name?` (${data.club_name})`:''}`,
    detail:[data.pigeon_ring&&`Ring ${data.pigeon_ring}`,data.received_at_utc&&formatDateSeconds(data.received_at_utc),`code sent ${data.code}`,'the club checks the sticker'].filter(Boolean).join(' · '),receipt:()=>showReceipt(data)});
   const raceSel=f.querySelector('[data-sticker-race]'),keepRace=raceSel?.value;const clubSel=f.querySelector('[data-sticker-club]'),keepClub=clubSel?.value;f.reset();if(clubSel)clubSel.value=keepClub;if(raceSel)raceSel.value=keepRace;
   if(data.receipt_id)window.dispatchEvent(new CustomEvent('avilonx:receipt-shown',{detail:{id:data.receipt_id}}));
  };
 }
 const stickerForm=view.querySelector('#member-clock-form');
 stickerForm.barcode.addEventListener('input',()=>{const digits=stickerForm.barcode.value.replace(/[^0-9]/g,'').slice(0,6);if(digits!==stickerForm.barcode.value)stickerForm.barcode.value=digits;showScanResult(stickerForm,{});});
 // The camera box: tap to scan; the code read is filled in, then SEND.
 const stopScanBox=bindScanBox(stickerForm,{frameOnly:true,accept:sixDigitCode,skipped:'Only the 6-digit scratch code is read. Aim the frame at it.',onCode:code=>{stickerForm.barcode.value=code;showScanResult(stickerForm,{});stickerForm.barcode.focus();}});
 // NFC clocking: phone (Web NFC) or USB reader in keyboard mode.
 // Both Race dropdowns start on the club's latest race: the latest one already
 // released, else the newest. "Any open race I'm entered in" stays in the list.
 const nowMs=Date.now(),relMs=r=>r.release_at_utc?Date.parse(r.release_at_utc):NaN;
 const latestRace=[...eligible].sort((a,b)=>{const ra=relMs(a)<=nowMs,rb=relMs(b)<=nowMs;if(ra!==rb)return rb-ra;return (relMs(b)||0)-(relMs(a)||0)||b.id-a.id;})[0];
 if(latestRace)view.querySelectorAll('[data-sticker-race],[data-nfc-race]').forEach(sel=>{sel.value=String(latestRace.id);});
 // Choosing a club (either tab) lists its races in both tabs, starting on its latest race.
 view.querySelectorAll('[data-sticker-club],[data-nfc-club]').forEach(pick=>pick.addEventListener('change',()=>{
  const club=pick.value,latest=latestOf(eligible.filter(r=>inClub(r,club)));
  view.querySelectorAll('[data-sticker-club],[data-nfc-club]').forEach(other=>{other.value=club;});
  view.querySelectorAll('[data-sticker-race],[data-nfc-race]').forEach(sel=>{sel.innerHTML=raceOptionsHtml(club);sel.value=latest?String(latest.id):'';sel.dispatchEvent(new Event('change'));});
  const note=view.querySelector('[data-open-races]');if(note)note.textContent=raceNote(club);
 }));
 const nfcRace=view.querySelector('[data-nfc-race]'),nfcStart=view.querySelector('[data-nfc-start]'),nfcInput=view.querySelector('[data-nfc-input]'),nfcStatus=view.querySelector('[data-nfc-status]'),nfcLog=view.querySelector('[data-nfc-log]');
 let stopNfc=null;const pending=new Set();
 const nfcSay=(text,kind='info')=>{nfcStatus.textContent=text;nfcStatus.className=`nfc-status notice ${kind}`;nfcStatus.hidden=!text;};
 const logNfc=(text,kind)=>{const item=document.createElement('li');item.className=`nfc-log-item ${kind}`;item.textContent=text;nfcLog.prepend(item);while(nfcLog.children.length>20)nfcLog.lastElementChild.remove();};
 // Start scanning: the full-screen radar shows each tag as it is clocked.
 // The live race display (flight time, time now, release, distance, speed if a bird lands now):
 // the chosen race, or with "Any open race" the club's latest race of mine. Distance: my entry's.
 const liveRaceOf=select=>{
  const club=view.querySelector('[data-sticker-club]')?.value||'';
  const race=races.find(r=>String(r.id)===select?.value)||latestOf(eligible.filter(r=>inClub(r,club)));
  if(!race)return null;
  const mine=entries.find(e=>e.race_id===race.id&&Number(e.distance_m)>0);
  return {...race,distance_m:mine?.distance_m??null};
 };
 const stickerLive=bindRaceLive(stickerForm,()=>liveRaceOf(view.querySelector('[data-sticker-race]')));
 const nfcPanel=view.querySelector('.nfc-clock-panel'),nfcLive=bindRaceLive(nfcPanel,()=>liveRaceOf(nfcRace));
 const radar=createRadarScan({title:'Scanning',raceLabel:()=>nfcRace.selectedOptions[0]?.textContent||'',phoneButton:nfcStart});
 view.querySelectorAll('[data-sticker-race],[data-nfc-race],[data-sticker-club]').forEach(sel=>sel.addEventListener('change',()=>{stickerLive.refresh();nfcLive.refresh();}));
 
 // Phone NFC: a bottom sheet, "Ready to Scan" while waiting, "Scan Complete" after a tag.
 const PHONE_ART=`<svg class="nfc-sheet-art" viewBox="0 0 140 140" aria-hidden="true"><circle cx="70" cy="70" r="62" fill="none" stroke="#8e8e93" stroke-width="3"/><rect x="44" y="30" width="52" height="96" rx="9" fill="none" stroke="#8e8e93" stroke-width="3"/><path d="M47 44h46" stroke="#8e8e93" stroke-width="3"/><circle cx="70" cy="37" r="1.8" fill="#8e8e93"/></svg>`;
 const DONE_ART=`<svg class="nfc-sheet-art" viewBox="0 0 140 140" aria-hidden="true"><circle cx="70" cy="70" r="62" fill="none" stroke="#0a84ff" stroke-width="3"/><path d="m46 72 16 16 32-36" fill="none" stroke="#0a84ff" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/></svg>`;
 const ERROR_ART=`<svg class="nfc-sheet-art" viewBox="0 0 140 140" aria-hidden="true"><circle cx="70" cy="70" r="62" fill="none" stroke="#ff3b30" stroke-width="3"/><path d="m50 50 40 40M90 50 50 90" stroke="#ff3b30" stroke-width="7" stroke-linecap="round"/></svg>`;
 const sheet=document.createElement('dialog');sheet.className='nfc-sheet';sheet.setAttribute('aria-labelledby','nfc-sheet-title');view.append(sheet);
 const sheetShow=(state,{title,text,detail=''}={})=>{
  sheet.dataset.state=state;
  sheet.innerHTML=`<div class="nfc-sheet-grip" aria-hidden="true"></div><h2 id="nfc-sheet-title">${escapeHTML(title)}</h2>${state==='ready'?PHONE_ART:state==='done'?DONE_ART:ERROR_ART}<p class="nfc-sheet-text">${escapeHTML(text)}</p>${detail?`<p class="nfc-sheet-detail">${escapeHTML(detail)}</p>`:''}
   <div class="nfc-sheet-actions">${state==='ready'?'<button class="nfc-sheet-button" type="button" data-sheet-cancel>Cancel</button>':'<button class="nfc-sheet-button is-main" type="button" data-sheet-next>Scan next</button><button class="nfc-sheet-button" type="button" data-sheet-done>Done</button>'}</div>`;
  sheet.querySelector('[data-sheet-cancel]')?.addEventListener('click',()=>{sheet.close();endNfc();});
  sheet.querySelector('[data-sheet-done]')?.addEventListener('click',()=>{sheet.close();endNfc();});
  sheet.querySelector('[data-sheet-next]')?.addEventListener('click',()=>sheetShow('ready',READY));
  if(!sheet.open)sheet.showModal();
 };
 const READY={title:'Ready to Scan',get text(){return phoneNfcSupported()?'Hold your phone near the pigeon\'s tag.':isIos()?'Hold your iPhone near the pigeon\'s tag, then tap the notification.':'Tap the pigeon\'s tag on your USB NFC reader.';}};
 sheet.addEventListener('cancel',event=>{event.preventDefault();sheet.close();endNfc();});
 const clockTag=async uid=>{
  if(pending.has(uid))return;pending.add(uid);nfcSay(`Sending tag ${formatNfcUid(uid)}…`);
  try{
   const {data,error}=await supabase.rpc('submit_member_nfc_clock',{p_tag:uid,p_race_id:nfcRace.value?Number(nfcRace.value):null});
   if(isOffline(error)){
    keepScan({kind:'nfc',value:uid,raceId:nfcRace.value?Number(nfcRace.value):null,user:identity.profile.id});
    const text='No signal: the scan time is kept and it is sent by itself when you are online.';
    nfcSay(`Tag ${formatNfcUid(uid)} saved on this device. ${text}`,'info');if(sheet.open)sheetShow('done',{title:'Saved offline',text,detail:`Tag ${formatNfcUid(uid)}`});
    logNfc(`${formatNfcUid(uid)} · Saved offline, waiting to send`,'info');radar.report({kind:'info',ring:formatNfcUid(uid),detail:'Saved offline, waiting to send'});navigator.vibrate?.(120);return;
   }
   // Refused: an error from an older database, or { status: 'rejected', message } (nfc-log.sql).
   const refused=error?(error.code==='PGRST202'?'NFC clocking is not set up yet. Ask your club to run nfc-tags.sql.':error.message):data?.status==='accepted'||data?.status==='duplicate'?'':(data?.message||'This tag could not be clocked.');
   if(refused){const text=refused;nfcSay(text,'error');if(sheet.open)sheetShow('error',{title:'Not clocked',text,detail:`Tag ${formatNfcUid(uid)}`});logNfc(`${formatNfcUid(uid)} · ${text}`,'error');if(radar.isOpen())radar.report({kind:'error',ring:formatNfcUid(uid),detail:text});else navigator.vibrate?.([80,60,80]);return;}
   radar.report({kind:data.status==='accepted'?'success':'info',ring:data.pigeon_ring||formatNfcUid(uid),detail:data.message||'',time:data.received_at_utc||null});
   const time=data.received_at_utc?` Received ${formatDateSeconds(data.received_at_utc)}.`:'';
   nfcSay(`${data.message}${time}`,data.status==='accepted'?'success':'info');
   if(sheet.open)sheetShow('done',{title:data.status==='accepted'?'Scan Complete':'Already clocked',text:`${data.pigeon_ring||formatNfcUid(uid)} ${data.status==='accepted'?'clocked':'already has a receipt'}`,detail:data.received_at_utc?`${formatDateSeconds(data.received_at_utc)} · ${data.race||''}`:(data.message||'')});else showReceipt(data);logNfc(`${data.pigeon_ring} · ${data.status==='accepted'?'Clocked':'Already clocked'}${data.received_at_utc?` at ${formatDateSeconds(data.received_at_utc)}`:''}`,data.status==='accepted'?'success':'info');navigator.vibrate?.(120);
  }catch(error){const text=error.message||'Could not send the clocking. Check your internet connection and tap again.';nfcSay(text,'error');if(sheet.open)sheetShow('error',{title:'Not clocked',text});radar.report({kind:'error',ring:formatNfcUid(uid),detail:text});}
  finally{pending.delete(uid);}
 };
 nfcInput.addEventListener('keydown',event=>{if(event.key!=='Enter')return;event.preventDefault();const uid=readerUid(nfcInput.value);nfcInput.value='';if(uid)clockTag(uid);else if(uid===null)nfcSay(NFC_HELP,'error');});
 const endNfc=(text='Phone NFC stopped.')=>{if(sheet.open)sheet.close();stopNfc?.();stopNfc=null;if(nfcStart){nfcStart.textContent='Start phone NFC';nfcStart.setAttribute('aria-pressed','false');}if(text)nfcSay(text);};
 if(nfcStart)nfcStart.onclick=async()=>{
  if(stopNfc){endNfc();return;}
  nfcStart.disabled=true;
  try{stopNfc=await startPhoneNfc(clockTag,error=>{nfcSay(error.message,'error');if(sheet.open)sheetShow('error',{title:'Could not read the tag',text:error.message});});nfcStart.textContent='Stop phone NFC';nfcStart.setAttribute('aria-pressed','true');nfcSay('Ready. Hold a tag against the back of the phone.');sheetShow('ready',READY);}
  catch(error){nfcSay(error.message,'error');}
  finally{nfcStart.disabled=false;}
 };
 // Start scanning: the "Ready to Scan" sheet. Phones with NFC read the tag
 // themselves; on a computer the USB reader's taps are picked up on the page.
 view.querySelector('[data-radar-open]').onclick=async()=>{
  sheetShow('ready',READY);
  if(phoneNfcSupported()&&!stopNfc){
   try{stopNfc=await startPhoneNfc(clockTag,error=>{nfcSay(error.message,'error');if(sheet.open)sheetShow('error',{title:'Could not read the tag',text:error.message});});nfcSay('Ready. Hold a tag against the back of the phone.');}
   catch(error){sheetShow('error',{title:'NFC is not ready',text:error.message});}
  }
 };
 const onNfcHidden=()=>{if(document.hidden&&stopNfc)endNfc('Phone NFC paused while the app was in the background. Press Start again.');};
 document.addEventListener('visibilitychange',onNfcHidden);
 // On a laptop or desktop, also take taps from the AvilonX ACR122U helper
 // (it sends tags to the page instead of typing them). Phones and Macs skip it.
 const desktopHelper=()=>!/Android|iPhone|iPad|iPod|Macintosh/i.test(navigator.userAgent);
 const stopReaderKeys=listenForReaderKeys(uid=>clockTag(uid),{helper:desktopHelper,onBurst:state=>radar.readerState(state)});
 // Opened from the link written on a tag (iPhone): clock that tag straight away,
 // then drop the tag from the address so a refresh does not send it again.
 const linkParams=new URLSearchParams(location.search);
 if(linkParams.has('nfc')){
  const linkUid=normalizeNfcUid(linkParams.get('nfc'));
  linkParams.delete('nfc');history.replaceState(history.state,'',location.pathname+(linkParams.toString()?`?${linkParams}`:'')+location.hash);
  view.querySelector('.nfc-clock-panel')?.scrollIntoView({block:'start'});
  if(linkUid)clockTag(linkUid);else nfcSay('This tag link is not valid. Ask your club to rewrite the tag.','error');
 }
 // Scans kept with no signal: waiting to send (Send now), and the ones sent lately.
 const queueBox=document.createElement('section');queueBox.className='card offline-queue';queueBox.dataset.offlineQueue='';queueBox.hidden=true;
 view.querySelector('[data-clock-tabs]')?.after(queueBox);
 const showQueue=()=>{
  const me=identity.profile.id,waiting=pendingScans(me),sent=sentScans(me).slice(0,5);
  queueBox.hidden=!waiting.length&&!sent.length;if(queueBox.hidden)return;
  const cls=x=>x.status==='accepted'?'is-ok':x.status==='duplicate'?'is-info':'is-bad';
  queueBox.innerHTML=`<h3>${waiting.length?`Waiting to send (${waiting.length})`:'Sent from this device'}</h3>
   ${waiting.length?`<p class="muted">Scanned with no signal. The scan time is kept and each one is sent by itself as soon as you are online. Stay signed in.</p><ul class="offline-queue-list">${waiting.map(x=>`<li>${escapeHTML(x.kind==='nfc'?`Tag ${formatNfcUid(x.value)}`:`Sticker ${x.value}`)} · scanned ${escapeHTML(formatDateSeconds(x.scanned_at))}</li>`).join('')}</ul><button class="button secondary" type="button" data-offline-send>Send now</button>`:''}
   ${sent.length?`<h4>Sent lately</h4><ul class="offline-queue-list">${sent.map(x=>`<li class="${cls(x)}">${escapeHTML(describeScan(x))}</li>`).join('')}</ul>`:''}`;
  queueBox.querySelector('[data-offline-send]')?.addEventListener('click',async e=>{const b=e.currentTarget;b.disabled=true;b.textContent='Sending…';await sendKeptScans(identity.profile.id);if(!pendingScans(identity.profile.id).length)message('Every saved scan was sent.','success');else message('Still no signal. They are sent by themselves when you are online.','error');showQueue();});
 };
 const onQueue=()=>showQueue();window.addEventListener('avilonx:offline-queue',onQueue);showQueue();
 setPageCleanup(()=>{window.removeEventListener('avilonx:offline-queue',onQueue);stickerLive.stop();nfcLive.stop();radar.destroy();document.removeEventListener('visibilitychange',onNfcHidden);stopReaderKeys();stopScanBox();endNfc('');setPageCleanup(()=>{});});
}
