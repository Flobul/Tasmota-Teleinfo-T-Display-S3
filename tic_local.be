# TIC v3.0.0 LOCAL | T-Display-S3 | tic_local.be
# Genere par tools/build.py - modifier src/ ou tic_config.json.
var mode='LOCAL'
# EUR TTC/kWh : HC bleu, HP bleu, HC blanc, HP blanc, HC rouge, HP rouge
# EDF Tempo TTC 2026-08-01 | https://raw.githubusercontent.com/JC144/EDF_Simulateur_Prix/main/tarifs/historique/edf-tempo.json
var rates=[0.1356,0.1654,0.1536,0.1921,0.1615,0.7295]
# Option 9 kVA : EUR/mois, prorata jours calendaires, a ajuster au contrat
var include_subscription=false
var subscription=19.70
var rotation_sec=10
var home_sec=60
# Reglages utilisateur. Pages numerotees de 1 a 11.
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

import json
import string
# Validation integrale avant ecriture ; le dernier fichier valide reste recuperable.
def defaults()
  var c={'zoom':1440,'history':7,'visible':[1,2,3,4,5,6,7,8,9,10,11],'budget':0,'load_kwh':1,'native':false,
    'base':[],'hchp':[],'ejp':[],'tempo':[],'kind':'AUTO','hours':[],'web':true,'view':0,
    'rotation_pages':rotation_pages,'rotation_sec':rotation_sec,'home_sec':home_sec,'auto_mode':auto_mode,
    'night_enabled':night_enabled,'light_plan':light_plan,'warn_pct':warn_pct,'danger_pct':danger_pct,
    'subscription':subscription,'include_subscription':include_subscription,'auto_prices':auto_prices,
    'stale_seconds':stale_seconds,'watts_limits':watts_limits,'warn_load':warn_load,'warn_danger':warn_danger,
    'warn_tempo':warn_tempo,'warn_ecowatt':warn_ecowatt,'warn_lost':warn_lost,'show_hourly':show_hourly}
  return c
end
def inside(v,a,b) return type(v)=='int' && v>=a && v<=b end
def cfg_validate(params)
  if !isinstance(params,map) return nil end
  var c=defaults()
  for k:params.keys()
    if !c.contains(k) return nil end
    var x=params[k]
    if type(c[k])=='bool' && type(x) != 'bool' return nil end
    if isinstance(c[k],list) && !isinstance(x,list) return nil end
    c[k]=x
  end
  for entry:[['budget',0,100000],['subscription',0,999],['load_kwh',0.01,1000]]
    var v=c[entry[0]]
    if (type(v) != 'int' && type(v) != 'real') || !(v>=entry[1] && v<=entry[2]) return nil end
  end
  if [15,60,360,1440].find(c['zoom'])==nil || [7,30,12].find(c['history'])==nil || !inside(c['view'],0,2) return nil end
  if !inside(c['rotation_sec'],3,600) || !inside(c['home_sec'],5,3600) || !inside(c['stale_seconds'],10,900) return nil end
  if !inside(c['warn_pct'],5,99) || !inside(c['danger_pct'],c['warn_pct']+1,100) return nil end
  var pages=c['visible']
  if size(pages)==0 || size(pages)>11 || pages[0] != 1 || size(c['rotation_pages'])==0 || size(c['rotation_pages'])>24 return nil end
  var found=[]
  for p:pages
    if !inside(p,1,11) || found.find(p) != nil return nil end
    found.push(p)
  end
  for p:c['rotation_pages'] if !inside(p,1,11) return nil end end
  if size(c['light_plan'])==0 || size(c['light_plan'])>24 || size(c['watts_limits']) != 4 return nil end
  var prev=-1
  for pair:c['light_plan']
    if !isinstance(pair,list) || size(pair) != 2 || !inside(pair[0],prev+1,23) || !inside(pair[1],40,100) return nil end
    prev=pair[0]
  end
  prev=0
  for n:c['watts_limits'] if !inside(n,prev+1,99999) return nil end prev=n end
  if ['AUTO','TEMPO','BASE','HCHP','EJP'].find(c['kind'])==nil return nil end
  for kv:[['base',1],['hchp',2],['ejp',2],['tempo',6]]
    var v=c[kv[0]]
    if size(v)>0 && size(v) != kv[1] return nil end
    for a:v if (type(a) != 'real' && type(a) != 'int') || !(a>=0.01 && a<=3) return nil end end
  end
  if size(c['hours']) != 0 && (size(c['hours']) != 2 || !inside(c['hours'][0],0,23) || !inside(c['hours'][1],0,23) || c['hours'][0]==c['hours'][1]) return nil end
  return c
end
def cfg_read(file)
  try
    var f=open(file,'r') var raw=f.read(4097) f.close()
    if size(raw)<=4096 return cfg_validate(json.load(raw)) end
  except .. end
end
def cfg_load()
  for file:['tic_config.json','tic_config_b.json']
    var c=cfg_read(file)
    if c != nil return c end
  end
  return defaults()
end
def apply_settings(params)
  try
    var c=cfg_validate(params)
    if c==nil return false end
    var old=cfg_read('tic_config.json')
    if old != nil
      var b=open('tic_config_b.json','w') b.write(json.dump(old)) b.close()
      if cfg_read('tic_config_b.json')==nil return false end
    end
    var raw=json.dump(c)
    var f=open('tic_config.json','w') f.write(raw) f.close()
    var r=open('tic_config.json','r') var z=r.read(4097) r.close()
    return raw==z && cfg_read('tic_config.json') != nil
  except .. return false end
end
var cfg=cfg_load()
rotation_pages=cfg['rotation_pages']
rotation_sec=cfg['rotation_sec']
home_sec=cfg['home_sec']
auto_mode=cfg['auto_mode']
night_enabled=cfg['night_enabled']
light_plan=cfg['light_plan']
warn_pct=cfg['warn_pct']
danger_pct=cfg['danger_pct']
subscription=cfg['subscription']
include_subscription=cfg['include_subscription']
auto_prices=cfg['auto_prices']
stale_seconds=cfg['stale_seconds']
watts_limits=cfg['watts_limits']
warn_load=cfg['warn_load']
warn_danger=cfg['warn_danger']
warn_tempo=cfg['warn_tempo']
warn_ecowatt=cfg['warn_ecowatt']
warn_lost=cfg['warn_lost']
show_hourly=cfg['show_hourly']
var zoom=cfg['zoom'] var horizon=cfg['history'] var cursor=-1 var view=cfg['view']
var online=nil
var values={}
var times={}
var last_frame=''
var got=false
var bad=0
var fields=['U1','I1','P1','W1','C','TDAY','PSUB','PMAX','PH','ISUB','PW','PP','PTDAY','PYDAY','PC','PAVG','U2','U3','I2','I3']
var names=['tday','tmrw','day3','day4','day5','day6','day7']

# Releve et fraicheur. Les annonces et les cumuls changent de date a minuit,
# contrairement a la couleur tarifaire active qui peut couvrir deux dates.
def dated(k)
  return k=='today' || k=='tomorrow' || k=='TDAY' || k=='PTDAY' || k=='PYDAY'
end
def put(k,v)
  if v==nil return end
  values[k]=v times[k]=tasmota.millis()
  if dated(k) || (size(k)==2 && (k[0]=='T' || k[0]=='E')) times['day'+k]=tasmota.rtc('local')/86400 end
