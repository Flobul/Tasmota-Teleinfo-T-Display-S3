"""Run each real launcher and record the screen output offline for the gallery."""

import os
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEMO = ROOT / "tools" / "display"


def render(mode):
    name = f"tic_{mode}.be"
    vm = os.environ.get("BERRY", "berry")
    program = (ROOT / name).read_text()
    launcher = (
        (ROOT / "autoexec.be")
        .read_text()
        .replace("var tic_file='tic_local.be'", f"var tic_file='{name}'")
    )
    if mode == "local":
        assert not re.search(
            r"import mqtt|subscribe|tele/|teleinfo_|LWT", program, re.IGNORECASE
        )
    else:
        assert "Tele#" not in program and "mqtt.publish" not in program
    with tempfile.TemporaryDirectory() as work:
        d = Path(work)
        (d / name).write_text(program)
        (d / "autoexec.be").write_text(launcher)
        env = (DEMO / "device.inc").read_text()
        if mode == "mqtt":
            (d / "mqtt.be").write_text("return broker\n")

        def execute(src, *, named_globals=False):
            (d / "scene.be").write_text(env + "\n" + src + "\nprint('END OF SCENE')\n")
            result = subprocess.run(
                [vm, "-s", *(["-g"] if named_globals else []), "scene.be"],
                cwd=d,
                timeout=30,
                check=False,
                capture_output=True,
                text=True,
            )
            if (
                result.returncode
                or not result.stdout.rstrip().endswith("END OF SCENE")
                or "TIC demarrage impossible" in result.stdout
            ):
                raise RuntimeError((result.stdout + result.stderr)[-900:])
            return result.stdout

        boot = """
var loads=0
def load(name) loads+=1 compile(name,'file')() return true end
compile('autoexec.be','file')()
assert(size(timers)==1 && size(rules)==0)
for i:1..2 var f=timers[0][1] timers=[] f() end
assert(loads==1)
var up=rules['Button2#State'] var down=rules['Button1#State']
clear_screen() up(10) assert(screen('DECALER ?'))
clear_screen() down(10) assert(screen('DEMAIN'))
clear_screen() down(10) assert(screen('24H'))
clear_screen() down(10) assert(screen('INSTALLATION'))
clear_screen() down(11) assert(screen('Ci3x118y167'))
clear_screen() up(11) assert(screen('DEMAIN') && screen('Ci5x94y167'))
up(3) assert(lightval==100)
down(3) assert(lightval==80)
rules['Event#TicZoom'](15)
assert(screen('15M'))
clear_screen() rules['Button1#State'](10) rules['Button2#State'](10)
assert(screen('24H'))
"""
        # Tasmota loads the file separately with strict mode AND named globals.
        cold = execute(boot, named_globals=True)
        assert "TIC v" in cold and "TIC historique: sauvegarde 0" in cold
        scene = (DEMO / "scene.inc").read_text()
        frames = execute(
            program + "\n" + scene + "\ncheckpoint() assert(seq==1 && latest!=nil)"
        )
        # Reuse the gallery's actual Tempo snapshot in a fresh VM, not a mock restore.
        warm = execute(
            boot + "\ncompile('assert(seq==1 && latest!=nil && valid_rates(rates))')()",
            named_globals=True,
        )
        assert "TIC v" in warm and "TIC historique: sauvegarde 1" in warm
        return frames
