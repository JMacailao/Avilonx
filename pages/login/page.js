import '../../assets/js/error-report.js';
import { supabase, authError, USERNAME_RE, USERNAME_HELP, pageUrl as url } from '../../assets/js/shared.js';
import { mountPublicResults } from '../results/public.js';
import { claimDevice } from '../../assets/js/device-session.js';
import { markActive } from '../../assets/js/idle-logout.js';

const signOutUser = async()=>{const {error}=await supabase.auth.signOut({scope:'local'});if(error)throw error;};
// The page to return to after signing in, when it is a page of this site for the
// account's role (only member pages for members, only team pages for others).
const nextFor=role=>{
 const next=new URLSearchParams(location.search).get('next');
 if(!next||!next.startsWith('/')||next.startsWith('//'))return null;
 const target=new URL(next,location.origin);if(target.origin!==location.origin)return null;
 const area=role==='member'?'/pages/member/':role==='superadmin'?'/pages/superadmin/':'/pages/admin/';
 return target.pathname.includes(area)?target.pathname+target.search:null;
};
const homeFor = role=>url(role==='superadmin'?'pages/superadmin/clubs/index.html':['admin','staff'].includes(role)?'pages/admin/dashboard/index.html':'pages/member/dashboard/index.html');

// The sign-in button keeps its icons: only its label changes.
const signLabel=(button,text)=>{const label=button.querySelector('span');if(label)label.textContent=text;else button.textContent=text;};
export async function render() {
 const container=document.querySelector('#login-content');
 // Sign in / Race results: two tabs (results need no sign-in). A results link (?results=) opens that tab.
 const showTab=which=>{document.body.dataset.loginShow=which;document.querySelectorAll('[data-login-show]').forEach(b=>{if(b.tagName==='BUTTON')b.setAttribute('aria-selected',String(b.dataset.loginShow===which));});};
 document.querySelectorAll('button[data-login-show]').forEach(b=>b.onclick=()=>showTab(b.dataset.loginShow));
 if(new URLSearchParams(location.search).get('results'))showTab('results');
 // Big screens (1100px and up) show the race results with the sign-in card hidden; the header's
 // Sign in button shows it (and hides it again). Smaller screens use the two tabs above instead.
 const opener=document.querySelector('#open-signin');
 const openSignIn=(open,focus)=>{if(open)document.body.dataset.signinOpen='';else delete document.body.dataset.signinOpen;opener?.setAttribute('aria-expanded',String(open));
  if(open&&focus){const f=container.querySelector('input:not([type=hidden])');container.scrollIntoView({block:'nearest',behavior:'smooth'});f?.focus({preventScroll:true});}};
 if(opener)opener.onclick=()=>openSignIn(!('signinOpen' in document.body.dataset),true);
 // Sent here from a page that needs signing in: open the card at once.
 if(new URLSearchParams(location.search).get('next'))openSignIn(true,false);
 const resultsPanel=document.querySelector('[data-login-results]');if(resultsPanel&&!resultsPanel.dataset.mounted){resultsPanel.dataset.mounted='true';mountPublicResults(resultsPanel);}
 const {data:hasAdmin,error:checkError}=await supabase.rpc('has_admin_account');
 if(checkError){openSignIn(true,false);container.innerHTML='<span class="eyebrow">DATABASE SETUP NEEDED</span><h1>Finish database setup</h1><p>The AvilonX server could not open its database. Check that MySQL is running, that <code>database/avilonx.sql</code> was imported in phpMyAdmin, and the database settings in <code>api/config.php</code>, then reload this page.</p>';return;}
 const {data:{session}}=await supabase.auth.getSession();
 if(session){try{const {data:p}=await supabase.from('app_profiles').select('role').eq('id',session.user.id).maybeSingle();if(p){location.href=nextFor(p.role)||homeFor(p.role);return;}}catch(e){console.error(e);}}
 if(!hasAdmin){openSignIn(true,false);renderSuperAdmin(container);return;}
 renderSignIn(container);
}
function renderSignIn(container){
 let audience='team';
 container.innerHTML=`<div class="login-card-head"><span class="login-card-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/></svg></span><div><h1 id="login-title">Welcome back</h1><p data-login-intro>Sign in with your club-team username and password.</p></div></div><div class="login-tabs" role="tablist" aria-label="Choose sign-in type"><button class="login-tab active" id="audience-team" role="tab" type="button" data-audience="team" aria-controls="signin-pane" aria-selected="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="9" cy="8" r="3.2"/><path d="M3 20a6 6 0 0 1 12 0"/><circle cx="17" cy="9" r="2.6"/><path d="M15.5 14.2A5 5 0 0 1 21 19"/></svg>Club team</button><button class="login-tab" id="audience-member" role="tab" type="button" data-audience="member" aria-controls="signin-pane" aria-selected="false"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/></svg>Member</button></div><div id="signin-pane" role="tabpanel" aria-labelledby="audience-team" data-signin-pane><div data-login-message class="notice" hidden></div><form id="login-form" class="form-grid"><label class="field"><span><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/></svg>Username</span><input name="username" type="text" placeholder="Enter your username" minlength="3" maxlength="32" pattern="[A-Za-z0-9][A-Za-z0-9_.\\-]{2,31}" autocomplete="username" autocapitalize="none" spellcheck="false" required></label><label class="field"><span><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="5" y="10" width="14" height="10" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3"/></svg>Password</span><span class="password-field"><input name="password" type="password" placeholder="Enter your password" autocomplete="current-password" required><button type="button" class="password-eye" data-show-password aria-label="Show password" aria-pressed="false"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M2.5 12s3.5-6.5 9.5-6.5S21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12Z"/><circle cx="12" cy="12" r="3"/></svg></button></span></label><button class="button primary login-submit" type="submit"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10 4h8a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-8"/><path d="M4 12h11M11 8l4 4-4 4"/></svg><span>Sign in</span><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12h14M13 6l6 6-6 6"/></svg></button></form><p class="login-forgot" data-forgot-row><button class="text-button" type="button" data-forgot>Forgot password?</button></p><form id="forgot-form" class="form-grid" hidden><p class="login-forgot-intro">Enter your username. If your account has a confirmed email, we send it a link to choose a new password.</p><label class="field"><span>Username</span><input name="username" type="text" minlength="3" maxlength="32" autocomplete="username" autocapitalize="none" spellcheck="false" required></label><button class="button primary" type="submit">Send reset link</button><button class="text-button" type="button" data-forgot-back>← Back to sign in</button></form><p class="login-help" data-login-help>For club administrator access, contact your club administrator to create your account or reset your password.</p></div>`;
 const helpCopy=container.querySelector('[data-login-help]');
 const introCopy=container.querySelector('[data-login-intro]');
 const title=container.querySelector('#login-title'),tabs=[...container.querySelectorAll('[data-audience]')];
 const showAudience=next=>{
  audience=next;const isResults=false;
  tabs.forEach(option=>{const selected=option.dataset.audience===audience;option.classList.toggle('active',selected);option.setAttribute('aria-selected',String(selected));});
  
  title.textContent=isResults?'Public race results':audience==='member'?'Member sign in':'Welcome back';
  introCopy.textContent=isResults?'Choose a club and race date to view the results.':audience==='member'?'Sign in with the username and password your club administrator gave you.':'Sign in with your club-team username and password.';
  helpCopy.textContent=audience==='member'?'Need a member login? Ask your club administrator to create your account.':'For club administrator access, contact your club administrator to create your account or reset your password.';
  container.querySelector('[data-login-message]').hidden=true;
  showForgot(false);
 };
 // Forgot password: emails a reset link to the account's confirmed email (members, club administrators, Super Admin).
 const loginForm=container.querySelector('#login-form'),forgotForm=container.querySelector('#forgot-form');
 const showForgot=on=>{loginForm.hidden=on;forgotForm.hidden=!on;container.querySelector('[data-forgot-row]').hidden=on;if(on){forgotForm.elements.username.value=loginForm.elements.username.value.trim();forgotForm.elements.username.focus();}};
 container.querySelector('[data-forgot]').onclick=()=>{container.querySelector('[data-login-message]').hidden=true;showForgot(true);};
 container.querySelector('[data-forgot-back]').onclick=()=>{container.querySelector('[data-login-message]').hidden=true;showForgot(false);};
 forgotForm.onsubmit=async event=>{event.preventDefault();const username=forgotForm.elements.username.value.trim().toLowerCase();if(!USERNAME_RE.test(username)){loginMessage(container,USERNAME_HELP,'error');return;}
  const button=forgotForm.querySelector('[type=submit]');button.disabled=true;button.textContent='Sending…';
  const {error}=await supabase.functions.invoke('avilonx-password-reset',{body:{action:'reset',username}});
  button.disabled=false;button.textContent='Send reset link';
  if(error){loginMessage(container,'Reset by email is not available right now. Ask your club administrator to reset your password.','error');return;}
  loginMessage(container,'If this username has a confirmed email, a reset link was sent to it. It works for 1 hour; check the spam folder too. No email? Ask your club administrator to reset your password.','success');
  showForgot(false);};
 tabs.forEach(tab=>tab.onclick=()=>{
  showAudience(tab.dataset.audience);
 });
 const params=new URLSearchParams(location.search);
 if((params.get('next')||'').includes('/pages/member/')||params.get('audience')==='member')showAudience('member');
 if(params.get('reset')==='done')loginMessage(container,'Password changed. Sign in with your username and new password.','success');
 if(new URLSearchParams(location.search).get('signedout')==='idle')loginMessage(container,'You were signed out after 15 minutes without any activity. Sign in again to continue.','info');
 if(new URLSearchParams(location.search).get('signedout')==='device')loginMessage(container,'You were signed out because this account was signed in on another device. The club allows one device per account.','info');
 const form=container.querySelector('#login-form');
 const eye=container.querySelector('[data-show-password]');eye.onclick=()=>{const field=form.elements.password,show=field.type==='password';field.type=show?'text':'password';eye.setAttribute('aria-pressed',String(show));eye.setAttribute('aria-label',show?'Hide password':'Show password');field.focus();};
 form.onsubmit=async event=>{event.preventDefault();const username=form.elements.username.value.trim().toLowerCase();if(!USERNAME_RE.test(username)){loginMessage(container,USERNAME_HELP,'error');return;}const button=form.querySelector('[type=submit]');tabs.forEach(tab=>tab.disabled=true);button.disabled=true;signLabel(button,'Signing in…');
  const {data,error}=await supabase.auth.signInWithPassword({email:`${username}@users.mayma.invalid`,password:form.elements.password.value});
  if(error){tabs.forEach(tab=>tab.disabled=false);button.disabled=false;signLabel(button,'Sign in');loginMessage(container,'Sign-in failed. Check your username and password.','error');return;}
  const {data:profile,error:profileError}=await supabase.from('app_profiles').select('role,username,is_active').eq('id',data.user.id).maybeSingle();
  if(profileError||!profile||profile.username!==username){await signOutUser();tabs.forEach(tab=>tab.disabled=false);button.disabled=false;signLabel(button,'Sign in');loginMessage(container,'This account is not set up for the clocking app. Ask your administrator.','error');return;}
  if(profile.is_active===false){await signOutUser();tabs.forEach(tab=>tab.disabled=false);button.disabled=false;signLabel(button,'Sign in');loginMessage(container,'This account is disabled. Ask your club administrator to reactivate it.','error');return;}
  const isMember=profile.role==='member';
  if((audience==='member')!==isMember){await signOutUser();tabs.forEach(tab=>tab.disabled=false);button.disabled=false;signLabel(button,'Sign in');loginMessage(container,isMember?'This is a member account. Choose Member above.':'This is a club-team account. Choose Club team above.','error');return;}
  // One device per account (when the club uses it): ask before signing the other device out.
  if(profile.role!=='superadmin'&&!(await claimDevice())){await signOutUser();tabs.forEach(tab=>tab.disabled=false);button.disabled=false;signLabel(button,'Sign in');loginMessage(container,'Not signed in: the account stays signed in on the other device.','info');return;}
  markActive();location.href=nextFor(profile.role)||homeFor(profile.role);};
}
function renderSuperAdmin(container){
 container.innerHTML=`<span class="eyebrow" data-portal-eyebrow>FIRST-TIME SETUP</span><h1 data-portal-heading>Create superadmin account</h1><p data-portal-intro>This database is new. Choose a username and password for the superadmin. The superadmin creates the club accounts.</p><div id="setup-pane" data-setup-pane><div data-login-message class="notice" hidden></div><form id="superadmin-form" class="form-grid"><label class="field"><span>Superadmin username</span><input name="username" type="text" minlength="3" maxlength="32" pattern="[A-Za-z0-9][A-Za-z0-9_.\\-]{2,31}" autocomplete="username" autocapitalize="none" spellcheck="false" required></label><label class="field"><span>Password</span><input name="password" type="password" minlength="8" autocomplete="new-password" required></label><label class="field"><span>Confirm password</span><input name="confirm" type="password" minlength="8" autocomplete="new-password" required></label><button class="button primary" type="submit">Create superadmin <span>→</span></button></form><p class="login-help">Use at least 8 characters. This screen only appears once, while the database has no administrator.</p></div>`;
 const form=container.querySelector('#superadmin-form');
 form.onsubmit=async event=>{event.preventDefault();const username=form.elements.username.value.trim().toLowerCase(),password=form.elements.password.value;
  if(!USERNAME_RE.test(username)){loginMessage(container,USERNAME_HELP,'error');return;}
  if(password.length<8){loginMessage(container,'Choose a password with at least 8 characters.','error');return;}
  if(password!==form.elements.confirm.value){loginMessage(container,'The passwords do not match.','error');return;}
  const button=form.querySelector('[type=submit]');button.disabled=true;button.textContent='Creating…';
  const {error}=await supabase.rpc('create_superadmin',{p_username:username,p_password:password});
  if(error){button.disabled=false;button.textContent='Create superadmin →';const {data:exists}=await supabase.rpc('has_admin_account');if(exists){renderSignIn(container);loginMessage(container,'A superadmin already exists. Sign in with its username.','info');return;}loginMessage(container,authError(error),'error');return;}
  const {error:signInError}=await supabase.auth.signInWithPassword({email:`${username}@users.mayma.invalid`,password});
  if(signInError){renderSignIn(container);loginMessage(container,'Superadmin created. Sign in with your username and password.','info');return;}
  markActive();location.href=homeFor('superadmin');};
}
function loginMessage(container,text,kind){const node=container.querySelector('[data-login-message]');node.textContent=text;node.className=`notice ${kind}`;node.hidden=false;}
