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
#@mqtt
  if !rt['link'] return [2,'WIFI ABSENT'] end
  if !rt['net'] return [2,'BROKER ABSENT'] end
#@end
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
  text_at(8,5,2,1,'v@VERSION@ '+mode) text_at(196,5,2,7,st)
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
