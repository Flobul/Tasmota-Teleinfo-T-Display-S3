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
