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
