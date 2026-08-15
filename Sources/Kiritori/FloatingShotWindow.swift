import AppKit
import UniformTypeIdentifiers

/// 貼り付けたスクリーンショットを表示するビュー。
///
/// - 左クリック: このスクリーンショットを選択（key window / first responder）
/// - 左ドラッグ: スクリーンショットを移動
/// - Command + C: 画像をクリップボードへコピー
/// - Escape: このスクリーンショットを閉じる
/// - 右クリック: コンテキストメニュー
final class DraggableImageView: NSImageView {
    var onCopy: (() -> Void)?
    var onClose: (() -> Void)?

    override var acceptsFirstResponder: Bool {
        true
    }

    /// KIRITORI が非アクティブでも、最初のクリックをそのまま受け取る。
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        // クリックしたスクリーンショットをキーボード操作対象にする。
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(self)

        // borderless window を画像上のドラッグで移動する。
        window?.performDrag(with: event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = normalizedModifiers(event.modifierFlags)

        if modifiers == .command,
           event.charactersIgnoringModifiers?.lowercased() == "c" {
            onCopy?()
            return true
        }

        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        // Escape
        if event.keyCode == 53 {
            onClose?()
            return
        }

        super.keyDown(with: event)
    }

    private func normalizedModifiers(
        _ modifiers: NSEvent.ModifierFlags
    ) -> NSEvent.ModifierFlags {
        modifiers
            .intersection(.deviceIndependentFlagsMask)
            .subtracting([.capsLock, .numericPad, .function])
    }
}

/// キャプチャ画像を常時最前面に貼り付けるパネル。
final class FloatingShotWindow: NSPanel {
    let shotImage: NSImage

    var onCloseShot: ((FloatingShotWindow) -> Void)?

    /// borderless NSPanel でもクリック時に key window になれるようにする。
    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        false
    }

    init(image: NSImage, frame: NSRect) {
        self.shotImage = image

        super.init(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        isOpaque = true
        backgroundColor = .black
        hasShadow = true

        level = .floating

        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary
        ]

        // 他アプリをクリックしても消さない
        hidesOnDeactivate = false

        isReleasedWhenClosed = false

        let imageView = DraggableImageView(
            frame: NSRect(origin: .zero, size: frame.size)
        )

        imageView.autoresizingMask = [.width, .height]
        imageView.image = image
        imageView.imageScaling = .scaleAxesIndependently
        imageView.imageAlignment = .alignCenter
        imageView.menu = makeContextMenu()

        imageView.onCopy = { [weak self] in
            self?.copyImage()
        }

        imageView.onClose = { [weak self] in
            self?.closeShot()
        }

        contentView = imageView
    }

    func show() {
        orderFrontRegardless()
    }

    // MARK: - Actions

    @objc private func copyImage() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        if !pasteboard.writeObjects([shotImage]) {
            NSSound.beep()
        }
    }

    @objc private func savePNG() {
        let savePanel = NSSavePanel()

        savePanel.allowedContentTypes = [.png]
        savePanel.canCreateDirectories = true
        savePanel.nameFieldStringValue =
            "Screenshot-\(timestamp()).png"

        guard savePanel.runModal() == .OK,
              let url = savePanel.url,
              let tiff = shotImage.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(
                using: .png,
                properties: [:]
              ) else {
            return
        }

        do {
            try png.write(
                to: url,
                options: .atomic
            )
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @objc private func closeShot() {
        orderOut(nil)
        onCloseShot?(self)
    }

    // MARK: - Context menu

    private func makeContextMenu() -> NSMenu {
        let menu = NSMenu()

        let copy = NSMenuItem(
            title: "Copy",
            action: #selector(copyImage),
            keyEquivalent: ""
        )
        copy.target = self
        menu.addItem(copy)

        let save = NSMenuItem(
            title: "Save as PNG…",
            action: #selector(savePNG),
            keyEquivalent: ""
        )
        save.target = self
        menu.addItem(save)

        menu.addItem(.separator())

        let close = NSMenuItem(
            title: "Close",
            action: #selector(closeShot),
            keyEquivalent: ""
        )
        close.target = self
        menu.addItem(close)

        return menu
    }

    private func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"

        return formatter.string(from: Date())
    }
}