import CoreGraphics
import Testing
@testable import GlossariesCore

private let screen = CGRect(x: 0, y: 0, width: 1500, height: 900)
private let panel = CGRect(x: 400, y: 100, width: 800, height: 600)
private let least = CGSize(width: 288, height: 260)

@Suite struct Edge {
    private func edge(_ x: CGFloat, _ y: CGFloat) -> PanelEdge? { PanelEdge(at: CGPoint(x: x, y: y), of: panel, reach: 10) }

    @Test func anEdgeIsNearItsSide() {
        #expect(edge(405, 400) == .left)
        #expect(edge(1195, 400) == .right)
        #expect(edge(800, 695) == .top)
        #expect(edge(800, 105) == .bottom)
    }

    @Test func theOutermostPointsCount() {
        #expect(edge(400, 400) == .left)
        #expect(edge(1200, 400) == .right)
        #expect(edge(800, 700) == .top)
        #expect(edge(800, 100) == .bottom)
    }

    @Test func aCornerReachesFurtherAlongItsSides() {
        #expect(edge(405, 695) == [.left, .top])
        #expect(edge(405, 681) == [.left, .top])
        #expect(edge(1181, 105) == [.right, .bottom])
        #expect(edge(405, 679) == .left)
    }

    @Test func insideAndOutsideAreNotAnEdge() {
        #expect(edge(800, 400) == nil)
        #expect(edge(411, 400) == nil)
        #expect(edge(415, 685) == nil)
        #expect(edge(399, 400) == nil)
        #expect(edge(800, 701) == nil)
    }
}

@Suite struct Resizing {
    private func resized(_ edge: PanelEdge, _ x: CGFloat, _ y: CGFloat, from frame: CGRect = panel) -> CGRect {
        edge.resized(frame, by: CGVector(dx: x, dy: y), least: least, screen: screen)
    }

    @Test func onlyTheEdgeYouHoldMoves() {
        #expect(resized(.left, -50, 70) == CGRect(x: 350, y: 100, width: 850, height: 600))
        #expect(resized(.right, 50, 70) == CGRect(x: 400, y: 100, width: 850, height: 600))
        #expect(resized(.top, 50, 70) == CGRect(x: 400, y: 100, width: 800, height: 670))
        #expect(resized(.bottom, 50, -70) == CGRect(x: 400, y: 30, width: 800, height: 670))
    }

    @Test func aCornerMovesBothItsEdges() {
        #expect(resized([.left, .bottom], 100, 40) == CGRect(x: 500, y: 140, width: 700, height: 560))
        #expect(resized([.right, .top], 100, 40) == CGRect(x: 400, y: 100, width: 900, height: 640))
    }

    @Test func stopsAtTheSmallestSizeWithoutPushingTheOtherSide() {
        #expect(resized([.left, .bottom], 5000, 5000) == CGRect(x: 912, y: 440, width: 288, height: 260))
        #expect(resized([.right, .top], -5000, -5000) == CGRect(x: 400, y: 100, width: 288, height: 260))
    }

    @Test func stopsAtTheScreen() {
        #expect(resized([.left, .bottom], -5000, -5000) == CGRect(x: 0, y: 0, width: 1200, height: 700))
        #expect(resized([.right, .top], 5000, 5000) == CGRect(x: 400, y: 100, width: 1100, height: 800))
    }

    /// Dragged partly off the screen, or smaller than the smallest size on a tiny screen.
    @Test func takingHoldOfAnEdgeNeverMakesItJump() {
        let off = CGRect(x: -100, y: 100, width: 800, height: 600)
        #expect(resized(.left, 0, 0, from: off) == off)
        let small = CGRect(x: 0, y: 0, width: 200, height: 200)
        #expect(resized([.left, .bottom], 0, 0, from: small) == small)
        #expect(resized([.right, .top], 0, 0, from: small) == small)
    }
}
