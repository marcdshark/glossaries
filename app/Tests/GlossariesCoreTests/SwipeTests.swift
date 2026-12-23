import Testing
@testable import GlossariesCore

@Suite struct SwipeOrScroll {
    private var swipe = Swipe(distance: 60)

    /// What each event of one gesture leads to.
    private mutating func gesture(_ moves: (Double, Double)..., momentum: [(Double, Double)] = []) -> [Swipe.Answer] {
        var answers: [Swipe.Answer] = []
        for (i, move) in moves.enumerated() { answers.append(swipe.handle(i == 0 ? .began : .changed, x: move.0, y: move.1)) }
        answers.append(swipe.handle(.ended, x: 0, y: 0))
        for move in momentum { answers.append(swipe.handle(.momentum, x: move.0, y: move.1)) }
        return answers
    }

    @Test mutating func upAndDownIsScrolling() {
        #expect(gesture((0, 2), (0, -10), (0, -30), momentum: [(0, -20)]) == [.wait, .scroll, .scroll, .scroll, .scroll])
    }

    @Test mutating func fingersToTheLeftIsTheNext() {
        #expect(gesture((-2, 0), (-20, 1), (-50, 2)) == [.wait, .pull(-22), .step(1), .nothing])
    }

    @Test mutating func fingersToTheRightIsThePrevious() {
        #expect(gesture((30, 0), (40, 0)) == [.pull(30), .step(-1), .nothing])
    }

    @Test mutating func oneSwipeIsOneStepHoweverFar() {
        let answers = gesture((-100, 0), (-300, 0), (200, 0), momentum: [(-200, 0), (-100, 0)])
        #expect(answers == [.step(1), .nothing, .nothing, .nothing, .nothing, .nothing])
    }

    @Test mutating func aShortFlickCounts() {
        #expect(gesture((-10, 0), (-25, 0), momentum: [(-40, 0)]) == [.pull(-10), .pull(-35), .step(1), .nothing])
    }

    @Test mutating func lettingGoEarlyOrMovingBackSpringsBack() {
        #expect(gesture((-10, 0), (-10, 0)).last == .pull(0))
        #expect(gesture((-50, 0), (45, 0)).last == .pull(0))
    }

    @Test mutating func scrollingStaysScrollingWhenYouDriftSideways() {
        #expect(gesture((0, 10), (-80, 0), (-80, 0)) == [.scroll, .scroll, .scroll, .scroll])
    }

    /// It began a little sideways, but it is a scroll. The terms spring back and scroll.
    @Test mutating func aSloppyScrollIsStillAScroll() {
        #expect(gesture((-4, 1), (-8, -60), (-8, -80), (-8, -80), (-7, -80)) == [.pull(-4), .scroll, .scroll, .scroll, .scroll, .scroll])
        #expect(gesture((-10, 0), (-20, 5), (-10, 60), momentum: [(-80, 20)]) == [.pull(-10), .pull(-30), .scroll, .scroll, .scroll])
    }

    @Test mutating func driftingDownALittleIsStillASwipe() {
        #expect(gesture((-10, 0), (-25, 10), (-30, 15)) == [.pull(-10), .pull(-35), .step(1), .nothing])
    }

    @Test mutating func aShakyStartIsStillASwipe() {
        #expect(gesture((-2, 2), (-3, 2), (-20, 1), (-40, 0)) == [.wait, .wait, .pull(-25), .step(1), .nothing])
        #expect(gesture((-2, 2), (-3, 2), (-5, 1), (-55, 0)) == [.wait, .wait, .pull(-10), .step(1), .nothing])
    }

    @Test mutating func neverSwitchesWhenItWentFurtherUpOrDown() {
        #expect(gesture((-10, 0), (-60, 70)) == [.pull(-10), .scroll, .scroll])
        #expect(gesture((-10, 0), (-25, 0), (0, 40)) == [.pull(-10), .pull(-35), .scroll, .scroll])
    }

    @Test mutating func theNextGestureStartsAfresh() {
        _ = gesture((-100, 0))
        #expect(gesture((0, 10)).first == .scroll)
        #expect(gesture((-100, 0)).first == .step(1))
    }

    @Test mutating func barelyTouchingDoesNothing() {
        #expect(gesture((1, 0), (1, 1)) == [.wait, .wait, .nothing])
        #expect(swipe.handle(.momentum, x: -200, y: 0) == .nothing)
    }
}
