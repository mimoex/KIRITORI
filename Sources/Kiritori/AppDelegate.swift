import AppKit
import CoreGraphics

@MainActor
final class AppDelegate:
    NSObject,
    NSApplicationDelegate {

    private let hotKeyManager =
        HotKeyManager()

    private var statusItem:
        NSStatusItem?

    // デュアルディスプレイ対応:
    // 以前の SelectionController? ではなく SelectionSession? を保持する
    private var selectionSession:
        SelectionSession?

    private var floatingWindows:
        [FloatingShotWindow] = []

    func applicationDidFinishLaunching(
        _ notification: Notification
    ) {
        setupStatusItem()

        hotKeyManager.onPressed = {
            [weak self] in
            self?.beginCapture()
        }

        do {
            try hotKeyManager
                .registerControlShiftZ()
        } catch {
            showError(
                """
                グローバルホットキーの登録に失敗しました。
                \(error)
                """
            )
        }
    }

    private func setupStatusItem() {
        let item =
            NSStatusBar.system.statusItem(
                withLength:
                    NSStatusItem.squareLength
            )

        item.button?.image = NSImage(
            systemSymbolName:
                "camera.viewfinder",
            accessibilityDescription:
                "KIRITORI"
        )

        let menu = NSMenu()

        let capture = NSMenuItem(
            title: "Capture  ⌃⇧Z",
            action:
                #selector(captureFromMenu),
            keyEquivalent: ""
        )

        capture.target = self
        menu.addItem(capture)

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Quit KIRITORI",
            action:
                #selector(quitApplication),
            keyEquivalent: "q"
        )

        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
    }

    @objc private func captureFromMenu() {
        beginCapture()
    }

    @objc private func quitApplication() {
        NSApp.terminate(nil)
    }

    private func beginCapture() {
        /*
        * 古いselection sessionが残っていたとしても
        * 必ず破棄して新しいものを開始する。
        *
        * これにより、
        * 「一度失敗すると二度と暗くならない」
        * 状態を防ぐ。
        */
        if let oldSession =
            selectionSession {

            print(
                "[selection] stale session detected; resetting"
            )

            oldSession.cancel()

            selectionSession =
                nil
        }

        if !CGPreflightScreenCaptureAccess() {
            let granted =
                CGRequestScreenCaptureAccess()

            guard granted else {
                showError(
                    """
                    画面収録の許可が必要です。
                    システム設定 → プライバシーとセキュリティ → 画面とシステムオーディオの収録 で許可してください。
                    """
                )

                return
            }
        }

        let screens =
            NSScreen.screens

        guard !screens.isEmpty else {
            showError(
                "ディスプレイを取得できませんでした。"
            )

            return
        }

        print(
            "[display] count = \(screens.count)"
        )

        for screen in screens {
            let id =
                screen.deviceDescription[
                    NSDeviceDescriptionKey(
                        "NSScreenNumber"
                    )
                ]

            print(
                """
                [display]
                name: \(screen.localizedName)
                id: \(String(describing: id))
                frame: \(screen.frame)
                scale: \(screen.backingScaleFactor)
                """
            )
        }

        let session =
            SelectionSession(
                screens: screens,

                onSelected: {
                    [weak self]
                    screen,
                    rect in

                    guard let self else {
                        return
                    }

                    /*
                    * capture開始前に必ずnilへ。
                    */
                    self.selectionSession =
                        nil

                    self.capture(
                        screen: screen,
                        rect: rect
                    )
                },

                onCancelled: {
                    [weak self] in

                    self?.selectionSession =
                        nil
                }
            )

        selectionSession =
            session

        session.show()
    }

    private func capture(
        screen: NSScreen,
        rect: NSRect
    ) {
        Task { [weak self] in
            guard let self else {
                return
            }

            do {
                let shot =
                    try await
                    CaptureManager.capture(
                        screen: screen,
                        selectionInScreen: rect
                    )

                self.showFloatingShot(
                    shot,
                    screen: screen,
                    selectionRect: rect
                )

            } catch {
                self.showError(
                    error.localizedDescription
                )
            }
        }
    }

    private func showFloatingShot(
        _ shot: CapturedShot,
        screen: NSScreen,
        selectionRect: NSRect
    ) {
        // SelectionOverlay 内では座標はその画面のローカル座標。
        // ここで macOS 全体のグローバル座標へ戻す。
        let globalFrame = NSRect(
            x:
                screen.frame.minX
                + selectionRect.minX,

            y:
                screen.frame.minY
                + selectionRect.minY,

            width:
                shot.pointSize.width,

            height:
                shot.pointSize.height
        )

        let window =
            FloatingShotWindow(
                image: shot.image,
                frame: globalFrame
            )

        window.onCloseShot = {
            [weak self] closedWindow in

            self?.floatingWindows
                .removeAll {
                    $0 === closedWindow
                }
        }

        floatingWindows.append(
            window
        )

        window.show()
    }

    private func showError(
        _ message: String
    ) {
        let alert = NSAlert()

        alert.alertStyle = .warning
        alert.messageText =
            "KIRITORI"

        alert.informativeText =
            message

        alert.runModal()
    }
}