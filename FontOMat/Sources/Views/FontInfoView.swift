import SwiftUI

struct FontInfoView: View {
    let fontCount: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("\(fontCount) mitgelieferte Schriften", systemImage: "textformat")
                    Label("OTF und TTF", systemImage: "doc")
                    Label("Persistente Installation", systemImage: "iphone")
                }

                Section("So funktioniert es") {
                    Text("Beim Installieren oder Entfernen zeigt iOS einen Systemdialog. Erst nach deiner Zustimmung wird die Änderung ausgeführt.")
                    Text("Installierte Schriften findest du auch unter Einstellungen → Allgemein → Schriften.")
                    Text("Andere Apps müssen eine Schrift gezielt anfordern, bevor sie sie verwenden können.")
                }

                Section("Datenschutz") {
                    Text("Font-o-mat arbeitet ausschließlich mit den im App-Bundle enthaltenen Dateien und überträgt keine Daten.")
                }
            }
            .navigationTitle("Über Font-o-mat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}
