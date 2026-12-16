#!/usr/bin/env python3
"""Подготовить облегчённый архив Wanderly для внешней проверки."""

import argparse
from collections import Counter
import json
from pathlib import Path, PurePath
import re
import struct
import subprocess
import tempfile
import unicodedata
from zipfile import ZIP_DEFLATED, ZipFile


ROOT = Path(__file__).resolve().parents[1]
COURSEWORK = Path("coursework-local")
CATALOG = Path("Wanderly/attractions.json")
ASSETS = Path("Wanderly/Assets.xcassets")
BRAND_IMAGES = {
    ASSETS / "AppIcon.appiconset/AppIcon.png",
    ASSETS / "WanderlyMark.imageset/WanderlyMark.png",
}
SKIP_DIRS = {".git", ".cache", "__pycache__", "cache", "caches", "deriveddata", "xcuserdata",
             ".build", "build", "dist", ".venv"}
SECRET_NAME = re.compile(r"(?:^|[._-])(?:secrets?|credentials?|tokens?|api[_-]?keys?)(?:[._-]|$)", re.I)
SECRET_VALUE = re.compile(
    r"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----|gh[pousr]_[A-Za-z0-9_]{30,}|"
    r"github_pat_[A-Za-z0-9_]{30,}|sk-(?:proj-)?[A-Za-z0-9_-]{24,}|"
    r"AKIA[A-Z0-9]{16}|AIza[A-Za-z0-9_-]{35}|xox[baprs]-[A-Za-z0-9-]{12,}|"
    r"""(?i:\b(?:[\w-]*[_-])?(?:api[_-]?key|access[_-]?token|auth[_-]?token|token|client[_-]?secret|password)"""
    r"""["']?\s*[:=]\s*["']?)[A-Za-z0-9_.+/=-]{8,}"""
)
XCODE_SUFFIXES = {".pbxproj", ".xcworkspacedata", ".xcscheme", ".xctestplan", ".xcconfig"}
PYTHON_SUFFIXES = {".py", ".json", ".toml", ".ini", ".cfg", ".md"}
CONTACT_SHEET = re.compile(r"(?:.+-)?contact-sheet\.(?:jpe?g|png)", re.I)


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT).decode("utf-8", errors="replace")


def excluded(path):
    return any(
        part.casefold() in SKIP_DIRS
        or part.casefold().startswith(".env")
        or part.casefold().endswith((".xcresult", ".xcarchive", ".zip", ".pyc"))
        or SECRET_NAME.search(part)
        for part in path.parts
    )


def stage_directory(option):
    if option is None:
        return None
    path = (ROOT / option).resolve()
    if not path.is_dir() or (ROOT / COURSEWORK).resolve() not in path.parents:
        raise ValueError("Папка отчёта должна находиться внутри coursework-local/")
    relative = path.relative_to(ROOT)
    if excluded(relative):
        raise ValueError(f"Папка исключена из архива: {relative}")
    return relative


def archive_files(review):
    files = {
        Path(".gitignore"), Path("AGENTS.md"), Path("PROJECT_STATUS.md"), CATALOG,
        COURSEWORK / "Материалы_для_курсовой.md",
        Path(__file__).resolve().relative_to(ROOT),
    }
    for file in git("ls-files", "--cached", "--others", "--exclude-standard", "-z").split("\0"):
        if not file:
            continue
        path = Path(file)
        if excluded(path):
            continue
        top = path.parts[0]
        if (
            top in {"Wanderly", "WanderlyTests", "WanderlyUITests"} and path.suffix == ".swift"
            or path == Path("Wanderly/Info.plist")
            or path in BRAND_IMAGES
            or top == "Wanderly.xcodeproj" and path.suffix in XCODE_SUFFIXES
            or top == "scripts" and path.suffix in PYTHON_SUFFIXES
            or ASSETS in path.parents and path.name == "Contents.json"
        ):
            if (ROOT / path).is_file():
                files.add(path)

    if review is None:
        return sorted(files)

    # Direct children are the final deliverables. Subdirectories hold working batches.
    for path in (ROOT / review).iterdir():
        if path.is_file() and not excluded(path.relative_to(ROOT)) and (
            path.suffix == ".md" or CONTACT_SHEET.fullmatch(path.name)
            or path.name.endswith("-contact-index.txt")
        ):
            files.add(path.relative_to(ROOT))
    if not any(p.parent == review and p.suffix == ".md" for p in files):
        raise ValueError(f"В {review} нет редакционного отчёта")
    if not any(p.parent == review and CONTACT_SHEET.fullmatch(p.name) for p in files):
        raise ValueError(f"В {review} нет итогового контактного листа")
    return sorted(files)


