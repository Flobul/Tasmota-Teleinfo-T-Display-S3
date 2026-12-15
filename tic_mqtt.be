# TIC v2.4.2 MQTT | T-Display-S3 | tic_mqtt.be
var mode='MQTT'
# Prefixe du compteur (et non de cet ecran), barre finale comprise.
var source='tele/teleinfo_E30C90/'
# EUR TTC/kWh : HC bleu, HP bleu, HC blanc, HP blanc, HC rouge, HP rouge
# EDF Tempo TTC 2026-08-01 | https://raw.githubusercontent.com/JC144/EDF_Simulateur_Prix/main/tarifs/historique/edf-tempo.json
var rates=[0.1356,0.1654,0.1536,0.1921,0.1615,0.7295]
# Option 9 kVA : EUR/mois, prorata jours calendaires, a ajuster au contrat
var include_subscription=false
var subscription=19.70
var rotation_sec=10
var home_sec=60
# Reglages utilisateur. Pages numerotees de 1 a 8.
var auto_mode=false
var rotation_pages=[1,2,3,4,5,6]
var min_light=40
var night_enabled=true
# [heure locale, %] en ordre croissant. Avant la premiere heure, derniere valeur.
var light_plan=[[7,60],[9,100],[19,80],[21,60],[22,40]]
var power_colors=true
var watts_limits=[500,1000,2000,4000]
var warn_pct=80 var danger_pct=95
var warn_load=true var warn_danger=true
var warn_tempo=true var warn_ecowatt=true var warn_lost=true
var stale_seconds=120
var show_marker=true var show_comparison=true
var show_hourly=true
var auto_prices=true var github_first=true
# Fin des reglages
if size(rotation_pages)==0 rotation_pages=[1] end
for p:rotation_pages if type(p) != 'int' || p<1 || p>8 raise 'value_error','rotation_pages: 1..8' end end
if rotation_sec<1 || home_sec<1 || min_light<1 || min_light>100 || stale_seconds<1 || warn_pct<1 || danger_pct<warn_pct || danger_pct>100 || size(watts_limits) != 4 raise 'value_error','reglages TIC' end
import json
import string
var values={}
var times={}
var last_frame=''
var online=nil
var got=false
var bad=0
var fields=['U1','I1','P1','W1','C','TDAY','PSUB']
var names=['tday','tmrw','day3','day4','day5','day6','day7']

# Releve et fraicheur
def put(k,v)
  if v==nil return end
  values[k]=v times[k]=tasmota.millis()
end
def fresh(k)
  if !times.contains(k) return nil end
  var age=tasmota.millis()-times[k]
  if age<0 || age>=stale_seconds*1000 return nil end
  return values[k]
end
def tic_num(v)
  return type(v)=='int' || type(v)=='real'
end
def color(v)
  if v=='Blanc' || v==2 return 1 end
  if v=='Bleu' || v==1 return 4 end
  if v=='Rouge' || v==3 return 2 end
  return 15
end
def eco(v)
  if v=='Normal' || v==1 return 3 end
  if v=='Orange' || v==2 return 16 end
  if v=='Rouge' || v==3 return 2 end
  return 15
end

# Index Tempo, historique et tarifs
var indices=['HC BLEU','HP BLEU','HC BLANC','HP BLANC','HC ROUGE','HP ROUGE']
var avg=[] var peaks=[]
for j:1..288 avg.push(nil) peaks.push(nil) end
var slot=0 var total_w=0 var samples=0
var week=[] var day0=nil var month0=nil var latest=nil
var billday=0 var billmonth=0 var ycost=nil
var index_time=0  # dernier CONTRACT complet de cette session
var seq=0 var pending=false var saved_at=0 var last_sample=0
var tag=mode+':'+source
var prefix='tic2_'+mode
var price_date='2026-08-01'
var price_state='LOCAL'
var checked=0 var next_try=0 var cache_version=0
var cache_files=['tic_tarifs.json','tic_tarifs_b.json']
var urls=['https://www.api-couleur-tempo.fr/api/tarifs','https://raw.githubusercontent.com/JC144/EDF_Simulateur_Prix/main/tarifs/historique/edf-tempo.json']
def month_len(y,m)
  if m==2 && y%4==0 && (y%100 != 0 || y%400==0) return 29 end
  return [31,28,31,30,31,30,31,31,30,31,30,31][m-1]
end
def valid_date(d)
  if type(d) != 'string' || size(d) != 10 || d<'2026-08-01' return false end
  var y=int(d[0..3]) var m=int(d[5..6]) var j=int(d[8..9])
  return m>=1 && m<=12 && j>=1 && j<=month_len(y,m) && d==string.format('%04d-%02d-%02d',y,m,j)
end
def valid_rates(v)
  if !isinstance(v,list) || size(v) != 6 return false end
  for x:v if !tic_num(x) || !(x>=0.01 && x<=3.0) return false end end
  return true
