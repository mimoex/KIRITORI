import AppKit
import XCTest
@testable import KIRITORI

final class ResizeFrameCalculatorTests: XCTestCase {
    private let original = NSRect(x: 100, y: 200, width: 400, height: 300)
    private let minimumDimension: CGFloat = 64

    func testRightEdgeKeepsLeftEdgeFixed() {
        let result = resize(edges: .right, delta: NSPoint(x: 100, y: 0))

        XCTAssertEqual(result.minX, original.minX, accuracy: 0.001)
        XCTAssertEqual(result.width, 500, accuracy: 0.001)
        XCTAssertAspectRatio(result, matches: original)
    }

    func testLeftEdgeKeepsRightEdgeFixed() {
        let result = resize(edges: .left, delta: NSPoint(x: 100, y: 0))

        XCTAssertEqual(result.maxX, original.maxX, accuracy: 0.001)
        XCTAssertEqual(result.width, 300, accuracy: 0.001)
        XCTAssertAspectRatio(result, matches: original)
    }

    func testTopEdgeKeepsBottomEdgeFixed() {
        let result = resize(edges: .top, delta: NSPoint(x: 0, y: 60))

        XCTAssertEqual(result.minY, original.minY, accuracy: 0.001)
        XCTAssertEqual(result.height, 360, accuracy: 0.001)
        XCTAssertAspectRatio(result, matches: original)
    }

    func testBottomEdgeKeepsTopEdgeFixed() {
        let result = resize(edges: .bottom, delta: NSPoint(x: 0, y: 60))

        XCTAssertEqual(result.maxY, original.maxY, accuracy: 0.001)
        XCTAssertEqual(result.height, 240, accuracy: 0.001)
        XCTAssertAspectRatio(result, matches: original)
    }

    func testCornersKeepOppositeCornerFixed() {
        let cases: [(ResizeEdges, NSPoint, NSPoint)] = [
            ([.right, .top], NSPoint(x: 80, y: 60), NSPoint(x: original.minX, y: original.minY)),
            ([.left, .top], NSPoint(x: -80, y: 60), NSPoint(x: original.maxX, y: original.minY)),
            ([.right, .bottom], NSPoint(x: 80, y: -60), NSPoint(x: original.minX, y: original.maxY)),
            ([.left, .bottom], NSPoint(x: -80, y: -60), NSPoint(x: original.maxX, y: original.maxY))
        ]

        for (edges, delta, fixedCorner) in cases {
            let result = resize(edges: edges, delta: delta)
            let actualFixedCorner = NSPoint(
                x: edges.contains(.left) ? result.maxX : result.minX,
                y: edges.contains(.bottom) ? result.maxY : result.minY
            )

            XCTAssertEqual(actualFixedCorner.x, fixedCorner.x, accuracy: 0.001)
            XCTAssertEqual(actualFixedCorner.y, fixedCorner.y, accuracy: 0.001)
            XCTAssertAspectRatio(result, matches: original)
        }
    }

    func testMinimumSizeConstrainsBothDimensions() {
        let result = resize(
            edges: [.left, .bottom],
            delta: NSPoint(x: 1_000, y: 1_000)
        )

        XCTAssertGreaterThanOrEqual(result.width, minimumDimension)
        XCTAssertGreaterThanOrEqual(result.height, minimumDimension)
        XCTAssertEqual(result.height, minimumDimension, accuracy: 0.001)
        XCTAssertEqual(result.maxX, original.maxX, accuracy: 0.001)
        XCTAssertEqual(result.maxY, original.maxY, accuracy: 0.001)
        XCTAssertAspectRatio(result, matches: original)
    }

    func testAspectRatioForLandscapeAndPortraitFrames() {
        let frames = [
            NSRect(x: 10, y: 20, width: 400, height: 300),
            NSRect(x: 10, y: 20, width: 1_600, height: 900),
            NSRect(x: 10, y: 20, width: 300, height: 500)
        ]

        for frame in frames {
            let result = ResizeFrameCalculator.frame(
                from: frame,
                edges: .right,
                delta: NSPoint(x: 75, y: 0),
                minimumDimension: minimumDimension
            )

            XCTAssertAspectRatio(result, matches: frame)
        }
    }

    private func resize(edges: ResizeEdges, delta: NSPoint) -> NSRect {
        ResizeFrameCalculator.frame(
            from: original,
            edges: edges,
            delta: delta,
            minimumDimension: minimumDimension
        )
    }

    private func XCTAssertAspectRatio(
        _ result: NSRect,
        matches expected: NSRect,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(
            result.width / result.height,
            expected.width / expected.height,
            accuracy: 0.000_001,
            file: file,
            line: line
        )
    }
}
