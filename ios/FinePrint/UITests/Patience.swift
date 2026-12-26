import XCTest

/// How long a test waits for what must come. A wait that is met ends at once, so only a failing test takes
/// this long; on the runner one look at the screen has taken 18 seconds.
let patience: TimeInterval = 30

/// A UI test ends at its first failure: all it waits for after that comes no more.
@MainActor
class AppTestCase: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }
}

/// Whether this comes to be, asked again until it does: a slow machine draws it late. On one that stands
/// still a look can outlast the whole wait, so the last look, after it, is the one that tells.
@MainActor
func settles(_ isSo: () -> Bool) -> Bool {
    let end = Date(timeIntervalSinceNow: patience)
    while Date() < end {
        if isSo() { return true }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
    }
    return isSo()
}

/// Whether the player comes to see this, with nothing over it.
@MainActor
func hittable(_ element: XCUIElement) -> Bool { settles { inView(element) } }

/// Whether the player sees this now. Where it stands is asked first: `isHittable` fails the test by itself
/// for a row the page has just carried off the screen.
@MainActor
func inView(_ element: XCUIElement) -> Bool {
    guard element.exists, let frame = try? element.snapshot().frame else { return false }
    return frame.intersection(screen).height > 8 && element.isHittable
}

@MainActor private let screen = XCUIApplication().frame

/// Where this stands once nothing moves it: the same in two looks with a breath between them.
@MainActor
func resting(_ element: XCUIElement) throws -> CGRect {
    var place: CGRect?
    let still = settles {
        let before = place
        place = element.frame
        return place == before
    }
    return try XCTUnwrap(still ? place : nil, "it never stands still")
}

/// Reads on until this is in the dock, in as many taps as this phone's page needs.
@MainActor
func reads(_ app: XCUIApplication, to goal: XCUIElement) -> Bool {
    let end = Date(timeIntervalSinceNow: patience)
    while !goal.waitForExistence(timeout: 1), Date() < end {
        for tap in ["dock.readOn", "dock.yourTurn"] where app.buttons[tap].exists { app.buttons[tap].tap() }
    }
    return goal.exists
}

/// Reads to the story's end and opens the moves.
@MainActor
func readToTheMoves(_ app: XCUIApplication) -> Bool { reads(app, to: app.otherElements["dock.whole"]) }

/// Scrolls the story back, off `last`, the words it stands at the foot with.
@MainActor
func scrollsBack(_ app: XCUIApplication, off last: XCUIElement) -> Bool {
    let stood = last.frame.minY
    app.swipeDown()
    return settles { !inView(last) || last.frame.minY > stood + 40 }
}