end
def decode_price(raw,k,today)
  var o=json.load(raw) var v=[] var d=nil
  if k==0
    d=o['dateDebut']
    for key:['bleuHC','bleuHP','blancHC','blancHP','rougeHC','rougeHP'] v.push(o[key]) end
  else
    var row=nil
    for a:o
      var dt=a['date']
      if valid_date(dt) && dt<=today && (d==nil || dt>d) d=dt row=a end
    end
    if row==nil return nil end
    for g:row['groups']
      if g['kvas'].find(9) != nil
        for c:['bleu','blanc','rouge']
          for h:['HC','HP'] v.push(g['rates'][c][h]/100.0) end
        end
        break
      end
    end
  end
  if valid_date(d) && d>=price_date && d<=today && valid_rates(v) return [d,v] end
end
def read_prices(i)
  var f=open(cache_files[i],'r') var raw=f.read() f.close()
  var p=json.load(raw)
  if isinstance(p,list) && size(p)==4 && type(p[0])=='int' && p[0]>0 && valid_date(p[1]) && valid_rates(p[2]) && type(p[3])=='int' && p[3]>0 return p end
end
def load_prices()
  for i:0..1
    try
      var p=read_prices(i)
      if p != nil && p[0]>cache_version && p[1]>=price_date
        cache_version=p[0] price_date=p[1] rates=p[2] checked=p[3] price_state='CACHE'
      end
    except .. end
  end
end
def fetch_prices(k)
  var w=nil var body=nil
  try
    w=webclient()
    w.begin(urls[k]) w.set_timeouts(3500,2500)
    var code=w.GET()
    if code==200 && w.get_size()<=12288 body=w.get_string() else print('TIC HTTPS',k,code) end
  except .. as err,msg print('TIC HTTPS',k,err,msg) end
  if w != nil try w.close() except .. end end
  if type(body)=='string' && size(body)<=12288 return body end
end
var offsets=[0.0,0.0,0.0,0.0]
def reprice(v)
  if latest != nil
    for i:0..5
      var factor=(rates[i]-v[i])/1000.0
      offsets[i%2]+=factor*(latest[i]-day0[i])
      offsets[2+i%2]+=factor*(latest[i]-month0[i])
    end
  end
  rates=v
end
def cost(start,part,monthly)
  if start==nil || latest==nil return nil end
  var j=monthly ? 2 : 0
  var eur=(part==1 ? 0.0 : offsets[j])+(part==2 ? 0.0 : offsets[j+1])
  for i:0..5
    if !tic_num(rates[i]) || rates[i]<=0 return nil end
    if latest[i]<start[i] return nil end
    if part==0 || (part==1 && i%2==1) || (part==2 && i%2==0)
      eur+=real(latest[i]-start[i])*rates[i]/1000.0
    end
  end
  if part==0 && include_subscription
    var d=tasmota.time_dump(billday*86400)
    eur+=subscription*(monthly ? d['day'] : 1)/real(month_len(d['year'],d['month']))
  end
  return string.format('%.2f',eur)
end
def billing(obj,day,ts)
  var arr=[] var reset=false
  for i:0..5
    var x=obj.find(indices[i])
    if type(x) != 'int' || x<0 return end
    arr.push(x)
    if latest != nil && x<latest[i] reset=true end
  end
  var dt=tasmota.time_dump(ts) var month=dt['year']*100+dt['month']
  if day != billday || reset
    # Ne pas imputer au nouveau jour une coupure a cheval sur minuit.
    var near=day==billday+1 && !reset && latest != nil && index_time>0 && ts>=index_time && ts-index_time<stale_seconds
    ycost=near ? cost(day0,0) : nil
    day0=near ? latest : arr
    offsets[0]=0.0 offsets[1]=0.0 billday=day
  end
  if month != billmonth || reset month0=day0 offsets[2]=0.0 offsets[3]=0.0 billmonth=month end
  latest=arr index_time=ts pending=true put('indexes',1)
end
def record_day(day,wh,c)
  if !tic_num(wh) || wh<0 || wh>999999 return end
  for row:week
    if row[0]==day row[1]=int(wh) if c != nil row[2]=c end return end
  end
  week.push([day,int(wh),c==nil ? 15 : c])
end
def advance(t)
  if t<=0 || t==slot return end
  var first=slot+1
  if t<slot || t-slot>=288 first=t-287 end
  for j:first..t avg[j%288]=nil peaks[j%288]=nil end
  slot=t total_w=0 samples=0
