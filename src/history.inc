# Les tableaux rapides (15 min / 1 h / 6 h) restent en RAM. Tranches UTC.
var rings=[]
for span:[5,20,90,300]
  var cap=span==90 ? 240 : (span==300 ? 288 : 180)
  var row=[] row.resize(cap)
  if span==300
    # La serie persistante emploie directement avg et peaks, sans tampon double.
    rings.push({'t':0,'step':span,'at':row})
  else
    rings.push({'t':0,'step':span,'n':0,'sum':0,'a':row,'peak':row[0..-1],'at':row[0..-1]})
  end
end
var volt=[] volt.resize(288)
var hist={'daily':{},'months':{},'byhour':{},'floor':{},'night':[],'last':0,'lastVA':0,'weekAt':0,'nightDay':0,'trend':0,'low':nil,'high':nil}
def ring_add(r,utc,w)
  var t=utc/r['step'] var a=r['a'] var n=size(a) var j=t%n
  if r['t'] != t
    var b=r['t']+1
    if t<r['t'] || t-b>=n b=t-n+1 end
    for k:b..t a[k%n]=nil r['peak'][k%n]=nil r['at'][k%n]=nil end
    r['t']=t r['n']=0 r['sum']=0
  end
  r['n']+=1 r['sum']+=int(w) a[j]=r['sum']/r['n']
  if r['peak'][j]==nil || r['peak'][j]<w r['peak'][j]=int(w) r['at'][j]=tasmota.rtc('local')%86400 end
end
def remember_day(day,wh)
  if type(wh) != 'int' || wh<0 || wh>999999 return end
  var k=str(day) var old=hist['daily'].find(k)
  if old==wh return end
  var today=tasmota.rtc('local')/86400
  if day>today || day<today-399 return end
  var dt=tasmota.time_dump(day*86400) var m=dt['year']*12+dt['month']-1
  var months=hist['months'] var id=str(m)
  if !months.contains(id) months[id]=[0,0] end
  if old==nil months[id][1]+=1 old=0 end
  months[id][0]+=wh-old hist['daily'][k]=wh
end
def prune_hist(day)
  var dt=tasmota.time_dump(day*86400) var m=dt['year']*12+dt['month']-1
  for pair:[['daily',day-399],['byhour',day-7],['floor',day-6],['months',m-11]]
    var obj=hist[pair[0]] var gone=[]
    for key:obj.keys() if int(key)<pair[1] gone.push(key) end end
    for key:gone obj.remove(key) end
  end
end
def same_record(day,hr,wh,replace)
  if type(wh) != 'int' || wh<0 || wh>999999 || hr<0 || hr>23 return end
  var k=str(day) var h=hist['byhour']
  if !h.contains(k) var row=[] row.resize(24) h[k]=row end
  if replace || h[k][hr]==nil h[k][hr]=wh end
end
def series_data(ts,wh,w)
  var day=ts/86400 var hour=ts/3600%24 var utc=tasmota.rtc('utc')
  if ts%3600<stale_seconds same_record(day,hour,wh,false) end
  for i:0..2 ring_add(rings[i],utc,w) end
  var q=rings[1] var now=q['t'] var trend=0 var short=0 var long=0 var cnt=0
  for j:0..5
    var a=q['a'][(now-j)%180]
    if a==nil continue end
    if j<3 short+=a else long+=a end cnt+=1
  end
  if cnt==6 && (short-long>150 || long-short>150) trend=short>long ? 1 : -1 end
  hist['trend']=trend
  # 20e percentile des moyennes de 5 min de 01:00 a 05:00 ; au moins 2 h couvertes.
  if hist['last']==slot return end
  hist['last']=slot
  if ts%86400>3600 && ts%86400<=18000 && avg[(slot-1)%288] != nil
    var buf=hist['night'] var a=avg[(slot-1)%288] var j=0
    while j<size(buf) && a>=buf[j] j+=1 end
    if size(buf)<60 buf.insert(j,a) end
    if size(buf)>=24 hist['floor'][str(day)]=buf[size(buf)/5] end
  end
