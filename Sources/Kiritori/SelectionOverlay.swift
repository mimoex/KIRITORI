import AppKit

final class SelectionPanel: NSPanel {
    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        false
    }
}

final class SelectionOverlayView: NSView {
    let targetScreen: NSScreen

    var onFinish: ((NSScreen, NSRect) -> Void)?
    var onCancel: (() -> Void)?

    private var startPoint: NSPoint?
    private var selectionRect: NSRect = .zero

    init(
        frame: NSRect,
        screen: NSScreen
    ) {
        self.targetScreen = screen

        super.init(frame: frame)
    }

    required init?(coder: NSCoder) {
        fatalError(
            "init(coder:) has not been implemented"
        )
    }

    override var acceptsFirstResponder: Bool {
        true
    }

    /*
     * アプリが非アクティブだった場合でも、
     * 最初のクリックをこのViewが受け取る。
     */
    override func acceptsFirstMouse(
        for event: NSEvent?
    ) -> Bool {
        true
    }

    // MARK: - Mouse

    override func mouseDown(
        with event: NSEvent
    ) {
        /*
         * サブディスプレイ側をクリックした場合、
         * そのpanelをkey windowにする。
         */
        window?.makeKey()
        window?.makeFirstResponder(self)

        let point =
            clamp(
                convert(
                    event.locationInWindow,
                    from: nil
                )
            )

        startPoint = point

        selectionRect =
            NSRect(
                origin: point,
                size: .zero
            )

        needsDisplay = true
    }

    override func mouseDragged(
        with event: NSEvent
    ) {
        guard let startPoint else {
            return
        }

        let current =
            clamp(
                convert(
                    event.locationInWindow,
                    from: nil
                )
            )

        selectionRect =
            normalizedRect(
                from: startPoint,
                to: current
            )
            .intersection(bounds)

        needsDisplay = true
    }

    override func mouseUp(
        with event: NSEvent
    ) {
        guard let startPoint else {
            return
        }

        let current =
            clamp(
                convert(
                    event.locationInWindow,
                    from: nil
                )
            )

        let rect =
            normalizedRect(
                from: startPoint,
                to: current
            )
            .intersection(bounds)

        self.startPoint = nil
        selectionRect = rect

        needsDisplay = true

        guard
            rect.width >= 2,
            rect.height >= 2
        else {
            resetSelection()
            return
        }

        print(
            """
            [selection]
              screen: \(targetScreen.localizedName)
              frame: \(targetScreen.frame)
              local rect: \(rect)
            """
        )

        onFinish?(
            targetScreen,
            rect
        )
    }

    override func rightMouseDown(
        with event: NSEvent
    ) {
        onCancel?()
    }

    // MARK: - Keyboard

    override func keyDown(
        with event: NSEvent
    ) {
        // Escape
        if event.keyCode == 53 {
            onCancel?()
            return
        }

        super.keyDown(with: event)
    }

    // MARK: - Drawing

    override func draw(
        _ dirtyRect: NSRect
    ) {
        super.draw(dirtyRect)

        // 画面を暗くする
        NSColor.black
            .withAlphaComponent(0.32)
            .setFill()

        bounds.fill()

        guard
            selectionRect.width > 0,
            selectionRect.height > 0,
            let context =
                NSGraphicsContext
                    .current?
                    .cgContext
        else {
            return
        }

        // 選択範囲を透明に戻す
        context.saveGState()

        context.setBlendMode(.clear)

        context.fill(
            selectionRect
        )

        context.restoreGState()

        // 選択枠
        NSColor.white.setStroke()

        let outline =
            NSBezierPath(
                rect:
                    selectionRect
                        .insetBy(
                            dx: 0.5,
                            dy: 0.5
                        )
            )

        outline.lineWidth = 1
        outline.stroke()

        drawSizeLabel()
    }

    private func drawSizeLabel() {
        guard
            selectionRect.width > 0,
            selectionRect.height > 0
        else {
            return
        }

        let text =
            "\(Int(selectionRect.width)) × \(Int(selectionRect.height))"

        let attributes:
            [NSAttributedString.Key: Any] = [
                .font:
                    NSFont
                        .monospacedDigitSystemFont(
                            ofSize: 12,
                            weight: .medium
                        ),

                .foregroundColor:
                    NSColor.white
            ]

        let attributed =
            NSAttributedString(
                string: text,
                attributes: attributes
            )

        let textSize =
            attributed.size()

        let padding: CGFloat = 6

        var x =
            selectionRect.minX

        var y =
            selectionRect.minY
            - textSize.height
            - padding * 2
            - 4

        if y < bounds.minY + 4 {
            y =
                selectionRect.maxY
                + 4
        }

        var box =
            NSRect(
                x: x,
                y: y,

                width:
                    textSize.width
                    + padding * 2,

                height:
                    textSize.height
                    + padding * 2
            )

        if box.maxX > bounds.maxX {
            x =
                bounds.maxX
                - box.width
                - 4

            box.origin.x = x
        }

        if box.maxY > bounds.maxY {
            y =
                bounds.maxY
                - box.height
                - 4

            box.origin.y = y
        }

        NSColor.black
            .withAlphaComponent(0.75)
            .setFill()

        NSBezierPath(
            roundedRect: box,
            xRadius: 4,
            yRadius: 4
        ).fill()

        attributed.draw(
            at:
                NSPoint(
                    x:
                        box.minX
                        + padding,

                    y:
                        box.minY
                        + padding
                )
        )
    }

    private func clamp(
        _ point: NSPoint
    ) -> NSPoint {
        NSPoint(
            x:
                min(
                    max(
                        point.x,
                        bounds.minX
                    ),
                    bounds.maxX
                ),

            y:
                min(
                    max(
                        point.y,
                        bounds.minY
                    ),
                    bounds.maxY
                )
        )
    }