end
def fresh(k)
  if !times.contains(k) return nil end
  var age=tasmota.millis()-times[k]
  var maxage=stale_seconds
  if dated(k) && times.find('day'+k) != tasmota.rtc('local')/86400 return nil end
  if size(k)==2 && (k[0]=='T' || k[0]=='E')
    if times.find('day'+k) != tasmota.rtc('local')/86400 return nil end
    maxage=21600
  end
  if age<0 || age>=maxage*1000 return nil end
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
  if v=='Décarboné' || v=='Decarbone' || v==0 return 5 end
  if v=='Normal' || v==1 return 3 end
  if v=='Alerte' || v=='Orange' || v==2 return 16 end
  if v=='Coupure' || v=='Rouge' || v==3 return 2 end
  return 15
end

# Index Tempo, historique et tarifs
var kind=cfg['kind']
var bill={'state':'PARTIEL','monthAt':0,'dayAt':0,'changed':false,'previous':nil,'type':'','monthly':false}
var indices=['HC BLEU','HP BLEU','HC BLANC','HP BLANC','HC ROUGE','HP ROUGE']
var avg=[] var peaks=[]
for j:1..288 avg.push(nil) peaks.push(nil) end
var slot=0 var total_w=0 var samples=0
var week=[] var day0=nil var month0=nil var latest=nil
var billday=0 var billmonth=0 var ycost=nil
var index_time=0  # dernier CONTRACT complet de cette session
var seq=0 var pending=false var saved_at=0 var last_sample=0

var tag='LOCAL:TIC'

var prefix='tic3_'+mode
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
      if g['kvas'].find(int(fresh('PSUB')*fresh('PH')/1000)) != nil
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
  if size(cfg['tempo'])>0 return end
  if latest != nil && (kind=='TEMPO' || kind=='AUTO') && str(rates) != str(v)
    bill['changed']=true
    for i:0..5
      var factor=(rates[i]-v[i])/1000.0
      offsets[i%2]+=factor*(latest[i]-day0[i])
      offsets[2+i%2]+=factor*(latest[i]-month0[i])
    end
  end
  rates=v
end
def prices()
  if kind=='UNKNOWN' return nil end
  if kind=='TEMPO' || kind=='AUTO' return size(cfg['tempo'])>0 ? cfg['tempo'] : rates end
  var v=cfg[string.tolower(kind)]
  if size(v)==0 return nil end
  if kind=='BASE' return [v[0],v[0],0,0,0,0] end
  return [v[0],v[1],0,0,0,0]
end
def profile(obj)
  if cfg['kind'] != 'AUTO' return cfg['kind'] end
  var name=string.toupper(str(obj.find('name','')))
  if string.find(name,'TEMPO')>=0 || obj.contains('HC BLEU') || obj.contains('HCJB') return 'TEMPO' end
  if name=='BASE' || obj.contains('BASE') || obj.contains('TH..') return 'BASE' end
  if name=='EJP' || obj.contains('HEURE POINTE') || obj.contains('EJPHPM') || obj.contains('PM..') return 'EJP' end
  if name=='HC/HP' || obj.contains('HEURE CREUSE') || obj.contains('HEURES CREUSES') || obj.contains('HCHC') || obj.contains('HC..') return 'HCHP' end
  return name=='' ? kind : 'UNKNOWN'
end
def counters(obj,k)
  if k=='AUTO' || k=='UNKNOWN' return nil end
  if k=='BASE' return [0,obj.find('BASE',obj.find('TH..',obj.find('CONSO'))),0,0,0,0] end
  if k=='EJP' return [obj.find('HEURE NORMALE',obj.find('EJPHN',obj.find('HN..'))),obj.find('HEURE POINTE',obj.find('EJPHPM',obj.find('PM..'))),0,0,0,0] end
  if k=='HCHP' return [obj.find('HEURE CREUSE',obj.find('HEURES CREUSES',obj.find('HCHC',obj.find('HC..')))),obj.find('HEURE PLEINE',obj.find('HEURES PLEINES',obj.find('HCHP',obj.find('HP..')))),0,0,0,0] end
  var old=['HCJB','HPJB','HCJW','HPJW','HCJR','HPJR'] var a=[]
  for i:0..5 a.push(obj.find(indices[i],obj.find(old[i]))) end
  return a
end
def cost(start,part,monthly)
  var tariff=prices()
  if start==nil || latest==nil || tariff==nil return nil end
  var j=monthly ? 2 : 0
  var eur=(part==1 ? 0.0 : offsets[j])+(part==2 ? 0.0 : offsets[j+1])
  for i:0..5
    if tariff[i]<=0 && latest[i] != start[i] return nil end
    if latest[i]<start[i] return nil end
    if part==0 || (part==1 && i%2==1) || (part==2 && i%2==0)
      eur+=real(latest[i]-start[i])*tariff[i]/1000.0
    end
  end
  if part==0 && include_subscription
    var d=tasmota.time_dump(billday*86400)
    eur+=subscription*(monthly ? d['day'] : 1)/real(month_len(d['year'],d['month']))
  end
  return string.format('%.2f',eur)
end
def billing(obj,day,ts)
  var k=profile(obj) var arr=counters(obj,k) var reset=false
  # Avant les premiers index, les seules indications tarifaires restent utiles.
  if latest==nil kind=k end
  if arr==nil
    if k=='UNKNOWN'
      for key:['indexes','tariff','calhour','active','ejp'] times.remove(key) end
    end
    return k=='AUTO'
  end
  for i:0..5
    if type(arr[i]) != 'int' || arr[i]<0 return k==kind end
    if k==kind && latest != nil && arr[i]<latest[i] reset=true end
  end
  # Ne basculer depuis un contrat facture qu'apres validation de tous les index.
  if k != kind
    if kind != 'AUTO' || k != 'TEMPO'
      latest=nil day0=nil month0=nil billday=0 billmonth=0 index_time=0 ycost=nil
      bill['previous']=nil bill['state']='PARTIEL' bill['changed']=false bill['monthly']=false
    end
    kind=k
  end
  var dt=tasmota.time_dump(ts) var month=dt['year']*100+dt['month']
  var close=index_time>0 && ts>=index_time && ts-index_time<stale_seconds
  var near=close && day==billday+1 && !reset && latest != nil
  if month != billmonth || reset
    bill['previous']=near && bill['monthly'] ? cost(month0,0,true) : nil
    bill['monthly']=near && dt['day']==1
    bill['monthAt']=near ? day*86400 : ts
  end
  if day != billday || reset
    ycost=near ? cost(day0,0) : nil
    day0=near ? latest : arr
    bill['state']=near ? 'COMPLET' : (reset || billday>0 ? 'INCOMPLET' : 'PARTIEL')
    bill['changed']=false bill['dayAt']=near ? day*86400 : ts
    offsets[0]=0.0 offsets[1]=0.0 billday=day
  elif !close && latest != nil bill['state']='INCOMPLET' end
  if month != billmonth || reset month0=day0 offsets[2]=0.0 offsets[3]=0.0 billmonth=month end
  latest=arr index_time=ts pending=true put('indexes',1)
  return true
end
# Conserver le dernier echantillon pour le diagnostic, jamais pour les alertes.
var rt={'ts':0,'tick':0,'state':0,'net':true,'link':true,'events':[],'rev':0,'lastVA':0,'skipped':0,'spike':0,'lastUTC':0,'period':0,'conflict':false,'top':0,'topAt':0,'count':0,'day':0,'recover':0}
def forget_data()
  times={} got=false rt['state']=0 rt['tick']=0 rt['ts']=0 rt['lastUTC']=0
end
def mark(s)
  var queue=rt['events']
  if size(queue)>=6 queue.remove(0) end
  queue.push([tasmota.rtc('local'),s]) rt['rev']+=1