end
#@local
var native_state={'seen':0,'day':0,'base':nil,'run':cfg['native'],'anchors':{}}
def native_row(day,hour,total,indexes)
  var today=tasmota.rtc('local')/86400
  if !inside(day,today-400,today) || !inside(hour,0,23) || type(total) != 'int' || total<0 return end
  # 23 signifie la fin de la tranche 23 h - minuit, pas son debut.
  var s=native_state
  if s['day']==day && total>=s['base']
    var used=total-s['base']
    if day>=today-7 && hour<23 same_record(day,hour+1,used,false) end
    if hour==23 && !hist['daily'].contains(str(day)) remember_day(day,used) end
  end
  if hour==23
    s['base']=total s['day']=day+1
    if day+1>=today-7 same_record(day+1,0,0,false) end
    if indexes != nil && day>=today-32
      var first=today-tasmota.time_dump(today*86400)['day']+1
      if day+1==first || day+1==today s['anchors'][str(day+1)]=indexes end
    end
  end
  s['seen']+=1
end
# Index Tempo de minuit uniquement. Ne pas revaloriser une periode deja corrigee.
def native_budget()
  var a=native_state['anchors']
  if kind != 'TEMPO' || !size(a) || fresh('indexes')==nil || latest==nil || billday != tasmota.rtc('local')/86400 return end
  var first=billday-tasmota.time_dump(billday*86400)['day']+1
  for d:[billday,first]
    var k=str(d) var base=a.find(k)
    if base==nil continue end
    a.remove(k)
    var ok=true
    for i:0..5 if base[i]>latest[i] ok=false end end
    if !ok continue end
    if d==billday && bill['state'] != 'COMPLET' && !bill['changed'] && offsets[0]==0 && offsets[1]==0
      day0=base bill['state']='COMPLET' bill['dayAt']=d*86400 pending=true
    end
    if d==first && !bill['monthly'] && offsets[2]==0 && offsets[3]==0
      month0=base bill['monthly']=true bill['monthAt']=d*86400 pending=true
    end
  end
end
#@end
def record_day(day,wh,c)
  if !tic_num(wh) || wh<0 || wh>999999 return end
  remember_day(day,int(wh))
  for row:week
    if row[0]==day row[1]=int(wh) if c != nil row[2]=c end return end
  end
  week.push([day,int(wh),c==nil ? 15 : c])
end
def advance(t)
  if t<=0 || t==slot return end
  var first=slot+1
  if t<slot || t-slot>=288 first=t-287 end
  for j:first..t avg[j%288]=nil peaks[j%288]=nil volt[j%288]=nil rings[3]['at'][j%288]=nil end
  slot=t total_w=0 samples=0
end
# La tension peut varier a puissance constante, ou arriver seule.
def record_voltage(ts,u)
  if ts<1700000000 return end
  var day=ts/86400
  if day != hist['nightDay']
    hist['nightDay']=day hist['night']=[] hist['low']=nil hist['high']=nil prune_hist(day)
  end
  if !tic_num(u) || u<=0 || u>=500 return end
  advance(tasmota.rtc('utc')/300)
  if hist['low']==nil || u<hist['low'] hist['low']=u end
  if hist['high']==nil || u>hist['high'] hist['high']=u end
  volt[slot%288]=int(u) pending=true
end
def collect(g,obj)
  var ts=tasmota.rtc('local')
  if ts<1700000000 return end
  var day=ts/86400
  advance(tasmota.rtc('utc')/300)
  if tic_num(obj.find('TDAY')) || tic_num(obj.find('YDAY')) pending=true end
  if g=='CONTRACT'
    if !billing(obj,day,ts) return false end
    for row:week if row[0]==day row[2]=color(obj.find('tday')) end end
    return true
  elif g=='METER'
    var kept=[]
    for row:week if row[0]>=day-6 && row[0]<=day kept.push(row) end end
    week=kept
    record_day(day-1,obj.find('YDAY'),nil)
    record_day(day,obj.find('TDAY'),fresh('today'))
    var w=obj.find('W1')
    if tic_num(w) && w>=0 && w<=99999
      advance(tasmota.rtc('utc')/300)
      var j=slot%288
      if samples<10000 total_w+=int(w) samples+=1 end
      avg[j]=total_w/samples
      if peaks[j]==nil || w>peaks[j] peaks[j]=int(w) rings[3]['at'][j]=ts%86400 end
      series_data(ts,obj.find('TDAY'),w)
      last_sample=ts pending=true
    end
  end
end