    private func normalizedRect(
        from a: NSPoint,
        to b: NSPoint
    ) -> NSRect {
        NSRect(
            x: min(a.x, b.x),
            y: min(a.y, b.y),
            width: abs(a.x - b.x),
            height: abs(a.y - b.y)
        )
    }

    private func resetSelection() {
        startPoint = nil
        selectionRect = .zero

        needsDisplay = true
    }
}


// MARK: - Per-screen controller

final class SelectionController {
    let screen: NSScreen

    private let panel:
        SelectionPanel

    private let overlayView:
        SelectionOverlayView

    init(
        screen: NSScreen,
        onSelected:
            @escaping (
                NSScreen,
                NSRect
            ) -> Void,
        onCancelled:
            @escaping () -> Void
    ) {
        self.screen = screen

        /*
         * 重要:
         * 各ディスプレイ専用のNSPanelを作る。
         */
        panel =
            SelectionPanel(
                contentRect:
                    NSRect(
                        origin: .zero,
                        size: screen.frame.size
                    ),

                styleMask:
                    [.borderless],

                backing:
                    .buffered,

                defer:
                    false,

                screen:
                    screen
            )

        overlayView =
            SelectionOverlayView(
                frame:
                    NSRect(
                        origin: .zero,
                        size: screen.frame.size
                    ),

                screen:
                    screen
            )

        overlayView
            .autoresizingMask = [
                .width,
                .height
            ]

        panel.isOpaque = false

        panel.backgroundColor =
            .clear

        panel.hasShadow = false

        /*
         * スクショUIなので通常ウィンドウより上。
         */
        panel.level =
            .screenSaver

        /*
         * Spaces / fullscreenを跨げるようにする。
         */
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]

        // 他アプリ非アクティブでも消さない
        panel.hidesOnDeactivate =
            false

        panel.isReleasedWhenClosed =
            false

        panel.ignoresMouseEvents =
            false

        panel.acceptsMouseMovedEvents =
            true

        panel.animationBehavior =
            .none

        panel.contentView =
            overlayView

        /*
         * NSScreen.frameはglobal coordinateなので、
         * 明示的に対象画面へ移動する。
         *
         * 外部画面が左にあれば x < 0 でも正常。
         */
        panel.setFrame(
            screen.frame,
            display: false
        )

        overlayView.onFinish = {
            screen,
            rect in

            onSelected(
                screen,
                rect
            )
        }

        overlayView.onCancel = {
            onCancelled()
        }
    }

    func show() {
        /*
         * makeKeyAndOrderFrontではなく、
         * まず全パネルを表示する。
         */
        panel.setFrame(
            screen.frame,
            display: true
        )

        panel.orderFrontRegardless()
    }

    func makeKey() {
        panel.makeKeyAndOrderFront(
            nil
        )

        panel.makeFirstResponder(
            overlayView
        )
    }

    func dismiss() {
        panel.orderOut(nil)

        overlayView.onFinish =
            nil

        overlayView.onCancel =
            nil
    }
}


// MARK: - Multi-display session

final class SelectionSession {
    private var controllers:
        [SelectionController] = []

    private var finished =
        false

    private var onSelected:
        ((NSScreen, NSRect) -> Void)?

    private var onCancelled:
        (() -> Void)?

    init(
        screens: [NSScreen],

        onSelected:
            @escaping (
                NSScreen,
                NSRect
            ) -> Void,

        onCancelled:
            @escaping () -> Void
    ) {
        self.onSelected =
            onSelected

        self.onCancelled =
            onCancelled

        controllers =
            screens.map { screen in

                SelectionController(
                    screen: screen,

                    onSelected: {
                        [weak self]
                        selectedScreen,
                        rect in

                        self?.finish(
                            screen:
                                selectedScreen,
                            rect:
                                rect
                        )
                    },

                    onCancelled: {
                        [weak self] in

                        self?.cancel()
                    }
                )
            }
    }

    func show() {
        print(
            "[selection] screens = \(controllers.count)"
        )

        for controller in controllers {
            print(
                """
                [selection] overlay
                  name: \(controller.screen.localizedName)
                  frame: \(controller.screen.frame)
                """
            )

            controller.show()
        }

        /*
         * ここでアプリをアクティブにする。
         * 先に全windowを表示してから行う。
         */
        NSApp.activate(
            ignoringOtherApps: true
        )

        /*
         * マウスポインタがある画面を
         * 最初のkey windowにする。
         *
         * サブ側をクリックすれば
         * SelectionOverlayView.mouseDown() が
         * そちらをkeyに切り替える。
         */
        let mouse =
            NSEvent.mouseLocation

        if let controller =
            controllers.first(
                where: {
                    NSMouseInRect(
                        mouse,
                        $0.screen.frame,
                        false
                    )
                }
            ) {

            controller.makeKey()

        } else {
            controllers.first?
                .makeKey()
        }
    }

    func cancel() {
        guard !finished else {
            return
        }

        finished = true

        dismissAll()

        let callback =
            onCancelled

        onSelected = nil
        onCancelled = nil

        callback?()
    }

    private func finish(
        screen: NSScreen,
        rect: NSRect
    ) {
        guard !finished else {
            return
        }

        finished = true

        /*
         * キャプチャ前に全overlayを消す。
         */
        dismissAll()

        let callback =
            onSelected

        onSelected = nil
        onCancelled = nil

        callback?(
            screen,
            rect
        )
    }

    private func dismissAll() {
        for controller in controllers {
            controller.dismiss()
        }

        controllers.removeAll()
    }
}