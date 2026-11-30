# Builds downloads/<Addon>.zip for every addon folder (run from the repository root).
# Each zip holds the addon folder itself, so it can be unzipped straight into Interface\AddOns.
import os, zipfile

ADDONS = ["WritPrice", "WaylaidCrates", "MarketHistory", "HerbPrice", "QuestPlanner"]
os.makedirs("downloads", exist_ok=True)
for addon in ADDONS:
    out = os.path.join("downloads", addon + ".zip")
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for name in sorted(os.listdir(addon)):
            info = zipfile.ZipInfo(addon + "/" + name, date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            with open(os.path.join(addon, name), "rb") as f:
                z.writestr(info, f.read())
    print(out)