end
def alarm(v)
  var cleared=false
  for k:['load','period','volt']
    if !v.contains(k) || type(v[k]) != 'string' continue end
    var on=size(v[k])>0 var prev=fresh(k)
    if on && !prev
      mark(k=='volt' ? 'TENSION' : (k=='period' ? 'POINTE' : 'DEPASSEMENT'))
      if k=='volt'
        var stamp=tasmota.rtc('local')
        if rt['day'] != stamp/86400 rt['day']=stamp/86400 rt['count']=0 rt['top']=0 rt['topAt']=0 end
        rt['count']+=1 rt['voltAt']=stamp
      end
    elif !on && prev cleared=true end
    put(k,on)
    if k=='load' put('linkysrc',['ADPS','ADIR1','ADIR2','ADIR3','STGE'].find(v[k]) != nil) end
  end
  if cleared && !fresh('load') && !fresh('period') && !fresh('volt')
    rt['recover']=tasmota.millis()+8000 mark('RETOUR NORMAL')
  end
end
def limit_state(p,sub,lim)
  var old=rt['state'] var level=0
  if p != nil && lim != nil && lim>0 && p>=lim*(old==3 ? 0.97 : 1.0) level=3
  elif p != nil && sub != nil && sub>0
    var z=100.0*p/sub
    if z>=danger_pct-(old>=2 ? 3 : 0) level=2
    elif z>=warn_pct-(old>=1 ? 3 : 0) level=1 end
  end
  if old != level && level>0 mark(['','CHARGE','RISQUE','SEUIL PMAX'][level]) end
  rt['state']=level
end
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
# Sauvegardes alternees
def valid_array(xs,n,hi)
  if !isinstance(xs,list) || size(xs) != n return false end
  for x:xs if x != nil && !inside(x,0,hi) return false end end
  return true
end
def snapshot(n,legacy)
  var f=open((legacy ? 'tic2_'+mode : prefix)+str(n%2)+'.json','r')
  var raw=f.read(28673) f.close()
  if size(raw)>28672 return nil end
  var a=json.load(raw)
  if !isinstance(a,list) || (legacy ? (size(a) != 16 && size(a) != 19) : size(a) != 26) || a[0] != tag || type(a[1]) != 'int' return nil end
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
  if size(a)>=19
    if !valid_rates(a[16]) || !isinstance(a[17],list) || size(a[17]) != 4 || !valid_date(a[18]) return nil end
    for x:a[17] if !tic_num(x) return nil end end
  end
  if !legacy
    if !isinstance(a[19],map) || !isinstance(a[20],map) || !valid_array(a[21],288,500) || !valid_array(a[22],288,86399) return nil end
    if ['AUTO','TEMPO','HCHP','EJP','BASE','UNKNOWN'].find(a[23])==nil || !valid_array(a[24],4,2147483647) || a[25] != a[1] return nil end
    if cfg['kind'] != 'AUTO' && a[23] != cfg['kind'] return nil end
    var h=a[19]
    for k:['daily','byhour','months','floor']
      if !isinstance(h[k],map) return nil end
      for key:h[k].keys()
        var v=h[k][key]
        if str(int(key)) != key return nil end
        if k=='byhour'
          if !valid_array(v,24,999999) return nil end
        elif k=='months'
          if !valid_array(v,2,31000000) || v[0]==nil || v[1]==nil return nil end
        elif !inside(v,0,999999) return nil end
      end
    end
    if !isinstance(h['night'],list) || size(h['night'])>60 return nil end
    for v:h['night'] if !inside(v,0,99999) return nil end end
    for v:a[24] if v==nil return nil end end
    for k:['dayAt','monthAt'] if !inside(a[20][k],0,2147483647) return nil end end
    if ['PARTIEL','COMPLET','INCOMPLET'].find(a[20]['state'])==nil return nil end
    var old=a[20]['previous']
    if old != nil
      if type(old) != 'string' || size(old)>14 return nil end
      for j:0..(size(old)-1) if string.find('0123456789.',old[j])<0 return nil end end
    end
  end
  return a
end
# Garder la semaine 2.x tant que l'horloge ne permet pas de dater les cumuls.
def resume_week()
  var rows=rt.find('week2')
  if rows==nil return true end
  if tasmota.rtc('local')<1700000000 return false end
  for row:rows
    if !hist['daily'].contains(str(row[0])) remember_day(row[0],row[1]) end
  end
  rt.remove('week2') rt['rev']+=1 pending=true
  return true
end
def restore()
  var legacy=false
  for passno:0..1
    if passno==1
      if seq>0 || (cfg['kind'] != 'AUTO' && cfg['kind'] != 'TEMPO') break end
      legacy=true
    end
  for n:0..1
    try
      var a=snapshot(n,legacy)
      if a != nil && a[1]>seq
        index_time=0
        seq=a[1] slot=a[2] avg=a[3] peaks=a[4] total_w=a[5] samples=a[6] week=a[7]
        day0=a[8] month0=a[9] latest=a[10] billday=a[11] billmonth=a[12] ycost=a[13] saved_at=a[14]
        offsets=[0.0,0.0,0.0,0.0]
        if size(a)>=19 rates=a[16] offsets=a[17] price_date=a[18] end
        if !legacy
          hist=a[19] bill=a[20] volt=a[21] rings[3]['at']=a[22] kind=a[23]
          rt['top']=a[24][0] rt['topAt']=a[24][1] rt['day']=a[24][2] rt['count']=a[24][3]
        else
          rt['week2']=week
          if latest != nil kind='TEMPO' end
        end
      end
    except .. end
  end
  end
  resume_week()
  print('TIC historique: sauvegarde',seq)
end
def checkpoint()
  if slot==0 || !resume_week() return end
  var n=seq+1
  try
    var data=json.dump([tag,n,slot,avg,peaks,total_w,samples,week,day0,month0,latest,billday,billmonth,ycost,slot,n,rates,offsets,price_date,
      hist,bill,volt,rings[3]['at'],kind,[rt['top'],rt['topAt'],rt['day'],rt['count']],n])
    if size(data)>28672 print('TIC sauvegarde trop grande') return end
    var f=open(prefix+str(n%2)+'.json','w') f.write(data) f.close() data=nil
    var check=snapshot(n,false)
    if check != nil && check[1]==n
      seq=n saved_at=slot pending=false print('TIC sauvegarde OK',n)
    else print('TIC sauvegarde invalide') end
  except .. as err,msg print('TIC sauvegarde impossible',err,msg) end
end
def update_prices(force)
  var utc=tasmota.rtc('utc')
  if !rt['link'] || utc<1700000000 || kind != 'TEMPO' || size(cfg['tempo'])>0 || fresh('PSUB')==nil || fresh('PH')==nil return end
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
# CSV Teleinfo : cumul de fin de l'heure locale inscrite.
var nat_state=nil
var nat_codes=['BBR-','TEMPO-','Tempo-','TEMPOAP7-','TempoAP7-','BASE-','HC..-','HCHP-','HEURESCREUSES-','']
def nat_header(s,line)
  var p=string.split(line,';',18) var q=size(p)-4
  var expected=[6,6,6,6,6,1,2,2,2,0][s['k']]
  if q<1 || q>14 || (expected && q != expected) return false end
  if p[0] != 'dddwwdmmddhh' || p[1] != 'prod' || p[-2] != 'solar' || p[-1] != 'forecast' return false end
  for i:1..q if p[i+1] != 'conso'+str(i) return false end end
  s['q']=q s['tempo']=s['k']<3 && expected==6
  return true
end

