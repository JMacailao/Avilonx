import { mountPublicResults } from '../../results/public.js';
import { mountSeason } from '../../../assets/js/season.js';
import { supabase, escapeHTML, formatDateSeconds, number } from '../../../assets/js/shared.js';
import { resultCardsHtml, cardStatus, CHECK_STICKER_TAG, OFFLINE_TAG } from '../../../assets/js/result-cards.js';
import { dayText } from '../../../assets/js/member-races.js';
import { resultFiltersHtml, readResultFilters, filterArgs, raceChecksHtml, uncheckedRaces } from '../../../assets/js/result-filters.js';

export async function render(view,identity) {
  view.innerHTML=`<div class="split-heading"><div><h2>Race results</h2></div></div><section class="panel" data-my-results hidden></section><section class="panel public-results-panel"><div class="login-card-head public-results-head"><span class="login-card-icon is-trophy" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M8 4h8v5a4 4 0 0 1-8 0V4Z"/><path d="M8 6H5a3 3 0 0 0 3 4M16 6h3a3 3 0 0 1-3 4M12 13v4M9 20h6M10 17h4"/></svg></span><div><h3>Public race results</h3><p>Search and filter race results from participating clubs.</p></div></div><div data-member-public-results></div></section><section class="panel" data-season hidden></section>`;
  mountMyResults(view.querySelector('[data-my-results]')).catch(error=>console.warn('My results unavailable:',error));
  mountSeason(view.querySelector('[data-season]'),{memberId:identity?.profile?.member_id??null}).catch(error=>console.warn('Season standings unavailable:',error));
  // The public results open on my club and today (Philippine time), already shown.
  await mountPublicResults(view.querySelector('[data-member-public-results]'),{clubId:identity?.profile?.club_id??null,date:new Date(Date.now()+8*3600e3).toISOString().slice(0,10)});
}

// My results on a race day, one section per club (member_results_all): race, bird,
// arrival, speed and my rank in that club's race. Only my own rows; clubs never mixed.
// "12:50:54 AM" (Philippine time): the day is chosen above the table.
const arrivalTime=v=>{if(!v)return '—';const d=new Date(String(v).replace(' ','T')+(/[zZ]|[+-]\d\d:?\d\d$/.test(String(v))?'':'Z'));return Number.isNaN(d.getTime())?'—':d.toLocaleTimeString('en-US',{timeZone:'Asia/Manila',hour:'numeric',minute:'2-digit',second:'2-digit'});};
async function mountMyResults(panel,date=null,filters={}){
  const {data,error}=await supabase.rpc('member_results_all',{...(date?{p_race_date:date}:{}),...filterArgs(filters)});
  if(error||!data?.dates?.length){panel.hidden=true;return;}
  panel.hidden=false;
  const rank=r=>r.disqualified?'DQ':r.rank==null?'—':`${r.rank} of ${r.ranked_count}`;
  panel.innerHTML=`<div class="panel-heading"><h3>My results</h3><select data-my-results-date aria-label="Race day">${data.dates.map(d=>`<option value="${escapeHTML(d)}"${d===data.race_date?' selected':''}>${escapeHTML(dayText(d))} ${escapeHTML(d.slice(0,4))}</option>`).join('')}</select></div><div class="result-filters-box" data-my-result-filters></div>
    ${data.clubs?.length?data.clubs.map(c=>`<section class="my-results-club has-result-cards" data-my-results-club="${Number(c.club_id)}"><h4>${escapeHTML(c.club_name)}</h4>${raceChecksHtml([...new Set(c.rows.map(r=>r.race_name))])}<div class="table-scroll scroll-x"><table><thead><tr><th scope="col">Race</th><th scope="col">Bird</th><th scope="col">Arrival</th><th scope="col">Speed</th><th scope="col">Rank</th></tr></thead>
      <tbody>${c.rows.map(r=>`<tr data-race-row="${escapeHTML(r.race_name)}"><td>${escapeHTML(r.race_name)}</td><td>${escapeHTML(r.bird)}${r.check_sticker?` ${CHECK_STICKER_TAG}`:''}${r.offline?` ${OFFLINE_TAG}`:''}</td><td>${escapeHTML(arrivalTime(r.arrival_at_utc))}</td><td>${r.speed_m_per_min==null?'—':`${escapeHTML(number(r.speed_m_per_min))} m/min`}</td><td>${rank(r)}</td></tr>`).join('')}</tbody></table></div>${resultCardsHtml(c.rows.map(r=>({rank:r.disqualified?'DQ':r.rank??null,title:r.race_name,ring:r.bird,race:r.race_name,
      status:cardStatus({clocked:Boolean(r.arrival_at_utc),verification:r.verification,disqualified:r.disqualified,dqText:'DQ',checkSticker:r.check_sticker}),speed:r.speed_m_per_min,distance_m:r.distance_m,arrival:r.arrival_at_utc,
      extras:[r.rank!=null?`${r.rank} of ${r.ranked_count}`:null,r.category,r.pooling?'Pooling':null]})))}</section>`).join(''):'<p class="small">No clocked birds on this day.</p>'}`;
  // Several races in a club that day: only the races ticked show.
  panel.querySelectorAll('[data-my-results-club]').forEach(sec=>sec.querySelectorAll('[data-race-checks] input').forEach(b=>b.onchange=()=>{const off=uncheckedRaces(sec);sec.querySelectorAll('tr[data-race-row],.result-card[data-race-row]').forEach(tr=>{tr.hidden=off.has(tr.dataset.raceRow);});}));
  // Filters: the choices of my clubs on this day; the ranks start again at 1 within the filter.
  const box=panel.querySelector('[data-my-result-filters]');
  // The clubs to offer choices for: those of the day without filters (kept, so a filter with no birds still shows the lists).
  const clubIds=Object.keys(filters).length&&panel._clubIds?panel._clubIds:(panel._clubIds=(data.clubs||[]).map(c=>c.club_id));
  Promise.all(clubIds.map(id=>supabase.rpc('public_result_filters',{p_club_id:id,p_race_date:data.race_date}).then(r=>r.data).catch(()=>null))).then(list=>{
    const merge=key=>[...new Set(list.flatMap(c=>c?.[key]||[]))].sort();
    box.innerHTML=resultFiltersHtml({categories:merge('categories'),race_types:merge('race_types'),pooling:merge('pooling'),remarks:merge('remarks')},filters);
    box.querySelectorAll('[data-result-filter]').forEach(s=>s.onchange=()=>mountMyResults(panel,data.race_date,readResultFilters(box)));
  });
  panel.querySelector('[data-my-results-date]').onchange=event=>mountMyResults(panel,event.target.value,filters);
}
