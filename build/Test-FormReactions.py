"""Render the SkyrimNet fragment with isolated decorator fixtures."""
from pathlib import Path
import sys
from jinja2 import Environment, StrictUndefined

root = Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]
source = root / "SKSE/Plugins/SkyrimNet/overlay/prompts/submodules/character_bio/7160_living_alteration.prompt"
template = Environment(undefined=StrictUndefined).from_string(source.read_text(encoding="utf-8").replace("{% else if ", "{% elif "))
forms = ("Dollform", "Horseform", "Cowform", "Rabbitform", "Trollform")

def render(effect="", mode="full", npc=1, player=2, hidden=False, visible=True, distance=40, suppressed=False, installed=True, tier=0, job="", follower=False, guard=False, profession=""):
    def read_tier(key):
        assert effect and key == "cfl_"+(forms[int(effect[-1])-1] if "FXA7" in effect else effect[4:-10])+"MarkTier"
        return tier
    return template.render(render_mode=mode, actorUUID=npc, player=dict(UUID=player, name="Traveler"),
        isValidActor=bool, is_player=lambda actor: actor==player,
        default=lambda value,fallback: value, suppress_host_persona=suppressed,
        exists=lambda name: hidden and name=="stealthHiddenPlayer",
        is_plugin_loaded=lambda name: installed and name=="Dollform.esp",
        distance_between=lambda a,b: distance, has_line_of_sight=lambda a,b: visible,
        get_global_value=read_tier, is_follower=lambda actor:follower,
        is_in_faction=lambda actor,role: role==job, decnpc=lambda actor:{"isGuard":guard,"class":profession},
        has_magic_effect=lambda actor,edid: actor==2 and edid==effect).strip()

assert not render()
for i,form in enumerate(forms,1):
    for edid in (f"cfl_{form}SelfEffect", f"cfl_BM_FXA7{i}"):
        for mode in ("full","thoughts","transform"):
            result = render(edid,mode)
            assert f"Traveler is temporarily in {form}" in result and all(other not in result for other in forms if other!=form)
        for args in [dict(npc=0),dict(player=0),dict(npc=2),dict(mode="short"),dict(visible=False),
                     dict(hidden=True),dict(suppressed=True),dict(installed=False),dict(distance=1201)]:
            assert not render(edid,**args), args
    real = f"cfl_{form}SelfEffect"
    for t in range(5):
        assert ("subtle" if t<2 else "distinct" if t<4 else "second skin") in render(real,tier=t)
        assert "fleeting" in render(f"cfl_BM_FXA7{i}",tier=t)
for form,options,word in [
    ("Dollform",dict(job="JobMerchantFaction"),"bargaining"),
    ("Horseform",dict(follower=True),"gear"),
    ("Cowform",dict(job="JobFarmerFaction"),"cattle"),
    ("Cowform",dict(job="JobInnkeeperFaction"),"jug of milk"),
    ("Rabbitform",dict(follower=True),"scout"),
    ("Trollform",dict(guard=True),"offense"),
    ("Trollform",dict(profession="Warrior"),"reach"),
    ("Dollform",dict(follower=True),"talking"),
    ("Horseform",dict(job="JobMerchantFaction"),"freight"),
    ("Cowform",dict(follower=True),"grazing"),
    ("Rabbitform",dict(guard=True),"suspicion"),
    ("Trollform",dict(follower=True),"flank")
]:
    real = f"cfl_{form}SelfEffect"
    assert word in render(real,**options) and word not in render(real)
print("Passed 183 mocked SkyrimNet reaction checks.")