end
def collect(g,obj)
  var ts=tasmota.rtc('local')
  if ts<1700000000 return end
  var day=ts/86400
  advance(tasmota.rtc('utc')/300)
  if tic_num(obj.find('TDAY')) || tic_num(obj.find('YDAY')) pending=true end
  if g=='CONTRACT'
    billing(obj,day,ts)
    for row:week if row[0]==day row[2]=color(obj.find('tday')) end end
  elif g=='METER'
    var kept=[]
    for row:week if row[0]>=day-6 && row[0]<=day kept.push(row) end end
    week=kept
    record_day(day-1,obj.find('YDAY'),nil)
    record_day(day,obj.find('TDAY'),nil)
    var w=obj.find('W1')
    if tic_num(w) && w>=0 && w<=99999
      advance(tasmota.rtc('utc')/300)
      var j=slot%288
      if samples<10000 total_w+=int(w) samples+=1 end
      avg[j]=total_w/samples
      if peaks[j]==nil || w>peaks[j] peaks[j]=int(w) end
      last_sample=ts pending=true
    end
  end
end

# Sauvegardes alternees
def snapshot(n)
  var f=open(prefix+str(n%2)+'.json','r')
  var raw=f.read() f.close()
  var a=json.load(raw)
  if !isinstance(a,list) || (size(a) != 16 && size(a) != 19) || a[0] != tag || type(a[1]) != 'int' return nil end
  if size(a[3]) != 288 || size(a[4]) != 288 || size(a[7])>7 return nil end
  if a[15] != a[1] || a[1]<1 || a[1]%2 != n%2 return nil end
  for k:[2,5,6,11,12,14]
    if type(a[k]) != 'int' || a[k]<0 return nil end
  end
  if a[14] != a[2] || a[6]>10000 || a[5]>a[6]*99999 return nil end
  for k:[3,4,7] if !isinstance(a[k],list) return nil end end
  for i:0..287
    var x=a[3][i] var y=a[4][i]
    if x==nil && y==nil continue end
    if type(x) != 'int' || type(y) != 'int' || x<0 || y<x || y>99999 return nil end
  end
  for r:a[7]
    if !isinstance(r,list) || size(r) != 3 return nil end
    for v:r if type(v) != 'int' || v<0 return nil end end
    if r[1]>999999 || r[2]>15 return nil end
  end
  for k:8..10
    if a[k]==nil && a[10]==nil && a[11]==0 continue end
    if !isinstance(a[k],list) || size(a[k]) != 6 return nil end
    for x:a[k] if type(x) != 'int' || x<0 return nil end end
  end
  if a[13] != nil
    if type(a[13]) != 'string' || size(a[13])>14 return nil end
    for i:0..(size(a[13])-1) if string.find('0123456789.',a[13][i])<0 return nil end end
  end
  if size(a)==19
    if !valid_rates(a[16]) || !isinstance(a[17],list) || size(a[17]) != 4 || !valid_date(a[18]) return nil end
    for x:a[17] if !tic_num(x) return nil end end
  end
  return a
end
def restore()
  for n:0..1
    try
      var a=snapshot(n)
      if a != nil && a[1]>seq
        index_time=0
        seq=a[1] slot=a[2] avg=a[3] peaks=a[4] total_w=a[5] samples=a[6] week=a[7]
        day0=a[8] month0=a[9] latest=a[10] billday=a[11] billmonth=a[12] ycost=a[13] saved_at=a[14]
        offsets=[0.0,0.0,0.0,0.0]
        if size(a)==19 rates=a[16] offsets=a[17] price_date=a[18] end
      end
    except .. end
  end
  print('TIC historique: sauvegarde',seq)
end
def checkpoint()
  if slot==0 return end
  var n=seq+1
  try
    var data=json.dump([tag,n,slot,avg,peaks,total_w,samples,week,day0,month0,latest,billday,billmonth,ycost,slot,n,rates,offsets,price_date])
    var f=open(prefix+str(n%2)+'.json','w') f.write(data) f.close() data=nil
    var check=snapshot(n)
    if check != nil && check[1]==n
      seq=n saved_at=slot pending=false print('TIC sauvegarde OK',n)
    else print('TIC sauvegarde invalide') end
  except .. as err,msg print('TIC sauvegarde impossible',err,msg) end
end
def update_prices(force)
  var utc=tasmota.rtc('utc')
  if utc<1700000000 return end
  if !force && (utc<next_try || (utc>=checked && utc-checked<604800)) return end
  next_try=utc+21600
  var dt=tasmota.time_dump(tasmota.rtc('local'))
  var today=string.format('%04d-%02d-%02d',dt['year'],dt['month'],dt['day'])
  for k:(github_first ? [1,0] : [0,1])
    try
      var body=fetch_prices(k)
      if body==nil continue end
      var p=decode_price(body,k,today)
      if p==nil continue end
      var n=cache_version+1 var i=(n+1)%2
      var raw=json.dump([n,p[0],p[1],utc])
      var f=open(cache_files[i],'w') f.write(raw) f.close()
      var check=read_prices(i)
      if check==nil || json.dump(check) != raw continue end
      cache_version=n price_date=p[0] checked=utc
      reprice(p[1]) price_state=k==0 ? 'API OK' : 'GITHUB OK'
      print('TIC tarifs',price_state,price_date,rates)
      if pending || latest != nil checkpoint() end
      return
    except .. as err,msg print('TIC tarifs',k,err,msg) end
  end
  price_state='ECHEC - GRILLE CONSERVEE'
  print('TIC tarifs',price_state,price_date)