def nat_line(s,line)
  var p=string.split(line,';',18) var q=s['q'] var stamp=p[0]
  if size(p) != q+4 || size(stamp) != 12 return end
  var ordinal=int(stamp[0..2]) var h=int(stamp[10..11])
  var w=int(stamp[3..4]) var d=int(stamp[5])
  if ordinal<1 || ordinal>366 || h<0 || h>23 || w<1 || w>53 || d<1 || d>7 return end
  var y=s['year'] var day=(y-1970)*365+(y-1969)/4+ordinal-1
  var slot_id=day*24+h
  if slot_id>=s['limit'] || slot_id<=s['last'] return end
  if s.find('cache') != day
    s['dt']=tasmota.time_dump(day*86400) s['cache']=day
  end
  var dt=s['dt']
  if dt['year'] != y || stamp != string.format('%03d%02d%d%02d%02d%02d',ordinal,w,d,dt['month'],dt['day'],h) return end
  var total=0 var ix=[]
  for i:1..q+3
    var x=p[i]
    if size(x)>10 || (size(x)==10 && x>'2147483647') return end
    var v=int(x)
    if v<0 || str(v) != x return end
    if i>=2 && i<=q+1
      if total>2147483647-v || (s['last']>0 && v<s['prev'][i-2]) return end
      total+=v ix.push(v)
    end
  end
  s['last']=slot_id s['prev']=ix
  native_row(day,h,total,s['tempo'] ? ix[0..] : nil)
end

# Relire le fragment coupe au bloc suivant, jamais une ligne entiere sans borne.
def nat_block(s,raw)
  var a=0
  for i:1..32
    var b=string.find(raw,'\n',a)
    if b<0
      if a==0 && s['pos']>0 s['skip']=true a=size(raw) end
      break
    end
    var n=b-a
    if n && raw[b-1]=='\r' n-=1 end
    var line=n>0 && n<168 ? raw[a..a+n-1] : ''
    if s['pos']==0 && a==0
      if !nat_header(s,line) return false end
    elif s['skip'] s['skip']=false
    elif n>=20 && n<168 nat_line(s,line) end
    a=b+1
  end
  s['pos']+=a
  return a>0 && s['pos']<s['length']
end

def native_step()
  if nat_state==false || !cfg['native'] return false end
  if nat_state==nil
    var ts=tasmota.rtc('local')
    if type(ts) != 'int' || ts<1700000000 return true end
    var y=tasmota.time_dump(ts)['year']
    nat_state={'year':y-1,'end':y,'limit':ts/3600,'last':0,'k':0,'pos':0,'skip':false}
  end
  var s=nat_state var raw=nil var f=nil
  try
    f=open('teleinfo-'+nat_codes[s['k']]+str(s['year'])+'.csv','r')
    var length=f.size()
    if s['pos']==0 s['length']=length end
    var n=s['length']-s['pos']
    if n>0 && length>=s['length'] && length<=1500000
      if n>768 n=768 end
      f.seek(s['pos'])
      if f.tell()==s['pos']
        var text=f.read(n)
        if size(text)==n raw=text end
      end
    end
  except .. end
  if f != nil f.close() end
  if raw != nil && nat_block(s,raw) return true end
  s['k']+=1 s['pos']=0 s['skip']=false
  if s['last']>0 || s['k']>=size(nat_codes)
    if s['year']==s['end'] nat_state=false return false end
    s['year']+=1 s['k']=0 s['last']=0
  end
  return true
end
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

def local_group(g)
  tasmota.add_rule('Tele#'+g,def(v)
    try ingest(g,v) except .. as err,msg bad+=1 print('TIC local',g,err,msg) end
  end)
end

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
  if fresh('volt') return [2,'TENSION ANORMALE'] end
  if fresh('load') return [2,fresh('linkysrc') ? 'DEPASSEMENT LINKY' : 'DEPASSEMENT TIC'] end
  if fresh('period') return [16,'PERIODE DE POINTE'] end
  var va=fresh('high') var sub=fresh('PSUB')
  var pct=(va==nil || sub==nil || sub<=0) ? 0 : int(100.0*va/sub)
  if warn_danger && va != nil && rt['state']==3 return [2,'SEUIL PMAX'] end
  if warn_danger && va != nil && rt['state']==2 return [2,'RISQUE '+str(pct)+'%'] end
  if warn_ecowatt && fresh('E0')==2 return [2,'ECOWATT ROUGE'] end
  if warn_load && va != nil && rt['state']==1 return [16,'CHARGE '+str(pct)+'%'] end
  if warn_ecowatt && fresh('E0')==16 return [16,'ECOWATT ORANGE'] end
  if warn_tempo && fresh('tomorrow')==2 return [2,'DEMAIN ROUGE'] end
  if rt['recover']>tasmota.millis() return [3,'RETOUR NORMAL'] end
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
  var w=fresh('W1') var idx=rate_index() var v=prices()
  if !show_hourly || w==nil || idx==nil || v==nil return '' end
  return string.format('%.2f',w*v[idx]/1000.0)+' EUR/h'
end
# Pages du tableau de bord
# Une seule emprise de texte par ligne ; jamais de contenu brut du broker.
def text_at(x,y,s,c,label)
  var text=str(label) var lim=(320-x)/(6*s)
  if size(text)>lim text=text[0..lim-1] end
  show('[Bi0f0s'+str(s)+'Ci'+str(c)+'x'+str(x)+'y'+str(y)+']'+text)
end
def line_pair(y,k,v,c)
  text_at(9,y,2,14,k)
  var s=str(v) var x=310-size(s)*12
  if x<12*size(k)+15 text_at(309-6*size(s),y+4,1,c,s)
  else text_at(x,y,2,c,s) end
end
def hh(ts)
  if ts==nil || ts<0 return '--:--' end
  return two((ts/3600)%24)+':'+two((ts/60)%60)
end
def fmt(v)
  return v==nil ? '--' : string.format('%.2f',real(v))
end
def tname(c) return c==4 ? 'BLEU' : (c==1 ? 'BLANC' : (c==2 ? 'ROUGE' : '--')) end
def transition()
  var t=tasmota.rtc('local') var a=cfg['hours'] var idx=rate_index()
  if idx==nil || t<1700000000 || (kind != 'TEMPO' && kind != 'HCHP') return nil end
  if size(a)==0
    if kind != 'TEMPO' return nil end
    a=[6,22]
  end
  var h=t/3600%24 var hp=a[0]<a[1] ? h>=a[0] && h<a[1] : h>=a[0] || h<a[1]
  if hp != (idx%2==1) return nil end
  var endat=(hp ? a[1] : a[0])*3600
  var delta=(endat-t%86400+86400)%86400
  var v=idx-1
  if !hp
    v=1
    if kind=='TEMPO'
      var c=[4,1,2].find(announcement(endat<=t%86400 ? 1 : 0))
      v=c==nil ? nil : 2*c+1
    end
  end
  return [delta,v,hp ? 'HC' : 'HP']
end

