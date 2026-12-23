import CoreGraphics
import Testing
@testable import GlossariesCore

private let laptop = CGRect(x: 0, y: 0, width: 1500, height: 900)
private let monitor = CGRect(x: 1500, y: -100, width: 1920, height: 1080)
private let size = CGSize(width: 480, height: 760)

@Suite struct Place {
    @Test func startsOnTheRightOfTheScreenYouAreOn() {
        let frame = PanelPlace.frame(size: size, corner: nil, screens: [laptop, monitor], current: laptop, margin: 16)
        #expect(frame == CGRect(x: 1004, y: 70, width: 480, height: 760))
    }

    @Test func comesBackWhereItWasLeft() {
        let corner = CGPoint(x: 2500, y: 900)
        let frame = PanelPlace.frame(size: size, corner: corner, screens: [laptop, monitor], current: laptop, margin: 16)
        #expect(frame == CGRect(x: 2020, y: 140, width: 480, height: 760))
    }

    @Test func movesToAScreenThatIsStillThere() {
        let corner = CGPoint(x: 3000, y: 900)
        let frame = PanelPlace.frame(size: size, corner: corner, screens: [laptop], current: laptop, margin: 16)
        #expect(laptop.contains(frame))
        #expect(frame.size == size)
    }

    @Test func draggedPartlyOffTheScreenComesBackWhole() {
        let corner = CGPoint(x: 100, y: 300)
        let frame = PanelPlace.frame(size: size, corner: corner, screens: [laptop, monitor], current: monitor, margin: 16)
        #expect(frame == CGRect(x: 0, y: 0, width: 480, height: 760))
    }

    @Test func takesNoMoreThanItsShareOfTheWidth() {
        let wide = CGSize(width: 1200, height: 760)
        func width(on screen: CGRect) -> CGFloat {
            PanelPlace.frame(size: wide, share: 0.6, corner: nil, screens: [screen], current: screen, margin: 16).width
        }
        #expect(width(on: laptop) == 900)
        #expect(width(on: CGRect(x: 0, y: 0, width: 2560, height: 1440)) == 1200)
    }

    @Test func theShareIsThatOfTheScreenItIsOn() {
        let wide = CGSize(width: 1200, height: 760)
        let corner = CGPoint(x: 3400, y: 900)
        let frame = PanelPlace.frame(size: wide, share: 0.6, corner: corner, screens: [laptop, monitor], current: laptop, margin: 16)
        #expect(frame.width == 1152)
    }

    @Test func shrinksToFitASmallScreen() {
        let small = CGRect(x: 0, y: 0, width: 1000, height: 600)
        let wide = CGSize(width: 1200, height: 760)
        func frame(corner: CGPoint?) -> CGRect {
            PanelPlace.frame(size: wide, corner: corner, screens: [small], current: small, margin: 16)
        }
        #expect(frame(corner: nil) == CGRect(x: 16, y: 16, width: 968, height: 568))
        let dragged = frame(corner: CGPoint(x: 5000, y: 5000))
        #expect(dragged.size == CGSize(width: 968, height: 568))
        #expect(small.contains(dragged))
    }
}

/// The size you gave it yourself.
@Suite struct SizeOfYourOwn {
    private let start = CGSize(width: 1100, height: 760)
    private let least = CGSize(width: 288, height: 260)

    private func frame(own: OwnSize, on screen: CGRect, corner: CGPoint? = nil) -> CGRect {
        PanelPlace.frame(
            size: start, share: 0.6, own: own, least: least, corner: corner, screens: [screen], current: screen, margin: 16)
    }

    @Test func winsFromTheStartingSizeAndItsShare() {
        #expect(frame(own: OwnSize(), on: laptop).size == CGSize(width: 900, height: 760))
        #expect(frame(own: OwnSize(width: 1300, height: 500), on: laptop).size == CGSize(width: 1300, height: 500))
        #expect(frame(own: OwnSize(width: 400, height: 300), on: laptop).size == CGSize(width: 400, height: 300))
    }

    @Test func mayFillTheScreenButNotMore() {
        #expect(frame(own: OwnSize(width: 1500, height: 900), on: laptop) == laptop)
        #expect(frame(own: OwnSize(width: 5000, height: 5000), on: laptop) == laptop)
    }

    @Test func neverTooSmallToBeUseful() {
        #expect(frame(own: OwnSize(width: 10, height: 10), on: laptop).size == least)
        let tiny = CGRect(x: 0, y: 0, width: 200, height: 200)
        #expect(frame(own: OwnSize(width: 10, height: 10), on: tiny) == tiny)
    }

    @Test func keepsItsTopRightCorner() {
        let frame = frame(own: OwnSize(width: 700, height: 400), on: laptop, corner: CGPoint(x: 1000, y: 800))
        #expect(frame == CGRect(x: 300, y: 400, width: 700, height: 400))
    }

    @Test func onlyTheSideYouDraggedIsYours() {
        #expect(frame(own: OwnSize(height: 500), on: laptop).size == CGSize(width: 900, height: 500))
        #expect(frame(own: OwnSize(height: 500), on: monitor).size == CGSize(width: 1100, height: 500))
        #expect(frame(own: OwnSize(width: 400), on: laptop).size == CGSize(width: 400, height: 760))
    }

    @Test func remembersEachSideOnItsOwn() {
        let old = CGSize(width: 900, height: 760)
        var own = OwnSize()
        own.remember(from: old, to: old)
        #expect(own == OwnSize())
        own.remember(from: old, to: CGSize(width: 900, height: 500))
        #expect(own == OwnSize(height: 500))
        own.remember(from: CGSize(width: 900, height: 500), to: CGSize(width: 700, height: 500))
        #expect(own == OwnSize(width: 700, height: 500))
    }

    /// It was wider than this screen. Making it lower here does not forget how wide it was.
    @Test func aSideYouLeaveAloneIsNotForgotten() {
        var own = OwnSize(width: 1800, height: 760)
        own.remember(from: CGSize(width: 1500, height: 760), to: CGSize(width: 1500, height: 500))
        #expect(own == OwnSize(width: 1800, height: 500))
    }
}