end

# Acquisition
def ingest(group,obj)
  if !isinstance(obj,map) return end
  if (group=='METER' || group=='CONTRACT') collect(group,obj) end
  if group=='ESP32'
    var temp=obj.find('Temperature')
    if tic_num(temp) && temp>=-50 && temp<150 put('temp',temp) end
  elif group=='METER'
    for keyname:fields
      var v=obj.find(keyname)
      if tic_num(v) && v>=0 && v<=999999 put(keyname,v) end
    end
    if tic_num(obj.find('W1')) && !got got=true print('TIC: METER W1 recu') end
  elif group=='CONTRACT'
    put('today',color(obj.find('tday'))) put('tomorrow',color(obj.find('tmrw')))
    var hour=obj.find('hour')
    put('tariff',hour=='Pleine' ? 'HP' : (hour=='Creuse' ? 'HC' : '--'))
  elif group=='TEMPO'
    var numeric=tic_num(obj.find('tday'))
    for i:0..6
      var k=numeric && i>=2 ? 'day'+str(i) : names[i]
      if obj.contains(k) put('T'+str(i),color(obj[k])) end
    end
  elif group=='ECOWATT'
    for i:0..2
      var e=i==0 ? 'tday' : (i==1 ? 'tmrw' : 'day2')
      var item=obj.find('day'+str(i))
      if isinstance(item,map) put('E'+str(i),eco(item.find('dval')))
      elif obj.contains(e) put('E'+str(i),eco(obj[e])) end
    end
  elif group=='STATE'
    var up=obj.find('UptimeSec')
    if type(up)=='int' && up>=0 put('up',str(up/86400)+'j '+string.format('%02d:%02d',(up/3600)%24,(up/60)%60)) end
    var heap=obj.find('Heap')
    if tic_num(heap) put('heap',heap) end
    var wifi=obj.find('Wifi')
    if isinstance(wifi,map) && tic_num(wifi.find('RSSI')) put('wifi',wifi['RSSI']) end
  end
end
def receive(topic,idx,payload,raw)
  if type(payload) != 'string' && type(idx)=='string' payload=idx end
  if type(payload) != 'string' return true end
  if topic==source+'LWT'
    if payload=='Offline' online=false values={} times={} got=false
    elif payload=='Online' online=true end
    return true
  end
  if online==false return true end
  try
    var packet=json.load(payload)
    if !isinstance(packet,map) bad+=1 return true end
    if topic==source+'STATE' ingest('STATE',packet)
    else
      for g:['METER','CONTRACT','TEMPO','ECOWATT','ESP32']
        if packet.contains(g) ingest(g,packet[g]) end
      end
    end
  except .. as err,msg
    bad+=1
  end
  return true
end

# Ecran, horloge et luminosite
var page=0
var idle=0
var clock_text=''
var days=['DI','LU','MA','ME','JE','VE','SA']
var last_slot=nil
var saved_day=nil
var check_time=0
var notice=0
def current_light()
  var r=tasmota.cmd('DisplayDimmer')
  if type(r)=='instance' && r.contains('DisplayDimmer') return int(r['DisplayDimmer']) end
  print('TIC: DisplayDimmer indisponible',r)
  return nil
end
def light(target,show)
  var old=current_light()
  if old==nil return false end
  if target<min_light target=min_light elif target>100 target=100 end
  if old  !=  target tasmota.cmd('DisplayDimmer '+str(target)) end
  var actual=current_light()
  if actual==nil return false end
  if show
    notice=3
    tasmota.cmd('DisplayText [Bi0Ci0x56y58R208:54Ci5x57y59u206:52:8f0s3Ci1x74y73]LUM '+str(actual)+'%')
  end
  return actual==target
end
def schedule_light()
  if !night_enabled
    if saved_day != nil && light(saved_day,false) saved_day=nil end
    last_slot=nil
    return
  end
  var ts=tasmota.rtc('local')
  if ts==nil || ts<1700000000 || size(light_plan)==0 return end
  var hr=tasmota.time_dump(ts)['hour']
  var chosen=light_plan[-1]
  for item:light_plan
    if hr<item[0] break end
    chosen=item
  end
  if last_slot==chosen[0] return end
  if saved_day==nil saved_day=current_light() end
  if saved_day != nil && light(chosen[1],false) last_slot=chosen[0] end
