import AppKit
import SwiftUI

/// A SwiftUI ScrollView consumes the arrow keys before a row can handle them on macOS.
/// Only intercept navigation in our own visible list, never while editing or menu tracking.
struct MidasPanelKeys: NSViewRepresentable {
    let move: (KeyEquivalent) -> Bool

    func makeNSView(context: Context) -> KeyView {
        let view = KeyView()
        view.move = self.move
        return view
    }

    func updateNSView(_ view: KeyView, context: Context) {
        view.move = self.move
    }

    static func dismantleNSView(_ view: KeyView, coordinator: ()) {
        view.stop()
        view.move = nil
    }

    final class KeyView: NSView {
        var move: ((KeyEquivalent) -> Bool)?
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            self.stop()
            guard self.window != nil else { return }
            self.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, let window = self.window, event.window === window,
                      window.isKeyWindow, !self.isHiddenOrHasHiddenAncestor,
                      !(window.firstResponder is NSTextView),
                      event.modifierFlags.isDisjoint(with: [.shift, .command, .control, .option]),
                      let move = self.move else { return event }
                switch event.keyCode {
                case 125: return move(.downArrow) ? nil : event
                case 126: return move(.upArrow) ? nil : event
                case 36, 76: return move(.return) ? nil : event
                default: return event
                }
            }
        }

        func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            self.monitor = nil
        }
    }
}
