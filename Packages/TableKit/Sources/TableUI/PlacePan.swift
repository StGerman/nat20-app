#if os(iOS)
    import SwiftUI
    import UIKit

    /// A finger over the place. It is UIKit's own, so that the place moves first and the swipe that would show
    /// no more of it turns the table's page.
    struct PlacePan: UIGestureRecognizerRepresentable {
        /// Whether a finger going so many points to the right has more of the place to show.
        let moves: (Double) -> Bool
        let went: (_ from: CGPoint, _ to: CGPoint) -> Void
        let lifted: (_ at: CGPoint, _ speed: CGPoint) -> Void

        func makeCoordinator(converter: CoordinateSpaceConverter) -> Hand { Hand(moves: moves) }

        func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
            let pan = UIPanGestureRecognizer()
            pan.maximumNumberOfTouches = 1
            pan.delegate = context.coordinator
            return pan
        }

        func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) { context.coordinator.moves = moves }

        func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
            let at = pan.location(in: pan.view)
            switch pan.state {
            case .began: context.coordinator.from = at
            case .changed: went(context.coordinator.from, at)
            case .ended: lifted(at, pan.velocity(in: pan.view))
            case .cancelled, .failed: lifted(at, .zero)
            default: break
            }
        }

        final class Hand: NSObject, UIGestureRecognizerDelegate {
            var moves: (Double) -> Bool
            var from = CGPoint.zero

            init(moves: @escaping (Double) -> Bool) { self.moves = moves }

            func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
                guard let pan = gesture as? UIPanGestureRecognizer else { return true }
                let way = pan.velocity(in: pan.view)
                return abs(way.y) > abs(way.x) || moves(way.x)
            }

            /// The pages wait for this one to decide.
            func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
                other is UIPanGestureRecognizer
            }
        }
    }
#endif
