/* Connectlr multi-member audio/video group calls. Mesh WebRTC: keep groups small for phone data and battery use. */
(() => {
 let active=null;
 const $=id=>document.getElementById(id);
 const say=msg=>{if(typeof window.toast==='function')window.toast(msg);else console.log(msg)};
 const esc=s=>String(s||'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
 async function turnServers(){const {data,error}=await supabaseClient.functions.invoke('turn-credentials',{body:{}});if(error)throw new Error('Secure call settings unavailable: '+error.message);if(!Array.isArray(data?.iceServers)||!data.iceServers.length)throw new Error('No secure call servers were returned.');return data.iceServers}
 function buildUI(){
  if($('clGroupCallOverlay'))return;
  const st=document.createElement('style');st.textContent='#clGroupCallOverlay{position:fixed;inset:0;z-index:10060;background:rgba(6,13,28,.94);display:none;align-items:center;justify-content:center;padding:10px}#clGroupCallPanel{width:min(900px,100%);max-height:94vh;overflow:auto;background:#fff;color:#18202b;border-radius:20px;padding:15px}#clGroupCallGrid{display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:10px;margin-top:14px}#clGroupCallGrid .cl-gcall-tile{min-width:0;min-height:145px;background:#172235;color:#fff;border-radius:13px;overflow:hidden;display:grid;place-items:center;position:relative}#clGroupCallGrid video{width:100%;height:100%;min-height:145px;max-height:38vh;object-fit:cover}#clGroupCallGrid .cl-gcall-name{position:absolute;bottom:7px;left:8px;background:#0009;color:#fff;padding:4px 8px;border-radius:12px;font-size:12px}#clGroupCallControls{display:flex;gap:8px;justify-content:center;flex-wrap:wrap;margin-top:14px}#clGroupCallControls button{border:0;border-radius:22px;padding:11px 16px;background:#0038a8;color:#fff;font-weight:750}#clGroupCallControls .danger{background:#c8102e}#clGroupCallStatus{font-size:13px;color:#667085}@media(max-width:520px){#clGroupCallGrid{grid-template-columns:repeat(2,minmax(0,1fr))}#clGroupCallGrid .cl-gcall-tile,#clGroupCallGrid video{min-height:115px}}';document.head.append(st);
  const overlay=document.createElement('div');overlay.id='clGroupCallOverlay';overlay.innerHTML='<section id="clGroupCallPanel"><div style="display:flex;justify-content:space-between;gap:12px;align-items:center;flex-wrap:wrap"><div><b id="clGroupCallTitle">Connectlr group call</b><div id="clGroupCallStatus">Connecting…</div></div><span id="clGroupCallCount">1 participant</span></div><div id="clGroupCallGrid"></div><div id="clGroupCallControls"><button id="clGroupMute">Mute</button><button id="clGroupCamera">Camera off</button><button id="clGroupLeave" class="danger">Leave call</button></div></section>';document.body.append(overlay);
  $('clGroupLeave').onclick=()=>leave(true);$('clGroupMute').onclick=toggleMute;$('clGroupCamera').onclick=toggleCamera;
 }
 function tile(id,label,local=false){let el=document.getElementById('clg-'+id);if(el)return el;const box=document.createElement('div');box.className='cl-gcall-tile';box.id='clg-'+id;const media=document.createElement('video');media.autoplay=true;media.playsInline=true;media.muted=local;box.append(media);const name=document.createElement('span');name.className='cl-gcall-name';name.textContent=label+(local?' (You)':'');box.append(name);$('clGroupCallGrid').append(box);return box}
 function setCount(){if(!active)return;const n=1+active.peers.size;$('clGroupCallCount').textContent=n+' participant'+(n===1?'':'s')}
 function signal(to,event,data={}){if(!active?.channel)return Promise.resolve();return active.channel.send({type:'broadcast',event:'signal',payload:{from:currentUser.id,to,event,...data}})}
 async function peerFor(peerId,label){
  if(active.peers.has(peerId))return active.peers.get(peerId);
  const pc=new RTCPeerConnection({iceServers:active.iceServers,iceTransportPolicy:'all'}),entry={pc,label,pending:[]};active.peers.set(peerId,entry);
  active.stream.getTracks().forEach(t=>pc.addTrack(t,active.stream));
  pc.onicecandidate=e=>{if(e.candidate)signal(peerId,'ice',{candidate:e.candidate.toJSON()}).catch(()=>{})};
  pc.ontrack=e=>{const box=tile(peerId,label);const v=box.querySelector('video');const stream=e.streams?.[0]||new MediaStream([e.track]);if(v.srcObject!==stream){v.srcObject=stream;v.play().catch(()=>{})}};
  pc.onconnectionstatechange=()=>{if(!active)return;if(pc.connectionState==='failed')$('clGroupCallStatus').textContent='A member connection failed. Check network quality.'};
  tile(peerId,label);setCount();return entry;
 }
 async function syncPeers(){
  if(!active)return;
  const state=active.channel.presenceState(),others=[];
  Object.entries(state).forEach(([key,rows])=>{if(key!==currentUser.id){const p=rows?.[rows.length-1]||{};others.push({id:p.user_id||key,name:p.name||'Group member'})}});
  for(const p of others){const entry=await peerFor(p.id,p.name);if(currentUser.id.localeCompare(p.id)<0&&!entry.pc.localDescription){try{const offer=await entry.pc.createOffer();await entry.pc.setLocalDescription(offer);await signal(p.id,'offer',{description:entry.pc.localDescription})}catch(e){console.warn('Group call offer failed',e)}}}
  setCount();
 }
 async function handleSignal(p){
  if(!active||p.from===currentUser.id)return;if(p.event!=='end'&&p.event!=='leave'&&p.to!==currentUser.id)return;
  if(p.event==='end'){await leave(false);return}
  if(p.event==='leave'){const gone=active.peers.get(p.from);if(gone){gone.pc.close();active.peers.delete(p.from)}document.getElementById('clg-'+p.from)?.remove();setCount();return}
  const entry=await peerFor(p.from,p.name||'Group member'),pc=entry.pc;
  if(p.event==='offer'){await pc.setRemoteDescription(new RTCSessionDescription(p.description));for(const c of entry.pending.splice(0)){try{await pc.addIceCandidate(new RTCIceCandidate(c))}catch(e){}}const answer=await pc.createAnswer();await pc.setLocalDescription(answer);await signal(p.from,'answer',{description:pc.localDescription})}
  else if(p.event==='answer'&&!pc.remoteDescription){await pc.setRemoteDescription(new RTCSessionDescription(p.description));for(const c of entry.pending.splice(0)){try{await pc.addIceCandidate(new RTCIceCandidate(c))}catch(e){}}}
  else if(p.event==='ice'&&p.candidate){if(pc.remoteDescription){try{await pc.addIceCandidate(new RTCIceCandidate(p.candidate))}catch(e){}}else entry.pending.push(p.candidate)}
 }
 async function start(group,type){
  if(active)return say('You are already in a group call.');
  if(!window.isSecureContext||!navigator.mediaDevices?.getUserMedia)return say('Camera and microphone access needs a secure browser connection.');
  buildUI();$('clGroupCallTitle').textContent=group.name+' · '+(type==='video'?'Video call':'Voice call');$('clGroupCallStatus').textContent='Preparing microphone and secure connection…';$('clGroupCallOverlay').style.display='flex';$('clGroupCallGrid').innerHTML='';
  try{
   const {data:profile}=await supabaseClient.from('profiles').select('full_name,username').eq('id',currentUser.id).maybeSingle();
   const {data:existing,error:findError}=await supabaseClient.from('group_call_sessions').select('id,created_by,call_type,started_at').eq('group_id',group.id).eq('status','active').maybeSingle();if(findError)throw findError;
   let session=existing,host=false;
   if(session&&Date.now()-new Date(session.started_at).getTime()>2*60*60*1000){await supabaseClient.from('group_call_sessions').update({status:'ended',ended_at:new Date().toISOString()}).eq('id',session.id);session=null}
   if(!session){const created=await supabaseClient.from('group_call_sessions').insert({group_id:group.id,created_by:currentUser.id,call_type:type}).select('id,created_by,call_type,started_at').single();if(created.error){const retry=await supabaseClient.from('group_call_sessions').select('id,created_by,call_type,started_at').eq('group_id',group.id).eq('status','active').maybeSingle();if(retry.error||!retry.data)throw created.error;session=retry.data}else{session=created.data;host=true}}
   type=session.call_type||type;const iceServers=await turnServers();const stream=await navigator.mediaDevices.getUserMedia({audio:true,video:type==='video'});
   active={group,session,host,type,stream,iceServers,peers:new Map(),channel:null};
   tile(currentUser.id,profile?.full_name||profile?.username||'You',true).querySelector('video').srcObject=stream;
   $('clGroupCamera').style.display=type==='video'?'inline-flex':'none';
   $('clGroupCallStatus').textContent='Joining group call…';
   const channel=supabaseClient.channel('group-call:'+session.id,{config:{private:true,presence:{key:currentUser.id},broadcast:{ack:true}}});
   active.channel=channel;
   channel.on('presence',{event:'sync'},()=>syncPeers().catch(e=>console.warn(e)));
   channel.on('presence',{event:'join'},()=>syncPeers().catch(e=>console.warn(e)));
   channel.on('presence',{event:'leave'},({key})=>{if(!active)return;const peer=active.peers.get(key);if(peer){peer.pc.close();active.peers.delete(key);document.getElementById('clg-'+key)?.remove();setCount()}});
   channel.on('broadcast',{event:'signal'},msg=>handleSignal(msg.payload||{}).catch(e=>{console.warn(e);if($('clGroupCallStatus'))$('clGroupCallStatus').textContent='A group connection needs to reconnect.'}));
   await new Promise((resolve,reject)=>{const timer=setTimeout(()=>reject(new Error('Group call connection timed out.')),15000);channel.subscribe(status=>{if(status==='SUBSCRIBED'){clearTimeout(timer);resolve()}else if(['CHANNEL_ERROR','TIMED_OUT','CLOSED'].includes(status)){clearTimeout(timer);reject(new Error('Could not join secure group call ('+status+').'))}})});
   const activeCount=Object.values(channel.presenceState()).reduce((n,rows)=>n+(rows?.length||0),0);if(activeCount>=6)throw new Error('Group calls currently support up to 6 people at a time to protect phone connections.');
   await channel.track({user_id:currentUser.id,name:profile?.full_name||profile?.username||'Group member',call_type:type,joined_at:new Date().toISOString()});
   $('clGroupCallStatus').textContent='Connected to group room. Waiting for other members…';setCount();await syncPeers();
  }catch(e){console.error('Group call start:',e);say(e.message||'Could not start group call.');await leave(false);if($('clGroupCallOverlay'))$('clGroupCallOverlay').style.display='none'}
 }
 async function leave(notifyOthers=true){
  if(!active){if($('clGroupCallOverlay'))$('clGroupCallOverlay').style.display='none';return}
  const call=active;active=null;
  try{if(notifyOthers&&call.channel){if(call.host){await call.channel.send({type:'broadcast',event:'signal',payload:{event:'end',from:currentUser.id}})}else await call.channel.send({type:'broadcast',event:'signal',payload:{event:'leave',from:currentUser.id}});await call.channel.untrack()}}catch(e){}
  call.peers.forEach(p=>p.pc.close());call.stream.getTracks().forEach(t=>t.stop());if(call.channel)await supabaseClient.removeChannel(call.channel);
  if(call.host)await supabaseClient.from('group_call_sessions').update({status:'ended',ended_at:new Date().toISOString()}).eq('id',call.session.id);
  if($('clGroupCallOverlay'))$('clGroupCallOverlay').style.display='none';
 }
 function toggleMute(){if(!active)return;const t=active.stream.getAudioTracks()[0];if(t){t.enabled=!t.enabled;$('clGroupMute').textContent=t.enabled?'Mute':'Unmute'}}
 function toggleCamera(){if(!active)return;const t=active.stream.getVideoTracks()[0];if(t){t.enabled=!t.enabled;$('clGroupCamera').textContent=t.enabled?'Camera off':'Camera on'}}
 window.startConnectGroupCall=start;
 window.leaveConnectGroupCall=()=>leave(true);
})();