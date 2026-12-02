import SwiftUI
import UniformTypeIdentifiers

/// A minimal document picker, because `.fileImporter` and `.p12` files do not
/// always agree on a content type.
struct DocumentPicker: UIViewControllerRepresentable {

    let types: [UTType]
    let onPick: (URL) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPick(url)
        }
    }
}

extension UTType {
    static var signingCertificate: UTType {
        UTType(filenameExtension: "p12") ?? .data
    }

    static var mobileProvision: UTType {
        UTType(filenameExtension: "mobileprovision") ?? .data
    }
}
