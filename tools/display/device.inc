# Double de Tasmota : ne contacte ni appareil ni reseau.
var ms=2000 var epoch=1797262560 var offset=0 var rules={} var timers=[] var cmds=[] var subs={} var lightval=80 var connected=true var requests=[] var answers={} var drivers=[]
class MockHost
 def millis() return ms end
 def rtc(k) return k=='utc' ? epoch-offset : epoch end
 def time_dump(t)
  var day=t/86400 var y=1970
  while day>=365
    var span=y%4==0 ? 366 : 365
    if day<span break end
    day-=span y+=1
  end
  var m=1
  for n:[31,y%4==0 ? 29 : 28,31,30,31,30,31,31,30,31,30,31]
   if day<n break end
   day-=n m+=1
  end
  return {'year':y,'month':m,'day':day+1,'hour':t/3600%24,'min':t/60%60,'sec':t%60,'weekday':(t/86400+4)%7}
 end
 def cmd(s,b)
  cmds.push(s)
  if s=='Status 11' return {'StatusSTS':{'UptimeSec':11000,'Heap':108,'Wifi':{'RSSI':78}}} end
  if s=='DisplayDimmer' return {'DisplayDimmer':lightval} end
  if s[0..13]=='DisplayDimmer ' lightval=int(s[14..]) end
 end
 def add_rule(k,f) assert(!rules.contains(k)) rules[k]=f end
 def add_driver(d) drivers.push(d) end
 def is_network_up() return true end
 def set_timer(n,f) timers.push([n,f]) end
 def wifi() return {'up':true,'rssi':-47} end
end
var tasmota=MockHost()
class MockBus
 def subscribe(k,f) assert(!subs.contains(k)) subs[k]=f end
 def connected() return connected end
end
var broker=MockBus()
class webclient
 var text
 def begin(url) requests.push(url) self.text=answers.find(url,'') end
 def set_timeouts(a,b) end
 def GET() return self.text=='' ? 500 : 200 end
 def get_size() return size(self.text) end
 def get_string() return self.text end
 def close() end
end
def jump(sec) ms+=sec*1000 epoch+=sec end
def screen(s)
 import string
 for c:cmds if string.find(c,s)>=0 return true end end
 return false
end
def clear_screen() cmds=[] end
