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
