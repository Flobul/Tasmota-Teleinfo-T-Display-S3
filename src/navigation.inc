# Navigation et rafraichissement
var active=[] var pos=0
def page_list()
  active=[]
  for i:cfg['visible']
    if (i==8 || i==5) && kind != 'TEMPO' && kind != 'AUTO' continue end
    if i==11 && (kind=='BASE' || kind=='EJP' || kind=='UNKNOWN') continue end
    active.push(i-1)
  end
end
page_list()
def step(direction,automatic)
  page_list()
  cursor=-1 zoom=cfg['zoom'] horizon=cfg['history'] view=cfg['view']
  if automatic
    for k:1..size(rotation_pages)
      pos=(pos+1)%size(rotation_pages)
      var p=rotation_pages[pos]-1
      if active.find(p) != nil page=p return end
    end
    page=0
  else
    var i=active.find(page)
    page=i==nil ? 0 : active[(i+size(active)+direction)%size(active)]
    var first=rotation_pages.find(page+1)
    pos=first==nil ? -1 : first
  end
end
def signature()
  var sig=str(page)+':'+kind+':'+str(view)
  if page==1 sig+=str(tasmota.rtc('utc')/rings[[15,60,360,1440].find(zoom)]['step'])+str(fresh('W1')==nil)
  elif page==3 sig+=str(last_sample/30)+str(fresh('indexes')==nil)+str(billday)+str(rt['rev'])
  elif page==5
    if view==0 sig+=str(tasmota.millis()/8000) end
    sig+=str(tasmota.rtc('local')/86400)+':'+str(billday)+str(fresh('indexes')==nil)+str(latest)+bill['state']+str(bill['monthly'])
    if fresh('indexes')==nil sig+=textval('TDAY') end
  elif page==2
    if view==0 sig+=str(tasmota.millis()/7000) end
    for k:fields if k != 'W1' && k != 'TDAY' sig+=':'+textval(k) end end
  elif page==4
    sig+=str(calendar(0)['day'])+str(mismatch())+str(announcement(0))+str(announcement(1))
    for i:0..6 sig+=str(paint('T'+str(i)))+':' end
    for i:0..2 sig+=str(paint('E'+str(i)))+':' end
  elif page==6
    sig+=str(rt['rev'])+str(mismatch())+str(rt['net'])+str(rt['link'])+str(rt['period'])+textval('temp')+textval('up')+str(last_sample)+str(online)+textval('heap')+textval('wifi')+str(fresh('W1') != nil)+str(bad)
  end
  if page==7 sig+=str(active_color())+str(tariff_now())+str(online)+price_state+price_date+str(rates) end
  if page==9 sig+=str(tasmota.rtc('utc')/300)+':'+str(rt['rev'])+':'+str(hist['low'])+':'+str(hist['high']) end
  if page==8 || page==10 sig+=str(tasmota.rtc('local')/60)+str(rt['rev'])+str(rate_index())+str(fresh('U1'))+str(fresh('tomorrow')) end
  return sig
end

#@local
def local_status()
  try
    var result=tasmota.cmd('Status 11',true)
    if isinstance(result,map) ingest('STATE',result.find('StatusSTS')) end
  except .. as err,msg bad+=1 end
end
#@end
def draw(partial)
  page_list()
  if active.find(page)==nil page=0 end
#@local
  if page==6 && !partial local_status() end
#@end
  notice=0
  if page==7 last_frame=signature() show('[Bi0z]') prices_view()
  else
    last_frame=signature()
    if page != 4 && !(partial && page==2) show('[Bi0z]') end
    if page==0 live_home(true)
    elif page==2 live_grid(partial)
    elif page==4 tempo_view()
    elif page==1 chart()
    elif page==3 history_week()
    elif page==5 bill_view()
    elif page==6 diag_view()
    elif page==8 floor_view()
    elif page==9 voltage_view()
    elif page==10 optimise()
    end
  end
  var bar='[Bi0'
  for i:0..(size(active)-1)
    bar+=(active[i]==page ? (auto_mode ? 'Ci3' : 'Ci5') : 'Ci15')+'x'+str(160-size(active)*6+i*12)+'y167R9:2'
  end
  tasmota.cmd('DisplayText '+bar+']')
  alert_draw(true)
end
# Boutons et commandes console : haut (-1), bas (+1).
def page_key(v,delta)
  if int(v)==3
    idle=0
    var n=current_light()
    if n  !=  nil light(n-delta*20,true) end
    return
  elif int(v)==10
    step(delta,false)
  elif int(v)==11
    if delta<0 page=0 pos=0 auto_mode=false else auto_mode = !auto_mode end
  else
    return
  end
  idle=0
  draw()
end
def refresh_tick()
  if rt.contains('week2') resume_week() end
#@mqtt
  try
    var up=mqtt.connected()
    if !up && rt['net'] forget_data() end
    rt['net']=up
  except .. end
