import Cocoa

struct Versions: Codable {
    var mp_tag: String
    var mp_sha: String
    var exif_ver: String
}

struct FolderAnalysis {
    let total: Int
    let livePairs: [(img: String, mov: String)]
    let regPhotos: [String]
    let regVideos: [String]
    let otherFiles: [String]
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var statusLabel: NSTextField!
    var updateButton: NSButton!
    var folderField: NSTextField!
    var browseButton: NSButton!
    var deleteMovCheck: NSButton!
    var startButton: NSButton!
    var stopButton: NSButton!
    var progressBar: NSProgressIndicator!
    var progressLabel: NSTextField!
    var logView: NSTextView!

    let configKey = "LiveToMotionPhotoDir"
    var photoDir = ""
    var isRunning = false
    var shouldCancel = false

    var bundledDir: String { (Bundle.main.resourcePath ?? "") + "/bundled" }
    var mpDir: String { bundledDir + "/MotionPhoto2" }
    var exifDir: String { bundledDir + "/exiftool" }
    var pylibsDir: String { bundledDir + "/pylibs" }
    var versionsFile: String { bundledDir + "/versions.json" }

    func applicationDidFinishLaunching(_ notification: Notification) {
        photoDir = UserDefaults.standard.string(forKey: configKey) ?? ""
        setupMenu()
        buildUI()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        verifyBundled()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func setupMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Вийти з LiveToMotion", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem(); main.addItem(editItem)
        let editMenu = NSMenu(title: "Правка")
        editMenu.addItem(withTitle: "Копіювати", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Вибрати все", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        NSApp.mainMenu = main
    }

    func buildUI() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 570),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false
        )
        window.title = "iPhone Live → Motion Photo"
        window.minSize = NSSize(width: 620, height: 480)
        window.center()
        guard let cv = window.contentView else { return }

        statusLabel = NSTextField(labelWithString: "Завантаження...")
        statusLabel.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        statusLabel.textColor = .systemGreen
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        updateButton = NSButton(title: "Перевірити оновлення", target: self, action: #selector(checkUpdates))
        updateButton.bezelStyle = .rounded
        updateButton.translatesAutoresizingMaskIntoConstraints = false
        updateButton.setContentHuggingPriority(.required, for: .horizontal)

        let sep = NSBox(); sep.boxType = .separator; sep.translatesAutoresizingMaskIntoConstraints = false

        let dirTitle = NSTextField(labelWithString: "Папка з оригіналами фото та відео:")
        dirTitle.font = NSFont.boldSystemFont(ofSize: 13)
        dirTitle.translatesAutoresizingMaskIntoConstraints = false

        folderField = NSTextField(string: photoDir.isEmpty ? "Папку не обрано" : photoDir)
        folderField.isEditable = false; folderField.isSelectable = true
        folderField.isBezeled = true; folderField.bezelStyle = .squareBezel
        folderField.lineBreakMode = .byTruncatingMiddle
        folderField.translatesAutoresizingMaskIntoConstraints = false
        folderField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        browseButton = NSButton(title: "Обрати папку...", target: self, action: #selector(chooseFolder))
        browseButton.bezelStyle = .rounded
        browseButton.translatesAutoresizingMaskIntoConstraints = false
        browseButton.setContentHuggingPriority(.required, for: .horizontal)

        deleteMovCheck = NSButton(
            checkboxWithTitle: "Видаляти зайві .MOV після вшивання (звичайні відео без пари не чіпає)",
            target: nil, action: nil
        )
        deleteMovCheck.state = .on
        deleteMovCheck.translatesAutoresizingMaskIntoConstraints = false

        startButton = NSButton(title: "Почати конвертацію", target: self, action: #selector(startConversion))
        startButton.bezelStyle = .rounded
        startButton.translatesAutoresizingMaskIntoConstraints = false
        startButton.setContentHuggingPriority(.required, for: .horizontal)

        stopButton = NSButton(title: "Зупинити", target: self, action: #selector(stopConversion))
        stopButton.bezelStyle = .rounded
        stopButton.isEnabled = false
        stopButton.translatesAutoresizingMaskIntoConstraints = false
        stopButton.setContentHuggingPriority(.required, for: .horizontal)

        progressBar = NSProgressIndicator()
        progressBar.style = .bar
        progressBar.isIndeterminate = false
        progressBar.minValue = 0; progressBar.maxValue = 100; progressBar.doubleValue = 0
        progressBar.translatesAutoresizingMaskIntoConstraints = false

        progressLabel = NSTextField(labelWithString: "Очікування запуску")
        progressLabel.font = NSFont.systemFont(ofSize: 12)
        progressLabel.textColor = .secondaryLabelColor
        progressLabel.lineBreakMode = .byTruncatingMiddle
        progressLabel.translatesAutoresizingMaskIntoConstraints = false

        let logTitle = NSTextField(labelWithString: "Хід роботи та звіт:")
        logTitle.font = NSFont.boldSystemFont(ofSize: 13)
        logTitle.translatesAutoresizingMaskIntoConstraints = false

        let scrollView = NSTextView.scrollableTextView()
        scrollView.borderType = .bezelBorder
        scrollView.hasVerticalScroller = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        logView = scrollView.documentView as? NSTextView
        logView.isEditable = false; logView.isSelectable = true
        logView.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        logView.textColor = .labelColor; logView.backgroundColor = .textBackgroundColor
        logView.textContainerInset = NSSize(width: 8, height: 8)

        [statusLabel, updateButton, sep, dirTitle, folderField, browseButton,
         deleteMovCheck, startButton, stopButton, progressBar, progressLabel,
         logTitle, scrollView].forEach { cv.addSubview($0) }

        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: cv.topAnchor, constant: 16),
            statusLabel.leadingAnchor.constraint(equalTo: cv.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: updateButton.leadingAnchor, constant: -10),
            updateButton.centerYAnchor.constraint(equalTo: statusLabel.centerYAnchor),
            updateButton.trailingAnchor.constraint(equalTo: cv.trailingAnchor, constant: -16),

            sep.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 12),
            sep.leadingAnchor.constraint(equalTo: cv.leadingAnchor, constant: 16),
            sep.trailingAnchor.constraint(equalTo: cv.trailingAnchor, constant: -16),

            dirTitle.topAnchor.constraint(equalTo: sep.bottomAnchor, constant: 12),
            dirTitle.leadingAnchor.constraint(equalTo: cv.leadingAnchor, constant: 16),
            folderField.topAnchor.constraint(equalTo: dirTitle.bottomAnchor, constant: 6),
            folderField.leadingAnchor.constraint(equalTo: cv.leadingAnchor, constant: 16),
            folderField.trailingAnchor.constraint(equalTo: browseButton.leadingAnchor, constant: -8),
            browseButton.centerYAnchor.constraint(equalTo: folderField.centerYAnchor),
            browseButton.trailingAnchor.constraint(equalTo: cv.trailingAnchor, constant: -16),

            deleteMovCheck.topAnchor.constraint(equalTo: folderField.bottomAnchor, constant: 12),
            deleteMovCheck.leadingAnchor.constraint(equalTo: cv.leadingAnchor, constant: 16),

            startButton.topAnchor.constraint(equalTo: deleteMovCheck.bottomAnchor, constant: 14),
            startButton.leadingAnchor.constraint(equalTo: cv.leadingAnchor, constant: 16),
            stopButton.centerYAnchor.constraint(equalTo: startButton.centerYAnchor),
            stopButton.leadingAnchor.constraint(equalTo: startButton.trailingAnchor, constant: 8),

            progressBar.topAnchor.constraint(equalTo: startButton.bottomAnchor, constant: 12),
            progressBar.leadingAnchor.constraint(equalTo: cv.leadingAnchor, constant: 16),
            progressBar.trailingAnchor.constraint(equalTo: cv.trailingAnchor, constant: -16),

            progressLabel.topAnchor.constraint(equalTo: progressBar.bottomAnchor, constant: 4),
            progressLabel.leadingAnchor.constraint(equalTo: cv.leadingAnchor, constant: 16),
            progressLabel.trailingAnchor.constraint(equalTo: cv.trailingAnchor, constant: -16),

            logTitle.topAnchor.constraint(equalTo: progressLabel.bottomAnchor, constant: 12),
            logTitle.leadingAnchor.constraint(equalTo: cv.leadingAnchor, constant: 16),
            scrollView.topAnchor.constraint(equalTo: logTitle.bottomAnchor, constant: 6),
            scrollView.leadingAnchor.constraint(equalTo: cv.leadingAnchor, constant: 16),
            scrollView.trailingAnchor.constraint(equalTo: cv.trailingAnchor, constant: -16),
            scrollView.bottomAnchor.constraint(equalTo: cv.bottomAnchor, constant: -16)
        ])
        window.makeKeyAndOrderFront(nil)
    }

    func loadVersions() -> Versions {
        if let d = try? Data(contentsOf: URL(fileURLWithPath: versionsFile)),
           let v = try? JSONDecoder().decode(Versions.self, from: d) { return v }
        return Versions(mp_tag: "невідомо", mp_sha: "", exif_ver: "невідомо")
    }

    func saveVersions(_ v: Versions) {
        if let d = try? JSONEncoder().encode(v) {
            try? d.write(to: URL(fileURLWithPath: versionsFile))
        }
    }

    func verifyBundled() {
        let fm = FileManager.default
        let ok = fm.fileExists(atPath: mpDir + "/motionphoto2.py") && fm.isExecutableFile(atPath: exifDir + "/exiftool")
        if ok {
            let v = loadVersions()
            statusLabel.stringValue = "Офлайн-режим готовий ✔  (MotionPhoto2 \(v.mp_tag) • ExifTool \(v.exif_ver))"
            statusLabel.textColor = .systemGreen
            startButton.isEnabled = true
            var isDir: ObjCBool = false
            if !photoDir.isEmpty && fm.fileExists(atPath: photoDir, isDirectory: &isDir) && isDir.boolValue {
                previewFolder(photoDir)
            } else {
                log("Усі компоненти запаковані всередині програми — інтернет для роботи не потрібен.")
                log("Натисніть «Обрати папку...», щоб обрати папку з оригіналами фото.")
            }
        } else {
            statusLabel.stringValue = "Помилка: відсутні вбудовані файли ✖"
            statusLabel.textColor = .systemRed
            startButton.isEnabled = false
            log("Вбудовані компоненти не знайдено. Перезберіть програму за допомогою build.sh.")
        }
    }

    func log(_ text: String) {
        DispatchQueue.main.async {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
                .foregroundColor: NSColor.labelColor
            ]
            self.logView.textStorage?.append(NSAttributedString(string: text + "\n", attributes: attrs))
            self.logView.scrollToEndOfDocument(nil)
        }
    }

    func clearLog() { DispatchQueue.main.async { self.logView.string = "" } }

    func runCmd(_ exe: String, args: [String], cwd: String? = nil) -> (code: Int32, out: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        if let cwd = cwd { p.currentDirectoryURL = URL(fileURLWithPath: cwd) }
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "\(exifDir):/usr/bin:/bin:/usr/sbin:/sbin"
        env["PYTHONPATH"] = pylibsDir
        env["PYTHONUNBUFFERED"] = "1"
        p.environment = env
        p.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        p.standardOutput = pipe; p.standardError = pipe
        do {
            try p.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            return (p.terminationStatus, String(data: data, encoding: .utf8) ?? "")
        } catch { return (-1, error.localizedDescription) }
    }

    @objc func chooseFolder() {
        if isRunning { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false; panel.canChooseDirectories = true
        panel.prompt = "Обрати"
        panel.message = "Оберіть папку з оригіналами фото та відео"
        panel.directoryURL = URL(fileURLWithPath: !photoDir.isEmpty && FileManager.default.fileExists(atPath: photoDir) ? photoDir : NSHomeDirectory() + "/Desktop")
        panel.beginSheetModal(for: window) { r in
            if r == .OK, let u = panel.url {
                self.photoDir = u.path
                self.folderField.stringValue = self.photoDir
                UserDefaults.standard.set(self.photoDir, forKey: self.configKey)
                self.previewFolder(self.photoDir)
            }
        }
    }

    func analyzeFolder(_ folder: String) -> FolderAnalysis {
        let fm = FileManager.default
        let items = ((try? fm.contentsOfDirectory(atPath: folder)) ?? []).filter { name in
            if name.hasPrefix(".") { return false }
            var isDir: ObjCBool = false
            fm.fileExists(atPath: folder + "/" + name, isDirectory: &isDir)
            return !isDir.boolValue
        }.sorted()
        let set = Set(items)
        var pairs: [(String, String)] = [], photos: [String] = [], videos: [String] = [], others: [String] = []
        for f in items {
            let u = URL(fileURLWithPath: f)
            let base = u.deletingPathExtension().lastPathComponent
            let ext = u.pathExtension.lowercased()
            if ext == "heic" || ext == "jpg" || ext == "jpeg" {
                if set.contains("\(base).MOV") { pairs.append((f, "\(base).MOV")) }
                else if set.contains("\(base).mov") { pairs.append((f, "\(base).mov")) }
                else { photos.append(f) }
            } else if ext == "mov" || ext == "mp4" {
                let isLiveMov = ext == "mov" && ["HEIC","heic","JPG","jpg","JPEG","jpeg"].contains { set.contains("\(base).\($0)") }
                if !isLiveMov { videos.append(f) }
            } else { others.append(f) }
        }
        return FolderAnalysis(total: items.count, livePairs: pairs, regPhotos: photos, regVideos: videos, otherFiles: others)
    }

    func previewFolder(_ folder: String) {
        clearLog()
        let a = analyzeFolder(folder)
        progressBar.doubleValue = 0
        progressLabel.stringValue = "Готово до конвертації (\(a.livePairs.count) Live Photos)"
        log("Папка: \(folder)")
        log("Всього файлів у папці: \(a.total)")
        log("  • Live Photos (пар фото+відео): \(a.livePairs.count) (буде конвертовано)")
        log("  • Звичайних фото (без відео):   \(a.regPhotos.count) (залишаться як є)")
        log("  • Звичайних відео (без фото):   \(a.regVideos.count) (залишаться як є)")
        log("  • Інших файлів (.AAE тощо):     \(a.otherFiles.count) (залишаться як є)")
        if a.livePairs.isEmpty { log("\n⚠ У цій папці немає пар Live Photos для конвертації.") }
    }

    func fileSize(_ path: String) -> UInt64 {
        (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? UInt64) ?? 0
    }

    @objc func stopConversion() {
        shouldCancel = true
        stopButton.isEnabled = false
        progressLabel.stringValue = "Зупинка після завершення поточного файлу..."
    }

    @objc func startConversion() {
        var isDir: ObjCBool = false
        if photoDir.isEmpty || !FileManager.default.fileExists(atPath: photoDir, isDirectory: &isDir) || !isDir.boolValue {
            let alert = NSAlert(); alert.messageText = "Папку не обрано"
            alert.informativeText = "Натисніть «Обрати папку...» і вкажіть папку з фото."; alert.runModal(); return
        }
        let doDelete = (deleteMovCheck.state == .on)
        let currentDir = photoDir
        isRunning = true; shouldCancel = false
        startButton.isEnabled = false; browseButton.isEnabled = false; updateButton.isEnabled = false
        stopButton.isEnabled = true

        DispatchQueue.global(qos: .userInitiated).async {
            defer {
                DispatchQueue.main.async {
                    self.isRunning = false
                    self.startButton.isEnabled = true; self.browseButton.isEnabled = true
                    self.updateButton.isEnabled = true; self.stopButton.isEnabled = false
                }
            }

            self.clearLog()
            DispatchQueue.main.async {
                self.progressBar.isIndeterminate = false
                self.progressBar.doubleValue = 0
                self.progressLabel.stringValue = "Етап 1/2: Аналіз файлів у папці..."
            }
            let a = self.analyzeFolder(currentDir)
            if a.livePairs.isEmpty {
                DispatchQueue.main.async { self.progressLabel.stringValue = "Немає Live Photos для обробки" }
                self.log("У папці немає пар Live Photos. Нічого не змінено.")
                return
            }

            let totalPairs = a.livePairs.count
            DispatchQueue.main.async {
                self.progressBar.minValue = 0
                self.progressBar.maxValue = Double(totalPairs)
                self.progressBar.doubleValue = 0
            }

            let fm = FileManager.default
            var converted: [String] = []
            var failed: [(name: String, reason: String)] = []
            var deletedMovs = 0
            var processed = 0
            var wasCancelled = false

            for (idx, pair) in a.livePairs.enumerated() {
                if DispatchQueue.main.sync(execute: { self.shouldCancel }) {
                    wasCancelled = true; break
                }
                let num = idx + 1
                let pct = Int((Double(idx) / Double(totalPairs)) * 100.0)
                DispatchQueue.main.async {
                    self.progressLabel.stringValue = "Етап 2/2: Конвертація \(num) з \(totalPairs) (\(pct)%) — \(pair.img)"
                }

                let imgPath = currentDir + "/" + pair.img
                let movPath = currentDir + "/" + pair.mov
                let oldSize = self.fileSize(imgPath)

                let res = self.runCmd("/usr/bin/python3", args: [
                    self.mpDir + "/motionphoto2.py",
                    "--input-image", imgPath,
                    "--input-video", movPath,
                    "--overwrite"
                ], cwd: self.mpDir)

                processed += 1
                let newSize = self.fileSize(imgPath)

                if res.code == 0 && newSize > oldSize {
                    converted.append(pair.img)
                    let addedMB = String(format: "%.1f", Double(newSize - oldSize) / 1_048_576.0)
                    var movNote = "(.MOV залишено)"
                    if doDelete && fm.fileExists(atPath: movPath), (try? fm.removeItem(atPath: movPath)) != nil {
                        deletedMovs += 1
                        movNote = "— .MOV видалено"
                    }
                    self.log("[\(num)/\(totalPairs)] ✔ \(pair.img) (+\(addedMB) МБ) \(movNote)")
                } else {
                    let reason = res.code != 0
                        ? (res.out.split(separator: "\n").last.map(String.init) ?? "помилка коду \(res.code)")
                        : "розмір не збільшився (вже конвертовано раніше)"
                    failed.append((pair.img, reason))
                    self.log("[\(num)/\(totalPairs)] ✖ \(pair.img) — пропущено: \(reason) (.MOV збережено)")
                }

                DispatchQueue.main.async {
                    self.progressBar.doubleValue = Double(num)
                    let donePct = Int((Double(num) / Double(totalPairs)) * 100.0)
                    self.progressLabel.stringValue = "Оброблено \(num) з \(totalPairs) (\(donePct)%)"
                }
            }

            DispatchQueue.main.async {
                self.progressLabel.stringValue = wasCancelled
                    ? "Зупинено користувачем на \(processed) з \(totalPairs)"
                    : "Завершено: \(processed) з \(totalPairs) (100%)"
            }

            self.log("\n" + String(repeating: "=", count: 56))
            self.log(wasCancelled ? "           ПІДСУМКОВИЙ ЗВІТ (ЗУПИНЕНО)" : "                   ПІДСУМКОВИЙ ЗВІТ")
            self.log(String(repeating: "=", count: 56))
            self.log("Всього файлів було на старті:              \(a.total)")
            self.log("✔ Успішно перероблено (Live → Motion):     \(converted.count)")
            self.log("✔ Видалено зайвих .MOV файлів:             \(deletedMovs)")
            if wasCancelled {
                self.log("• Не оброблено через зупинку:              \(totalPairs - processed) пар")
            }
            if !failed.isEmpty {
                self.log("\n✖ Пропущено пар Live Photo (\(failed.count)) — їхні .MOV збережено:")
                for f in failed { self.log("   - \(f.name): \(f.reason)") }
            }
            if !a.regPhotos.isEmpty {
                self.log("\n• Звичайні фото (\(a.regPhotos.count)) — залишені без змін (немає парного .MOV):")
                for f in a.regPhotos.prefix(8) { self.log("   - \(f)") }
                if a.regPhotos.count > 8 { self.log("   ... та ще \(a.regPhotos.count - 8) файлів") }
            }
            if !a.regVideos.isEmpty {
                self.log("\n• Звичайні відео (\(a.regVideos.count)) — залишені без змін (немає парного фото):")
                for f in a.regVideos.prefix(8) { self.log("   - \(f)") }
                if a.regVideos.count > 8 { self.log("   ... та ще \(a.regVideos.count - 8) файлів") }
            }
            if !a.otherFiles.isEmpty {
                self.log("\n• Інші файли (\(a.otherFiles.count)) — залишені без змін (.AAE тощо):")
                for f in a.otherFiles.prefix(8) { self.log("   - \(f)") }
                if a.otherFiles.count > 8 { self.log("   ... та ще \(a.otherFiles.count - 8) файлів") }
            }
            self.log(String(repeating: "=", count: 56))
        }
    }

    @objc func checkUpdates() {
        if isRunning { return }
        updateButton.isEnabled = false
        progressLabel.stringValue = "Перевірка наявності оновлень в інтернеті..."

        DispatchQueue.global(qos: .userInitiated).async {
            let cur = self.loadVersions()
            let gh = self.runCmd("/usr/bin/curl", args: ["-fsSL", "--max-time", "8", "https://api.github.com/repos/PetrVys/MotionPhoto2/releases/latest"])
            let ex = self.runCmd("/usr/bin/curl", args: ["-fsSL", "--max-time", "8", "https://exiftool.org/ver.txt"])

            if gh.code != 0 && ex.code != 0 {
                DispatchQueue.main.async {
                    self.updateButton.isEnabled = true
                    self.progressLabel.stringValue = "Немає інтернету — працюємо автономно"
                    let a = NSAlert()
                    a.messageText = "Немає з'єднання з інтернетом"
                    a.informativeText = "Програма повністю автономна й продовжує працювати з вбудованими версіями (MotionPhoto2 \(cur.mp_tag), ExifTool \(cur.exif_ver))."
                    a.runModal()
                }
                return
            }

            var latestTag = cur.mp_tag
            var releaseNotes = ""
            if gh.code == 0, let data = gh.out.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                if let t = obj["tag_name"] as? String, !t.isEmpty { latestTag = t }
                if let b = obj["body"] as? String { releaseNotes = b.trimmingCharacters(in: .whitespacesAndNewlines) }
            }

            let latestExif = (ex.code == 0) ? ex.out.trimmingCharacters(in: .whitespacesAndNewlines) : cur.exif_ver
            let mpHasUpd = !latestTag.isEmpty && latestTag != cur.mp_tag
            let exifHasUpd = !latestExif.isEmpty && latestExif.count <= 12 && latestExif != cur.exif_ver

            var msg = ""
            if mpHasUpd {
                let shortNotes = releaseNotes.isEmpty ? "Опис змін не вказано." : String(releaseNotes.prefix(350))
                msg += "▪ MotionPhoto2: є оновлення \(cur.mp_tag) → \(latestTag)\n"
                msg += "  Що нового: \(shortNotes)\n"
                msg += "  Чи потрібно: бажано оновити, якщо є виправлення для HEIC/Live Photos.\n\n"
            } else {
                msg += "▪ MotionPhoto2 (\(cur.mp_tag)): актуальна версія, оновлення не потрібне.\n\n"
            }

            if exifHasUpd {
                msg += "▪ ExifTool: є оновлення \(cur.exif_ver) → \(latestExif)\n"
                msg += "  Що нового: підтримка нових моделей камер і дрібні правки метаданих.\n"
                msg += "  Чи потрібно: НЕ обов'язково, якщо ваші фото вже конвертуються коректно."
            } else {
                msg += "▪ ExifTool (\(cur.exif_ver)): актуальна версія, оновлення не потрібне."
            }

            DispatchQueue.main.async {
                self.updateButton.isEnabled = true
                self.progressLabel.stringValue = "Перевірку оновлень завершено"
                let alert = NSAlert()
                alert.messageText = (mpHasUpd || exifHasUpd) ? "Доступні оновлення компонентів" : "У вас найсвіжіші версії"
                alert.informativeText = msg
                if mpHasUpd || exifHasUpd {
                    alert.addButton(withTitle: "Оновити всередині програми")
                    alert.addButton(withTitle: "Не зараз")
                    if alert.runModal() == .alertFirstButtonReturn {
                        self.performUpdate(updateMP: mpHasUpd, newTag: latestTag, updateExif: exifHasUpd, newExif: latestExif)
                    }
                } else {
                    alert.addButton(withTitle: "ОК")
                    alert.runModal()
                }
            }
        }
    }

    func performUpdate(updateMP: Bool, newTag: String, updateExif: Bool, newExif: String) {
        updateButton.isEnabled = false; startButton.isEnabled = false
        progressBar.isIndeterminate = true; progressBar.startAnimation(nil)
        progressLabel.stringValue = "Завантаження оновлень у програму..."

        DispatchQueue.global(qos: .userInitiated).async {
            let fm = FileManager.default
            var v = self.loadVersions()
            var errs: [String] = []

            if updateMP {
                let tmp = "/tmp/mp_update_\(Int(Date().timeIntervalSince1970))"
                let r = self.runCmd("/usr/bin/git", args: ["clone", "--depth", "1", "https://github.com/PetrVys/MotionPhoto2.git", tmp])
                if r.code == 0 {
                    let sha = self.runCmd("/usr/bin/git", args: ["-C", tmp, "rev-parse", "--short", "HEAD"]).out.trimmingCharacters(in: .whitespacesAndNewlines)
                    try? fm.removeItem(atPath: tmp + "/.git")
                    try? fm.removeItem(atPath: self.mpDir)
                    do {
                        try fm.moveItem(atPath: tmp, toPath: self.mpDir)
                        v.mp_tag = newTag; v.mp_sha = sha
                        self.log("✔ MotionPhoto2 оновлено до \(newTag).")
                    } catch { errs.append("MotionPhoto2: \(error.localizedDescription)") }
                } else {
                    try? fm.removeItem(atPath: tmp)
                    errs.append("Не вдалося завантажити MotionPhoto2.")
                }
            }

            if updateExif {
                let tar = "/tmp/exif_upd.tar.gz"
                let tmpDir = "/tmp/exif_upd_dir"
                try? fm.removeItem(atPath: tmpDir); try? fm.createDirectory(atPath: tmpDir, withIntermediateDirectories: true)
                var dl = self.runCmd("/usr/bin/curl", args: ["-fsSL", "https://exiftool.org/Image-ExifTool-\(newExif).tar.gz", "-o", tar])
                if dl.code != 0 {
                    dl = self.runCmd("/usr/bin/curl", args: ["-fsSL", "https://sourceforge.net/projects/exiftool/files/Image-ExifTool-\(newExif).tar.gz/download", "-o", tar])
                }
                if dl.code == 0 && self.runCmd("/usr/bin/tar", args: ["-xzf", tar, "-C", tmpDir]).code == 0 {
                    try? fm.removeItem(atPath: self.exifDir)
                    do {
                        try fm.moveItem(atPath: "\(tmpDir)/Image-ExifTool-\(newExif)", toPath: self.exifDir)
                        v.exif_ver = newExif
                        self.log("✔ ExifTool оновлено до \(newExif).")
                    } catch { errs.append("ExifTool: \(error.localizedDescription)") }
                } else { errs.append("Не вдалося завантажити ExifTool \(newExif).") }
                try? fm.removeItem(atPath: tar); try? fm.removeItem(atPath: tmpDir)
            }

            self.saveVersions(v)
            DispatchQueue.main.async {
                self.progressBar.stopAnimation(nil); self.progressBar.isIndeterminate = false; self.progressBar.doubleValue = 0
                self.updateButton.isEnabled = true; self.startButton.isEnabled = true
                self.verifyBundled()
                self.progressLabel.stringValue = errs.isEmpty ? "Оновлення успішно встановлено ✔" : "Оновлення завершено з помилками"
                if !errs.isEmpty { self.log("Помилки оновлення:\n" + errs.joined(separator: "\n")) }
            }
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
