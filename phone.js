/* Connectlr Phone: separate number dialer and phone-only call history. */
(function(){
  const style=document.createElement('style');
  style.textContent=[
    '.phone-hub{grid-column:1/-1;display:grid;gap:14px}',
    '.phone-hero{padding:20px;border-radius:20px;background:linear-gradient(125deg,#102d63,#0646a8 62%,#c8102e);color:#fff;display:flex;align-items:center;justify-content:space-between;gap:12px}',
    '.phone-hero h2{margin:0 0 4px;font-size:23px}.phone-hero p{margin:0;color:#eaf1ff;font-size:13px}',
    '.phone-panel{background:var(--card);border:1px solid var(--line);border-radius:18px;padding:15px;min-width:0}',
    '.phone-tabs{display:grid;grid-template-columns:repeat(3,1fr);gap:7px;background:var(--soft);padding:5px;border-radius:13px}',
    '.phone-tab{border:0;border-radius:10px;background:transparent;color:var(--muted);padding:10px 6px;font-weight:800}.phone-tab.active{background:var(--card);color:var(--ink);box-shadow:0 2px 8px #00000012}',
    '.phone-number-screen{min-height:96px;display:grid;align-content:center;justify-items:center;gap:5px;border-radius:16px;background:var(--soft);padding:14px;margin:13px 0}',
    '.phone-number-screen input{width:100%;border:0;outline:0;background:transparent;color:var(--ink);text-align:center;font-size:clamp(23px,6vw,32px);font-weight:800;letter-spacing:.5px}',
    '.phone-number-screen small{color:var(--muted);font-size:11px}',
    '.phone-keypad{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:9px;max-width:420px;margin:0 auto}',
    '.phone-key{height:58px;border:1px solid var(--line);border-radius:15px;background:var(--soft);color:var(--ink);font-size:23px;font-weight:750}.phone-key:active{transform:scale(.97);background:#eaf0fb;color:#123b78}',
    '.phone-actions{display:flex;align-items:center;justify-content:center;gap:18px;margin-top:14px}',
    '.phone-call-btn{width:66px;height:66px;border:0;border-radius:50%;background:#159447;color:#fff;font-size:27px;box-shadow:0 7px 18px #15944740}',
    '.phone-sub-btn{width:43px;height:43px;border:0;border-radius:50%;background:var(--soft);color:var(--ink);font-size:18px}',
    '.phone-hint{font-size:11px;color:var(--muted);text-align:center;margin:11px 0 0}',
    '.phone-contact-list,.phone-history-list{display:grid;gap:9px;margin-top:12px}',
    '.phone-contact{display:flex;align-items:center;gap:10px;border:1px solid var(--line);border-radius:14px;padding:10px;background:var(--card)}.phone-contact-info{flex:1;min-width:0}.phone-contact-info b,.phone-contact-info small{display:block;overflow-wrap:anywhere}.phone-contact-info small{font-size:12px;color:var(--muted);margin-top:2px}',
    '.phone-search,.phone-setting-input{width:100%;border:1px solid var(--line);border-radius:12px;padding:12px;background:var(--soft);color:var(--ink);font:inherit}',
    '.phone-setting-row{display:flex;align-items:flex-start;gap:10px;margin:12px 0}.phone-setting-row input{width:18px;height:18px;accent-color:#1456c0;flex:none;margin-top:2px}',
    '.phone-history-row{display:flex;align-items:center;gap:10px;border-bottom:1px solid var(--line);padding:10px 0}.phone-history-row:last-child{border:0}.phone-history-copy{flex:1;min-width:0}.phone-history-copy b,.phone-history-copy small{display:block;overflow-wrap:anywhere}.phone-history-copy small{font-size:11px;color:var(--muted);margin-top:3px}',
    '@media(min-width:850px){.phone-main-grid{display:grid;grid-template-columns:minmax(300px,.9fr) minmax(280px,1.1fr);gap:14px;align-items:start}}',
    '@media(max-width:420px){.phone-panel{padding:11px}.phone-key{height:54px}.phone-hero{padding:16px}.phone-hero h2{font-size:20px}}'
  ].join('');
  document.head.append(style);

  const digits=value=>String(value||'').replace(/\D/g,'');
  function normalized(value){
    let d=digits(value);
    if(!d)return '';
    if(d.startsWith('231'))return '+'+d;
    if(d.startsWith('0'))d=d.slice(1);
    return '+231'+d;
  }
  function phoneEsc(value){
    return String(value||'').replace(/[&<>"']/g,ch=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[ch]));
  }

  window.renderCalls=async function renderConnectlrPhone(){
    const root=document.getElementById('featureGrid');
    if(!currentUser){root.innerHTML='<div class="feature">Please sign in to use Connectlr Phone.</div>';return;}
    root.innerHTML=[
      '<section class="phone-hub">',
      '<header class="phone-hero"><div><div style="font-size:11px;font-weight:900;letter-spacing:.8px">CONNECTLR · PHONE</div><h2>Call your Connectlr contacts</h2><p>Internet voice calls to members who share their number.</p></div><div style="font-size:42px" aria-hidden="true">☎</div></header>',
      '<div class="phone-panel"><div class="phone-tabs"><button class="phone-tab active" id="phoneTabKeypad" type="button">⌨ Keypad</button><button class="phone-tab" id="phoneTabContacts" type="button">♧ Contacts</button><button class="phone-tab" id="phoneTabHistory" type="button">◷ Recent</button></div>',
      '<section id="phoneKeypadPanel"><div class="phone-number-screen"><small>NUMBER TO CALL · LIBERIA +231</small><input id="phoneDialNumber" type="tel" inputmode="tel" autocomplete="tel" placeholder="+231 77 000 0000" aria-label="Phone number to call"><small id="phoneDialHint">Enter a Connectlr member number</small></div>',
      '<div class="phone-keypad" id="phoneKeypad">'+['1','2','3','4','5','6','7','8','9','*','0','#'].map(k=>'<button class="phone-key" type="button" data-phone-key="'+k+'">'+k+'</button>').join('')+'</div>',
      '<div class="phone-actions"><button class="phone-sub-btn" id="phoneClear" type="button" title="Clear number">C</button><button class="phone-call-btn" id="phoneCallButton" type="button" title="Start internet voice call">☎</button><button class="phone-sub-btn" id="phoneBackspace" type="button" title="Delete last digit">⌫</button></div>',
      '<p class="phone-hint">Calls use the internet and connect to other Connectlr members. Calls to ordinary MTN or Orange numbers require a separate operator connection.</p></section>',
      '<section id="phoneContactsPanel" class="hidden"><input id="phoneContactSearch" class="phone-search" type="search" placeholder="Search contacts or phone numbers"><div id="phoneContactsList" class="phone-contact-list">Loading shared contacts…</div></section>',
      '<section id="phoneHistoryPanel" class="hidden"><div class="section-head"><div><b>Phone call history</b><small class="muted" style="display:block">Separate from Messenger call history</small></div><button class="btn btn-light" id="phoneRefreshHistory" type="button">Refresh</button></div><div id="phoneHistoryList" class="phone-history-list">Loading calls…</div></section>',
      '</div>',
      '<section class="phone-panel"><h3 style="margin:0 0 5px">My phone number</h3><p class="muted" style="font-size:12px;margin:0">Phone sign-ups publish their verified sign-in number automatically. Email sign-ups keep their number private unless they choose to publish it.</p><div id="phoneOwnNumberArea" style="margin-top:12px">Loading privacy settings…</div></section>',
      '</section>'
    ].join('');

    const input=document.getElementById('phoneDialNumber');
    const hint=document.getElementById('phoneDialHint');
    const contactsList=document.getElementById('phoneContactsList');
    const historyList=document.getElementById('phoneHistoryList');
    const phoneLogin=!!(currentUser.phone&&currentUser.phone_confirmed_at);
    let contacts=[];
    function setTab(which){
      ['Keypad','Contacts','History'].forEach(name=>{
        const panel=document.getElementById('phone'+name+'Panel');
        const tab=document.getElementById('phoneTab'+name);
        panel.classList.toggle('hidden',name.toLowerCase()!==which);
        tab.classList.toggle('active',name.toLowerCase()===which);
      });
    }
    document.getElementById('phoneTabKeypad').onclick=()=>setTab('keypad');
    document.getElementById('phoneTabContacts').onclick=()=>setTab('contacts');
    document.getElementById('phoneTabHistory').onclick=()=>setTab('history');
    document.querySelectorAll('[data-phone-key]').forEach(button=>button.onclick=()=>{input.value+=button.dataset.phoneKey;input.focus();});
    document.getElementById('phoneClear').onclick=()=>{input.value='';hint.textContent='Enter a Connectlr member number';input.focus();};
    document.getElementById('phoneBackspace').onclick=()=>{input.value=input.value.slice(0,-1);input.focus();};
    input.addEventListener('input',()=>{hint.textContent=input.value.trim()?normalized(input.value):'Enter a Connectlr member number';});

    const [mine,details]=await Promise.all([
      supabaseClient.from('call_directory').select('phone_number,visibility').eq('user_id',currentUser.id).maybeSingle(),
      supabaseClient.from('profile_details').select('phone').eq('user_id',currentUser.id).maybeSingle()
    ]);
    if(mine.error)console.warn('Connectlr Phone privacy settings:',mine.error.message);
    let myNumber=phoneLogin?currentUser.phone:(mine.data?.phone_number||details.data?.phone||'');
    let isPublic=phoneLogin||mine.data?.visibility==='everyone';
    if(phoneLogin&&myNumber){
      const saved=await supabaseClient.from('call_directory').upsert({user_id:currentUser.id,phone_number:myNumber,visibility:'everyone',updated_at:new Date().toISOString()},{onConflict:'user_id'});
      if(saved.error)console.warn('Could not publish verified phone sign-in number:',saved.error.message);
    }
    const ownArea=document.getElementById('phoneOwnNumberArea');
    if(phoneLogin){
      ownArea.innerHTML='<div class="phone-setting-input" style="font-weight:800">'+phoneEsc(myNumber)+'</div><p class="muted" style="font-size:12px;margin:8px 0 0">Your verified phone sign-in number is public to signed-in Connectlr members in Phone.</p>';
    }else{
      ownArea.innerHTML='<label for="phoneOwnNumber" style="display:block;font-size:13px;font-weight:750;margin-bottom:6px">Your phone number (optional)</label><input id="phoneOwnNumber" class="phone-setting-input" type="tel" inputmode="tel" placeholder="+231 77 000 0000" value="'+phoneEsc(myNumber)+'"><label class="phone-setting-row"><input id="phoneMakePublic" type="checkbox" '+(isPublic?'checked':'')+'><span><b>Make my phone number public</b><small class="muted" style="display:block">Your number is private by default. If you turn this on, signed-in Connectlr members can find and call you through Connectlr Phone. This is optional.</small></span></label><button id="phoneSavePrivacy" class="btn btn-primary" type="button">Save phone privacy</button><p id="phonePrivacyStatus" class="muted" style="font-size:12px;margin:8px 0 0">Your number is '+(isPublic?'public':'private')+'.</p>';
      document.getElementById('phoneSavePrivacy').onclick=async()=>{
        const number=document.getElementById('phoneOwnNumber').value.trim();
        const makePublic=document.getElementById('phoneMakePublic').checked;
        if(number&&!/^\+?[0-9()\-\s]{7,25}$/.test(number))return toast('Enter a valid phone number.');
        if(makePublic&&!number)return toast('Enter your phone number before making it public.');
        const button=document.getElementById('phoneSavePrivacy');button.disabled=true;button.textContent='Saving…';
        const result=await supabaseClient.from('call_directory').upsert({user_id:currentUser.id,phone_number:number||null,visibility:makePublic?'everyone':'private',updated_at:new Date().toISOString()},{onConflict:'user_id'});
        button.disabled=false;button.textContent='Save phone privacy';
        if(result.error){toast('Could not save phone privacy: '+result.error.message);return;}
        myNumber=number;isPublic=makePublic;
        document.getElementById('phonePrivacyStatus').textContent='Your number is '+(isPublic?'public':'private')+'.';
        toast('Phone privacy saved.');await loadContacts();
      };
    }

    async function loadContacts(){
      contactsList.textContent='Loading shared contacts…';
      const [shared,blocked]=await Promise.all([
        supabaseClient.from('call_directory').select('user_id,phone_number,visibility').neq('user_id',currentUser.id).limit(300),
        supabaseClient.from('blocked_users').select('blocked_id').eq('blocker_id',currentUser.id)
      ]);
      if(shared.error){contactsList.textContent='Could not securely load shared phone contacts.';console.warn(shared.error);return;}
      const rows=(shared.data||[]).filter(row=>row.phone_number&&['everyone','friends'].includes(row.visibility));
      const ids=rows.map(row=>row.user_id);
      if(!ids.length){contacts=[];contactsList.textContent='No Connectlr members have shared a phone number with you yet.';return;}
      const people=await supabaseClient.from('profiles').select('id,username,full_name,avatar_url').in('id',ids).limit(300);
      if(people.error){contactsList.textContent='Could not load contact names.';return;}
      const blockedIds=new Set((blocked.data||[]).map(row=>row.blocked_id));
      contacts=(people.data||[]).filter(person=>!blockedIds.has(person.id)).map(person=>{
        const row=rows.find(item=>item.user_id===person.id);
        return {...person,phone_number:row?.phone_number||''};
      });
      renderContacts();
    }
    function renderContacts(){
      const search=(document.getElementById('phoneContactSearch')?.value||'').trim().toLowerCase();
      const visible=contacts.filter(person=>[person.full_name,person.username,person.phone_number].some(value=>String(value||'').toLowerCase().includes(search)));
      contactsList.innerHTML='';
      if(!visible.length){contactsList.textContent='No shared contacts match your search.';return;}
      visible.forEach(person=>{
        const row=document.createElement('div');row.className='phone-contact';
        const av=document.createElement('div');av.innerHTML=avatarHTML(person);row.append(av.firstElementChild);
        const info=document.createElement('div');info.className='phone-contact-info';
        const name=document.createElement('b');name.textContent=person.full_name||person.username||'Connectlr member';
        const number=document.createElement('small');number.textContent=person.phone_number;
        info.append(name,number);row.append(info);
        const call=document.createElement('button');call.className='btn btn-primary';call.type='button';call.textContent='☎ Call';
        call.onclick=()=>startConnectCall(person,'audio','phone');
        row.append(call);contactsList.append(row);
      });
    }
    document.getElementById('phoneContactSearch').addEventListener('input',renderContacts);
    async function dial(){
      const target=normalized(input.value);
      if(!target){toast('Enter a phone number first.');return;}
      hint.textContent='Finding the Connectlr account…';
      const button=document.getElementById('phoneCallButton');
      button.disabled=true;
      try{
        // Query the privacy-filtered directory directly so dialing a public number
        // does not depend on the contact list being loaded or its display limit.
        const {data:rows,error}=await supabaseClient.from('call_directory')
          .select('user_id,phone_number,visibility')
          .neq('user_id',currentUser.id)
          .limit(1000);
        if(error)throw error;
        const matches=(rows||[]).filter(row=>row.phone_number&&normalized(row.phone_number)===target);
        const unique=[...new Map(matches.map(row=>[row.user_id,row])).values()];
        if(unique.length===0){
          hint.textContent='No public Connectlr account was found for this number.';
          toast('No Connectlr account with this shared number was found. Ordinary MTN/Orange calls need a separate operator connection.');
          return;
        }
        if(unique.length>1){
          hint.textContent='More than one account matches this number.';
          toast('More than one Connectlr account uses this number. Please choose the person in Contacts.');
          setTab('contacts');return;
        }
        const personId=unique[0].user_id;
        const [personResult,blockedResult]=await Promise.all([
          supabaseClient.from('profiles').select('id,username,full_name,avatar_url').eq('id',personId).maybeSingle(),
          supabaseClient.from('blocked_users').select('blocked_id').eq('blocker_id',currentUser.id)
        ]);
        if(personResult.error)throw personResult.error;
        if(blockedResult.error)throw blockedResult.error;
        if((blockedResult.data||[]).some(row=>row.blocked_id===personId)){
          toast('You have blocked this member. Unblock them before calling.');return;
        }
        if(!personResult.data){toast('The Connectlr account could not be found.');return;}
        const person={...personResult.data,phone_number:unique[0].phone_number};
        hint.textContent='Calling '+(person.full_name||person.username||'Connectlr member')+'…';
        startConnectCall(person,'audio','phone');
      }catch(error){
        console.warn('Connectlr Phone number lookup failed:',error);
        hint.textContent='Could not look up this number.';
        toast('Could not look up this number. Please try again.');
      }finally{
        button.disabled=false;
      }
    }
    document.getElementById('phoneCallButton').onclick=dial;
    input.addEventListener('keydown',event=>{if(event.key==='Enter')dial();});

    async function loadHistory(){
      historyList.textContent='Loading Phone calls…';
      const {data:rows,error}=await supabaseClient.from('call_history').select('id,caller_id,receiver_id,call_type,status,started_at,duration_seconds').eq('call_source','phone').or('caller_id.eq.'+currentUser.id+',receiver_id.eq.'+currentUser.id).order('started_at',{ascending:false}).limit(30);
      if(error){historyList.textContent='Could not load Phone call history.';console.warn(error);return;}
      if(!rows?.length){historyList.textContent='Your Connectlr Phone calls will appear here.';return;}
      const ids=[...new Set(rows.map(row=>row.caller_id===currentUser.id?row.receiver_id:row.caller_id))];
      const people=await supabaseClient.from('profiles').select('id,full_name,username').in('id',ids);
      const names=new Map((people.data||[]).map(person=>[person.id,person.full_name||person.username||'Connectlr member']));
      historyList.innerHTML='';
      rows.forEach(call=>{
        const other=call.caller_id===currentUser.id?call.receiver_id:call.caller_id;
        const row=document.createElement('div');row.className='phone-history-row';
        const icon=document.createElement('span');icon.textContent='☎';icon.style.fontSize='22px';
        const copy=document.createElement('div');copy.className='phone-history-copy';
        const title=document.createElement('b');title.textContent=(call.caller_id===currentUser.id?'Outgoing · ':'Incoming · ')+(names.get(other)||'Connectlr member');
        const meta=document.createElement('small');meta.textContent=String(call.status||'').replace(/_/g,' ')+' · '+new Date(call.started_at).toLocaleString()+(call.duration_seconds?' · '+call.duration_seconds+' sec':'');
        copy.append(title,meta);row.append(icon,copy);
        const again=document.createElement('button');again.className='btn btn-light';again.type='button';again.textContent='Call again';
        again.onclick=()=>{const person=contacts.find(item=>item.id===other);if(person)startConnectCall(person,'audio','phone');else toast('This member is no longer sharing their number with you.');};
        row.append(again);historyList.append(row);
      });
    }
    await Promise.all([loadContacts(),loadHistory()]);
    document.getElementById('phoneRefreshHistory').onclick=loadHistory;
  };
})();
