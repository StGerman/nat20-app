import SwiftUI

#if canImport(UIKit)
    import UIKit

    /// The first paragraph of a place: its first letter three lines tall in the accent, the text wrapped
    /// around it (design §7.2). SwiftUI's `Text` cannot wrap around a shape, so this is one TextKit view
    /// with an exclusion path.
    struct DropCapParagraph: UIViewRepresentable {
        let text: String
        let read: Bool

        func makeUIView(context: Context) -> CapTextView { CapTextView() }

        func updateUIView(_ view: CapTextView, context: Context) {
            view.show(text, read: read)
        }

        func sizeThatFits(_ proposal: ProposedViewSize, uiView: CapTextView, context: Context) -> CGSize? {
            guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
            return CGSize(width: width, height: uiView.height(for: width))
        }
    }

    /// A text view that draws no frame of its own and keeps its cap beside the first three lines.
    final class CapTextView: UITextView {
        private let cap = UILabel()
        /// What is shown, so an update that changes nothing lays nothing out again.
        private var shown: (text: String, read: Bool, size: UIContentSizeCategory)?

        init() {
            super.init(frame: .zero, textContainer: nil)
            isEditable = false
            isScrollEnabled = false
            isSelectable = false
            backgroundColor = .clear
            textContainerInset = .zero
            textContainer.lineFragmentPadding = 0
            cap.isAccessibilityElement = false
            addSubview(cap)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        func show(_ text: String, read: Bool) {
            let size = traitCollection.preferredContentSizeCategory
            if let shown, shown.text == text, shown.read == read, shown.size == size { return }
            shown = (text, read, size)
            // VoiceOver reads the paragraph whole, the cap's letter included.
            accessibilityLabel = text
            let body = TextStyle.narration
            let first = text.prefix(1)
            cap.attributedText = NSAttributedString(
                string: String(first),
                attributes: [.font: body.withSize(body.lineHeight * 3 * 0.86), .foregroundColor: TextStyle.color("accent")])
            cap.sizeToFit()
            let capFrame = CGRect(x: 0, y: -body.lineHeight * 0.12, width: cap.bounds.width + 6, height: body.lineHeight * 3 + 2)
            cap.frame.origin = CGPoint(x: 0, y: capFrame.minY - body.lineHeight * 0.18)
            textContainer.exclusionPaths = [UIBezierPath(rect: capFrame)]
            attributedText = NSAttributedString(string: String(text.dropFirst()), attributes: TextStyle.narrationAttributes(read: read))
        }

        func height(for width: CGFloat) -> CGFloat {
            let fit = sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
            return max(ceil(fit), TextStyle.narration.lineHeight * 3 + 4)
        }
    }

    /// Literata at the narration's size, scaled with Dynamic Type, and the tokens as `UIColor`.
    enum TextStyle {
        static var narration: UIFont {
            Fonts.register()
            let base = UIFont(name: "Literata", size: 18) ?? .systemFont(ofSize: 18)
            return UIFontMetrics(forTextStyle: .body).scaledFont(for: base)
        }

        static func color(_ name: String) -> UIColor {
            UIColor(named: name, in: .module, compatibleWith: nil) ?? .label
        }

        static func narrationAttributes(read: Bool) -> [NSAttributedString.Key: Any] {
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = Typeface.narrationSpacing
            return [.font: narration, .foregroundColor: color(read ? "ink-2" : "ink"), .paragraphStyle: paragraph]
        }
    }
#else
    /// On the Mac (CON-39) the paragraph comes with its own view; until then, the plain text.
    struct DropCapParagraph: View {
        let text: String
        let read: Bool

        var body: some View {
            Text(text).font(Typeface.narration).foregroundStyle(read ? Theme.ink2 : Theme.ink)
        }
    }
#endif
