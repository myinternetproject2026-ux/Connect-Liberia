(() => {
  let inbox = null, inboxPoll = null, active = null, seenIncoming = new Set();
  const $c = id => document.getElementById(id);
  const notify = msg => { if (typeof window.toast === 'function') window.toast(msg); else console.log(msg); };

  function buildCallUI() {
    if ($c('clCallOverlay')) return;
    const style = document.createElement('style');
    style.textContent = '#clCallOverlay{position:fixed;inset:0;z-index:10050;background:rgba(8,16,32,.88);display:none;align-items:center;justify-content:center;padding:10px}#clCallPanel{width:min(480px,100%);max-height:92vh;overflow:auto;background:#fff;color:#18202b;border-radius:18px;padding:14px;box-shadow:0 20px 70px #0008}#clCallVideos{display:grid;grid-template-columns:1fr 1fr;gap:8px}#clCallVideos video{width:100%;height:auto;aspect-ratio:4/3;max-height:38vh;min-height:120px;object-fit:cover;background:#111;border-radius:12px}#clLocalVideo{transform:scaleX(-1)}#clCallButtons{display:flex;gap:8px;justify-content:center;flex-wrap:wrap;margin-top:12px}#clCallButtons button{border:0;border-radius:22px;padding:11px 15px;min-height:42px;background:#0038a8;color:#fff;font-size:14px;font-weight:700}#clCallButtons .danger{background:#c8102e}#clIncomingActions{display:flex;gap:8px;justify-content:center;margin-top:12px}#clIncomingActions button{border:0;border-radius:22px;padding:11px 18px;min-height:44px;color:#fff;font-size:14px;font-weight:700}#clAccept{background:#16834a}#clReject{background:#c8102e}@media(max-width:480px){#clCallVideos{grid-template-columns:1fr}#clCallVideos video{max-height:32vh;min-height:130px}}';
    document.head.append(style);
    const overlay = document.createElement('div');
    overlay.id = 'clCallOverlay';
    overlay.innerHTML = '<section id="clCallPanel"><div style="display:flex;justify-content:space-between;gap:12px;align-items:center"><div><b id="clCallTitle">Connect Liberia call</b><div id="clCallStatus" style="font-size:13px;color:#697586;margin-top:4px">Connecting…</div></div><button id="clCallClose" type="button" aria-label="Close call" style="border:0;background:#eef2f7;border-radius:50%;width:36px;height:36px;font-size:20px">×</button></div><div id="clIncomingActions" style="display:none"><button id="clAccept" type="button">Accept</button><button id="clReject" type="button">Decline</button></div><div id="clCallVideos" style="display:none;margin-top:14px"><video id="clRemoteVideo" autoplay playsinline></video><video id="clLocalVideo" autoplay muted playsinline></video></div><div id="clCallButtons" style="display:none"><button id="clMute" type="button">Mute</button><button id="clCamera" type="button">Turn camera off</button><button id="clHangup" class="danger" type="button">End call</button></div></section>';
    document.body.append(overlay);
    $c('clCallClose').onclick = () => { if (active) finishCall('ended', true); else overlay.style.display='none'; };
    $c('clAccept').onclick = acceptIncoming;
    $c('clReject').onclick = () => finishCall('rejected', true);
    $c('clHangup').onclick = () => finishCall('ended', true);
    $c('clMute').onclick = toggleMute;
    $c('clCamera').onclick = toggleCamera;
  }

  function showCall(title, status, incoming=false, callType='audio') {
    buildCallUI();
    $c('clCallTitle').textContent = title;
    $c('clCallStatus').textContent = status;
    $c('clCallOverlay').style.display = 'flex';
    $c('clIncomingActions').style.display = incoming ? 'flex' : 'none';
    $c('clCallVideos').style.display = incoming ? 'none' : 'grid';
    $c('clCallButtons').style.display = incoming ? 'none' : 'flex';
    $c('clCamera').style.display = callType === 'video' ? 'inline-flex' : 'none';
  }
  function setStatus(s) { if ($c('clCallStatus')) $c('clCallStatus').textContent=s; }

  function mediaConstraints(type){
    const lowData=!!(currentUser&&localStorage.getItem('connectlr-messenger-low-data-'+currentUser.id)==='on');
    return {audio:true,video:type==='video'?{width:{ideal:lowData?320:1280},height:{ideal:lowData?240:720},frameRate:{ideal:lowData?12:24}}:false};
  }
  async function getTurnServers() {
    const {data,error} = await supabaseClient.functions.invoke('turn-credentials',{body:{}});
    if (error) throw new Error('Could not obtain secure call connection settings. '+error.message);
    if (!Array.isArray(data?.iceServers) || !data.iceServers.length) throw new Error('The call connection service returned no ICE servers.');
    return data.iceServers;
  }
  async function subscribeCallChannel(callId) {
    await supabaseClient.realtime.setAuth();
    const channel = supabaseClient.channel('call:'+callId,{config:{private:true,broadcast:{ack:true}}});
    channel.on('broadcast',{event:'signal'}, async msg => {
      if (!active || active.id!==callId) return;
      await handleSignal(msg.payload||{});
    });
    await new Promise((resolve,reject)=>{
      const timer=setTimeout(()=>reject(new Error('Call signaling connection timed out.')),12000);
      channel.subscribe(status=>{
        if(status==='SUBSCRIBED'){clearTimeout(timer);resolve();}
        else if(status==='CHANNEL_ERROR'||status==='TIMED_OUT'||status==='CLOSED'){clearTimeout(timer);reject(new Error('Could not connect to the secure call channel ('+status+').'));}
      });
    });
    return channel;
  }
  async function sendSignal(event, data={}) {
    if (!active?.channel) return;
    const result=await active.channel.send({type:'broadcast',event:'signal',payload:{event,...data}});
    if(result==='error') console.warn('Call signal delivery reported an error.');
  }
  async function createPeer() {
    const iceServers=await getTurnServers();
    const pc=new RTCPeerConnection({iceServers,iceTransportPolicy:'all'});
    active.pc=pc;
    // Keep ICE candidates that arrived before the offer created this peer connection.
    if(!Array.isArray(active.pendingIce))active.pendingIce=[];
    active.localStream.getTracks().forEach(track=>pc.addTrack(track,active.localStream));
    pc.onicecandidate=e=>{if(e.candidate)sendSignal('ice',{candidate:e.candidate.toJSON()}).catch(console.warn)};
    pc.ontrack=e=>{
      let stream=e.streams?.[0];
      if(!stream){stream=new MediaStream();stream.addTrack(e.track);}
      const remote=$c('clRemoteVideo');
      if(remote.srcObject!==stream){remote.srcObject=stream;remote.play().catch(()=>{});}
    };
    pc.onconnectionstatechange=()=>{
      if(!active)return;
      if(pc.connectionState==='connected')setStatus('Connected — '+(active.type==='video'?'video':'voice')+' call');
      if(pc.connectionState==='failed')setStatus('Connection failed. Check the network connection on both phones and try again.');
      if(pc.connectionState==='disconnected')setStatus('Connection interrupted. Reconnecting…');
      if(pc.connectionState==='connecting')setStatus('Connecting both phones…');
    };
    pc.oniceconnectionstatechange=()=>{
      if(!active)return;
      if(pc.iceConnectionState==='checking')setStatus('Finding a secure route between both phones…');
      if(pc.iceConnectionState==='connected'||pc.iceConnectionState==='completed')setStatus('Secure connection established. Starting media…');
      if(pc.iceConnectionState==='failed')setStatus('Could not establish the media connection. Please try again on another network.');
    };
    return pc;
  }
  async function startConnectCall(person,type,callSource='messenger') {
    if(active){notify('Please finish your current call first.');return;}
    const personName=person.full_name||person.username||'Member';
    showCall(personName, 'Preparing your '+(type==='video'?'camera and microphone':'microphone')+'…', false, type);
    if(!window.isSecureContext||!navigator.mediaDevices?.getUserMedia){
      setStatus('This app cannot access the microphone/camera. Please update ConnectLR and allow these permissions.');
      notify('Microphone/camera access is unavailable in this app version.');
      return;
    }
    let media=null, callRow=null;
    try{
      media=await navigator.mediaDevices.getUserMedia(mediaConstraints(type));
      setStatus('Starting secure call…');
      const {data:row,error}=await supabaseClient.from('call_history').insert({caller_id:currentUser.id,receiver_id:person.id,call_type:type==='video'?'video':'voice',call_source:callSource==='phone'?'phone':'messenger',status:'initiated'}).select().single();
      if(error)throw error;
      callRow=row;
      active={id:row.id,type,person,role:'caller',localStream:media,pc:null,channel:null,startedAt:null};
      $c('clLocalVideo').srcObject=media;
      setStatus('Connecting to call service…');
      active.channel=await subscribeCallChannel(row.id);
      setStatus('Ringing '+personName+'…');
      active.ringTimer=setTimeout(()=>{if(active?.id===row.id&&!active.startedAt)finishCall('missed',true)},35000);
    }catch(err){
      if(media)media.getTracks().forEach(track=>track.stop());
      if(callRow?.id){
        await supabaseClient.from('call_history').update({status:'ended',ended_at:new Date().toISOString()}).eq('id',callRow.id);
      }
      active=null;
      setStatus(err.message||'Could not start the call. Please check microphone/camera permission and try again.');
      notify(err.message||'Could not start the call.');
    }
  }
  async function handleIncoming(row) {
    if(!row?.id||seenIncoming.has(row.id)||active)return;
    seenIncoming.add(row.id);
    const {data:caller}=await supabaseClient.from('profiles').select('id,username,full_name').eq('id',row.caller_id).maybeSingle();
    if(active){return;}
    active={id:row.id,type:row.call_type==='video'?'video':'audio',person:caller||{full_name:'Connect Liberia member'},role:'receiver',row,channel:null,pc:null,localStream:null,startedAt:null};
    showCall((row.call_source==='phone'?'Connectlr Phone · ':'Messenger · ')+(caller?.full_name||caller?.username||'Connectlr member')+' is calling',active.type==='video'?'Incoming video call':'Incoming voice call',true,active.type);
    active.incomingTimer=setTimeout(()=>{if(active?.id===row.id&&!active.startedAt)finishCall('missed',true)},45000);
  }
  async function acceptIncoming() {
    if(!active||active.role!=='receiver')return;
    try{
      $c('clAccept').disabled=true;$c('clReject').disabled=true;
      setStatus('Preparing your '+(active.type==='video'?'camera and microphone':'microphone')+'…');
      clearTimeout(active.incomingTimer);
      active.localStream=await navigator.mediaDevices.getUserMedia(mediaConstraints(active.type));
      $c('clLocalVideo').srcObject=active.localStream;
      active.channel=await subscribeCallChannel(active.id);
      $c('clIncomingActions').style.display='none';$c('clCallVideos').style.display='grid';$c('clCallButtons').style.display='flex';
      await sendSignal('accepted');
      setStatus('Connecting call…');
    }catch(err){notify(err.message||'Could not accept the call.');finishCall('ended',true);}
    finally{$c('clAccept').disabled=false;$c('clReject').disabled=false;}
  }
  async function handleSignal(p) {
    if(!active)return;
    if(p.event==='accepted'&&active.role==='caller'){
      clearTimeout(active.ringTimer);
      active.startedAt=Date.now();
      setStatus('Connecting…');
      try{
        await createPeer();
        const offer=await active.pc.createOffer();
        await active.pc.setLocalDescription(offer);
        await sendSignal('offer',{description:active.pc.localDescription});
      }catch(e){notify(e.message||'Could not create the call connection.');finishCall('failed',true);}
    } else if(p.event==='offer'&&active.role==='receiver'){
      try{
        await createPeer();
        await active.pc.setRemoteDescription(new RTCSessionDescription(p.description));
        for(const candidate of active.pendingIce.splice(0)){try{await active.pc.addIceCandidate(new RTCIceCandidate(candidate));}catch(e){console.warn('Queued ICE candidate failed:',e.message);}}
        const answer=await active.pc.createAnswer();
        await active.pc.setLocalDescription(answer);
        await sendSignal('answer',{description:active.pc.localDescription});
        active.startedAt=Date.now();setStatus('Connecting…');
      }catch(e){notify('Could not answer the call: '+e.message);finishCall('failed',true);}
    } else if(p.event==='answer'&&active.role==='caller'&&active.pc){
      await active.pc.setRemoteDescription(new RTCSessionDescription(p.description));
      for(const candidate of active.pendingIce.splice(0)){try{await active.pc.addIceCandidate(new RTCIceCandidate(candidate));}catch(e){console.warn('Queued ICE candidate failed:',e.message);}}
      active.startedAt=Date.now();
    } else if(p.event==='ice'&&p.candidate){
      // ICE may arrive before the offer/peer connection; queue it instead of dropping it.
      if(active.pc&&active.pc.remoteDescription){
        try{await active.pc.addIceCandidate(new RTCIceCandidate(p.candidate));}
        catch(e){console.warn('ICE candidate could not be added:',e.message);}
      }else{
        if(!Array.isArray(active.pendingIce))active.pendingIce=[];
        active.pendingIce.push(p.candidate);
      }
    } else if(p.event==='hangup'){
      finishCall('ended',false);
    } else if(p.event==='rejected'){
      finishCall('rejected',false);
      notify('The other member declined the call.');
    }
  }
  function toggleMute(){
    if(!active?.localStream)return;
    const track=active.localStream.getAudioTracks()[0];if(!track)return;
    track.enabled=!track.enabled;$c('clMute').textContent=track.enabled?'Mute':'Unmute';
  }
  function toggleCamera(){
    if(!active?.localStream)return;
    const track=active.localStream.getVideoTracks()[0];if(!track)return;
    track.enabled=!track.enabled;$c('clCamera').textContent=track.enabled?'Turn camera off':'Turn camera on';
  }
  async function finishCall(status,send=true){
    if(!active){if($c('clCallOverlay'))$c('clCallOverlay').style.display='none';return;}
    const call=active;active=null;
    clearTimeout(call.ringTimer);clearTimeout(call.incomingTimer);
    if(send&&call.channel){try{await call.channel.send({type:'broadcast',event:'signal',payload:{event:status==='rejected'?'rejected':'hangup'}})}catch(e){}}
    if(call.pc){call.pc.ontrack=null;call.pc.onicecandidate=null;call.pc.close();}
    if(call.localStream)call.localStream.getTracks().forEach(t=>t.stop());
    if(call.channel)await supabaseClient.removeChannel(call.channel);
    if($c('clLocalVideo'))$c('clLocalVideo').srcObject=null;
    if($c('clRemoteVideo'))$c('clRemoteVideo').srcObject=null;
    if($c('clCallOverlay'))$c('clCallOverlay').style.display='none';
    try{const savedStatus=status==='failed'?'ended':status;const {error}=await supabaseClient.from('call_history').update({status:savedStatus,ended_at:new Date().toISOString(),duration_seconds:call.startedAt?Math.max(0,Math.floor((Date.now()-call.startedAt)/1000)):0}).eq('id',call.id);if(error)console.warn('Call history update failed:',error.message);}catch(e){console.warn('Call history update failed:',e.message);}
  }
  async function pollIncomingCalls(){
    if(!supabaseClient||!currentUser||active||document.visibilityState==='hidden')return;
    const cutoff=new Date(Date.now()-2*60*1000).toISOString();
    const {data,error}=await supabaseClient.from('call_history').select('id,caller_id,receiver_id,call_type,call_source,status,started_at').eq('receiver_id',currentUser.id).eq('status','initiated').gte('started_at',cutoff).order('started_at',{ascending:false}).limit(5);
    if(error){console.warn('Incoming call check:',error.message);return;}
    for(const row of (data||[])){if(!active)await handleIncoming(row);}
  }
  function startInbox(){
    if(!supabaseClient||!currentUser)return;
    if(!inbox){
      inbox=supabaseClient.channel('connect-liberia-call-inbox-'+currentUser.id)
        .on('postgres_changes',{event:'INSERT',schema:'public',table:'call_history',filter:'receiver_id=eq.'+currentUser.id},payload=>{
          const row=payload.new;
          if(row?.status==='initiated')handleIncoming(row).catch(e=>console.warn('Incoming call:',e.message));
        }).subscribe(status=>{if(status==='CHANNEL_ERROR'||status==='TIMED_OUT')console.warn('Call inbox realtime status:',status)});
    }
    pollIncomingCalls().catch(e=>console.warn('Incoming call polling:',e.message));
    if(!inboxPoll)inboxPoll=setInterval(()=>pollIncomingCalls().catch(e=>console.warn('Incoming call polling:',e.message)),3000);
  }
  async function initCalls(){
    buildCallUI();
    const {data,error}=await supabaseClient.auth.getUser();
    if(error)console.warn('Call inbox could not read the signed-in session:',error.message);
    if(data?.user){currentUser=data.user;startInbox();}
    supabaseClient.auth.onAuthStateChange((event,session)=>{
      if(event==='SIGNED_OUT'){
        currentUser=null;
        if(active)finishCall('ended',false);
        if(inbox)supabaseClient.removeChannel(inbox);
        inbox=null;
        if(inboxPoll)clearInterval(inboxPoll);
        inboxPoll=null;
      }
      if(session?.user){currentUser=session.user;setTimeout(startInbox,0);}
    });
  }
  window.startConnectCall=startConnectCall;
  window.startConnectCallInbox=startInbox;
  if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',()=>{if(typeof supabaseClient!=='undefined'&&supabaseClient)initCalls();});
  else if(typeof supabaseClient!=='undefined'&&supabaseClient)initCalls();
})();