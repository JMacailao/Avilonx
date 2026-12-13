import { scrollX } from '../../results/public.js';
import { loadRaceData, olderRacesNote, bindOlderRaces } from '../../../assets/js/recent-races.js';
import { resultFiltersHtml, readResultFilters, entryMatches, choicesFromEntries, raceChecksHtml, uncheckedRaces } from '../../../assets/js/result-filters.js';
import { mountSeason } from '../../../assets/js/season.js';
import { supabase, escapeHTML, formatDate, stateTag, number, tableRows, ringLabel, distanceKm, formatDateSeconds, raceSummaryHtml } from '../../../assets/js/shared.js';
import { resultCardsHtml, cardStatus, entryExtras, CHECK_STICKER_TAG, OFFLINE_TAG } from '../../../assets/js/result-cards.js';
import { showUpState } from '../showup/page.js';
import { raceRows, exportRaceToExcel } from '../../../assets/js/race-export.js';
import { message } from '../../../assets/js/shared.js';
import { reviewIssues, reviewHtml } from './review.js';

export async function render(view) {
 const season=document.createElement('section');season.className='panel';season.dataset.season='';season.hidden=true;
 // Recent races only (the last 60 days), unless "Show older races" was chosen.
 const {races,allRaces,entries,clocks,members}=await loadRaceData();
 // Birds saved with Check sticker that the club has not checked yet (tagged).
 let waitingChecks=new Set();try{const {data}=await supabase.from('sticker_checks').select('race_entry_id').eq('status','waiting');waitingChecks=new Set((data||[]).map(x=>x.race_entry_id));}catch{/* check-sticker not set up */}
 const rows=entries.map(e=>{const clock=clocks.find(x=>x.race_entry_id===e.id),race=races.find(x=>x.id===e.race_id),member=members.find(x=>x.id===e.member_id);const seconds=clock&&race?(new Date(clock.received_at_utc+'Z')-new Date(race.release_at_utc+'Z'))/1000:null;return {...e,clock,race,member,seconds,velocity:seconds>0?e.distance_m*60/seconds:null,checkSticker:Boolean(clock)&&waitingChecks.has(e.id)};});
 rows.forEach(r=>{r.show=r.clock?showUpState(r.clock,r,r.race):null;});// Rank within each race, by speed (disqualified and rejected birds are not ranked).
 const ranked=rows.filter(r=>r.velocity!==null&&r.clock.verification!=='rejected'&&r.show?.key!=='disqualified').sort((x,y)=>y.velocity-x.velocity);const places=new Map();ranked.forEach(r=>{const n=(places.get(r.race_id)||0)+1;places.set(r.race_id,n);r.rank=n;});
 view.innerHTML=`<div class="split-heading"><div><h2>Race results</h2></div><div class="results-actions"><label class="field race-filter"><span>Schedule</span><select id="race-filter"><option value="all">All races</option>${[...races].sort((x,y)=>(y.release_at_utc||'').localeCompare(x.release_at_utc||'')||y.id-x.id).map(r=>`<option value="${r.id}">${escapeHTML(r.name)}${r.is_practice?' (practice)':''}</option>`).join('')}</select></label><button class="button secondary" type="button" data-export-race>Export Excel</button><button class="button secondary" type="button" data-print-results>Print / PDF</button></div></div><section class="panel review-panel" data-review hidden><div class="panel-heading"><h3>Results review</h3></div><div data-review-body></div></section><section class="panel"><div class="result-filters-box" data-admin-result-filters></div><div class="race-checks-box" data-admin-race-checks></div><div id="results-table" class="has-result-cards"></div></section>`;view.querySelector('.split-heading').insertAdjacentHTML('afterend',olderRacesNote(allRaces.length,races.length));bindOlderRaces(view);view.append(season);mountSeason(season).catch(error=>console.warn('Season standings unavailable:',error));
 const filter=view.querySelector('#race-filter');
 // Opens on the most recent race: the latest one already released, else the newest schedule. "All races" stays in the list.
 const releasedAt=r=>r.release_at_utc?new Date(r.release_at_utc+'Z').getTime():NaN,now=Date.now();
 // The latest released race that has clocked birds (else the latest released, else the newest).
 const withResults=new Set(rows.filter(r=>r.clock).map(r=>r.race_id)),released=[...races].filter(r=>releasedAt(r)<=now).sort((x,y)=>releasedAt(y)-releasedAt(x));
 const latest=released.find(r=>withResults.has(r.id))||released[0]||races[0];
 if(latest)filter.value=String(latest.id);const raceOrder=new Map([...filter.options].map((o,i)=>[o.value,i]));
 // Category, race type, pooling, remark: only those birds, ranked again from 1 in each race.
 const filterBox=view.querySelector('[data-admin-result-filters]');filterBox.innerHTML=resultFiltersHtml(choicesFromEntries(entries));
 const rerank=list=>{const picked=readResultFilters(filterBox);if(!Object.keys(picked).length)return list;const shown=list.filter(r=>entryMatches(r,picked)).map(r=>({...r}));const places=new Map();shown.filter(r=>r.rank!=null).sort((x,y)=>y.velocity-x.velocity).forEach(r=>{const n=(places.get(r.race_id)||0)+1;places.set(r.race_id,n);r.rank=n;});return shown;};
 filterBox.querySelectorAll('[data-result-filter]').forEach(s=>s.onchange=()=>draw());
 // "All races": a check box per race, to show only the races chosen.
 const checksBox=view.querySelector('[data-admin-race-checks]');let offRaces=new Set();
 const drawChecks=()=>{const names=filter.value==='all'?[...new Set(rows.filter(r=>r.velocity!==null||r.clock).map(r=>r.race?.name).filter(Boolean))]:[];checksBox.innerHTML=raceChecksHtml(names,offRaces);checksBox.querySelectorAll('input').forEach(b=>b.onchange=()=>{offRaces=uncheckedRaces(checksBox);draw();});};
 filter.addEventListener('change',drawChecks);drawChecks();
 function draw(){const list=rerank(rows.filter(r=>(filter.value==='all'&&!offRaces.has(r.race?.name))||String(r.race_id)===filter.value)).sort((x,y)=>(raceOrder.get(String(x.race_id))??0)-(raceOrder.get(String(y.race_id))??0)||(x.rank||Infinity)-(y.rank||Infinity));view.querySelector('#results-table').innerHTML=raceHeaders(list)+scrollX(tableRows(list,[{key:'rank',label:'Rank',render:r=>r.rank?`<span class="rank-badge rank-${Math.min(r.rank,4)}">#${r.rank}</span>`:'—'},{key:'member',label:'Member',render:r=>`${escapeHTML(r.member?.member_no||'—')} · ${escapeHTML(r.member?.full_name||'')}`},{key:'race',label:'Race',render:r=>escapeHTML(r.race?.name||'—')},{key:'pigeon_ring',label:'Ring',render:r=>escapeHTML(ringLabel(r.pigeon_ring,r.remarks))+(r.checkSticker?` ${CHECK_STICKER_TAG}`:'')+(r.clock?.time_source==='phone'?` ${OFFLINE_TAG}`:'')},{key:'distance_m',label:'Distance',render:r=>distanceKm(r.distance_m)},{key:'clock',label:'Arrival · PH',render:r=>escapeHTML(r.clock?formatDateSeconds(r.clock.received_at_utc):'Not clocked')},{key:'velocity',label:'Velocity · m/min',render:r=>r.velocity?number(r.velocity):'—'},{key:'verification',label:'Review',render:r=>r.show?`<span class="showup-status is-${r.show.key}">${escapeHTML(r.show.label)}</span>`:stateTag('pending')}],'No race entries to show.',false))+resultCardsHtml(list.map(r=>({rank:r.show?.key==='disqualified'?'DQ':r.rank||null,
   title:r.member?.full_name||r.member?.member_no||'—',ring:`${ringLabel(r.pigeon_ring,r.remarks)}${r.member?.member_no?` · ${r.member.member_no}`:''}`,
   status:r.show?.key==='waiting'?{label:'Waiting show-up',tone:'pr'}:r.show?.key==='not_needed'?{label:'Clocked',tone:'pr'}:cardStatus({clocked:Boolean(r.clock),verification:r.clock?.verification,disqualified:r.show?.key==='disqualified',checkSticker:r.checkSticker}),
   speed:r.velocity||null,distance_m:r.distance_m,arrival:r.clock?.received_at_utc,
   extras:[filter.value==='all'?r.race?.name:null,...entryExtras(r).slice(0,2)]})),'No race entries to show.');}filter.onchange=draw;draw();
 let readers=[];try{const {data,error}=await supabase.rpc('admin_list_rfid_devices');if(!error)readers=data||[];}catch{/* rfid-devices.sql not run */}
 const review=view.querySelector('[data-review]');function drawReview(){const race=races.find(r=>String(r.id)===filter.value);review.hidden=!race;if(!race)return;view.querySelector('[data-review-body]').innerHTML=reviewHtml(race,reviewIssues(race,rows.filter(r=>r.race_id===race.id),readers),escapeHTML);}
 filter.addEventListener('change',drawReview);drawReview();
 view.querySelector('[data-print-results]').onclick=()=>window.print();
 view.querySelector('[data-export-race]').onclick=async()=>{const race=races.find(r=>String(r.id)===filter.value);if(!race){message('Choose one race under Schedule to export it.','error');filter.focus();return;}let birds=[];try{const {data}=await supabase.from('pigeons').select('id,bird_name,color,sex,age_class');birds=data||[];}catch{/* not set up */}try{await exportRaceToExcel(race,raceRows(race,entries,clocks,members,birds));message('Excel file downloaded.','success');}catch(error){message(error.message,'error');}};
}

// Phones only (CSS swaps them for the table): one compact card per entry.
const flight=seconds=>{if(!(seconds>0))return '';const t=Math.round(seconds);return [Math.floor(t/3600),Math.floor(t%3600/60),t%60].map(n=>String(n).padStart(2,'0')).join(':');};

// One header per race shown: release point, coordinates, release time and
// birds clocked of entered (clocks the club rejected are not counted).
function raceHeaders(list){
 const byRace=new Map();
 list.forEach(r=>{if(!r.race)return;const s=byRace.get(r.race.id)||{race:r.race,entered:0,clocked:0};s.entered++;if(r.clock&&r.clock.verification!=='rejected')s.clocked++;byRace.set(r.race.id,s);});
 if(!byRace.size)return '';
 return `<div class="race-summaries">${[...byRace.values()].map(({race,entered,clocked})=>raceSummaryHtml({name:race.name,lap:race.lap,location:race.release_location,latitude:race.release_latitude,longitude:race.release_longitude,release_at_utc:race.release_at_utc,status:race.status,entered,clocked})).join('')}</div>`;
}