def live_home(full)
  var a=announcement(0) var z=announcement(1) var tariff=tariff_now()
  var prediction=z==15 && paint('T1') != 15
  if prediction z=paint('T1') end
  if tariff==nil tariff='--' end
  var top=str(a)+'/'+str(z)+tariff+kind+str(prediction)+str(active_color())+str(mismatch())
  if full || top != last_top
    last_top=top clock_text=clock_now()
    show('[Bi0Ci0x0y0R320:94]')
    if kind=='AUTO' || kind=='TEMPO'
      text_at(10,8,2,1,'TEMPO') text_at(95,8,2,7,tariff+' '+tname(active_color()))
      card(10,"AUJOURD'HUI",a) card(165,prediction ? 'PREV. J+1' : (mismatch() ? 'DEMAIN *' : 'DEMAIN'),z)
    else
      text_at(10,8,2,1,kind=='UNKNOWN' ? 'CONTRAT' : kind)
      text_at(10,40,3,7,kind=='BASE' ? 'BASE' : (kind=='EJP' ? textval('ejp') : tariff))
      text_at(10,72,2,5,textval('PSUB')+' VA / PHASE')
    end
    text_at(250,8,2,5,clock_text)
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
  var rate=hourly() var alt=(tasmota.millis()/6000)%3 var nextp=transition()
  if alt==1 && nextp != nil rate=nextp[2]+' dans '+hh(nextp[0]) end
  if alt==2 && rate_index() != nil && prices() != nil rate=string.format('%.4f',prices()[rate_index()])+' EUR/kWh' end
  if fresh('PW') != nil && alt==2 rate='INJECTION '+textval('PW')+' W' end
  var tr=fresh('W1')==nil ? 0 : hist['trend']
  if full || rate+str(tr) != last_hourly
    last_hourly=rate+str(tr)
    show('[Bi0Ci0x8y138R162:9]')
    text_at(10,138,1,tr==0 ? 14 : (tr>0 ? 16 : 3),tr==0 ? '=' : (tr>0 ? '+' : '-'))
    text_at(25,138,1,5,rate)
  end
end
def live_grid(partial)
  var sub=fresh('PSUB') var ph=fresh('PH') var va=fresh('P1') var hi=fresh('high')
  if partial show('[Bi0Ci0x0y0R320:163]') end
  text_at(8,5,2,1,ph==3 ? 'TRIPHASE' : 'INSTALLATION')
  text_at(206,5,2,5,sub==nil || ph==nil ? '-- kVA' : string.format('%g',real(sub)*ph/1000.0)+' kVA')
  if view==1 || (view==0 && (tasmota.millis()/7000)%2==1)
    var same_day=rt['topAt']>0 && rt['day']==tasmota.rtc('local')/86400
    line_pair(31,'PIC DU JOUR',same_day ? str(rt['top'])+' VA' : '--',7)
    line_pair(55,'HEURE DU PIC',hh(same_day ? rt['topAt'] : nil),1)
    line_pair(79,'SEUIL/PHASE',textval('PMAX')+' VA',5)
    line_pair(103,'ABONNEMENT',textval('ISUB')+' A',1)
    if fresh('PW') != nil || fresh('PP') != nil
      line_pair(134,'INJECTION',fresh('PW')==nil ? textval('PP')+' VA' : textval('PW')+' W',3)
    else line_pair(134,'TENSION L1',textval('U1')+' V',1) end
    return
  end
  if ph==3
    for i:1..3
      var k=str(i)
      text_at(8,6+i*20,2,5,'L'+k+' '+textval('U'+k)+'V '+textval('LP'+k)+'VA')
      text_at(258,10+i*20,1,1,numval('I'+k,'%.1f')+' A')
    end
  else
    show('[Ci5x10y29U145:56:6Ci7x165y29U145:56:6]')
    show('[Ci0Bi5f0s2x40y36]TENSION[s3x37y57]'+textval('U1')+' V')
    var amps=numval('I1','%.2f')+' A'
    show('[Ci0Bi7f0s2x184y36]INTENSITE[s3x'+str(165+(145-size(amps)*18)/2)+'y57]'+amps)
  end
  var pct=hi==nil || sub==nil || sub<=0 ? nil : int(100.0*hi/sub+0.5)
  line_pair(94,textval('P1')+' VA',pct==nil ? '--' : str(pct)+'%',7)
  show('[Ci15x10y117R300:10]')
  if pct != nil && pct>0 show('[Ci'+str(rt['state']>=2 ? 2 : (rt['state']==1 ? 16 : 3))+'x10y117R'+str(pct>100 ? 300 : pct*3)+':10]') end
  text_at(10,139,2,5,'LIBRE '+(pct==nil ? '--' : str(sub-hi))+' VA')
  text_at(217,139,2,1,'FP '+numval('C','%.2f'))
end
def tempo_view()
  var colors=[]
  for i:0..6
    var announced=i<2 ? announcement(i) : 15
    colors.push(announced==15 ? paint('T'+str(i)) : announced)
  end
  show('[Bi0zf0s2Ci1x8y6]TEMPO / PREV.[Ci5x218y6]'+(mismatch() ? 'ECART' : '7 JOURS'))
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
  if utc<1700000000 text_at(52,68,2,7,'ATTENTE HORLOGE') return end
  advance(utc/300)
  var r=rings[[15,60,360,1440].find(zoom)] var step=r['step']
  var a=zoom==1440 ? avg : r['a'] var b=zoom==1440 ? peaks : r['peak']
  var n=size(a) var last=utc/step var gap=last-r['t']
  if zoom==1440 gap=0 end
  var high=0 var at=nil var total=0 var count=0
  for i:0..(n-1)
    if i>=n-gap continue end
    var j=(last-i)%n
    if a[j]==nil continue end
    total+=a[j] count+=1
    # Un pic importe de la v2 est valide meme sans heure precise.
    if count==1 || b[j]>high high=b[j] at=r['at'][j] end
  end
  var scale=(high/1000+1)*1000
  text_at(5,6,2,1,zoom==15 ? '15M' : str(zoom/60)+'H')
  text_at(62,6,2,7,count==0 ? 'MAX --' : 'MAX '+str(high)+' W')
  chart_value(true)
  show('[Ci15x26y32h288x26y77h288x26y122h288x26y32v91x98y32v91x170y32v91x242y32v91x313y32v91]')
  text_at(0,30,1,14,str(scale/1000)+'k') text_at(7,119,1,14,'0')
  if count==0 text_at(58,68,2,1,'ATTENTE MESURES') end
  var line='[Ci5' var prev=nil var px=0 var mark_at=nil
  for i:0..(n-1)
    var j=(last+1+i)%n var w=i<gap ? nil : a[j]
    if w==nil prev=nil continue end
    var x=26+i*287/(n-1) var y=122-w*90/scale
    if prev==nil line+='x'+str(x)+'y'+str(y)+'K1'
    else line+='x'+str(px)+'y'+str(prev)+'L'+str(x)+':'+str(y) end
    prev=y px=x
    if cursor>=0 && i==cursor*(n-1)/287 mark_at=w end
    if size(line)>158 show(line+']') line='[Ci5' end
  end
  if size(line)>4 show(line+']') end
  if show_marker && prev != nil show('[Ci3x313y'+str(prev)+'K3]') end
  for i:0..4 text_at(10+69*i,129,1,14,hh(localtime-zoom*60+zoom*15*i)) end
  if cursor>=0
    show('[Ci7x'+str(cursor+26)+'y32v91]')
    text_at(9,145,2,7,hh(localtime-(n-1-cursor*(n-1)/287)*step)+' / '+(mark_at==nil ? '--' : str(mark_at))+' W')
  else
    text_at(8,146,2,5,'MOY '+(count>0 ? str(total/count) : '--')+' W')
    text_at(192,146,2,7,'PIC '+hh(at))
  end