end
def show(s)
  tasmota.cmd('DisplayText '+s)
end
def two(n)
  return (n<10 ? '0' : '')+str(n)
end
def clock_now()
  var dt=tasmota.time_dump(tasmota.rtc('local'))
  if dt['year']<2024 return '--:--' end
  return two(dt['hour'])+':'+two(dt['min'])
end
def calendar(offset)
  return tasmota.time_dump(tasmota.rtc('local')+offset*86400)
end
def textval(k)
  var v=fresh(k)
  return v==nil ? '--' : str(v)
end
def numval(k,fmt)
  var v=fresh(k)
  return v==nil ? '--' : string.format(fmt,real(v))
end
def paint(k)
  var c=fresh(k)
  return c==nil ? 15 : c
end
def card(x,title,c)
  var label=c==1 ? 'BLANC' : (c==4 ? 'BLEU' : (c==2 ? 'ROUGE' : '--'))
  show('[Ci'+str(c)+'x'+str(x)+'y34U145:58:6Bi'+str(c)+(c==1 ? 'Ci0' : 'Ci1')+'f0s2x'+str(x+(145-12*size(title))/2)+'y43]'+title+'[s3x'+str(x+(145-18*size(label))/2)+'y65]'+label)
end
var last_top=''
var started=tasmota.millis()
var previous_alert=''
def power_color(w)
  if w==nil return 15 end
  if !power_colors return 3 end
  for i:0..3 if w<=watts_limits[i] return [4,3,7,16][i] end end
  return 2
end
def alert_info()
  if warn_lost && (online==false || (fresh('W1')==nil && (got || tasmota.millis()-started>=stale_seconds*1000))) return [2,'TIC ABSENTE'] end
  var va=fresh('P1') var sub=fresh('PSUB')
  var pct=(va==nil || sub==nil || sub<=0) ? 0 : int(100.0*va/sub)
  if warn_danger && pct>=danger_pct return [2,'RISQUE '+str(pct)+'%'] end
  if warn_ecowatt && fresh('E0')==2 return [2,'ECOWATT ROUGE'] end
  if warn_load && pct>=warn_pct return [16,'CHARGE '+str(pct)+'%'] end
  if warn_ecowatt && fresh('E0')==16 return [16,'ECOWATT ORANGE'] end
  if warn_tempo && fresh('tomorrow')==2 return [2,'DEMAIN ROUGE'] end
  return [0,'']
end
def alert_draw(full)
  var a=alert_info() var msg=a[1]
  if !full && previous_alert==msg return end
  previous_alert=msg
  show('[Bi0Ci'+str(a[0])+'x4y165R83:4x233y165R83:4]')
  if page==0
    show('[Bi0Ci0x5y148R310:16]')
    if msg != '' show('[Bi0Ci'+str(a[0])+'f0s2x'+str(160-6*size(msg))+'y148]'+msg) end
  end
end
var last_power='' var last_energy='' var last_hourly=''
def hourly()
  var w=fresh('W1') var col=fresh('today') var h=fresh('tariff')
  if !show_hourly || w==nil || (h != 'HP' && h != 'HC') return '' end
  var i=[4,1,2].find(col)
  if i==nil return '' end
  return string.format('%.2f',w*rates[i*2+(h=='HP' ? 1 : 0)]/1000.0)+' EUR/h'
end

# Pages du tableau de bord
def live_home(full)
  var a=paint('today') var z=paint('tomorrow')
  var tariff=textval('tariff')
  var top=str(a)+'/'+str(z)+tariff+str(online)
  if full || top != last_top
    last_top=top clock_text=clock_now()
    show('[Bi0f0s2Ci1x10y8]TEMPO[Ci7x120y8]'+tariff+'[Ci5x250y8]'+clock_text)
    card(10,"AUJOURD'HUI",a) card(165,'DEMAIN',z)
  end
  var power=textval('W1')+' W'
  var daily_wh=fresh('TDAY')
  var kwh=daily_wh==nil ? '--' : string.format('%.3f',real(daily_wh)/1000.0)
  if full || power != last_power
    last_power=power
    var sz=size(power)<=5 ? 5 : (size(power)<=7 ? 4 : 3)
    show('[Bi0Ci0x5y97R171:40f0Ci'+str(power_color(fresh('W1')))+'s'+str(sz)+'x8y98]'+power)
  end
  if full show('[Bi0Ci14f0s2x180y100]CONSO JOUR') end
  if full || kwh != last_energy
    last_energy=kwh
    show('[Bi0Ci0x178y121R142:21Ci1f0s2x180y123]'+kwh+' kWh')
  end
  var rate=hourly()
  if full || rate != last_hourly
    last_hourly=rate
    show('[Bi0Ci0x8y138R160:9Ci5f0s1x10y138]'+rate)
  end
