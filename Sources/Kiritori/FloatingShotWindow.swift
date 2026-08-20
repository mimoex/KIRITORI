import AppKit
import UniformTypeIdentifiers

// MARK: - Resize edge

struct ResizeEdges: OptionSet {
    let rawValue: Int

    static let left   = ResizeEdges(rawValue: 1 << 0)
    static let right  = ResizeEdges(rawValue: 1 << 1)
    static let top    = ResizeEdges(rawValue: 1 << 2)
    static let bottom = ResizeEdges(rawValue: 1 << 3)
}

struct ResizeFrameCalculator {
    static func frame(
        from original: NSRect,
        edges: ResizeEdges,
        delta: NSPoint,
        minimumDimension: CGFloat
    ) -> NSRect {
        guard original.width > 0, original.height > 0 else {
            return original
        }

        let minimumScale = max(
            minimumDimension / original.width,
            minimumDimension / original.height
        )
        let changesWidth = edges.contains(.left) || edges.contains(.right)
        let changesHeight = edges.contains(.top) || edges.contains(.bottom)

        guard changesWidth || changesHeight else {
            return original
        }

        let widthScale: CGFloat = if edges.contains(.left) {
            (original.width - delta.x) / original.width
        } else {
            (original.width + delta.x) / original.width
        }

        let heightScale: CGFloat = if edges.contains(.bottom) {
            (original.height - delta.y) / original.height
        } else {
            (original.height + delta.y) / original.height
        }

        let requestedScale: CGFloat

        if changesWidth && changesHeight {
            // The dominant pointer axis drives a corner resize.
            requestedScale = abs(delta.x / original.width)
                >= abs(delta.y / original.height)
                ? widthScale
                : heightScale
        } else if changesWidth {
            requestedScale = widthScale
        } else {
            requestedScale = heightScale
        }

        let scale = max(minimumScale, requestedScale)
        let newSize = NSSize(
            width: original.width * scale,
            height: original.height * scale
        )

        let newX: CGFloat
        if edges.contains(.left) {
            newX = original.maxX - newSize.width
        } else if edges.contains(.right) {
            newX = original.minX
        } else {
            newX = original.midX - newSize.width / 2
        }

        let newY: CGFloat
        if edges.contains(.bottom) {
            newY = original.maxY - newSize.height
        } else if edges.contains(.top) {
            newY = original.minY
        } else {
            newY = original.midY - newSize.height / 2
        }

        return NSRect(origin: NSPoint(x: newX, y: newY), size: newSize)
    }
}


// MARK: - Draggable / Resizable Image View

final class DraggableImageView: NSImageView {
    var onCopy: (() -> Void)?
    var onClose: (() -> Void)?

    /// 端から何pt以内をリサイズ領域とするか
    private let resizeMargin: CGFloat = 8

    /// 最小表示サイズ
    private let minimumDimension: CGFloat = 64

    private var resizeEdges: ResizeEdges = []

    private var resizeStartFrame: NSRect = .zero
    private var resizeStartMouseLocation: NSPoint = .zero

    override var acceptsFirstResponder: Bool {
        true
    }

    override func acceptsFirstMouse(
        for event: NSEvent?
    ) -> Bool {
        true
    }

    // MARK: - Mouse