#@end
#@local
  if page==6 && check_time%15==0 local_status() end
  if native_state['run']
    try
      native_state['run']=native_step()
      if !native_state['run']
        if native_state['seen']>0 pending=true rt['rev']+=1 end
        print('TIC CSV : lignes retenues',native_state['seen'])
      end
    except .. as err
      native_state['run']=false bad+=1 print('TIC CSV : lecture interrompue',err)
    end
  end
  if cfg['native'] native_budget() end
#@end
  if check_time%10==0
    try
      var wf=tasmota.wifi()
      if isinstance(wf,map) rt['link']=wf.find('up',true) rt['rssi']=wf.find('rssi') end
    except .. end
  end
  if notice>0
    notice-=1
    if notice==0 draw() end
  end
  if page>0 && rt.find('lastKind') != kind
    page_list()
    if active.find(page)==nil page=0 draw() end
  end
  rt['lastKind']=kind
  if notice==0 && last_frame != ''
    if page==0 live_home(false)
    elif last_frame != signature() draw(true)
    elif page==1 chart_value(false)
    elif page==9 voltage_values(false)
    elif page==6 diag_age(false) end
  end
  if page==0 && notice==0 && clock_text  !=  ''
    var now=clock_now()
    if now  !=  clock_text
      clock_text=now
      show('[Bi0f0s2Ci5x250y8]'+now)
    end
  end
  if notice==0 && last_frame != '' alert_draw(false) end
  if night_enabled schedule_light() end
  check_time+=1
  if check_time>=60
    check_time=0
    if auto_prices update_prices(false) end
    if pending && (saved_at==0 || slot-saved_at>=6 || slot<saved_at) checkpoint() end
  end
  idle+=1
  if auto_mode && idle>=rotation_sec
    step(1,true)
    idle=0
    draw()
  elif !auto_mode && idle>=home_sec
    idle=0
    if page  !=  0 page=0 draw() end
  end
end
def web_info()
  var msg='TIC @VERSION@ | '+kind+' | '+(mismatch() ? 'ECART TEMPO' : 'OK')+' | '+str(rt['period'])+' s | rejets '+str(rt['skipped'])+' | erreurs '+str(bad)
#@local
  if cfg['native'] msg+=' | CSV '+str(native_state['seen'])+(native_state['run'] ? ' ...' : '') end
#@end
  for row:rt['events'] msg+=' / '+hh(row[0])+' '+row[1] end
  return msg
end
def tick()
  try refresh_tick() except .. as err,msg print('TIC tick',err,msg) end
  tasmota.set_timer(1000,tick)
end

def route_event(name,value)
  var n=int(value)
  if str(n) != str(value) return false end
  var target=page+1
  if name=='TicPage' target=n
  elif name=='TicZoom' && [15,60,360,1440].find(n) != nil target=2
  elif name=='TicHistory' && [7,30,12].find(n) != nil target=4
  elif name=='TicCursor' && inside(n,-1,287) target=2
  elif name=='TicView' && inside(n,0,2) target=page+1
  else return false end
  page_list()
  if active.find(target-1)==nil return false end
  if name=='TicPage' zoom=cfg['zoom'] horizon=cfg['history'] view=cfg['view'] end
  if name=='TicZoom' zoom=n end
  if name=='TicHistory' horizon=n end
  if name=='TicView' view=n end
  cursor=name=='TicCursor' ? n : -1
  page=target-1 auto_mode=false idle=0 draw()
  return true
end
def bind_event(name)
  tasmota.add_rule('Event#'+name,def(v) route_event(name,str(v)) end)
end

# Avec les globales nommees de Tasmota, isoler les temporaires et les boucles
# de demarrage dans une fonction, hors de la table de constantes du script.
def tic_boot()
  restore()
  var baseline=rates
  load_prices()
  var recovered=rates
  rates=baseline
  reprice(recovered)
  tasmota.add_rule('Event#TicTarifs',def(v) if str(v)=='1' tasmota.set_timer(100,def() update_prices(true) end) end end)

#@local
  for g:['METER','CONTRACT','TEMPO','ECOWATT','ESP32','CAL','ALERT'] local_group(g) end
#@end
#@mqtt
  for k:['LIVE','SENSOR','RTE','LWT','STATE'] mqtt.subscribe(source+k,receive) end
  print('TIC: abonnements demandes',source)
#@end
  tasmota.add_rule('Button2#State',def(v) page_key(v,-1) end)
  tasmota.add_rule('Button1#State',def(v) page_key(v,1) end)
  tasmota.add_rule('Event#TicUp',def(v) page_key(v,-1) end)
  tasmota.add_rule('Event#TicDown',def(v) page_key(v,1) end)
  for ev:['TicPage','TicZoom','TicHistory','TicCursor','TicView'] bind_event(ev) end
  tasmota.add_rule('Event#TicNight',def(v)
    if str(v)=='1' || str(v)=='0'
      last_slot=nil night_enabled=(str(v)=='1')
      schedule_light()
    end
  end)
  tasmota.add_rule('Event#TicSave',def(v) if str(v)=='1' checkpoint() end end)
  tasmota.set_timer(1000,tick)
  tasmota.set_timer(2500,draw)
  print('TIC v@VERSION@ @MODE@ : pret')
end
tic_boot()
