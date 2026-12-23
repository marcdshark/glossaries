import CoreGraphics
import Testing
@testable import GlossariesCore

private let laptop = CGRect(x: 0, y: 0, width: 1500, height: 900)
private let monitor = CGRect(x: 1500, y: -100, width: 1920, height: 1080)
private let size = CGSize(width: 480, height: 760)

@Suite struct Place {
    @Test func startsAtTheTopRightOfTheScreenYouAreOn() {
        func frame(on screen: CGRect) -> CGRect {
            PanelPlace.frame(size: size, corner: nil, screens: [laptop, monitor], current: screen, margin: 20)
        }
        #expect(frame(on: laptop) == CGRect(x: 1000, y: 120, width: 480, height: 760))
        #expect(frame(on: monitor) == CGRect(x: 2920, y: 200, width: 480, height: 760))
    }

    /// A message has another size, and the glossary after it takes the same corner.
    @Test func everySizeStartsInTheSameCorner() {
        let small = PanelPlace.frame(size: CGSize(width: 300, height: 200), corner: nil, screens: [laptop], current: laptop, margin: 20)
        #expect(small == CGRect(x: 1180, y: 680, width: 300, height: 200))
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
    private let start = CGSize(width: 900, height: 760)
    private let least = CGSize(width: 288, height: 260)

    private func frame(own: OwnSize, on screen: CGRect, corner: CGPoint? = nil) -> CGRect {
        PanelPlace.frame(
            size: start, own: own, least: least, corner: corner, screens: [screen], current: screen, margin: 16)
    }

    @Test func winsFromTheStartingSize() {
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

/// The settings next to the panel, so both can be seen.
@Suite struct SettingsPlace {
    private let laptop = CGRect(x: 0, y: 80, width: 1470, height: 840)
    private let settings = CGSize(width: 500, height: 700)

    private func place(_ panel: CGRect, on screen: CGRect) -> CGRect {
        let middle = CGRect(x: screen.midX - 250, y: screen.maxY - 740, width: settings.width, height: settings.height)
        return PanelPlace.beside(panel, middle, on: screen, gap: 20)
    }

    @Test func staysInTheMiddleWhenItIsClear() {
        let screen = CGRect(x: 0, y: 0, width: 2560, height: 1400)
        #expect(place(CGRect(x: 1840, y: 1058, width: 700, height: 322), on: screen).minX == 1030)
        // The panel is on another screen.
        #expect(place(CGRect(x: 1600, y: 500, width: 700, height: 322), on: laptop).minX == 485)
    }

    @Test func goesToTheSideWithTheMostRoom() {
        let left = place(CGRect(x: 750, y: 578, width: 700, height: 322), on: laptop)
        #expect(left == CGRect(x: 230, y: 180, width: 500, height: 700))
        let right = place(CGRect(x: 20, y: 578, width: 700, height: 322), on: laptop)
        #expect(right.minX == 740)
    }

    @Test func coversAsLittleAsItCanWhenThereIsNoRoom() {
        let screen = CGRect(x: 100, y: 0, width: 1100, height: 700)
        #expect(place(CGRect(x: 480, y: 358, width: 700, height: 322), on: screen).minX == 100)
        #expect(place(CGRect(x: 120, y: 358, width: 700, height: 322), on: screen).maxX == 1200)
    }
}
