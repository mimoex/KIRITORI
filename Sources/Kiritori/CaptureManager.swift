import AppKit
import CoreGraphics
import ScreenCaptureKit

enum CaptureError:
    Error,
    LocalizedError {

    case screenIDUnavailable
    case displayUnavailable
    case invalidSelection
    case cropFailed

    var errorDescription: String? {
        switch self {
        case .screenIDUnavailable:
            return """
            NSScreen から display ID を取得できませんでした。
            """

        case .displayUnavailable:
            return """
            ScreenCaptureKit で対象ディスプレイを取得できませんでした。
            """

        case .invalidSelection:
            return """
            選択範囲が不正です。
            """

        case .cropFailed:
            return """
            スクリーンショットの切り抜きに失敗しました。
            """
        }
    }
}


struct CapturedShot {
    let image: NSImage
    let pointSize: NSSize
}


@MainActor
enum CaptureManager {
    static func capture(
        screen: NSScreen,
        selectionInScreen: NSRect
    ) async throws -> CapturedShot {

        // NSScreen -> CGDirectDisplayID
        guard
            let screenNumber =
                screen.deviceDescription[
                    NSDeviceDescriptionKey(
                        "NSScreenNumber"
                    )
                ] as? NSNumber
        else {
            throw CaptureError
                .screenIDUnavailable
        }

        let displayID =
            CGDirectDisplayID(
                screenNumber.uint32Value
            )

        let content =
            try await
            SCShareableContent.current

        // NSScreenと同じ物理displayを探す
        guard
            let display =
                content.displays.first(
                    where: {
                        $0.displayID ==
                            displayID
                    }
                )
        else {
            throw CaptureError
                .displayUnavailable
        }

        // KIRITORI自身を除外
        let currentPID =
            NSRunningApplication
                .current
                .processIdentifier

        let ownApplication =
            content.applications.first(
                where: {
                    $0.processID ==
                        currentPID
                }
            )

        let filter:
            SCContentFilter

        if let ownApplication {
            filter =
                SCContentFilter(
                    display:
                        display,

                    excludingApplications: [
                        ownApplication
                    ],

                    exceptingWindows:
                        []
                )

        } else {
            filter =
                SCContentFilter(
                    display:
                        display,

                    excludingWindows:
                        []
                )
        }

        let configuration =
            SCStreamConfiguration()

        /*
         * ScreenCaptureKitでは
         *
         * contentRect = screen points
         * pointPixelScale = point -> pixel
         *
         * なので、これをそのまま
         * 出力pixelサイズに使う。
         */

        let pixelWidth =
            CGDisplayPixelsWide(
                displayID
            )

        let pixelHeight =
            CGDisplayPixelsHigh(
                displayID
            )

        configuration.width =
            Int(pixelWidth)

        configuration.height =
            Int(pixelHeight)

        configuration.showsCursor =
            false

        let fullImage =
            try await
            SCScreenshotManager
                .captureImage(
                    contentFilter:
                        filter,

                    configuration:
                        configuration
                )

        /*
         * 実際に返された画像サイズから
         * point -> pixel の倍率を求める。
         *
         * x/yを別々に出すことで
         * display scalingにも耐える。
         */

        let scaleX =
            CGFloat(
                fullImage.width
            )
            / screen.frame.width

        let scaleY =
            CGFloat(
                fullImage.height
            )
            / screen.frame.height

        /*
         * AppKit view coordinates:
         *
         *     ↑ y
         *     │
         *     └────→ x
         *
         * CGImage:
         *
         *     ┌────→ x
         *     │
         *     ↓ y
         *
         * なのでYを反転する。
         */

        let x =
            selectionInScreen.minX
            * scaleX

        let y =
            (
                screen.frame.height
                - selectionInScreen.maxY
            )
            * scaleY

        let width =
            selectionInScreen.width
            * scaleX

        let height =
            selectionInScreen.height
            * scaleY

        var cropRect =
            CGRect(
                x: x,
                y: y,
                width: width,
                height: height
            )
            .integral

        let imageBounds =
            CGRect(
                x: 0,
                y: 0,

                width:
                    fullImage.width,

                height:
                    fullImage.height
            )

        cropRect =
            cropRect.intersection(
                imageBounds
            )

        guard
            !cropRect.isNull,
            !cropRect.isEmpty,
            cropRect.width > 0,
            cropRect.height > 0
        else {
            throw CaptureError
                .invalidSelection
        }

        guard
            let cropped =
                fullImage.cropping(
                    to:
                        cropRect
                )
        else {
            throw CaptureError
                .cropFailed
        }

        let image =
            NSImage(
                cgImage:
                    cropped,

                size:
                    selectionInScreen
                        .size
            )

        return CapturedShot(
            image:
                image,

            pointSize:
                selectionInScreen
                    .size
        )
    }
}