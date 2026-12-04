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

// My results on a race day, one section per club (member_results_all): race, bird,
// arrival, speed and my rank in that club's race. Only my own rows; clubs never mixed.
async function mountMyResults(panel,date=null){
  const {data,error}=await supabase.rpc('member_results_all',date?{p_race_date:date}:{});
  if(error||!data?.dates?.length){panel.hidden=true;return;}
  panel.hidden=false;
  const rank=r=>r.disqualified?'DQ':r.rank==null?'—':`${r.rank} of ${r.ranked_count}`;
  panel.innerHTML=`<div class="panel-heading"><h3>My results</h3><select data-my-results-date aria-label="Race day">${data.dates.map(d=>`<option value="${escapeHTML(d)}"${d===data.race_date?' selected':''}>${escapeHTML(dayText(d))} ${escapeHTML(d.slice(0,4))}</option>`).join('')}</select></div>
    ${data.clubs?.length?data.clubs.map(c=>`<section class="my-results-club" data-my-results-club="${Number(c.club_id)}"><h4>${escapeHTML(c.club_name)}</h4><div class="table-scroll scroll-x"><table><thead><tr><th scope="col">Race</th><th scope="col">Bird</th><th scope="col">Arrival</th><th scope="col">Speed</th><th scope="col">Rank</th></tr></thead>
      <tbody>${c.rows.map(r=>`<tr><td>${escapeHTML(r.race_name)}</td><td>${escapeHTML(r.bird)}</td><td>${escapeHTML(formatDateSeconds(r.arrival_at_utc))}</td><td>${r.speed_m_per_min==null?'—':`${escapeHTML(number(r.speed_m_per_min))} m/min`}</td><td>${rank(r)}</td></tr>`).join('')}</tbody></table></div></section>`).join(''):'<p class="small">No clocked birds on this day.</p>'}`;
  panel.querySelector('[data-my-results-date]').onchange=event=>mountMyResults(panel,event.target.value);
}