    override func mouseDown(with event: NSEvent) {
        NSApp.activate(ignoringOtherApps: true)

        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(self)

        let point = convert(
            event.locationInWindow,
            from: nil
        )

        let edges = resizeEdges(at: point)

        if !edges.isEmpty {
            // リサイズ開始
            resizeEdges = edges

            if let window {
                resizeStartFrame = window.frame
            }

            resizeStartMouseLocation =
                NSEvent.mouseLocation

            return
        }

        // 端以外なら通常のウィンドウ移動
        window?.performDrag(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        guard !resizeEdges.isEmpty,
              let window
        else {
            return
        }

        let current =
            NSEvent.mouseLocation

        let deltaX =
            current.x
            - resizeStartMouseLocation.x

        let deltaY =
            current.y
            - resizeStartMouseLocation.y

        let newFrame =
            resizedFrame(
                original: resizeStartFrame,
                edges: resizeEdges,
                deltaX: deltaX,
                deltaY: deltaY
            )

        window.setFrame(
            newFrame,
            display: true
        )
        window.invalidateCursorRects(for: self)
    }

    override func mouseUp(with event: NSEvent) {
        resizeEdges = []
        window?.invalidateCursorRects(for: self)
    }

    // MARK: - Cursor

    override func resetCursorRects() {
        super.resetCursorRects()

        let margin = min(resizeMargin, bounds.width / 2, bounds.height / 2)
        let innerWidth = max(0, bounds.width - margin * 2)
        let innerHeight = max(0, bounds.height - margin * 2)

        addCursorRect(
            NSRect(x: margin, y: margin, width: innerWidth, height: innerHeight),
            cursor: .openHand
        )

        let regions: [(NSRect, ResizeEdges)] = [
            (NSRect(x: bounds.minX, y: bounds.maxY - margin, width: margin, height: margin), [.left, .top]),
            (NSRect(x: bounds.maxX - margin, y: bounds.maxY - margin, width: margin, height: margin), [.right, .top]),
            (NSRect(x: bounds.minX, y: bounds.minY, width: margin, height: margin), [.left, .bottom]),
            (NSRect(x: bounds.maxX - margin, y: bounds.minY, width: margin, height: margin), [.right, .bottom]),
            (NSRect(x: bounds.minX, y: bounds.minY + margin, width: margin, height: innerHeight), [.left]),
            (NSRect(x: bounds.maxX - margin, y: bounds.minY + margin, width: margin, height: innerHeight), [.right]),
            (NSRect(x: bounds.minX + margin, y: bounds.maxY - margin, width: innerWidth, height: margin), [.top]),
            (NSRect(x: bounds.minX + margin, y: bounds.minY, width: innerWidth, height: margin), [.bottom])
        ]

        for (rect, edges) in regions {
            addCursorRect(rect, cursor: resizeCursor(for: edges))
        }
    }

    private func resizeCursor(for edges: ResizeEdges) -> NSCursor {
        if #available(macOS 15.0, *) {
            let position: NSCursor.FrameResizePosition

            switch edges {
            case [.left, .top]: position = .topLeft
            case [.right, .top]: position = .topRight
            case [.left, .bottom]: position = .bottomLeft
            case [.right, .bottom]: position = .bottomRight
            case [.left]: position = .left
            case [.right]: position = .right
            case [.top]: position = .top
            default: position = .bottom
            }

            return NSCursor.frameResize(position: position, directions: .all)
        }

        if edges.contains(.left) || edges.contains(.right) {
            return .resizeLeftRight
        }

        return .resizeUpDown
    }

    // MARK: - Keyboard

    override func performKeyEquivalent(
        with event: NSEvent
    ) -> Bool {
        let modifiers =
            event.modifierFlags
                .intersection(
                    .deviceIndependentFlagsMask
                )
                .subtracting([
                    .capsLock,
                    .numericPad,
                    .function
                ])

        // Command + C
        if modifiers == .command,
           event.charactersIgnoringModifiers?
            .lowercased() == "c" {

            onCopy?()
            return true
        }

        return super.performKeyEquivalent(
            with: event
        )
    }

    override func keyDown(
        with event: NSEvent
    ) {
        // Escape
        if event.keyCode == 53 {
            onClose?()
            return
        }

        super.keyDown(with: event)
    }

    // MARK: - Resize detection

    private func resizeEdges(
        at point: NSPoint
    ) -> ResizeEdges {
        var edges: ResizeEdges = []

        if point.x <= bounds.minX + resizeMargin {
            edges.insert(.left)
        }

        if point.x >= bounds.maxX - resizeMargin {
            edges.insert(.right)
        }

        if point.y <= bounds.minY + resizeMargin {
            edges.insert(.bottom)
        }

        if point.y >= bounds.maxY - resizeMargin {
            edges.insert(.top)
        }

        return edges
    }

