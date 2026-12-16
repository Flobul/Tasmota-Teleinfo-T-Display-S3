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

#@local
var tag='LOCAL:TIC'
#@end
#@mqtt
var tag=mode+':'+source
#@end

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