end
def history_week()
  var t=tasmota.rtc('local') var day=t/86400 var dt=tasmota.time_dump(t)
  var n=horizon var last=n==12 ? dt['year']*12+dt['month']-1 : day
  var bars=[] var high=1000 var total=0 var count=0
  text_at(9,6,2,1,n==12 ? 'CONSO 12 MOIS' : 'CONSO '+str(n)+' JOURS') text_at(268,6,2,5,'kWh')
  for i:1..n
    var key=last-n+i var v=n==12 ? hist['months'].find(str(key),[nil])[0] : hist['daily'].find(str(key))
    bars.push(v)
    if v != nil total+=v count+=1 if v>high high=v end end
  end
  show('[Ci15x8y112h304]')
  var pitch=304/n var width=pitch-3
  for i:0..(n-1)
    var k=last-n+i+1 var wh=bars[i] var x=8+i*pitch var shade=5
    if n==7 for r:week if r[0]==k shade=r[2] end end end
    var height=wh==nil ? 0 : int(wh*62.0/high)
    if height>0 show('[Ci'+str(shade)+'x'+str(x)+'y'+str(112-height)+'R'+str(width)+':'+str(height)+']') end
    if n==7
      text_at(x+4,93-height,wh != nil && wh>=99500 ? 1 : 2,1,wh==nil ? '--' : str((wh+500)/1000))
      text_at(x+5,116,2,14,days[calendar(i-6)['weekday']])
    elif n==12 || i%5==0 || i==29
      text_at(x,116,1,14,two(n==12 ? k%12+1 : calendar(i-29)['day']))
    end
  end
  var h=dt['hour'] var data=hist['byhour'] var a=data.find(str(day)) var b=data.find(str(day-1))
  if n==7 && show_comparison && a != nil && b != nil && a[h] != nil && b[h] != nil && b[h]>0
    var delta=a[h]-b[h] var sum=0 var cnt=0
    for i:1..7 var f=data.find(str(day-i)) if f != nil && f[h] != nil sum+=f[h] cnt+=1 end end
    text_at(9,138,1,5,'A '+two(h)+'H / HIER '+fmt(delta/1000.0)+' kWh  '+string.format('%+d',int(100.0*delta/b[h]))+' %')
    text_at(9,151,1,1,'MOYENNE A CETTE HEURE : '+fmt(sum/(cnt*1000.0))+' kWh / '+str(cnt)+' J')
  else
    line_pair(141,'MOY. '+str(count)+(n==12 ? ' M' : ' J'),(count>0 ? fmt(total/1000.0/count) : '--')+' kWh',5)
  end
end
def euro(v)
  return v==nil ? '--' : v
end
def bill_view()
  var current=billday==tasmota.rtc('local')/86400 && fresh('indexes') != nil
  var now=current ? cost(day0,0) : nil
  if now==nil
    text_at(10,8,2,1,'BUDGET')
    text_at(10,48,2,7,current ? 'TARIFS A RENSEIGNER' : 'ATTENTE INDEX')
    line_pair(108,'CONSO JOUR',(fresh('TDAY')==nil ? '--' : fmt(fresh('TDAY')/1000.0))+' kWh',5)
    return
  end
  var monthly=cost(month0,0,true) var detail=view==0 ? (tasmota.millis()/8000)%3 : view
  text_at(8,6,2,1,'BUDGET EUR') text_at(179,6,2,7,bill['state'])
  if detail==0
    line_pair(33,'AUJOURD HUI',now,5) line_pair(58,'HIER',euro(ycost),1)
    if kind=='BASE' line_pair(85,'ENERGIE',fmt((latest[1]-day0[1])/1000.0)+' kWh',5)
    else
      line_pair(83,kind=='EJP' ? 'POINTE' : 'PLEINES',euro(cost(day0,1)),7)
      line_pair(108,kind=='EJP' ? 'NORMALES' : 'CREUSES',euro(cost(day0,2)),5)
    end
    line_pair(138,bill['monthly'] ? 'MOIS' : 'MOIS PART.',euro(monthly),1)
  elif detail==1
    var ts=tasmota.rtc('local') var dt=tasmota.time_dump(ts) var elapsed=ts-bill['monthAt']
    var projection='--'
    if elapsed>=86400 && bill['monthly'] && monthly != nil
      var sub=include_subscription ? subscription : 0 var daysin=month_len(dt['year'],dt['month'])
      projection=fmt((real(monthly)-sub*dt['day']/daysin)*86400.0*daysin/elapsed+sub)
    end
    line_pair(34,'MOIS',euro(monthly),1) line_pair(58,'PROJECTION',projection,5)
    line_pair(82,'OBJECTIF',cfg['budget']>0 ? fmt(cfg['budget']) : '--',7)
    line_pair(106,'MOIS AVANT',euro(bill['previous']),1)
    line_pair(137,'INJECTION',fresh('PTDAY')==nil ? '--' : fmt(fresh('PTDAY')/1000.0)+' kWh',3)
  else
    var kwh=0 var low=0 var amounts=[0.0,0.0,0.0] var listp=prices()
    for i:0..5
      var delta=latest[i]-day0[i] kwh+=delta
      if i%2==0 low+=delta end
      amounts[i/2]+=delta*listp[i]/1000.0
    end
    var high=real(cost(day0,1)) var value=high+real(cost(day0,2))
    line_pair(34,'EUR/kWh',kwh>0 ? string.format('%.4f',value*1000/kwh) : '--',1)
    if kind != 'BASE'
      line_pair(58,kind=='EJP' ? 'NORM. Wh' : 'HC / Wh',kwh>0 ? str(int(100.0*low/kwh))+' %' : '--',5)
      line_pair(82,kind=='EJP' ? 'PM / EUR' : 'HP / EUR',value>0 ? str(int(100.0*high/value))+' %' : '--',7)
    end
    if kind=='TEMPO' && !bill['changed']
      for i:0..2 text_at(10+104*i,111,1,[5,1,2][i],['BLEU','BLANC','ROUGE'][i]) text_at(10+104*i,130,2,1,fmt(amounts[i])) end
    end
  end
end

def floor_view()
  var total=0 var n=0 var t=tasmota.rtc('local')/86400 var f=hist['floor']
  for i:0..6 var p=f.find(str(t-i)) if p != nil total+=p n+=1 end end
  text_at(8,6,2,1,'TALON NOCTURNE') text_at(202,6,2,5,'01h - 05h')
  var p=f.find(str(t))
  text_at(9,35,2,14,'CETTE NUIT')
  if p==nil text_at(286,35,2,5,'--')
  else
    var watts=str(p)+' W'
    text_at(310-18*size(watts),31,3,5,watts)
  end
  if n==0 text_at(10,83,2,7,'ATTENTE : 24 X 5 MIN') return end
  var avgw=total/n
  line_pair(60,'MOY. '+str(n)+' N',str(avgw)+' W',1)
  var old=f.find(str(t-1))
  line_pair(85,'ECART HIER',p==nil || old==nil ? '--' : string.format('%+d W',p-old),7)
  line_pair(110,'SI CONSTANT',fmt(avgw*0.024)+' kWh/j',1)
  var rate=nil var wh=0
  if month0 != nil && latest != nil && fresh('indexes') != nil && prices() != nil
    for i:0..5 wh+=latest[i]-month0[i] end
    if wh>0 rate=(real(cost(month0,1,true))+real(cost(month0,2,true)))*1000.0/wh end
  end
  line_pair(138,'EST. / AN',rate==nil ? '--' : fmt(avgw*8.76*rate)+' EUR',5)
end

var last_voltage=''
def voltage_values(full)
  if tasmota.rtc('utc')<1700000000 return end
  var u=textval('U1')+' V' var fp='FP '+numval('C','%.2f')
  if !full && last_voltage==u+fp return end
  last_voltage=u+fp
  if !full show('[Bi0Ci0x237y5R83:16x9y117R108:16]') end
  text_at(237,5,2,5,u)
  text_at(9,117,2,14,fp)