end
def live_grid(partial)
  var sub=fresh('PSUB') var va=fresh('P1')
  var quota='--' var pct='--' var free='--' var width=0 var tint=3
  if sub != nil && sub>0
    quota=string.format('%g',real(sub)/1000.0)
    if va != nil
      var n=int(100.0*va/sub+0.5)
      pct=str(n) free=str(int(sub-va))
      width=int(300.0*va/sub+0.5)
      if width>300 width=300 end
      tint=100.0*va/sub>=danger_pct ? 2 : (100.0*va/sub>=warn_pct ? 16 : 3)
    end
  end
  var amps=numval('I1','%.2f')+' A'
  if partial show('[Bi0Ci0x210y4R110:20x5y91R310:21x5y136R310:25]') end
  show('[Bi0f0s2Ci1x10y6]INSTALLATION[Ci7x218y6]'+quota+' kVA[Ci5x10y29U145:56:6Ci7x165y29U145:56:6][Ci0Bi5x40y36]TENSION[s3x37y57]'+textval('U1')+' V[Bi7s2x184y36]INTENSITE[s3x'+str(165+(145-size(amps)*18)/2)+'y57]'+amps)
  show('[Bi0f0s2Ci1x10y94]'+textval('P1')+' VA[Ci'+str(tint)+'x258y94]'+pct+'%[Ci15x10y117R300:10][Ci5x10y139]LIBRE '+free+' VA[Ci1x226y139]FP '+numval('C','%.2f'))
  if width>0 show('[Ci'+str(tint)+'x10y117R'+str(width)+':10]') end
end
def tempo_view()
  var colors=[]
  for i:0..6 colors.push(paint('T'+str(i))) end
  show('[Bi0zf0s2Ci1x8y6]TEMPO RTE[Ci5x228y6]7 JOURS')
  var batch=''
  for i:0..6
    var dt=calendar(i) var x=8+44*i var c=colors[i]
    var valid=dt['year']>=2024
    var label=valid ? days[dt['weekday']] : '--'
    var date=valid ? two(dt['day']) : '--'
    batch+='[Ci'+str(c)+'x'+str(x)+'y32U40:61:5Bi'+str(c)+(c==1 ? 'Ci0' : 'Ci1')+'f0s2x'+str(x+8)+'y41]'+label+'[x'+str(x+8)+'y67]'+date
    if i%2==1 || i==6 show(batch) batch='' end
  end
  show('[Bi0Ci1f0s2x8y103]ECOWATT[Ci'+str(paint('E0'))+'x13y142K6Ci'+str(paint('E1'))+'x119y142K6Ci'+str(paint('E2'))+'x237y142K6][Ci1x26y135]AUJ.[x132y135]DEMAIN[x250y135]J+2')
end
var last_chart_w=''
def chart_value(full)
  var w=textval('W1')
  if full || w != last_chart_w
    last_chart_w=w
    show('[Bi0Ci0x215y5R104:19f0s2Ci'+str(power_color(fresh('W1')))+'x216y6]'+w+' W')
  end
end
def chart()
  var utc=tasmota.rtc('utc') var localtime=tasmota.rtc('local')
  if utc>=1700000000 advance(utc/300) end
  var high=0 var filled=0
  for v:peaks if v != nil filled+=1 if v>high high=v end end end
  var scale=(high/1000+1)*1000
  show('[Bi0f0s2Ci1x5y6]24H[Ci7x53y6]MAX '+(filled>0 ? str(high) : '--')+' W')
  chart_value(true)
  show('[Ci15x26y32h288x26y82h288x26y132h288x26y32v101x98y32v101x170y32v101x242y32v101x313y32v101][Ci14f0s1x1y30]'+str(scale/1000)+'k[x1y80]'+string.format('%.1f',scale/2000.0)+'k[x7y128]0')
  if filled==0 show('[Ci1Bi0f0s2x56y68]ATTENTE MESURES') end
  var line='[Ci5' var prev=nil
  for i:0..287
    var j=(slot+1+i)%288 var w=avg[j]
    if w==nil prev=nil continue end
    var x=26+i var y=132-w*100/scale
    if prev==nil line+='x'+str(x)+'y'+str(y)+'K1'
    else line+='x'+str(x-1)+'y'+str(prev)+'L'+str(x)+':'+str(y) end
    prev=y
    if size(line)>162 show(line+']') line='[Ci5' end
  end
  if size(line)>4 show(line+']') end
  if show_marker && prev != nil show('[Ci3x313y'+str(prev)+'K3]') end
  var axis=''
  for i:0..4
    var dt=tasmota.time_dump(localtime-86400+21600*i)
    axis+='[Bi0f0s1Ci1x'+str(10+69*i)+'y146]'+(localtime<1700000000 ? '--:--' : two(dt['hour'])+':'+two(dt['min']))
  end
  show(axis)