def image_dimensions(path):
    data = path.read_bytes()
    if data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR" and len(data) >= 24:
        return struct.unpack_from(">II", data, 16)
    if data[:2] == b"\xff\xd8":
        offset = 2
        # JPEG stores dimensions in a Start Of Frame segment before pixel data.
        while offset + 3 < len(data) and data[offset] == 0xFF:
            while offset < len(data) and data[offset] == 0xFF:
                offset += 1
            if offset + 2 >= len(data):
                break
            marker = data[offset]
            if marker in {0xDA, 0xD9}:
                break
            offset += 1
            length = struct.unpack_from(">H", data, offset)[0]
            if length < 2 or offset + length > len(data):
                break
            if 0xC0 <= marker <= 0xCF and marker not in {0xC4, 0xC8, 0xCC} and length >= 8:
                height, width = struct.unpack_from(">HH", data, offset + 3)
                return width, height
            offset += length
    raise ValueError(f"Не удалось прочитать размеры JPEG или PNG: {path.relative_to(ROOT)}")


def photo_inventory():
    attractions = json.loads((ROOT / CATALOG).read_text(encoding="utf-8"))
    places, photos = Counter(), Counter()
    inventory = []
    for attraction in attractions:
        country = attraction["countryCode"]
        places[country] += 1
        photos[country] += len(attraction["photos"])
        for photo in attraction["photos"]:
            local = photo["source"].get("local")
            if local is None:
                inventory.append(f"{country} | {attraction['id']} | Удалённый ресурс")
                continue
            name = local["name"]
            if PurePath(name).name != name:
                raise ValueError(f"Некорректное имя фоторесурса у {attraction['id']}")
            folder = ASSETS / f"{name}.imageset"
            info = json.loads((ROOT / folder / "Contents.json").read_text(encoding="utf-8"))
            filenames = sorted({image["filename"] for image in info["images"] if image.get("filename")})
            if not filenames or any(PurePath(filename).name != filename for filename in filenames):
                raise ValueError(f"Некорректный набор изображений: {folder}")
            for filename in filenames:
                path = folder / filename
                width, height = image_dimensions(ROOT / path)
                inventory.append(
                    f"{country} | {attraction['id']} | {path.as_posix()} | "
                    f"{(ROOT / path).stat().st_size} | {width}×{height}"
                )
    return [
        "Код страны | Достопримечательности | Фотографии",
        *(f"{code} | {places[code]} | {photos[code]}" for code in sorted(places)),
        "",
        "Страна | ID достопримечательности | Фоторесурс | Размер в байтах | Разрешение",
        *sorted(inventory),
    ]


def changed_files():
    entries = iter(git("status", "--porcelain=v1", "-z", "--untracked-files=all").split("\0"))
    for entry in entries:
        if not entry:
            continue
        status, path = entry[:2], entry[3:]
        if "R" in status or "C" in status:
            path = f"{next(entries)} -> {path}"
        yield f"{status} {path}"


def review_info(review):
    lines = [
        "Wanderly. Состояние рабочего дерева для внешней проверки",
        (f"Редакционные материалы: {review.as_posix()}" if review else
         "Редакционные материалы не указаны."),
        "Файлы фотографий отсутствуют в ZIP. Для проверки ресурсов нужен полный каталог.",
    ]
    for command in [("status", "--short", "--branch"), ("log", "--oneline", "-10"), ("diff", "--stat")]:
        lines.extend(("", "$ git " + " ".join(command), git(*command).rstrip()))
    lines.extend(("", "Изменённые и новые файлы", *changed_files(), "", *photo_inventory()))
    return SECRET_VALUE.sub("[скрыто]", "\n".join(lines) + "\n")


def create_archive(destination, review):
    files = archive_files(review)
    info = review_info(review)
    with tempfile.NamedTemporaryFile(dir=destination.parent, prefix=".Wanderly-review-",
                                     suffix=".zip", delete=False) as output:
        temporary = Path(output.name)
    try:
        with ZipFile(temporary, "w", compression=ZIP_DEFLATED) as archive:
            for path in files:
                full_path = ROOT / path
                if any((ROOT / part).is_symlink() for part in (path, *path.parents)):
                    raise ValueError(f"Символическая ссылка в составе архива: {path}")
                data = full_path.read_bytes()
                is_image = path in BRAND_IMAGES or CONTACT_SHEET.fullmatch(path.name)
                if not is_image and SECRET_VALUE.search(data.decode("utf-8")):
                    raise ValueError(f"Обнаружено значение, похожее на секрет: {path}")
                name = unicodedata.normalize("NFC", path.as_posix())
                archive.writestr(f"Wanderly/{name}", data)
            archive.writestr("Wanderly/review-info.txt", info)
        with ZipFile(temporary) as archive:
            if len(set(archive.namelist())) != len(files) + 1 or archive.testzip() is not None:
                raise ValueError("Архив не прошёл проверку целостности")
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--review-dir", type=Path,
                        help="Папка текущих редакционных материалов внутри coursework-local. "
                             "Без параметра отчёты и контактные листы не включаются.")
    args = parser.parse_args()
    destination = ROOT.parent / "Wanderly-review.zip"
    try:
        review = stage_directory(args.review_dir)
        create_archive(destination, review)
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Ошибка: {error}\n")
    print(f"{destination} ({destination.stat().st_size:,} байт)")


if __name__ == "__main__":
    main()
