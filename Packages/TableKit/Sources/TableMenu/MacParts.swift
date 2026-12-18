#if os(macOS)
    import AppKit
    import CoreImage
    import Foundation
    import IOKit.pwr_mgt
    import Launcher
    import ServiceManagement

    /// The code the iPhone scans (design §3.4): Core Image's QR from the link as the server gives it,
    /// dark squares on light paper whatever the theme, scaled without smoothing.
    public enum QRCode {
        public static func image(_ link: String, scale: CGFloat = 8) -> CGImage? {
            guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
            filter.setValue(Data(link.utf8), forKey: "inputMessage")
            filter.setValue("M", forKey: "inputCorrectionLevel")
            guard let code = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: scale, y: scale)) else { return nil }
            return CIContext(options: [.useSoftwareRenderer: true]).createCGImage(code, from: code.extent)
        }

        /// The same code as a PNG, for Claude's `open_table` and `table_code`.
        public static func png(_ link: String) -> Data? {
            guard let image = image(link) else { return nil }
            return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        }
    }

    /// The Mac stays awake while a table is open (rule 5); a closed lid still sleeps.
    @MainActor
    final class Awake {
        private var assertion: IOPMAssertionID?

        func hold() {
            guard assertion == nil else { return }
            var id = IOPMAssertionID(0)
            let made = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleSystemSleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "A Fine Print table is open" as CFString, &id)
            if made == kIOReturnSuccess { assertion = id }
        }

        func release() {
            guard let id = assertion else { return }
            IOPMAssertionRelease(id)
            assertion = nil
        }
    }

    /// Settings, "Open at login" (design §3.8), through `SMAppService`.
    public enum LoginItem {
        public static var on: Bool { SMAppService.mainApp.status == .enabled }

        /// Turns it on or off; the words of the refusal when macOS refuses.
        public static func set(_ on: Bool) -> String? {
            do {
                if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                return nil
            } catch {
                return error.localizedDescription
            }
        }
    }

    /// The mark in the menu bar (design §3.1): the app's keycap with its F as a template image, its shape
    /// the state.
    public enum MenuMark {
        public enum Shape: Sendable {
            case outline, opening, filled, needsYou
        }

        public static func shape(_ state: LauncherState) -> Shape {
            switch state {
            case .idle: .outline
            case .opening: .opening
            case .open: .filled
            case .failed: .needsYou
            }
        }

        public static func image(_ shape: Shape) -> NSImage {
            let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
                draw(shape)
                return true
            }
            image.isTemplate = true
            image.accessibilityDescription = "Fine Print Table"
            return image
        }

        private static func draw(_ shape: Shape) {
            let cap = NSBezierPath(roundedRect: NSRect(x: 1.5, y: 1.5, width: 15, height: 15), xRadius: 3.5, yRadius: 3.5)
            NSColor.black.set()
            cap.lineWidth = 1.5
            if shape == .filled { cap.fill() } else { cap.stroke() }
            if shape == .opening {
                for x in [5.0, 9.0, 13.0] { NSBezierPath(ovalIn: NSRect(x: x - 1.25, y: 7.75, width: 2.5, height: 2.5)).fill() }
                return
            }
            letter(knockedOut: shape == .filled)
            if shape == .needsYou {
                NSGraphicsContext.current?.compositingOperation = .clear
                NSBezierPath(ovalIn: NSRect(x: 11, y: 11, width: 7, height: 7)).fill()
                NSGraphicsContext.current?.compositingOperation = .sourceOver
                NSBezierPath(ovalIn: NSRect(x: 12.5, y: 12.5, width: 4.5, height: 4.5)).fill()
            }
        }

        private static func letter(knockedOut: Bool) {
            let font = NSFont.systemFont(ofSize: 10.5, weight: .bold)
            let words = NSAttributedString(string: "F", attributes: [.font: font, .foregroundColor: NSColor.black])
            let size = words.size()
            if knockedOut { NSGraphicsContext.current?.compositingOperation = .destinationOut }
            words.draw(at: NSPoint(x: 9 - size.width / 2, y: 9 - size.height / 2))
            NSGraphicsContext.current?.compositingOperation = .sourceOver
        }
    }
#endif