end
def history_week()
  var day=tasmota.rtc('local')/86400
  var high=1000 var sumwh=0 var count=0
  for r:week
    if r[0]>=day-6 && r[0]<=day
      if r[1]>high high=r[1] end
      sumwh+=r[1] count+=1
    end
  end
  show('[Bi0f0s2Ci1x9y6]CONSO 7 JOURS[Ci5x272y6]kWh[Ci15x8y112h304]')
  for i:0..6
    var x=10+i*44 var dt=calendar(i-6) var label='--' var h=0 var c=15
    for r:week
      if r[0]==day+i-6
        h=r[1]*64/high c=r[2] label=str((r[1]+500)/1000)
      end
    end
    if h>0 show('[Ci'+str(c)+'x'+str(x)+'y'+str(112-h)+'R34:'+str(h)+']') end
    show('[Bi0Ci1f0s2x'+str(x+17-6*size(label))+'y'+str(94-h)+']'+label+'[x'+str(x+5)+'y117]'+(dt['year']>=2024 ? days[dt['weekday']] : '--'))
  end
  var today=nil var yesterday=nil
  for r:week
    if r[0]==day today=r[1] elif r[0]==day-1 yesterday=r[1] end
  end
  if show_comparison && today != nil && yesterday != nil && yesterday>0
    var pct=int(100.0*today/yesterday+0.5)
    show('[Bi0f0s1Ci14x10y141]MOYENNE[Ci5x10y152]'+string.format('%.2f',sumwh/1000.0/count)+' kWh[Ci14x177y141]PART DU TOTAL D HIER[Ci1x177y152]'+str(pct)+'%')
    return
  end
  show('[Bi0f0s2Ci5x10y143]MOYENNE[Ci1x176y143]'+(count>0 ? string.format('%.2f',sumwh/1000.0/count) : '--')+' kWh')
end
def euro(v)
  return v==nil ? '--' : v
end
def bill_view()
  var current=billday==tasmota.rtc('local')/86400 && fresh('indexes') != nil
  var now=current ? cost(day0,0) : nil
  if now==nil
    var wh=fresh('TDAY')
    show('[Bi0f0s2Ci1x10y8]BUDGET[Ci7x10y49]'+(current ? 'TARIFS A RENSEIGNER' : 'ATTENTE INDEX')+'[Ci5x10y90]CONSO JOUR[Ci1s3x10y119]'+(wh==nil ? '--' : string.format('%.3f',wh/1000.0))+' kWh')
    return
  end
  show("[Bi0f0s2Ci1x10y6]BUDGET EUR[Ci7x172y6]EST. PARTIEL[Ci5x10y30U145:57:6Ci1x165y30U145:57:6][Bi5Ci0x17y38]AUJOURD'HUI[s3x28y60]"+now+"[Bi1s2x214y38]HIER[s3x185y60]"+euro(ycost))
  show('[Bi0f0s2Ci7x10y95]HEURES PLEINES[x200y95]'+euro(cost(day0,1))+'[Ci5x10y119]HEURES CREUSES[x200y119]'+euro(cost(day0,2))+'[Ci1x10y143]MOIS EN COURS[x200y143]'+euro(cost(month0,0,true)))
end
var last_age=''
def diag_age(full)
  var elapsed=tasmota.rtc('local')-last_sample
  var age=last_sample==0 || elapsed<0 ? '--' : str(elapsed)
  if !full && age==last_age return end
  last_age=age
  show('[Bi0Ci0x10y96R154:16Ci1f0s2x10y96]TIC '+age+'s')
end
def diag_view()
  var st=online==false ? 'OFFLINE' : (fresh('W1')==nil ? 'ATTENTE' : 'OK')
  show('[Bi0f0s2Ci1x10y6]v2.4.2 '+mode+'[Ci7x202y6]'+st+'[Ci3x10y30U145:57:6Ci7x165y30U145:57:6][Bi3Ci0x58y38]WIFI[s3x46y60]'+textval('wifi')+' %[Bi7s2x208y38]ESP32[s3x184y60]'+numval('temp','%.1f')+' C')
  diag_age(true)
  show('[Bi0f0s2Ci5x166y96]RAM '+textval('heap')+' Ko[Ci1x10y120]UPTIME '+textval('up')+'[Ci14x10y144]ERR '+str(bad)+'[x158y144]SAVE '+str(seq))
