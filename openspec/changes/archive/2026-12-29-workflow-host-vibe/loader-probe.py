import sys, collections
from types import SimpleNamespace
from vibe.core.config.harness_files import _harness_manager as hm
from vibe.core.skills.manager import SkillManager
import inspect
print(inspect.signature(hm.HarnessFilesManager), file=sys.stderr)
m = hm.HarnessFilesManager(sources=("user",))
print("dirs:", *[str(d) for d in m.user_skills_dirs])
cfg = SimpleNamespace(skill_paths=[], enabled_skills=[], disabled_skills=[])
class C(SimpleNamespace):
    def __getattr__(s, k): return None
cfg = C(skill_paths=[], enabled_skills=[], disabled_skills=[])
s = SkillManager(lambda: cfg, harness_files=m)
c = collections.Counter(k.name for k in s._claimants)
for n in sorted(s.available_skills): print(" ", n, c[n])
print("skills", len(s.available_skills), "claimed twice", [n for n in c if c[n] > 1])
print("issues", [(str(i.file), i.message) for i in s.config_issues])
