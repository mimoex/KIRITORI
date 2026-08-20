import AppKit
import CoreGraphics
import ScreenCaptureKit

enum CaptureError:
    Error,
    LocalizedError {

    case screenIDUnavailable
    case displayUnavailable
    case invalidSelection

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
         * selectionInScreenはAppKitの左下原点、
         * sourceRectはディスプレイの左上原点。
         * どちらも単位はpointなのでY座標だけ反転する。
         */
        let sourceRect =
            CGRect(
                x: selectionInScreen.minX,
                y:
                    screen.frame.height
                    - selectionInScreen.maxY,
                width: selectionInScreen.width,
                height: selectionInScreen.height
            )

        let pointPixelScale =
            CGFloat(filter.pointPixelScale)

        guard
            !sourceRect.isNull,
            !sourceRect.isEmpty,
            pointPixelScale.isFinite,
            pointPixelScale > 0
        else {
            throw CaptureError
                .invalidSelection
        }

        configuration.sourceRect =
            sourceRect

        configuration.width =
            Int(
                ceil(
                    sourceRect.width
                    * pointPixelScale
                )
            )

        configuration.height =
            Int(
                ceil(
                    sourceRect.height
                    * pointPixelScale
                )
            )

        configuration.showsCursor =
            false

        let capturedImage =
            try await
            SCScreenshotManager
                .captureImage(
                    contentFilter:
                        filter,

                    configuration:
                        configuration
                )

        let image =
            NSImage(
                cgImage:
                    capturedImage,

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
