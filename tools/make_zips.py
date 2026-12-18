# Builds downloads/<Addon>.zip for every addon (run from the repository root).
# Each zip holds the addon folder(s) themselves, so it can be unzipped straight into Interface\AddOns.
# MarketHistory.zip also holds MarketHistory_Import (needed to share data between accounts).
import os, zipfile

ZIPS = {
    "WritPrice": ["WritPrice"],
    "WaylaidCrates": ["WaylaidCrates"],
    "MarketHistory": ["MarketHistory", "MarketHistory_Import"],
    "HerbPrice": ["HerbPrice"],
    "QuestPlanner": ["QuestPlanner"],
    "QuickBuy": ["QuickBuy"],
    "EnchantPrices": ["EnchantPrices"],
}
os.makedirs("downloads", exist_ok=True)
for zipname, folders in ZIPS.items():
    out = os.path.join("downloads", zipname + ".zip")
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for folder in folders:
            for root, dirs, files in os.walk(folder):
                dirs.sort()
                for name in sorted(files):
                    path = os.path.join(root, name)
                    info = zipfile.ZipInfo(path.replace(os.sep, "/"), date_time=(2026, 1, 1, 0, 0, 0))
                    info.compress_type = zipfile.ZIP_DEFLATED
                    info.external_attr = 0o644 << 16
                    with open(path, "rb") as f:
                        z.writestr(info, f.read())
    print(out)