    // MARK: - Resize calculation

    private func resizedFrame(
        original: NSRect,
        edges: ResizeEdges,
        deltaX: CGFloat,
        deltaY: CGFloat
    ) -> NSRect {
        ResizeFrameCalculator.frame(
            from: original,
            edges: edges,
            delta: NSPoint(x: deltaX, y: deltaY),
            minimumDimension: minimumDimension
        )
    }
}


// MARK: - Floating Screenshot Window

final class FloatingShotWindow: NSPanel {
    let shotImage: NSImage

    var onCloseShot:
        ((FloatingShotWindow) -> Void)?

    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        false
    }

    init(
        image: NSImage,
        frame: NSRect
    ) {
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

        hidesOnDeactivate = false

        /*
         * ドラッグ処理はDraggableImageView側で
         * 明示的に扱う。
         */
        isMovableByWindowBackground = false

        isReleasedWhenClosed = false

        let imageView =
            DraggableImageView(
                frame:
                    NSRect(
                        origin: .zero,
                        size: frame.size
                    )
            )

        imageView.autoresizingMask = [
            .width,
            .height
        ]

        imageView.image =
            image

        /*
         * ウィンドウ自体の縦横比を固定するため、
         * scaleAxesIndependentlyでも画像は歪まない。
         */
        imageView.imageScaling =
            .scaleAxesIndependently

        imageView.imageAlignment =
            .alignCenter

        imageView.menu =
            makeContextMenu()

        imageView.onCopy = {
            [weak self] in

            self?.copyImage()
        }

        imageView.onClose = {
            [weak self] in

            self?.closeShot()
        }

        contentView =
            imageView
    }

    func show() {
        orderFrontRegardless()
    }

    // MARK: - Copy

    @objc private func copyImage() {
        let pasteboard =
            NSPasteboard.general

        pasteboard.clearContents()

        if !pasteboard.writeObjects([
            shotImage
        ]) {
            NSSound.beep()
        }
    }

    // MARK: - Save

    @objc private func savePNG() {
        let savePanel =
            NSSavePanel()

        savePanel.allowedContentTypes = [
            .png
        ]

        savePanel.canCreateDirectories =
            true

        savePanel.nameFieldStringValue =
            "Screenshot-\(timestamp()).png"

        guard
            savePanel.runModal() == .OK,
            let url = savePanel.url,
            let tiff =
                shotImage.tiffRepresentation,
            let bitmap =
                NSBitmapImageRep(
                    data: tiff
                ),
            let png =
                bitmap.representation(
                    using: .png,
                    properties: [:]
                )
        else {
            return
        }

        do {
            try png.write(
                to: url,
                options: .atomic
            )
        } catch {
            NSAlert(error: error)
                .runModal()
        }
    }

    // MARK: - Close

    @objc private func closeShot() {
        orderOut(nil)

        onCloseShot?(self)
    }

    // MARK: - Context Menu

    private func makeContextMenu()
        -> NSMenu {

        let menu = NSMenu()

        let copy =
            NSMenuItem(
                title: "Copy",
                action:
                    #selector(copyImage),
                keyEquivalent: ""
            )

        copy.target = self

        menu.addItem(copy)

        let save =
            NSMenuItem(
                title: "Save as PNG…",
                action:
                    #selector(savePNG),
                keyEquivalent: ""
            )

        save.target = self

        menu.addItem(save)

        menu.addItem(
            .separator()
        )

        let close =
            NSMenuItem(
                title: "Close",
                action:
                    #selector(closeShot),
                keyEquivalent: ""
            )

        close.target = self

        menu.addItem(close)

        return menu
    }

    private func timestamp()
        -> String {

        let formatter =
            DateFormatter()

        formatter.dateFormat =
            "yyyyMMdd-HHmmss"

        return formatter.string(
            from: Date()
        )
    }
}