end
def voltage_view()
  var utc=tasmota.rtc('utc')
  if utc<1700000000 text_at(52,68,2,7,'ATTENTE HORLOGE') return end
  advance(utc/300)
  text_at(8,5,2,1,'TENSION L1 / 24H')
  var hi=0 var lo=999
  for val:volt if val != nil if val>hi hi=val end if val<lo lo=val end end end
  if hi>0
    show('[Ci15x15y31h288x15y86h288]')
    var last=nil var line='[Ci5'
    for i:0..287
      var val=volt[(slot+i+1)%288]
      if val==nil last=nil continue end
      var y=84-(val-lo+1)*51/(hi-lo+2)
      if last==nil line+='x'+str(i+15)+'y'+str(y)+'K1'
      else line+='x'+str(i+14)+'y'+str(last)+'L'+str(i+15)+':'+str(y) end
      last=y
      if size(line)>155 show(line+']') line='[Ci5' end
    end
    if size(line)>4 show(line+']') end
  else text_at(26,52,2,14,'ATTENTE MESURES') end
  var today=tasmota.rtc('local')/86400
  var valid=hist['nightDay']==today && hist['low'] != nil && hist['high'] != nil
  line_pair(95,'MIN/MAX J',valid ? str(int(hist['low']))+' / '+str(int(hist['high']))+' V' : '--',1)
  voltage_values(true)
  var count=str(rt['day']==today ? rt['count'] : 0)+' ALERTES'
  text_at(310-12*size(count),117,2,7,count)
  var at=rt.find('voltAt')
  if at != nil && at/86400==today text_at(8,142,2,16,hh(at)+' TENSION') end
end

def optimise()
  var nextp=transition() var idx=rate_index() var v=prices() var loadsize=cfg['load_kwh']
  text_at(9,6,2,1,'DECALER ?') text_at(188,6,2,5,fmt(loadsize)+' kWh')
  if idx==nil || v==nil text_at(9,60,2,7,'TARIF INDISPONIBLE') return end
  var amount=loadsize*v[idx]
  line_pair(35,'MAINTENANT',fmt(amount)+' EUR',1)
  if nextp==nil text_at(10,70,2,7,'HORAIRE INCONNU') return end
  line_pair(60,nextp[2]+' DANS',hh(nextp[0]),5)
  if nextp[1]==nil text_at(10,94,2,7,'COULEUR INCONNUE') return end
  var after=loadsize*v[nextp[1]]
  line_pair(85,'APRES',fmt(after)+' EUR',1)
  line_pair(110,after>amount ? 'SURCOUT' : 'GAIN',fmt(after>amount ? after-amount : amount-after)+' EUR',after>amount ? 16 : 3)
  text_at(8,141,1,14,'ESTIMATION / HORAIRES CONFIGURES - HORS ABONNEMENT')
end
var last_age=''
def diag_age(full)
  if view != 0 return end
  var elapsed=tasmota.rtc('local')-last_sample
  var age=last_sample==0 || elapsed<0 ? '--' : str(elapsed)
  if !full && age==last_age return end
  last_age=age
  show('[Bi0Ci0x10y96R154:16Ci1f0s2x10y96]TIC '+age+'s')
end
def diag_view()
  var st=online==false ? 'OFFLINE' : (fresh('W1')==nil ? 'ATTENTE' : 'OK')
  if !rt['link'] st='WIFI HS' elif !rt['net'] st='BROKER HS' end
  text_at(8,5,2,1,'v3.0.0 '+mode) text_at(196,5,2,7,st)
  if view==1
    line_pair(31,'CADENCE',str(rt['period'])+' s',5)
    line_pair(56,'ECARTS',str(rt['skipped']),1)
    line_pair(81,'WIFI ECRAN',rt.find('rssi')==nil ? '--' : str(rt['rssi'])+' dBm',5)
    line_pair(106,'CALENDRIER',mismatch() ? 'ECART' : 'OK',mismatch() ? 16 : 3)
    line_pair(133,'DERNIER W',str(rt.find('lastW','--')),1)
    return
  elif view==2
    var q=rt['events']
    if size(q)==0 text_at(8,40,2,14,'AUCUNE ALERTE') end
    for i:0..(size(q)-1) text_at(9,30+22*i,2,5,hh(q[i][0])+' '+q[i][1]) end
    return
  end
  show('[Ci3x10y30U145:57:6Ci7x165y30U145:57:6][Bi3Ci0f0s2x42y38]WIFI SRC[s3x46y60]'+textval('wifi')+' %[Bi7s2x208y38]ESP32[s3x184y60]'+numval('temp','%.1f')+' C')
  diag_age(true)
  text_at(166,96,2,5,'RAM '+textval('heap')+' Ko')
  text_at(10,120,2,1,'UPTIME '+textval('up'))
  text_at(10,144,2,14,'ERR '+str(bad))
  text_at(150,144,2,mismatch() ? 16 : 14,mismatch() ? 'ECART TEMPO' : 'SAVE '+str(seq))
end
def prices_view()
  var colors=[4,1,2]
  var grid=prices()
  var sel=active_color() var period=tariff_now()
  show('[Bi0f0s2Ci1x8y6]TEMPO EUR/kWh[Ci5x185y6]'+price_date+'[Ci14x126y31]HC[x232y31]HP')
  for i:0..2
    var y=52+i*30
    show('[Bi0f0s2Ci'+str(colors[i])+'x7y'+str(y)+'U82:25:4Bi'+str(colors[i])+(i==1 ? 'Ci0' : 'Ci1')+'x18y'+str(y+5)+']'+['BLEU','BLANC','ROUGE'][i])
    for j:0..1
      var x=104+106*j
      var on=online != false && sel==colors[i] && period==['HC','HP'][j]
      var box=on ? 'Ci3x'+str(x-7)+'y'+str(y)+'U88:25:4Bi3Ci0' : 'Bi0Ci1'
      show('[f0s2'+box+'x'+str(x)+'y'+str(y+5)+']'+string.format('%.4f',grid[2*i+j]))
    end
  end
  text_at(8,143,2,5,size(cfg['tempo'])>0 ? 'MANUEL' : price_state)
  if checked>0 && size(price_state)<16
    var dt=tasmota.time_dump(checked) text_at(226,147,1,14,'MAJ '+two(dt['day'])+'/'+two(dt['month']))
  end
end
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

def local_status()
  try
    var result=tasmota.cmd('Status 11',true)
    if isinstance(result,map) ingest('STATE',result.find('StatusSTS')) end
  except .. as err,msg bad+=1 end
end
def draw(partial)
  page_list()
  if active.find(page)==nil page=0 end
  if page==6 && !partial local_status() end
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
  var msg='TIC 3.0.0 | '+kind+' | '+(mismatch() ? 'ECART TEMPO' : 'OK')+' | '+str(rt['period'])+' s | rejets '+str(rt['skipped'])+' | erreurs '+str(bad)
  if cfg['native'] msg+=' | CSV '+str(native_state['seen'])+(native_state['run'] ? ' ...' : '') end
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

  for g:['METER','CONTRACT','TEMPO','ECOWATT','ESP32','CAL','ALERT'] local_group(g) end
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
  print('TIC v3.0.0 LOCAL : pret')
