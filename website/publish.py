"""Yeni sürümü yayınlar: build -> GitHub Release -> site.

  python publish.py --build-dir build/release-<sürüm>
      Build klasöründeki PGMRepublic-<sürüm>.exe (Windows) ve
      PGMRepublic-<sürüm>.x86_64 (Linux/Fedora) dosyalarını tek zip'e koyar:
          Windows/PGMRepublic.exe
          Linux-Fedora/PGMRepublic.x86_64   (çalıştırma izniyle: çift tıkla açılır)
      Zip'i GitHub'da v<sürüm> sürümü (Release) olarak yükler, önceki tüm
      sürümleri siler (eski zip kalmaz), builds/version.json'ı ve sitedeki yedek
      sürüm bilgisini yazar. APK üretilmez. Linux'ta (Fedora) çalıştırılınca
      Linux build'i masaüstüne PGMRepublic.x86_64 olarak da koyar (eskisinin üstüne).
  python publish.py --build-dir ... --deploy   -> ayrıca siteyi Firebase'e yükler

Zip depoya girmez (iki platform birlikte GitHub'ın 100 MB dosya sınırını aşar);
indirme adresi hep en son Release'i gösterir. Sonra builds/version.json
commit'lenip push'lanır: sitedeki buton adresi, sürümü ve boyutu oradan okur.
Gerekenler: gh (GitHub CLI, oturum açık).
"""
import datetime
import json
import os
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

BUILD_DIR = Path(__file__).resolve().parent.parent / "build"
if "--build-dir" in sys.argv:
    BUILD_DIR = Path(sys.argv[sys.argv.index("--build-dir") + 1]).resolve()
HERE = Path(__file__).resolve().parent
REPO = HERE.parent
BUILDS = REPO / "builds"
SITE_FALLBACK = HERE / "public" / "version.json"
GH_REPO = "TriQue06/siyaset_oyunu_test_experimental"
ASSET = "PGMRepublic.zip"
## Her zaman en son Release'teki zip'i verir; app.js bu adresi version.json'dan okur.
DOWNLOAD_URL = f"https://github.com/{GH_REPO}/releases/latest/download/{ASSET}"
PATTERN = re.compile(r"PGMRepublic-(\d+)\.(\d+)\.(\d+)\.(exe|x86_64)$")


def newest(ext: str):
    best = None
    for f in BUILD_DIR.glob(f"PGMRepublic-*.{ext}"):
        m = PATTERN.match(f.name)
        if m:
            key = tuple(int(x) for x in m.groups()[:3])
            if best is None or key > best[0]:
                best = (key, f)
    return best


def gh(*args: str, capture: bool = False) -> str:
    r = subprocess.run(["gh", *args, "-R", GH_REPO], check=True, text=True,
                       capture_output=capture)
    return r.stdout if capture else ""


def add(z: zipfile.ZipFile, src: Path, arcname: str, mode: int) -> None:
    info = zipfile.ZipInfo.from_file(src, arcname)
    info.create_system = 3  # Unix: izinler Linux'ta korunur
    info.external_attr = (0o100000 | mode) << 16
    with open(src, "rb") as f:
        z.writestr(info, f.read(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)


def desktop_dir() -> Path:
    try:
        d = subprocess.run(["xdg-user-dir", "DESKTOP"], capture_output=True, text=True).stdout.strip()
    except FileNotFoundError:
        d = ""
    return Path(d) if d and Path(d).is_dir() else Path.home() / "Desktop"


def copy_to_desktop(linux_build: Path) -> None:
    """Fedora'da yayından sonra çift tıkla açılan Linux build'i masaüstüne koyar (eskisinin üstüne)."""
    dest = desktop_dir() / "PGMRepublic.x86_64"
    tmp = dest.with_name(dest.name + ".tmp")
    shutil.copyfile(linux_build, tmp)
    os.chmod(tmp, 0o755)
    os.replace(tmp, dest)  # oyun açıkken de güvenle değiştirilir
    print(f"Masaüstüne kondu: {dest}")


def main() -> None:
    exe, lin = newest("exe"), newest("x86_64")
    if exe is None or lin is None:
        sys.exit(f"Build klasöründe EXE ve Linux build birlikte olmalı: {BUILD_DIR}")
    if exe[0] != lin[0]:
        sys.exit(f"Sürümler uyuşmuyor: {exe[1].name} / {lin[1].name}")
    version = ".".join(str(x) for x in exe[0])
    tag = f"v{version}"

    zip_out = BUILD_DIR / ASSET
    with zipfile.ZipFile(zip_out, "w") as z:
        add(z, exe[1], "Windows/PGMRepublic.exe", 0o644)
        add(z, lin[1], "Linux-Fedora/PGMRepublic.x86_64", 0o755)
    size = zip_out.stat().st_size

    notes = (f"PGM: Republic {version}\n\n"
             "- Windows: zip'i çıkar, Windows/PGMRepublic.exe'yi çalıştır.\n"
             "- Linux (Fedora/KDE): zip'i çıkar, Linux-Fedora/PGMRepublic.x86_64'e çift tıkla.")
    gh("release", "create", tag, str(zip_out), "--title", f"PGM: Republic {version}",
       "--notes", notes, "--latest", "--target", "main")
    # Eski sürümler silinir: GitHub'da yalnız en son zip kalır.
    for old in json.loads(gh("release", "list", "--limit", "200", "--json", "tagName", capture=True)):
        if old["tagName"] != tag:
            gh("release", "delete", old["tagName"], "--yes", "--cleanup-tag")

    # Depodaki eski zip/APK artık kullanılmıyor.
    for old in ("PGMRepublic-Windows.zip", "SiyasetOyunu.apk", "SiyasetOyunu-Windows.zip"):
        (BUILDS / old).unlink(missing_ok=True)
    info = {
        "version": version,
        "date": datetime.date.today().strftime("%d.%m.%Y"),
        "exe": {"url": DOWNLOAD_URL, "size": size, "zip": True},
        "platforms": ["windows", "linux"],
    }
    text = json.dumps(info, ensure_ascii=False, indent=2) + "\n"
    BUILDS.mkdir(exist_ok=True)
    (BUILDS / "version.json").write_text(text, encoding="utf-8")
    SITE_FALLBACK.write_text(text, encoding="utf-8")
    print(f"Sürüm {version}: {ASSET} {size / 1048576:.0f} MB -> GitHub Release {tag}")
    if sys.platform.startswith("linux"):
        copy_to_desktop(lin[1])
    print("Sıradaki adım: builds/version.json'ı commit'le ve push'la.")
    if "--deploy" in sys.argv:
        subprocess.run("firebase deploy --only hosting", cwd=HERE, shell=True, check=True)


if __name__ == "__main__":
    main()
