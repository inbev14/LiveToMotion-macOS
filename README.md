# LiveToMotion for macOS

Утиліта та нативна графічна програма для macOS, яка пакетно конвертує **iPhone Live Photos** (`.HEIC`/`.JPG` + `.MOV`) у формат **Google Motion Photos** зі збереженням усіх метаданих (дати зйомки, геолокації, моделі камери) для завантаження в Google Фото.

Побудована як зручна офлайн-оболонка поверх [MotionPhoto2](https://github.com/PetrVys/MotionPhoto2) та [ExifTool](https://exiftool.org).

> **English summary:** A macOS CLI & native Swift/AppKit GUI wrapper around [MotionPhoto2](https://github.com/PetrVys/MotionPhoto2) and [ExifTool](https://exiftool.org) that converts iPhone Live Photos into Google Motion Photos offline, with live progress, safe `.MOV` cleanup, and a detailed report. Use it directly from the folder (`./run.sh`) or build a standalone `.app` bundle on demand (`./build.sh`).

---

## Два режими використання

Проєкт спеціально побудований так, щоб ви могли обрати зручніший спосіб:

1. **Без збірки `.app` (напряму з файлів)** — запустіть `./run.sh`. При першому запуску скрипт завантажить компоненти у локальну папку `.tools/` і одразу запустить конвертер із вибором папки, прогресом і звітом у Терміналі.
2. **Зібрати автономну програму `.app` за потреби** — запустіть `./build.sh`. Скрипт збере повноцінну програму `dist/LiveToMotion.app` зі значком, вікном, кнопками, прогрес-баром та вбудованими офлайн-компонентами.

---

## Можливості

* **Повна автономність (офлайн):** після першого завантаження компонентів (`MotionPhoto2`, `ExifTool`, бібліотек Python) інтернет для роботи не потрібен.
* **Живий прогрес:** показує поточний файл, відсоток виконання та доданий розмір у МБ; у GUI-версії є кнопка **«Зупинити»**.
* **Безпечне очищення:** окремий `.MOV` файл видаляється **тільки якщо** парне фото реально збільшилось у розмірі після вшивання відео. Звичайні фото, довгі відео та інші файли (`.AAE`, `.PNG` тощо) залишаються недоторканими.
* **Детальний звіт:** наприкінці показує, скільки файлів перероблено, скільки `.MOV` видалено, а які файли пропущено і з якої причини.
* **Перевірка оновлень за бажанням:** у `.app` є кнопка перевірки свіжих версій `MotionPhoto2` та `ExifTool` із поясненням, чи потрібно оновлюватися.

## Вимоги

* macOS 12 Monterey або новіша (працює на **Intel** та **Apple Silicon**).
* Встановлені Xcode Command Line Tools (`xcode-select --install`).

---

## Спосіб 1: Користуватися файлами напряму (без `.app`)

```bash
git clone https://github.com/inbev14/LiveToMotion-macOS.git
cd LiveToMotion-macOS
./run.sh
```

Можна також передати папку напряму та керувати опціями:

```bash
./run.sh ~/Desktop/Test            # обробити конкретну папку
./run.sh ~/Desktop/Test --keep-mov # не видаляти .MOV файли
./run.sh ~/Desktop/Test --yes      # без додаткових підтверджень
```

## Спосіб 2: Зібрати автономну програму `LiveToMotion.app`

```bash
./build.sh
```

Готова програма з’явиться у `dist/LiveToMotion.app` — перетягніть її у папку **«Програми» (Applications)**.

Додаткові параметри збірки:

```bash
./build.sh --zip      # зібрати .app і створити .zip-архів для GitHub Releases
./build.sh --offline  # зібрати .app, використовуючи вже завантажену папку .tools/ без інтернету
```

## Якщо завантажили готову збірку з Releases

Оскільки програма не підписана платним сертифікатом Apple Developer, macOS може показати попередження про «невідомого розробника» або «пошкоджений файл». Щоб зняти системний карантин, виконайте в Терміналі:

```bash
xattr -cr /Applications/LiveToMotion.app
```

*(Готова збірка з Releases підходить лише для тієї архітектури процесора та версії системного Python, на якій була зібрана. Для іншого Mac скористайтеся `./build.sh`.)*

---

## Структура проєкту

```text
LiveToMotion-macOS/
├── run.sh                   # Запуск конвертера напряму без збірки .app
├── build.sh                 # Збірка автономної програми dist/LiveToMotion.app (та --zip)
├── scripts/
│   ├── fetch_deps.sh        # Завантаження MotionPhoto2, ExifTool і бібліотек Python
│   └── make_icon.swift      # Генератор іконки програми
├── src/
│   ├── LiveToMotion.swift   # Код нативної macOS GUI-програми (Swift/AppKit)
│   ├── cli_convert.py       # Код консольного режиму для run.sh
│   └── gooey_shim.py        # Заглушка Gooey для запуску MotionPhoto2 без важких залежностей
├── THIRD_PARTY_NOTICES.md   # Інформація про ліцензії сторонніх компонентів
└── LICENSE                  # Ліцензія MIT
```

## Подяки та ліцензії (Credits)

Цей проєкт став можливим завдяки авторам наступних відкритих інструментів:

* **[MotionPhoto2](https://github.com/PetrVys/MotionPhoto2)** — автор **PetrVys** (основний механізм вшивання відео у фото).
* **[ExifTool](https://exiftool.org)** — автор **Phil Harvey** (збереження EXIF/XMP-метаданих).
* Бібліотеки Python: **[lxml](https://lxml.de)**, **[PyExifTool](https://github.com/sylikc/pyexiftool)**, **[six](https://github.com/benjaminp/six)**.

Код оболонки, консольного інтерфейсу, генератора іконки та скриптів збірки поширюється за ліцензією **MIT** (див. `LICENSE`). Детальніше про ліцензії сторонніх компонентів — у файлі `THIRD_PARTY_NOTICES.md`.
фвфівфів .. . 