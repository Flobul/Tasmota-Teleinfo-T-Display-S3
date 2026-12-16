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
