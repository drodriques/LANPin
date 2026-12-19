import SwiftUI

struct StatusView: View {
    @ObservedObject var model: LANPinModel
    @State private var draft: NetworkProfile?
    @State private var port = ""
    @State private var editing = false
    @State private var confirmsFixedIP = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("LANPin", systemImage: "pin.circle.fill").font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                row("Network", model.status.ssid ?? (model.status.address == nil ? "Unavailable" : "Wi-Fi (name unavailable)"))
                row("Wi-Fi IPv4", model.status.address ?? "Unavailable")
                row("IPv4 mode", model.status.mode ?? "Unknown")
                row("Metro", model.metroStatus)
            }
            if let url = model.metroURL {
                Text(url.absoluteString).font(.system(.body, design: .monospaced)).textSelection(.enabled)
            }
            Button("Copy Metro URL") { model.copyMetroURL() }.disabled(model.metroURL == nil)
            Divider()
            Toggle("Use fixed IP at home", isOn: Binding(
                get: { model.status.hasRestore && model.status.mode == "Manual" },
                set: { enabled in
                    if enabled { confirmsFixedIP = true } else { model.setFixed(false) }
                }
            ))
            .disabled(model.busy || (!model.canApply && !(model.status.hasRestore && model.status.mode == "Manual")))
            if model.status.hasRestore {
                Button("Restore Automatic (DHCP)") { model.setFixed(false) }.disabled(model.busy)
            }
            if model.status.ssid == nil {
                Button("Allow Wi-Fi Name Access") { model.requestLocation() }
            }
            if let text = model.status.recoveryIssue ?? model.message {
                Text(text).font(.footnote).fixedSize(horizontal: false, vertical: true)
            }
            if editing {
                editor
            } else {
                Button("Configure Home Network & Metro…") {
                    draft = model.profile
                    port = String(model.profile.port)
                    editing = true
                }
                .disabled(model.busy || model.status.hasRestore)
            }
            Divider()
            Button("Quit LANPin") { NSApplication.shared.terminate(nil) }
                .disabled(model.busy || model.status.hasRestore)
            if model.status.hasRestore {
                Text("Restore DHCP before quitting LANPin.").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(width: 350)
        .alert("Apply fixed IPv4 on this Wi-Fi network?", isPresented: $confirmsFixedIP) {
            Button("Cancel", role: .cancel) {}
            Button("Apply") { model.setFixed(true) }
        } message: {
            Text("Use an address reserved for your Mac or set aside by your router. Applying it may briefly interrupt Wi-Fi.")
        }
    }

    private func row(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(.secondary)
            Text(value).textSelection(.enabled)
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button("Use Current Wi-Fi as Home") {
                if let home = model.homeDraft() { draft = home }
            }
            .disabled(model.homeDraft() == nil)
            if let draft, !draft.ssid.isEmpty {
                Text("Saved access point: \(draft.ssid)").foregroundStyle(.secondary)
                TextField("Fixed IPv4 address", text: Binding(
                    get: { self.draft?.address ?? "" },
                    set: { self.draft?.address = $0 }
                ))
                Text("Subnet mask \(draft.mask) · Router \(draft.router)")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            TextField("Metro port", text: $port)
            HStack {
                Button("Cancel") { editing = false }
                Button("Save") {
                    guard var draft, let numericPort = Int(port), (1...65535).contains(numericPort) else { return }
                    draft.port = numericPort
                    model.save(draft)
                    editing = false
                }
                .disabled(!(1...65535).contains(Int(port) ?? 0) ||
                          (draft.map { !$0.ssid.isEmpty && !$0.hasValidIPv4Settings } ?? false))
            }
        }
    }
}