end
def prices_view()
  var colors=[4,1,2]
  var sel=fresh('today') var period=fresh('tariff')
  show('[Bi0f0s2Ci1x8y6]TEMPO EUR/kWh[Ci5x185y6]'+price_date+'[Ci14x126y31]HC[x232y31]HP')
  for i:0..2
    var y=52+i*30
    show('[Bi0f0s2Ci'+str(colors[i])+'x7y'+str(y)+'U82:25:4Bi'+str(colors[i])+(i==1 ? 'Ci0' : 'Ci1')+'x18y'+str(y+5)+']'+['BLEU','BLANC','ROUGE'][i])
    for j:0..1
      var x=104+106*j
      var on=online != false && sel==colors[i] && period==['HC','HP'][j]
      var box=on ? 'Ci3x'+str(x-7)+'y'+str(y)+'U88:25:4Bi3Ci0' : 'Bi0Ci1'
      show('[f0s2'+box+'x'+str(x)+'y'+str(y+5)+']'+string.format('%.4f',rates[2*i+j]))
    end
  end
  show('[Bi0Ci5f0s2x8y143]'+price_state)
end

# Navigation et rafraichissement
var active=[0,1,2,3,4,5,6,7]
var pos=0
def step(direction,automatic)
  if automatic
    var i=pos<size(rotation_pages) && rotation_pages[pos]==page+1 ? pos : rotation_pages.find(page+1)
    pos=i==nil ? 0 : (i+1)%size(rotation_pages)
    page=rotation_pages[pos]-1
  else
    page=(page+size(active)+direction)%size(active)
  end
end
def signature()
  var sig=str(page)
  if page==1 sig+=str(tasmota.rtc('utc')/300)+str(last_sample/30)+str(fresh('W1')==nil)
  elif page==3 sig+=str(last_sample/30)+str(fresh('indexes')==nil)+str(billday)
  elif page==5
    sig+=str(tasmota.rtc('local')/86400)+':'+str(billday)+str(fresh('indexes')==nil)+str(latest)
    if fresh('indexes')==nil sig+=textval('TDAY') end
  elif page==2
    for k:fields if k != 'W1' && k != 'TDAY' sig+=':'+textval(k) end end
  elif page==4
    sig+=str(calendar(0)['day'])
    for i:0..6 sig+=str(paint('T'+str(i)))+':' end
    for i:0..2 sig+=str(paint('E'+str(i)))+':' end
  elif page==6
    sig+=textval('temp')+textval('up')+str(last_sample)+str(online)+textval('heap')+textval('wifi')+str(fresh('W1') != nil)+str(bad)
  end
  if page==7 sig+=str(fresh('today'))+str(fresh('tariff'))+str(online)+price_state+price_date+str(rates) end
  return sig
end
def draw(partial)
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
    end
  end
  var bar='[Bi0'
  for i:0..(size(active)-1)
    bar+=(active[i]==page ? (auto_mode ? 'Ci3' : 'Ci5') : 'Ci15')+'x'+str(98+i*16)+'y167R12:2'
  end
  tasmota.cmd('DisplayText '+bar+']')
  alert_draw(true)
end
def key(v,delta)
  print('TIC state',v,'sens',delta)
  if int(v)==3
    idle=0
    var n=current_light()
    if n  !=  nil light(n-delta*20,true) end
    return
  elif int(v)==10
    step(delta,false)
  elif int(v)==11
    if delta<0 page=0 auto_mode=false else auto_mode = !auto_mode end
  else
    return
  end
  idle=0
  draw()
end
def refresh_tick()
  if notice>0
    notice-=1
    if notice==0 draw() end
  end
  if notice==0 && last_frame != ''
    if page==0 live_home(false)
    elif last_frame != signature() draw(true)
    elif page==1 chart_value(false)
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
def tick()
  try refresh_tick() except .. as err,msg print('TIC tick',err,msg) end
  tasmota.set_timer(1000,tick)
end

# Initialisation
restore()
var baseline=rates
load_prices()
var recovered=rates rates=baseline reprice(recovered)
tasmota.add_rule('Event#TicTarifs',def(v) if str(v)=='1' tasmota.set_timer(100,def() update_prices(true) end) end end)
import mqtt
for k:['LIVE','SENSOR','RTE','LWT','STATE'] mqtt.subscribe(source+k,receive) end
print('TIC: abonnements demandes',source)
tasmota.add_rule('Button2#State',def(v) key(v,-1) end)
tasmota.add_rule('Button1#State',def(v) key(v,1) end)
tasmota.add_rule('Event#TicUp',def(v) key(v,-1) end)
tasmota.add_rule('Event#TicDown',def(v) key(v,1) end)
tasmota.add_rule('Event#TicPage',def(v)
  var n=int(v)
  if n>=1 && n<=8 page=n-1 auto_mode=false idle=0 draw() end
end)
tasmota.add_rule('Event#TicNight',def(v)
  if str(v)=='1' || str(v)=='0'
    last_slot=nil night_enabled=(str(v)=='1')
    schedule_light()
  end
end)
tasmota.add_rule('Event#TicSave',def(v) if str(v)=='1' checkpoint() end end)
tasmota.set_timer(1000,tick)
tasmota.set_timer(2500,draw)
print('TIC v2.4.2 MQTT : pret')