# Trier le total et les valeurs par phase. PSUB et PMAX sont par phase.
def meter(obj)
  var ph=obj.find('PH',fresh('PH'))==3 ? 3 : 1
  var high=0 var ok=true
  for k:['P','W']
    var sum=0 var all=true
    for i:1..ph
      var key=k+str(i) var v=obj.find(key)
      if !tic_num(v) || v<0 || v>99999 all=false continue end
      put('L'+key,v) sum+=v
      if k=='P' && v>high high=v end
    end
    if k=='P' ok=all end
    var total=obj.find(k,all ? sum : nil)
    if tic_num(total) && total>=0 && total<=99999 put(k+'1',total)
    else times.remove(k+'1') end
  end
  for k:fields
    if k=='P1' || k=='W1' continue end
    var v=obj.find(k)
    if tic_num(v) && v>=0 && v<=999999 put(k,v)
    elif k=='PMAX' || k=='PW' || k=='PTDAY' || k=='PP' times.remove(k) end
  end
  put('PH',ph)
  var ts=tasmota.rtc('local')
  record_voltage(ts,obj.find('U1'))
  if rt['day'] != ts/86400 rt['day']=ts/86400 rt['top']=0 rt['topAt']=0 rt['count']=0 end
  var va=fresh('P1') var w=fresh('W1')
  if va != nil && va>=rt['top'] && ts>=1700000000 rt['top']=va rt['topAt']=ts end
  if ph==1 high=va elif !ok high=nil end
  if high != nil put('high',high) else times.remove('high') end
  limit_state(high,fresh('PSUB'),fresh('PMAX'))
  var stamp=tasmota.millis() var diff=stamp-rt['tick']
  if w != nil && !got got=true print('TIC: METER W1 recu') end
  if rt['tick']>0 && diff>=0 && diff<1200 && w==rt.find('lastW') && va==rt['lastVA'] && obj.find('TDAY')==rt.find('dayWh')
    rt['skipped']+=1 return
  end
  if w != nil
    if rt['tick']>0 && diff>0 rt['period']=diff/1000 end
    rt['tick']=stamp rt['lastW']=w rt['lastVA']=va rt['dayWh']=obj.find('TDAY')
    obj['W1']=w
  else obj.remove('W1') end
  collect('METER',obj)
end

# Acquisition
def ingest(group,obj)
  if !isinstance(obj,map) return end
  if group=='CONTRACT' && collect(group,obj)==false return end
  if group=='ESP32'
    var temp=obj.find('Temperature')
    if tic_num(temp) && temp>=-50 && temp<150 put('temp',temp) end
  elif group=='METER' meter(obj)
  elif group=='ALERT' alarm(obj)
  elif group=='CONTRACT'
    put('active',color(obj.find('color')))
    put('today',color(obj.find('tday'))) put('tomorrow',color(obj.find('tmrw')))
    var hour=obj.find('hour')
    if kind=='EJP'
      var period=obj.find('period')
      put('ejp',period=='Pointe Mobile' || obj.find('profile')=='PM..' ? 'PM' : (period=='Normale' || obj.find('profile')=='HN..' ? 'HN' : '--'))
    end
    put('tariff',hour=='Pleine' ? 'HP' : (hour=='Creuse' ? 'HC' : '--'))
  elif group=='CAL'
    put('cal',color(obj.find('level')))
    var hp=obj.find('hp')
    put('calhour',hp==1 ? 'HP' : (hp==0 ? 'HC' : '--'))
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

#@local
def local_group(g)
  tasmota.add_rule('Tele#'+g,def(v)
    try ingest(g,v) except .. as err,msg bad+=1 print('TIC local',g,err,msg) end
  end)
end
#@end
#@mqtt
import mqtt
# Comparer les messages dates dans leur base locale (ou UTC si Z).
def time_packet(packet)
  if !packet.contains('Time') return true end
  var s=packet['Time'] var utc=tasmota.rtc('utc')
  if utc<1700000000 return false end
  var ts=0
  if type(s)=='int' ts=s
  elif type(s)=='string' && size(s)>=19
    var y=int(s[0..3]) var m=int(s[5..6]) var d=int(s[8..9])
    var h=int(s[11..12]) var mi=int(s[14..15]) var sc=int(s[17..18])
    if y<2023 || y>2037 || m<1 || m>12 || d<1 || d>month_len(y,m) || h>23 || mi>59 || sc>59 return false end
    if string.format('%04d-%02d-%02dT%02d:%02d:%02d',y,m,d,h,mi,sc) != s[0..18] return false end
    var days=(y-1970)*365+(y-1969)/4+d-1
    for i:1..(m-1) days+=month_len(y,i) end
    ts=days*86400+h*3600+mi*60+sc
    if size(s)==19 ts-=tasmota.rtc('local')-utc
    elif size(s)==25 && (s[19]=='+' || s[19]=='-') && s[22]==':'
      ts-=(s[19]=='+' ? 1 : -1)*(int(s[20..21])*3600+int(s[23..24])*60)
    elif s[19..] != 'Z' return false end
  else return false end
  if ts<utc-stale_seconds || ts>utc+30 || ts<rt['ts'] return false end
  rt['ts']=ts return true
end
def receive(topic,idx,payload,raw)
  if type(payload) != 'string' && type(idx)=='string' payload=idx end
  if type(payload) != 'string' return true end
  if topic==source+'LWT'
    if payload=='Offline' online=false forget_data()
    elif payload=='Online' online=true end
    return true
  end
  if online==false return true end
  try
    var packet=json.load(payload)
    if !isinstance(packet,map) bad+=1 return true end
    if !time_packet(packet) rt['skipped']+=1 return true end
    if topic==source+'STATE' ingest('STATE',packet)
    else
      for g:['METER','CONTRACT','TEMPO','ECOWATT','ESP32','CAL','ALERT']
        if packet.contains(g) ingest(g,packet[g]) end
      end
    end
  except .. as err,msg
    bad+=1
  end
  return true
end
#@end

def tariff_now()
  var key=fresh('tariff')
  if key=='HC' || key=='HP' return key end
  return fresh('calhour')
end
def active_color()
  var c=fresh('active')
  return c==nil || c==15 ? fresh('cal') : c
end
def announcement(n)
  var c=fresh(n==0 ? 'today' : 'tomorrow')
  return c==nil ? 15 : c
end
def mismatch()
  var a=announcement(1) var b=fresh('T1')
  return a != 15 && b != nil && b != 15 && a != b
end
def rate_index()
  var h=tariff_now()
  if kind=='BASE' return fresh('indexes')==nil ? nil : 1 end
  if kind=='EJP' return fresh('ejp')=='PM' ? 1 : (fresh('ejp')=='HN' ? 0 : nil) end
  if h != 'HC' && h != 'HP' return nil end
  if kind=='HCHP' return h=='HC' ? 0 : 1 end
  if kind != 'TEMPO' return nil end
  var i=[4,1,2].find(active_color())
  return i==nil ? nil : i*2+(h=='HP' ? 1 : 0)
end
