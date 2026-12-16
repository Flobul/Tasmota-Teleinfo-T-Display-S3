# TIC v@VERSION@ @MODE@ | T-Display-S3 | tic_@mode@.be
# Genere par tools/build.py - modifier src/ ou tic_config.json.
var mode='@MODE@'
#@mqtt
var source='tele/teleinfo_E30C90/'
#@end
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
#@mqtt
  c['source']=source
#@end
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
#@mqtt
  var s=c['source']
  if type(s) != 'string' || size(s)<2 || size(s)>96 || s[-1] != '/' return nil end
  for i:0..(size(s)-1) if string.find('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/_.-',s[i])<0 return nil end end
#@end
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
#@mqtt
source=cfg['source']
#@end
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
