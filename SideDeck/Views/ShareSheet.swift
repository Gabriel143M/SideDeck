import SwiftUI
import UIKit

/// Wraps `UIActivityViewController` so a downloaded `.ipa` can go to ESign,
/// LiveContainer, Files or AirDrop. The share sheet is the only way iOS lets
/// one app hand a file to another.
struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    var onFinish: () -> Void = {}

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, _, _, _ in
            DispatchQueue.main.async { onFinish() }
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
