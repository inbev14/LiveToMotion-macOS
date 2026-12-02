#!/usr/bin/env python3
import argparse
import json
import os
import subprocess
import sys

CONFIG_FILE = os.path.expanduser("~/.live_to_motion_cli.json")

GREEN = "\033[0;32m"
YELLOW = "\033[1;33m"
RED = "\033[0;31m"
BLUE = "\033[0;34m"
CYAN = "\033[0;36m"
NC = "\033[0m"


def load_saved_dir():
    if os.path.exists(CONFIG_FILE):
        try:
            with open(CONFIG_FILE, "r", encoding="utf-8") as f:
                return json.load(f).get("photo_dir", "")
        except Exception:
            return ""
    return ""


def save_dir(path):
    try:
        with open(CONFIG_FILE, "w", encoding="utf-8") as f:
            json.dump({"photo_dir": path}, f, ensure_ascii=False)
    except Exception:
        pass


def ask_yes(prompt, default_yes=False):
    ans = input(prompt).strip().lower()
    if not ans:
        return default_yes
    return ans in ("y", "yes", "т", "так")


def pick_folder_interactive():
    saved = load_saved_dir()
    if saved and os.path.isdir(saved):
        print(f"Поточна папка з фото: {GREEN}{saved}{NC}")
        if not ask_yes("Змінити папку? (Enter — залишити цю, y — обрати іншу): ", default_yes=False):
            return saved

    print(f"{YELLOW}Оберіть папку з оригіналами фото у вікні Finder...{NC}")
    res = subprocess.run(
        [
            "osascript",
            "-e",
            'POSIX path of (choose folder with prompt "Оберіть папку з оригіналами фото та відео:")',
        ],
        capture_output=True,
        text=True,
    )
    folder = res.stdout.strip().rstrip("/")
    if not folder:
        folder = input("Або введіть шлях до папки вручну (Enter для виходу): ").strip()
        folder = os.path.expanduser(folder).rstrip("/")
    if not folder or not os.path.isdir(folder):
        print(f"{RED}Папку не обрано або вона не існує. Вихід.{NC}")
        sys.exit(0)
    save_dir(folder)
    return folder


def analyze_folder(folder):
    items = sorted(
        f for f in os.listdir(folder)
        if not f.startswith(".") and os.path.isfile(os.path.join(folder, f))
    )
    file_set = set(items)
    live_pairs = []
    reg_photos = []
    reg_videos = []
    other_files = []

    for f in items:
        base, ext = os.path.splitext(f)
        ext_l = ext.lower()
        if ext_l in (".heic", ".jpg", ".jpeg"):
            if f"{base}.MOV" in file_set:
                live_pairs.append((f, f"{base}.MOV"))
            elif f"{base}.mov" in file_set:
                live_pairs.append((f, f"{base}.mov"))
            else:
                reg_photos.append(f)
        elif ext_l in (".mov", ".mp4"):
            is_live_mov = ext_l == ".mov" and any(
                f"{base}{e}" in file_set for e in (".HEIC", ".heic", ".JPG", ".jpg", ".JPEG", ".jpeg")
            )
            if not is_live_mov:
                reg_videos.append(f)
        else:
            other_files.append(f)

    return len(items), live_pairs, reg_photos, reg_videos, other_files


