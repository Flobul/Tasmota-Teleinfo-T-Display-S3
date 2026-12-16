# Donnees synthetiques pour les rendus, jamais embarquees.
var ref=epoch var startday=epoch/86400*86400
for ix:0..29 remember_day(ref/86400-30+ix,14730+(ix*5837)%11000) end
for ix:0..6
 var dd=ref/86400-6+ix
 record_day(dd,15500+(ix*4872)%8600,[4,4,1,1,4,4,1][ix])
 same_record(dd,15,16800+(ix*513)%3800,true)
 hist['floor'][str(dd)]=295+ix*6
end
var cc={'name':'Tempo','tday':'Blanc','tmrw':'Bleu','hour':'Pleine','color':'Blanc','HC BLEU':1200000,'HP BLEU':510000,'HC BLANC':24501,'HP BLANC':56602,'HC ROUGE':460,'HP ROUGE':320}
epoch=startday-5000 ingest('CONTRACT',cc)
epoch=startday-15 cc['HC BLANC']+=6480 cc['HP BLANC']+=11700 ingest('CONTRACT',cc)
epoch=startday+15 ingest('CONTRACT',cc)
for i:0..287
 epoch=ref-(287-i)*300 ms+=300000
 var hr=(epoch/300)%288
 var w=320+(hr*37)%109
 for block:[[74,95,900],[89,95,800],[107,160,320],[145,155,1300],[191,238,505],[206,212,1050],[225,241,2470],[231,235,1050],[270,280,1300]]
  if hr>=block[0] && hr<=block[1] w+=block[2]+(i*53)%320 end
 end
 if i==287 w=831 end
 ingest('METER',{'PH':1,'PSUB':9000,'PMAX':9000,'ISUB':45,'P1':w+215,'W1':w,'U1':229+(hr/4)%7,'C':0.79,'I1':4.41})
end
jump(3) ingest('METER',{'PH':1,'PSUB':9000,'PMAX':9000,'ISUB':45,'P1':1046,'W1':831,'U1':237,'C':0.79,'I1':4.41,'TDAY':18780,'YDAY':18180})
cc['HC BLANC']+=6510 cc['HP BLANC']+=12270 ingest('CONTRACT',cc)
ingest('TEMPO',{'tday':'Blanc','tmrw':'Bleu','day3':'Bleu','day4':'Blanc','day5':'Rouge','day6':'Blanc','day7':'Bleu'})
ingest('ECOWATT',{'tday':'Normal','tmrw':'Normal','day2':'Alerte'})
ingest('ESP32',{'Temperature':44.2}) ingest('STATE',{'UptimeSec':156200,'Heap':136,'Wifi':{'RSSI':86}})
assert(fresh('W1')==831 && fresh('indexes') != nil && fresh('today')==1 && fresh('E0')==3)
for i:1..11
 cmds=[] rules['Event#TicPage'](i) assert(page==i-1)
 print('FRAME',i)
 for s:cmds if s[0..10]=='DisplayText' print(s) end end
end
for i:[2,3,4,6,7]
 rules['Event#TicPage'](i)
 for ix:1..2
  cmds=[]
  if i==2 rules['Event#TicZoom'](ix==1 ? 15 : 60)
  elif i==4 rules['Event#TicHistory'](ix==1 ? 12 : 30)
  else rules['Event#TicView'](ix) end
  print('FRAME',i*100+ix)
  for s:cmds if s[0..10]=='DisplayText' print(s) end end
 end
end
