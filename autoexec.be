# T-Display-S3 : choisir UN fichier, tic_local.be ou tic_mqtt.be.
var tic_file='tic_local.be'

def tic_start()
  try
    if !load(tic_file) print('TIC demarrage impossible : verifier',tic_file) end
  except .. as err,msg
    print('TIC demarrage impossible',tic_file,err,msg)
  end
end

def tic_init()
  tasmota.cmd('Backlog Sleep 10; SO73 1; SO13 0; SO1 0; SO11 0; ButtonDebounce 50; SO32 40; DisplayMode 0; TelePeriod 30')
  tasmota.set_timer(4000,tic_start)
end

tasmota.set_timer(6000,tic_init)