def main():
    parser = argparse.ArgumentParser(description="LiveToMotion CLI (iPhone Live -> Google Motion Photo)")
    parser.add_argument("folder", nargs="?", help="Шлях до папки з фото")
    parser.add_argument("--tools-dir", required=True, help="Шлях до папки .tools з компонентами")
    parser.add_argument("--keep-mov", action="store_true", help="Не видаляти файли .MOV після конвертації")
    parser.add_argument("--yes", "-y", action="store_true", help="Автоматично підтвердити запуск і очищення")
    args = parser.parse_args()

    mp_dir = os.path.join(args.tools_dir, "MotionPhoto2")
    mp_script = os.path.join(mp_dir, "motionphoto2.py")
    exif_dir = os.path.join(args.tools_dir, "exiftool")
    pylibs_dir = os.path.join(args.tools_dir, "pylibs")

    if not os.path.isfile(mp_script) or not os.path.isfile(os.path.join(exif_dir, "exiftool")):
        print(f"{RED}Помилка: компоненти у {args.tools_dir} не знайдено.{NC}")
        sys.exit(1)

    print(f"{BLUE}================================================{NC}")
    print(f"{BLUE}     Конвертер iPhone Live -> Motion Photo      {NC}")
    print(f"{BLUE}================================================{NC}\n")

    if args.folder:
        photo_dir = os.path.abspath(os.path.expanduser(args.folder))
        if not os.path.isdir(photo_dir):
            print(f"{RED}Папка не існує: {photo_dir}{NC}")
            sys.exit(1)
        save_dir(photo_dir)
    else:
        photo_dir = pick_folder_interactive()

    total, live_pairs, reg_photos, reg_videos, other_files = analyze_folder(photo_dir)

    print(f"\n{CYAN}--- Попередній аналіз папки ---{NC}")
    print(f"Папка:                        {photo_dir}")
    print(f"Всього файлів у папці:        {BLUE}{total}{NC}")
    print(f"Live Photos (пар фото+відео): {GREEN}{len(live_pairs)}{NC} (буде конвертовано)")
    print(f"Звичайних фото (без відео):   {len(reg_photos)} (залишаться як є)")
    print(f"Звичайних відео (без фото):   {len(reg_videos)} (залишаться як є)")
    print(f"Інших файлів (.AAE тощо):     {len(other_files)} (залишаться як є)")

    if not live_pairs:
        print(f"\n{YELLOW}У цій папці немає пар Live Photos для конвертації. Нічого не змінено.{NC}")
        return

    if not args.yes:
        print()
        if not ask_yes(f"Почати конвертацію {len(live_pairs)} Live Photos? (y/n): ", default_yes=False):
            print("Скасовано.")
            return

    env = os.environ.copy()
    env["PATH"] = f"{exif_dir}:{env.get('PATH', '')}"
    env["PYTHONPATH"] = pylibs_dir
    env["PYTHONUNBUFFERED"] = "1"

    converted = []
    failed = []
    safe_movs = []
    total_pairs = len(live_pairs)

    print(f"\n{BLUE}Конвертація запущена (Ctrl+C для зупинки)...{NC}\n")
    interrupted = False

    try:
        for idx, (img, mov) in enumerate(live_pairs, start=1):
            img_path = os.path.join(photo_dir, img)
            mov_path = os.path.join(photo_dir, mov)
            old_size = os.path.getsize(img_path)

            res = subprocess.run(
                [sys.executable, mp_script, "--input-image", img_path, "--input-video", mov_path, "--overwrite"],
                cwd=mp_dir,
                env=env,
                capture_output=True,
                text=True,
            )

            new_size = os.path.getsize(img_path)
            pct = int((idx / total_pairs) * 100)

            if res.returncode == 0 and new_size > old_size:
                added_mb = (new_size - old_size) / 1_048_576.0
                converted.append(img)
                safe_movs.append(mov_path)
                print(f"[{idx}/{total_pairs} | {pct:3d}%] {GREEN}✔{NC} {img} (+{added_mb:.1f} МБ)")
            else:
                if res.returncode != 0:
                    lines = [ln.strip() for ln in (res.stderr or res.stdout).splitlines() if ln.strip()]
                    reason = lines[-1] if lines else f"помилка коду {res.returncode}"
                else:
                    reason = "розмір не збільшився (вже конвертовано раніше)"
                failed.append((img, reason))
                print(f"[{idx}/{total_pairs} | {pct:3d}%] {RED}✖{NC} {img} — пропущено: {reason}")
    except KeyboardInterrupt:
        interrupted = True
        print(f"\n{YELLOW}Зупинено користувачем.{NC}")

    deleted_movs = 0
    if safe_movs and not args.keep_mov:
        do_delete = args.yes or ask_yes(
            f"\nВидалити {len(safe_movs)} зайвих .MOV файлів, які вже вшиті у фото? (y/n): ",
            default_yes=False,
        )
        if do_delete:
            for m in safe_movs:
                if os.path.exists(m):
                    os.remove(m)
                    deleted_movs += 1

    print(f"\n{BLUE}================================================{NC}")
    title = "         ПІДСУМКОВИЙ ЗВІТ (ЗУПИНЕНО)" if interrupted else "                ПІДСУМКОВИЙ ЗВІТ"
    print(f"{BLUE}{title}{NC}")
    print(f"{BLUE}================================================{NC}")
    print(f"Всього файлів було на старті:          {total}")
    print(f"{GREEN}✔ Успішно перероблено (Live -> Motion):{NC} {len(converted)}")
    print(f"{GREEN}✔ Видалено зайвих .MOV файлів:{NC}          {deleted_movs}")

    if failed:
        print(f"\n{RED}✖ Пропущено пар Live Photo ({len(failed)}) — їхні .MOV збережено:{NC}")
        for name, reason in failed:
            print(f"   - {name}: {reason}")

    if reg_photos:
        print(f"\n{YELLOW}• Звичайні фото ({len(reg_photos)}) — залишені без змін (немає парного .MOV):{NC}")
        for f in reg_photos[:8]:
            print(f"   - {f}")
        if len(reg_photos) > 8:
            print(f"   ... та ще {len(reg_photos) - 8} файлів")

    if reg_videos:
        print(f"\n{YELLOW}• Звичайні відео ({len(reg_videos)}) — залишені без змін (немає парного фото):{NC}")
        for f in reg_videos[:8]:
            print(f"   - {f}")
        if len(reg_videos) > 8:
            print(f"   ... та ще {len(reg_videos) - 8} файлів")

    if other_files:
        print(f"\n{YELLOW}• Інші файли ({len(other_files)}) — залишені без змін (.AAE тощо):{NC}")
        for f in other_files[:8]:
            print(f"   - {f}")
        if len(other_files) > 8:
            print(f"   ... та ще {len(other_files) - 8} файлів")

    print(f"{BLUE}================================================{NC}")


if __name__ == "__main__":
    main()