end
tic_boot()
# T-Display-S3 : extension facultative, en dernier dans le script.
def tic_web_init()
  if !cfg.find('web',true) print('TIC: Web desactive') return end
  import webserver as w
  var emit=w.content_send
  var zooms=[15,60,360,1440]
  var spans=[7,30,12]
  var controls=[['TicPage','Page',1..11],['TicZoom','Zoom (min)',zooms],['TicHistory','Historique',spans],['TicView','Vue',0..2],['TicCursor','Curseur',nil]]
  def trigger(op)
    if w.arg_size() != 2 return false end
    var v=w.arg('value')
    if size(v)>4 return false end
    for c:controls
      if op==c[0]
        if c[2]==nil
          var n=int(v)
          return str(n)==v && n>=-1 && n<=287 && route_event(op,v)
        end
        for x:c[2] if str(x)==v return route_event(op,v) end end
      end
    end
    return false
  end
  def begin_form(op)
    emit('<form action="/tic-s3" method="post"><input type="hidden" name="op" value="'+op+'">')
  end
  def choices(key,options,current)
    emit('<select name="'+key+'">')
    for x:options
      var label=type(x)=='bool' ? (x ? 'Oui' : 'Non') : str(x)
      emit('<option value="'+str(x)+'"'+(x==current ? ' selected' : '')+'>'+label+'</option>')
    end
    emit('</select>')
  end
  def pilot()
    emit('<fieldset><legend>Pilotage temporaire</legend>')
    for c:controls
      begin_form(c[0])
      emit('<label>'+c[1])
      if c[2] choices('value',c[2],nil)
      else emit('<input name="value" type="number" min="-1" max="287" value="-1" required>') end
      emit('</label><button>Afficher</button></form>')
    end
    emit('<small>Curseur : -1 ou 0 &agrave; 287.</small></fieldset>')
  end
  def fields()
    var rows=[['zoom','Zoom (min)'],['history','Historique (7 j, 30 j ou 12 mois)'],
      ['visible','Pages visibles'],['rotation_pages','Ordre de rotation'],
      ['auto_mode','Rotation automatique'],['rotation_sec','Intervalle (s)'],
      ['home_sec','Retour accueil (s)'],['night_enabled','Luminosit&eacute; programm&eacute;e'],
      ['light_plan','Paliers [[heure, %], ...]'],['warn_pct','Alerte (%)'],
      ['danger_pct','Danger (%)'],['budget','Budget (EUR)'],['subscription','Abonnement (EUR/mois)'],
      ['include_subscription','Inclure l&apos;abonnement'],['auto_prices','Tarifs automatiques'],
      ['load_kwh','Charge (kWh)'],mode=='LOCAL' ? ['native','Historique natif'] : ['source','Pr&eacute;fixe du compteur']]
    return rows
  end
  def settings()
    emit('<details><summary>R&eacute;glages au d&eacute;marrage</summary>')
    begin_form('save')
    for row:fields()
      var k=row[0]
      if !cfg.contains(k) continue end
      var x=cfg[k]
      emit('<label>'+row[1])
      if type(x)=='bool' choices(k,[false,true],x)
      elif k=='zoom' choices(k,zooms,x)
      elif k=='history' choices(k,spans,x)
      else
        var v=k=='source' ? x : json.dump(x)
        var kind=(type(x)=='int' || type(x)=='real') ? ' type="number" step="any"' : ''
        emit('<input name="'+k+'"'+kind+' value="'+w.html_escape(v)+'" required>')
      end
      emit('</label>')
    end
    emit('<p>Conservez les crochets des listes. Red&eacute;marrage manuel requis.</p><button>Enregistrer</button></form></details>')
  end
  # Borner le JSON AVANT decodage. Le parent verifie les plages et la coherence.
  def parse_field(k,s)
    if !size(s) || size(s)>256 return nil end
    if k=='source' return s end
    if type(cfg[k])=='bool'
      if s=='true' return true end
      if s=='false' return false end
      return nil
    end
    var array=isinstance(cfg[k],list)
    var depth=0
    var digits=0
    for i:0..(size(s)-1)
      var c=s[i]
      if c>='0' && c<='9'
        digits+=1
        if digits>9 return nil end
      else
        digits=0
        if array
          if c=='[' depth+=1 elif c==']' depth-=1
          elif c != ',' && c != ' ' return nil end
          if depth<0 || depth>2 return nil end
        elif string.find('-.+eE',c)<0 return nil end
      end
    end
    var v=json.load(s)
    if array return isinstance(v,list) ? v : nil end
    if type(v)=='int' return v end
    if type(v)=='real' && v>=0 && v<1e9 && (k=='subscription' || k=='load_kwh' || k=='budget') return v end
    return nil
  end
  def save_form()
    var proposed={}
    for key:cfg.keys() proposed[key]=cfg[key] end
    var count=1
    for row:fields()
      var k=row[0]
      if !cfg.contains(k) continue end
      if !w.has_arg(k) return false end
      count+=1
      var v=parse_field(k,w.arg(k))
      if v==nil return false end
      proposed[k]=v
    end
    return count==w.arg_size() && apply_settings(proposed)
  end
  var pending=false
  def serve(post)
    if w.state() != w.HTTP_ADMIN w.redirect('/') return end
    # Le controle natif peut refuser un Referer absent sans emettre de reponse.
    # Rediriger avant ce controle, jamais apres (un 401 peut deja etre parti).
    var host=w.header('Host')
    var ref=w.header('Referer')
    if !host || !ref || !(string.startswith(ref,'http://'+host+'/') || string.startswith(ref,'https://'+host+'/'))
      if post w.redirect('/') return end
      if tasmota.get_option(128)==0 w.redirect('/#tic-s3') return end
    end
    if !w.check_privileged_access() return end
    var msg=''
    if post
      var op=w.arg('op')
      if op=='save'
        if !pending pending=save_form() end
        if !pending msg='Sauvegarde refus&eacute;e.' end
      else
        msg=trigger(op) ? 'Commande appliqu&eacute;e.' : 'Commande refus&eacute;e.'
      end
    end
    w.content_start('T-Display S3')
    w.content_send_style('body>div{min-width:0!important;width:min(22rem,100%);box-sizing:border-box}pre{white-space:pre-wrap;overflow-wrap:anywhere}fieldset{min-width:0}fieldset form{display:flex;align-items:end;gap:.5em;margin:.4em}label{display:block;flex:1;min-width:0}details{margin:1em 0}details label{margin:.5em 0}summary{cursor:pointer}fieldset button{width:6em;font-size:1em}')
    if msg emit('<p role="status">'+msg+'</p>') end
    emit('<pre>'+w.html_escape(web_info())+'</pre>')
    pilot()
    if pending emit('<p>R&eacute;glages enregistr&eacute;s. Red&eacute;marrez manuellement pour les appliquer.</p>')
    else settings() end
    w.content_button()
    w.content_stop()
  end
  class TicWeb
    var bound
    def web_add_handler()
      if self.bound return end
      var first=false
      try
        w.on('/tic-s3',/->serve(false),w.HTTP_GET)
        first=true
        w.on('/tic-s3',/->serve(true),w.HTTP_POST)
        self.bound=true
        print('TIC: Web pret /tic-s3')
      except .. as err
        if first w.remove_route('/tic-s3',w.HTTP_GET) end
        print('TIC: routes Web indisponibles',err)
      end
    end
    # Le serveur peut avoir emis web_add_handler avant le chargement du script.
    def network_up()
      if !self.bound && w.state()==w.HTTP_ADMIN && tasmota.is_network_up()
        self.web_add_handler()
      end
    end
    def web_add_main_button()
      if w.state()!=w.HTTP_ADMIN return end
      # Le rendu de ce menu confirme qu'un serveur traite deja une requete.
      if !self.bound self.web_add_handler() end
      if self.bound
        emit('<form id="tic-s3" action="/tic-s3" method="get"><button>T-Display S3</button></form>')
      end
    end
    def web_add_config_button() self.web_add_main_button() end
  end
  var panel=TicWeb()
  tasmota.add_driver(panel)
  panel.network_up()
end
try tic_web_init()
except .. as err
  print('TIC: Web indisponible',err)
end
