import SwiftUI
import ServiceManagement

struct Panel: View {
    @ObservedObject var model: Model
    var choose: () -> Void
    private var accent: Color {
        if (model.conflict && model.mode != .disabled) || model.problem != nil || model.pending || model.state < 0 { return Color(red: 1, green: 0.77, blue: 0.38) }
        if model.gameActive { return Color(red: 0.27, green: 0.94, blue: 0.48) }
        return model.state == 0 ? Color(red: 0.39, green: 0.96, blue: 0.77) : Color(red: 0.45, green: 0.84, blue: 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                Image(nsImage: ControllerIcon.filled.image).accessibilityHidden(true)
                Text("AWDL Toggle").font(.headline)
                Spacer()
                Button { NSApplication.shared.terminate(nil) } label: {
                    Image(systemName: "power").frame(width: 22, height: 22)
                }.buttonStyle(.borderless).help("Quit AWDL Toggle").accessibilityLabel("Quit AWDL Toggle")
            }
            status
            if model.pending {
                VStack(alignment: .leading, spacing: 8) {
                    Text(model.registration == .requiresApproval
                         ? "In Login Items, enable AWDL Toggle under Background App Activity."
                         : "Register the helper once so AWDL Toggle can manage awdl0 across launches.")
                        .font(.callout).fixedSize(horizontal: false, vertical: true)
                    Button(model.registration == .requiresApproval ? "Open System Settings…" : "Register Helper") {
                        model.registerHelper()
                    }.buttonStyle(.borderedProminent)
                }
                Divider()
            }
            VStack(alignment: .leading, spacing: 8) {
                Picker("Control mode", selection: $model.mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).labelsHidden()
                Text(hint).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if let issue = model.problem {
                HStack {
                    Text(issue).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    if model.holding { Button("Retry", action: model.retry) }
                    else { Button("Dismiss", action: model.retry) }
                }.font(.callout)
            }
            Divider()
            HStack {
                Text("Added Apps").font(.headline)
                Spacer()
                Button(action: choose) { Label("Add App…", systemImage: "plus") }
                    .controlSize(.small)
            }
            if model.library.games.isEmpty {
                Text("No apps added").foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(8)
            } else {
                let games = model.library.games
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(games) { game in
                            GameRow(game: game, running: model.running.contains(game)) { model.remove(game) }
                        }
                    }
                }.frame(height: CGFloat(min(5, games.count)) * 46)
                    .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 11))
            }
            if let message = model.message {
                HStack {
                    Text(message).fixedSize(horizontal: false, vertical: true)
                    Button("Dismiss") { model.message = nil }
                }
            }
            Text("AirDrop, Handoff and Sidecar may be unavailable while AWDL is off.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider()
            if !model.pending {
                HStack {
                    Label(model.connected ? "Helper connected" : "Helper registered",
                          systemImage: model.connected ? "checkmark.circle.fill" : "gearshape")
                        .font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    Menu("Manage") {
                        Button("Remove Helper Registration", role: .destructive, action: model.unregisterHelper)
                    }.fixedSize().controlSize(.small)
                }
            }
            HStack {
                Text("Open at Login")
                Spacer()
                if model.login == .requiresApproval {
                    Button("Allow in Settings…") { SMAppService.openSystemSettingsLoginItems() }
                }
                Toggle("Open at Login", isOn: Binding(get: { model.login == .enabled || model.login == .requiresApproval },
                                                       set: model.loginChanged))
                    .toggleStyle(.switch).controlSize(.small).labelsHidden()
            }
        }
        .padding(16).frame(width: 348).fixedSize(horizontal: false, vertical: true)
    }

    private var hint: String {
        if model.conflict && model.mode != .disabled {
            return "Quit AWDL Control to let AWDL Toggle manage the interface. Only one app should control AWDL."
        }
        switch model.mode {
        case .automatic: return "On Wi-Fi, turn AWDL off when a game is in focus. Added apps keep it off even in the background."
        case .off: return "Keep AWDL off until you change modes or quit AWDL Toggle."
        case .disabled: return "Leave AWDL under macOS control, even while a game is open."
        }
    }

    private var status: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                Text(model.title).font(.system(size: 21, weight: .semibold, design: .rounded))
                Text(model.detail).font(.system(size: 12, weight: .medium))
                    .foregroundStyle(accent).lineLimit(2).help(model.detail)
            }
            Spacer(minLength: 0)
            ZStack {
                ForEach(0..<4) { index in
                    Circle().stroke(accent.opacity(0.32 - Double(index) * 0.075), lineWidth: 1)
                        .frame(width: CGFloat(44 + index * 22), height: CGFloat(44 + index * 22))
                }
                Image(nsImage: (model.state == 0 ? ControllerIcon.filled : .laptop).image)
                    .renderingMode(.template).foregroundStyle(accent)
            }.frame(width: 56, height: 56)
        }.padding(.horizontal, 16).frame(height: 88).foregroundStyle(.white)
            .background(LinearGradient(colors: [Color(red: 0.075, green: 0.12, blue: 0.21),
                                                Color(red: 0.09, green: 0.22, blue: 0.30)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

private struct GameRow: View {
    let game: Game
    let running: Bool
    var remove: () -> Void
    private var icon: NSImage {
        let ws = NSWorkspace.shared
        return ws.icon(forFile: ws.urlForApplication(withBundleIdentifier: game.id)?.path ?? game.path)
    }
    var body: some View {
        HStack(spacing: 9) {
            Image(nsImage: icon).resizable().frame(width: 30, height: 30)
            Text(game.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle).help(game.id)
            Spacer(minLength: 0)
            Text(running ? "Running" : "Closed").font(.caption)
                .foregroundStyle(running ? Color.green : Color.secondary)
            Button(action: remove) {
                Image(systemName: "minus.circle").frame(width: 20, height: 24)
            }.buttonStyle(.borderless).help("Remove \(game.name)").accessibilityLabel("Remove \(game.name)")
        }.padding(.horizontal, 9).frame(height: 46)
    }
}
