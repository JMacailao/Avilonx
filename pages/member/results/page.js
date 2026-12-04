import { mountPublicResults } from '../../results/public.js';
import { mountSeason } from '../../../assets/js/season.js';
import { supabase, escapeHTML, formatDateSeconds, number } from '../../../assets/js/shared.js';
import { dayText } from '../../../assets/js/member-races.js';

export async function render(view,identity) {
  view.innerHTML=`<div class="split-heading"><div><h2>Race results</h2></div></div><section class="panel" data-my-results hidden></section><section class="panel"><div data-member-public-results></div></section><section class="panel" data-season hidden></section>`;
  mountMyResults(view.querySelector('[data-my-results]')).catch(error=>console.warn('My results unavailable:',error));
  mountSeason(view.querySelector('[data-season]'),{memberId:identity?.profile?.member_id??null}).catch(error=>console.warn('Season standings unavailable:',error));
  await mountPublicResults(view.querySelector('[data-member-public-results]'));
}

// My result in each club for the same bird and race day, side by side (member_results_all):
// arrival, speed and my rank in that club's race. Only my own rows.
async function mountMyResults(panel,date=null){
  const {data,error}=await supabase.rpc('member_results_all',date?{p_race_date:date}:{});
  if(error||!data?.dates?.length){panel.hidden=true;return;}
  panel.hidden=false;
  const cell=(c,key)=>key==='arrival'?escapeHTML(formatDateSeconds(c.arrival_at_utc)):key==='speed'?(c.speed_m_per_min==null?'—':`${escapeHTML(number(c.speed_m_per_min))} m/min`):c.disqualified?'DQ':c.rank==null?'—':`${c.rank} of ${c.ranked_count}`;
  panel.innerHTML=`<div class="panel-heading"><h3>My results in all clubs</h3><select data-my-results-date aria-label="Race day">${data.dates.map(d=>`<option value="${escapeHTML(d)}"${d===data.race_date?' selected':''}>${escapeHTML(dayText(d))} ${escapeHTML(d.slice(0,4))}</option>`).join('')}</select></div>
    ${data.birds.length?data.birds.map(b=>`<div class="table-scroll my-results-bird"><table><caption>${escapeHTML(b.bird)}</caption><thead><tr><th scope="col"></th>${b.clubs.map(c=>`<th scope="col">${escapeHTML(c.club_name)}<span class="small"> · ${escapeHTML(c.race_name)}</span></th>`).join('')}</tr></thead>
      <tbody>${[['arrival','Arrival'],['speed','Speed'],['rank','Rank']].map(([key,label])=>`<tr><th scope="row">${label}</th>${b.clubs.map(c=>`<td>${cell(c,key)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`).join(''):'<p class="small">No clocked birds on this day.</p>'}`;
  panel.querySelector('[data-my-results-date]').onchange=event=>mountMyResults(panel,event.target.value);
}
