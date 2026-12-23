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

    @Test mutating func swipingStaysSwipingWhenYouDriftDown() {
        #expect(gesture((-10, 0), (-5, 80), (-5, 80)) == [.pull(-10), .pull(-15), .pull(-20), .pull(0)])
    }

    @Test mutating func diagonalIsScrolling() {
        #expect(gesture((-10, 8)).first == .scroll)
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
