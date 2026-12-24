import SwiftUI

struct FontInfoView: View {
    let fontCount: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("\(fontCount) bundled fonts", systemImage: "textformat")
                    Label("OTF and TTF", systemImage: "doc")
                    Label("Persistent installation", systemImage: "iphone")
                }

                Section("How It Works") {
                    Text("iOS shows a system dialog when you install or remove fonts. Nothing changes until you agree.")
                    Text("You can also find installed fonts in Settings → General → Fonts.")
                    Text("Other apps have to request a font explicitly before they can use it.")
                }

                Section("Privacy") {
                    Text("Font-o-mat only works with the files in the app bundle and does not transmit any data.")
                }
            }
            .navigationTitle("About Font-o-mat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
