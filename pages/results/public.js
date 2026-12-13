import { supabase, escapeHTML, formatDate, number, tableRows, distanceKm, formatDateSeconds, raceSummaryHtml } from '../../assets/js/shared.js';
import { formatNfcUid } from '../../assets/js/nfc.js';
import { resultCardsHtml, cardStatus, CHECK_STICKER_TAG, OFFLINE_TAG } from '../../assets/js/result-cards.js';
import { resultFiltersHtml, readResultFilters, filterArgs } from '../../assets/js/result-filters.js';

const ic = d => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${d}</svg>`;
const USERS_ICON = ic('<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c.7-3.6 3.2-5.5 6.5-5.5s5.8 1.9 6.5 5.5M16 4.8a3.5 3.5 0 0 1 0 6.4M18.5 14.8c1.6.7 2.6 2.4 3 5.2"/>');
const CALENDAR_ICON = ic('<rect x="4" y="5" width="16" height="15" rx="2"/><path d="M4 10h16M9 3v4M15 3v4"/>');
const SEARCH_ICON = ic('<circle cx="11" cy="11" r="6.5"/><path d="m16 16 4.5 4.5"/>');
const CLOCK_ICON = ic('<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>');
const SORT_ICON = ic('<path d="M7 4v16M3.5 16.5 7 20l3.5-3.5M17 20V4M13.5 7.5 17 4l3.5 3.5"/>');
// The Sort list: the same sorts as the column headings.
const SORTS = [['speed_m_per_min', -1, 'Speed (fastest)'], ['rank', 1, 'Rank'], ['arrival_at_utc', 1, 'Arrival (earliest)'], ['arrival_at_utc', -1, 'Arrival (latest)'], ['race_name', 1, 'Race (A–Z)'], ['loft_name', 1, 'Loft (A–Z)'], ['distance_m', -1, 'Distance (longest)']];
const FLAG_ICON = ic('<path d="M5 21V4h13l-2.5 4.5L18 13H5"/><path d="M9 4v9M13 4v9M5 8.5h13"/>');
// Races to show as a dropdown (phones too): all races, or one.
function racePickHtml(names, offRaces) {
  if (names.length < 2) return '';
  const shown = names.filter(n => !offRaces.has(n));
  const value = shown.length === names.length ? '' : shown.length === 1 ? shown[0] : '__some';
  const opt = (v, text) => `<option value="${escapeHTML(v)}"${v === value ? ' selected' : ''}>${escapeHTML(text)}</option>`;
  return `<label class="race-pick" data-race-pick><span>${FLAG_ICON}Races to show</span><select name="race_pick">${opt('', `All races (${names.length})`)}${names.map(n => opt(n, n)).join('')}${value === '__some' ? opt('__some', `${shown.length} of ${names.length} races`) : ''}</select></label>`;
}
const showLabel = text => `${SEARCH_ICON}<span>${text}</span>`;

function publicResultsMarkup() {
 return `<div class="public-results-content"><form class="form-grid public-results-filter" data-public-results-form><label class="field public-race-field"><span>${FLAG_ICON}Race</span><select name="race_id" data-public-race required><option value="">Loading races…</option></select></label><input type="hidden" name="club_id"><input type="hidden" name="race_date"><button class="visually-hidden" type="submit" tabindex="-1">Show results</button></form><div class="result-filters-box" data-public-result-filters></div><div class="race-checks-box" data-public-race-checks></div><div class="notice error public-results-error" data-public-results-error role="alert" hidden><span data-error-text></span><button class="text-button" type="button" data-retry-clubs>Try again</button></div><div class="public-results-toolbar" data-public-results-toolbar hidden><label class="result-search">${SEARCH_ICON}<input type="search" data-result-search placeholder="Search loft or ring…" aria-label="Search loft or ring" autocomplete="off"></label><div class="public-results-countrow"><span data-public-results-count></span><label class="public-results-sort">${SORT_ICON}<span class="visually-hidden">Sort</span><select data-public-results-sort aria-label="Sort results"></select></label></div></div><div class="race-summaries" data-public-race-summaries hidden></div><div data-public-results-table><div class="public-results-empty"><svg class="results-podium" viewBox="0 0 120 90" fill="none" aria-hidden="true"><path d="M60 6v8M44 14l4 5M76 14l-4 5M36 26h7M77 26h7" stroke="#8aa0b6" stroke-width="2.4" stroke-linecap="round"/><path d="m60 18 3.6 7.4 8.1 1.2-5.9 5.7 1.4 8.1L60 36.6l-7.2 3.8 1.4-8.1-5.9-5.7 8.1-1.2z" stroke="#f05a00" stroke-width="2.6" stroke-linejoin="round"/><path d="M47 48h26v30H47zM21 60h26v18H21zM73 60h26v18H73z" stroke="#00345f" stroke-width="3" stroke-linejoin="round"/><ellipse cx="60" cy="82" rx="46" ry="4" fill="#e3eaf1"/></svg><p>Choose a race to view its results.</p></div></div><dialog class="clock-history-dialog" data-clock-history-dialog aria-label="Clock history"><button class="clock-history-close" type="button" data-close-clock-history aria-label="Close">×</button><section class="clock-history" data-public-clock-history></section></dialog></div>`;
}
// options.clubId / options.date: open on that club and day, already shown (member's Results).
async function mountPublicResults(panel,options={}) {
 panel.innerHTML=publicResultsMarkup();
 const form=panel.querySelector('[data-public-results-form]'),clubSelect=form.elements.club_id,raceSelect=form.elements.race_id,errorBox=panel.querySelector('[data-public-results-error]'),errorText=panel.querySelector('[data-error-text]'),retryButton=panel.querySelector('[data-retry-clubs]'),toolbar=panel.querySelector('[data-public-results-toolbar]'),count=panel.querySelector('[data-public-results-count]'),table=panel.querySelector('[data-public-results-table]');
 let rows=[],refused=[];
 const setError=text=>{errorText.textContent=text;errorBox.hidden=!text;};
 // Sorting: click a column heading (again to reverse). Default: fastest first,
 // disqualified last, each race together.
 let sortKey='speed_m_per_min',sortDir=-1;
 const STATUS_ORDER=r=>r.disqualified?2:r.race_status==='closed'?1:0;
 const VERIFY_ORDER=r=>r.verification==='verified'?0:r.disqualified?2:1;
 const sortValue=(r,key)=>key==='race_status'?STATUS_ORDER(r):key==='verification'?VERIFY_ORDER(r):r[key];
 const compare=(a,b,key)=>{
  const av=sortValue(a,key),bv=sortValue(b,key);
  if(av==null||av===''){return bv==null||bv===''?0:1;} if(bv==null||bv==='')return -1;   // empty always last
  const n=typeof av==='number'||(!Number.isNaN(Number(av))&&!Number.isNaN(Number(bv))&&key!=='pigeon_ring'&&key!=='barcode'&&key!=='loft_name'&&key!=='race_name'&&key!=='arrival_at_utc');
  return (n?Number(av)-Number(bv):String(av).localeCompare(String(bv),undefined,{numeric:true,sensitivity:'base'}))*sortDir;
 };
 let offRaces=new Set(),summaryNames=[],shownDay='',focusRace='';
 const draw=()=>{
  // Several races that day: only the races ticked show.
  const checksBox=panel.querySelector('[data-public-race-checks]');
  // Every race of the day: those with a header (summaries) and those with results.
  const names=[...new Set([...summaryNames,...rows.map(r=>r.race_name)])];
  checksBox.innerHTML=focusRace?'':racePickHtml(names,offRaces);
  // Every screen size: one dropdown (all races, or one).
  const pick=checksBox.querySelector('[data-race-pick] select');
  if(pick)pick.onchange=()=>{if(pick.value==='__some')return;offRaces=new Set(pick.value?names.filter(n=>n!==pick.value):[]);draw();};
  // The race headers above the table: only the races ticked.
  panel.querySelectorAll('[data-race-summary]').forEach(h=>{h.hidden=offRaces.has(h.dataset.raceSummary);});
  const allRows=rows;rows=allRows.filter(r=>!offRaces.has(r.race_name));
  try{
  const manyRaces=new Set(rows.map(r=>r.race_name)).size>1;
  const byDefault=(a,b)=>{if(Boolean(a.disqualified)!==Boolean(b.disqualified))return a.disqualified?1:-1;const av=a.speed_m_per_min,bv=b.speed_m_per_min;if(av==null&&bv!=null)return 1;if(av!=null&&bv==null)return -1;return (Number(bv)||0)-(Number(av)||0);};
  const sorted=rows.slice().sort((a,b)=>{
   if(sortKey!=='race_name'){const byRace=String(a.race_name||'').localeCompare(String(b.race_name||''));if(byRace)return byRace;}
   // Speed and rank: disqualified birds stay last whichever way.
   if((sortKey==='speed_m_per_min'||sortKey==='rank')&&Boolean(a.disqualified)!==Boolean(b.disqualified))return a.disqualified?1:-1;
   return compare(a,b,sortKey)||byDefault(a,b);
  });
  // Phones: the search box keeps the birds whose loft or ring has the text.
  const term=(panel.querySelector('[data-result-search]')?.value||'').trim().toLowerCase();
  const shown=term?sorted.filter(r=>`${r.loft_name||''} ${r.pigeon_ring||''}`.toLowerCase().includes(term)):sorted;
  count.textContent=`${shown.length} result${shown.length===1?'':'s'}`;
  // The race header above names the race: a Race column only when the date has more than one race.
  const columns=[{key:'rank',label:'Rank',render:r=>r.rank?`<strong class="public-rank rank-${Math.min(Number(r.rank),4)}">${escapeHTML(String(r.rank))}</strong>`:'—'},...(manyRaces?[{key:'race_name',label:'Race'}]:[]),{key:'loft_name',label:'Loft'},{key:'distance_m',label:'Distance',render:r=>distanceKm(r.distance_m)},{key:'pigeon_ring',label:'Pigeon ring',render:r=>escapeHTML(r.pigeon_ring||'—')+(r.check_sticker?` ${CHECK_STICKER_TAG}`:'')+(r.offline?` ${OFFLINE_TAG}`:'')},{key:'barcode',label:'Code',render:r=>escapeHTML(r.barcode||'—')},{key:'arrival_at_utc',label:'Arrival · PH',render:r=>escapeHTML(formatDateSeconds(r.arrival_at_utc))},{key:'flight_seconds',label:'Flight',render:r=>escapeHTML(formatFlight(r.flight_seconds))},{key:'speed_m_per_min',label:'Speed · m/min',render:r=>r.speed_m_per_min==null?'—':number(r.speed_m_per_min)},{key:'race_status',label:'Status',render:r=>r.disqualified?'<span class="tag rejected" title="Disqualified: not brought to the club for Show up before the race closed">DQ</span>':r.race_status==='closed'?'<span class="tag closed">Closed · final</span>':'<span class="tag">Open</span>'},{key:'verification',label:'Verified',render:r=>r.verification==='verified'?'<span class="tag verified">✓ Verified</span>':r.disqualified?'<span class="tag pending">Not verified</span>':r.show_up_required===false?'<span class="tag">No show up</span>':'<span class="tag pending">Provisional</span>'}];
  // The Sort list shows the sort in use (a heading's sort not in the list is added for now).
  const sortSelect=panel.querySelector('[data-public-results-sort]'),current=`${sortKey}:${sortDir}`;
  const sortOptions=SORTS.map(([k,d,l])=>[`${k}:${d}`,l]);
  if(!sortOptions.some(([v])=>v===current)){const col=columns.find(c=>c.key===sortKey);sortOptions.unshift([current,`${col?.label||sortKey} (${sortDir>0?'↑':'↓'})`]);}
  sortSelect.innerHTML=sortOptions.map(([v,l])=>`<option value="${escapeHTML(v)}"${v===current?' selected':''}>Sort: ${escapeHTML(l)}</option>`).join('');
  sortSelect.onchange=()=>{const [k,d]=sortSelect.value.split(':');sortKey=k;sortDir=Number(d)||1;draw();};
  const search=panel.querySelector('[data-result-search]');if(search&&!search.oninput)search.oninput=()=>draw();
  // Laptops: the table. Phones (up to 720px): compact cards instead (assets/js/result-cards.js).
  const empty=term?'No bird matches that search.':'No results yet for this race.';
  table.classList.add('has-result-cards');
  table.innerHTML=scrollX(tableRows(shown,columns,empty,false))+resultCardsHtml(shown.map(r=>({
   rank:r.disqualified?'DQ':r.rank||null,title:r.loft_name,ring:r.pigeon_ring,
   status:cardStatus({clocked:r.speed_m_per_min!=null||Boolean(r.arrival_at_utc),verification:r.verification,disqualified:r.disqualified,checkSticker:r.check_sticker}),
   speed:r.speed_m_per_min,distance_m:r.distance_m,arrival:r.arrival_at_utc,
   extras:[manyRaces?r.race_name:null,r.category,r.pooling?'Pooling':null]})),empty);
  // Headings become sort buttons.
  table.querySelectorAll('thead th').forEach((th,i)=>{
   const col=columns[i];if(!col)return;
   const active=col.key===sortKey;
   th.setAttribute('aria-sort',active?(sortDir>0?'ascending':'descending'):'none');
   th.innerHTML=`<button type="button" class="th-sort${active?' is-active':''}" data-sort-key="${col.key}">${escapeHTML(col.label)}<span class="th-sort-arrow" aria-hidden="true">${active?(sortDir>0?'↑':'↓'):'↕'}</span></button>`;
  });
  table.querySelectorAll('[data-sort-key]').forEach(button=>button.onclick=()=>{
   const key=button.dataset.sortKey;
   // First click: the natural way (fastest, newest, longest first for numbers and times; A to Z for names).
   if(key===sortKey)sortDir=-sortDir;else{sortKey=key;sortDir=['speed_m_per_min','distance_m'].includes(key)?-1:1;}
   draw();table.querySelector(`[data-sort-key="${key}"]`)?.focus();
  });
  }finally{rows=allRows;}
 };
 // The latest races of every club, newest first. Same name on the same day in two clubs: the club is added.
 let races=[];
 const dayText=d=>{const t=new Date(`${d}T00:00:00Z`);return Number.isNaN(t.getTime())?d:t.toLocaleDateString('en-US',{timeZone:'UTC',month:'short',day:'numeric',year:'numeric'});};
 const loadRaces=async()=>{
  retryButton.disabled=true;setError('');raceSelect.disabled=true;raceSelect.innerHTML='<option value="">Loading races…</option>';
  const {data,error}=await supabase.rpc('public_latest_races');
  retryButton.disabled=false;
  if(error){raceSelect.innerHTML='<option value="">Races unavailable</option>';setError('Could not load the races. Check your connection and try again.');console.error('Could not load public races:',error);return;}
  races=data||[];
  const same=new Map();races.forEach(r=>{const k=`${r.race_name}|${r.race_date}`;same.set(k,(same.get(k)||0)+1);});
  raceSelect.innerHTML=races.length?'':'<option value="">No races yet</option>';
  races.forEach(r=>{const o=document.createElement('option');o.value=r.race_id;o.textContent=`${r.race_name}${same.get(`${r.race_name}|${r.race_date}`)>1?` · ${r.club_name}`:''} · ${dayText(r.race_date)}`;raceSelect.append(o);});
  raceSelect.disabled=!races.length;
 };
 // Show one race: its club and day load, and only that race shows.
 const showRace=id=>{const r=races.find(x=>String(x.race_id)===String(id));if(!r)return false;raceSelect.value=String(r.race_id);focusRace=r.race_name;clubSelect.value=r.club_id;form.elements.race_date.value=r.race_date;shownDay='';form.requestSubmit();return true;};
 raceSelect.addEventListener('change',()=>showRace(raceSelect.value));
 retryButton.onclick=async()=>{await loadRaces();if(races.length&&!raceSelect.dataset.shown)showRace(races[0].race_id);};
 // Clock history opens in a pop-up.
 const historyDialog=panel.querySelector('[data-clock-history-dialog]');
 // Each race card has a Clock history link: the pop-up shows that race only. (Inside the card's
 // summary, so preventDefault keeps the card from opening or closing.)
 panel.querySelector('[data-public-race-summaries]').addEventListener('click',event=>{
  const link=event.target.closest('[data-race-history]');if(!link)return;
  event.preventDefault();event.stopPropagation();const name=link.dataset.raceHistory;
  drawClockHistory(panel.querySelector('[data-public-clock-history]'),rows.filter(r=>r.race_name===name),refused.filter(r=>r.race_name===name));
  historyDialog.showModal();
 });
 panel.querySelector('[data-close-clock-history]').onclick=()=>historyDialog.close();
 historyDialog.addEventListener('click',event=>{if(event.target===historyDialog)historyDialog.close();});
 form.onsubmit=async event=>{
  event.preventDefault();const ticket=++submits;setError('');rows=[];toolbar.hidden=true;table.innerHTML='<p class="public-results-empty">Loading results…</p>';
  const args={p_club_id:Number(clubSelect.value),p_race_date:form.elements.race_date.value};
  // Another club or day: all its races show again (a race picked before was for that day).
  const dayKey=`${args.p_club_id}|${args.p_race_date}`;if(dayKey!==shownDay){shownDay=dayKey;offRaces=new Set();}raceSelect.dataset.shown='1';
  // Category, race type, pooling and remark: the ranks start again at 1 within the filter.
  const filterBox=panel.querySelector('[data-public-result-filters]'),chosen=readResultFilters(filterBox);
  const choices=await Promise.resolve(supabase.rpc('public_result_filters',args)).then(r=>r.error?null:r.data).catch(()=>null);
  filterBox.innerHTML=choices?resultFiltersHtml(choices,chosen):'';
  filterBox.querySelectorAll('[data-result-filter]').forEach(s=>s.onchange=()=>form.requestSubmit());
  const [{data,error},summaries,refusedResult]=await Promise.all([supabase.rpc('public_race_results',{...args,...filterArgs(readResultFilters(filterBox))}),Promise.resolve(supabase.rpc('public_race_summaries',args)).catch(()=>({data:null})),Promise.resolve(supabase.rpc('public_refused_clocks',args)).catch(()=>({data:null}))]);
  // Clock-ins not accepted (public-refused-clocks.sql); without it the history shows accepted ones only.
  if(ticket!==submits)return;   // a newer search is loading; its results win
  refused=refusedResult?.error?[]:(refusedResult?.data||[]);
  // Race headers need public_race_summaries (entry-remarks.sql); without it the results still show.
  const summaryBox=panel.querySelector('[data-public-race-summaries]'),dayRaces=error?[]:(summaries?.data||[]);
  summaryNames=dayRaces.map(race=>race.race_name);if(focusRace)offRaces=new Set([...new Set([...summaryNames,...(data||[]).map(r=>r.race_name)])].filter(n=>n!==focusRace));summaryBox.innerHTML=dayRaces.map(race=>`<div data-race-summary="${escapeHTML(race.race_name)}"${offRaces.has(race.race_name)?' hidden':''}>`+raceSummaryHtml({lineExtra:`<span class="race-summary-sep"> · </span><a class="race-history-link" href="#clock-history" data-race-history="${escapeHTML(race.race_name)}">${CLOCK_ICON}Clock history</a>`,name:race.race_name,lap:race.lap,location:race.release_location,latitude:race.release_latitude,longitude:race.release_longitude,release_at_utc:race.release_at_utc,status:race.race_status,entered:race.birds_entered,clocked:race.birds_clocked})+'</div>').join('');summaryBox.hidden=!dayRaces.length;
  if(error){setError('Could not load these results. Check your connection and try again.');table.innerHTML='';toolbar.hidden=true;console.error('Could not load public race results:',error);return;}
  rows=(data||[]).map(row=>({...row,speed_m_per_min:row.speed_m_per_min==null?null:Number(row.speed_m_per_min)}));sortKey='speed_m_per_min';sortDir=-1;toolbar.hidden=false;draw();
 };
 let submits=0;
 await loadRaces();
 // A link with ?results=<club id>&date=<YYYY-MM-DD> (the QR on the basketing sheet) opens that club's race of that day.
 const params=new URLSearchParams(location.search),club=params.get('results'),date=params.get('date');
 if(club&&/^\d+$/.test(club)&&/^\d{4}-\d{2}-\d{2}$/.test(date||'')){
  const hit=races.find(r=>String(r.club_id)===club&&r.race_date===date);
  if(hit)showRace(hit.race_id);else{focusRace='';raceSelect.value='';clubSelect.value=club;form.elements.race_date.value=date;form.requestSubmit();}
  return;
 }
 // Opens on the latest race (a member: the latest race of their club).
 const mine=options.clubId?races.find(r=>String(r.club_id)===String(options.clubId)):null;
 if(mine||races[0])showRace((mine||races[0]).race_id);
}
// Phones only (CSS swaps them for the table): one compact card per bird.
// Clock history: every clock-in of each race, in the order they came in.
function drawClockHistory(box,rows,refused=[]) {
 if(!box)return;
 if(!rows.length&&!refused.length){box.innerHTML='';return;}
 const at=value=>new Date(`${String(value).replace(' ','T')}${/[zZ]|[+-]\d\d:?\d\d$/.test(String(value))?'':'Z'}`);
 const time=value=>{const d=at(value);return Number.isNaN(d.getTime())?'—':d.toLocaleTimeString('en-PH',{timeZone:'Asia/Manila',hour:'numeric',minute:'2-digit',second:'2-digit'});};
 const day=value=>{const d=at(value);return Number.isNaN(d.getTime())?'':d.toLocaleDateString('en-PH',{timeZone:'Asia/Manila',month:'short',day:'numeric',year:'numeric'});};
 const pill=r=>r.disqualified?'<span class="pc-pill is-dq">DQ</span>':r.check_sticker?'<span class="pc-pill is-check">⚠ Check sticker</span>':r.verification==='verified'?'<span class="pc-pill is-ok">✓ Verified</span>':r.show_up_required===false?'':'<span class="pc-pill">Provisional</span>';
 // A code or tag that was not accepted: its time stamp, the loft, what was sent and why.
 const sent=r=>r.method==='nfc'&&/^[0-9A-F]+$/.test(r.code||'')?`Tag ${formatNfcUid(r.code)}`:`Code ${r.code||'—'}`;
 const how=r=>({telegram:' · Telegram',messenger:' · Messenger',nfc:' · NFC'})[r.method]||'';
 const refusedItem=r=>`<li class="is-refused"><span class="ch-n" aria-hidden="true"><svg viewBox="0 0 24 24" width="13" height="13" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round"><path d="M6 6l12 12M18 6L6 18"/></svg></span><span class="ch-time"><strong>${escapeHTML(time(r.attempt_at))}</strong><small>${escapeHTML(day(r.attempt_at))}</small></span><span class="ch-who"><strong>${escapeHTML(String(r.loft_name||'—').toUpperCase())}</strong><small class="ch-code">${escapeHTML(sent(r))}${escapeHTML(how(r))}</small>${r.reason?`<small class="ch-reason">${escapeHTML(r.reason)}</small>`:''}</span><span class="pc-pill is-dq">Not accepted</span></li>`;
 const acceptedItem=(r,n)=>`<li class="${r.disqualified?'is-dq':''}"><span class="ch-n">${n}</span><span class="ch-time"><strong>${escapeHTML(time(r.arrival_at_utc))}</strong><small>${escapeHTML(day(r.arrival_at_utc))}</small></span><span class="ch-who"><strong>${escapeHTML(String(r.loft_name||'—').toUpperCase())}</strong><small>${escapeHTML(r.pigeon_ring||'—')}</small></span>${pill(r)}</li>`;
 const races=[...new Set([...rows.map(r=>r.race_name||''),...refused.filter(r=>r.race_name).map(r=>r.race_name)])].sort((a,b)=>a.localeCompare(b));
 const loose=refused.filter(r=>!r.race_name||!races.includes(r.race_name));
 box.innerHTML=`<div class="clock-history-head"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/></svg><div><h3>Clock history</h3><p>Who clocked in, in the order they came in, and the codes not accepted</p></div></div>${races.map(name=>{
  // Accepted clock-ins (numbered) and refused ones, in time order.
  const items=[...rows.filter(r=>(r.race_name||'')===name&&r.arrival_at_utc).map(r=>({t:at(r.arrival_at_utc).getTime(),ok:r})),...refused.filter(r=>r.race_name===name).map(r=>({t:at(r.attempt_at).getTime(),no:r}))].sort((a,b)=>a.t-b.t);
  const accepted=items.filter(i=>i.ok).length,notAccepted=items.length-accepted;let n=0;
  return `<details class="clock-history-race" open><summary><span>${escapeHTML(name||'Race')}</span><span class="ch-counts"><span class="count-pill">${accepted} clock-in${accepted===1?'':'s'}</span>${notAccepted?`<span class="count-pill is-refused">${notAccepted} not accepted</span>`:''}</span></summary><ol class="clock-history-list">${items.map(i=>i.ok?acceptedItem(i.ok,++n):refusedItem(i.no)).join('')}</ol></details>`;
 }).join('')}${loose.length?`<details class="clock-history-race is-refused" open><summary><span>Not accepted</span><span class="count-pill is-refused">${loose.length}</span></summary><p class="small ch-note">Codes that did not match a pigeon in this club's races.</p><ol class="clock-history-list">${loose.map(refusedItem).join('')}</ol></details>`:''}`;
}
function formatFlight(seconds) {
 if(seconds==null||!Number.isFinite(Number(seconds))||Number(seconds)<0)return '—';
 const total=Math.round(Number(seconds)),hours=Math.floor(total/3600),minutes=Math.floor((total%3600)/60),remainder=total%60;
 return `${String(hours).padStart(2,'0')}:${String(minutes).padStart(2,'0')}:${String(remainder).padStart(2,'0')}`;
}
export { mountPublicResults };

// Results tables keep their columns on phones and scroll left to right (app.css .scroll-x).
export const scrollX = html => html.replace('<div class="table-scroll"', '<div class="table-scroll scroll-x"');
