import SwiftUI
import UniformTypeIdentifiers

/// Main content view shown when opening the Bridg window.
struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedTab = "home"

    var body: some View {
        NavigationSplitView {
            // Sidebar
            List {
                // The detail pane only shows Home until another item is picked;
                // without this link there was no way back to it (or its media controls).
                NavigationLink {
                    HomeDetailView()
                        .environmentObject(appState)
                } label: {
                    Label("Home", systemImage: "house")
                }

                Section("Connection") {
                    NavigationLink {
                        ConnectionView()
                            .environmentObject(appState)
                    } label: {
                        Label(appState.connectionState.displayText, systemImage: connectionIcon)
                            .foregroundColor(appState.connectionState.isConnected ? .green : .secondary)
                    }

                    NavigationLink {
                        DevicesView()
                            .environmentObject(appState)
                    } label: {
                        Label("Devices", systemImage: "laptopcomputer.and.iphone")
                            .badge(appState.phones.filter(\.connected).count)
                    }
                }

                Section("Features") {
                    NavigationLink {
                        MirrorView()
                            .environmentObject(appState)
                    } label: {
                        Label("Screen Mirror", systemImage: "rectangle.inset.filled.and.person.filled")
                    }

                    NavigationLink {
                        NotificationHistoryView()
                            .environmentObject(appState)
                    } label: {
                        Label("Notifications", systemImage: "bell")
                            .badge(appState.notificationHistory.count)
                    }

                    NavigationLink {
                        ClipboardHistoryView()
                            .environmentObject(appState)
                    } label: {
                        Label("Clipboard", systemImage: "doc.on.clipboard")
                    }

                    NavigationLink {
                        FileTransferView()
                            .environmentObject(appState)
                    } label: {
                        Label("File Transfer", systemImage: "arrow.up.arrow.down.circle")
                    }
                }

                Section("Settings") {
                    NavigationLink {
                        SettingsView()
                            .environmentObject(appState)
                    } label: {
                        Label("Settings", systemImage: "gear")
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
            .listStyle(.sidebar)
        } detail: {
            // Default detail view
            HomeDetailView()
                .environmentObject(appState)
        }
        .navigationTitle("Bridg")
        // Drop anywhere in the window to share with the selected phone.
        .shareDropTarget()
    }

    private var connectionIcon: String {
        switch appState.connectionState {
        case .connected: return "checkmark.circle.fill"
        case .disconnected: return "xmark.circle"
        case .discovering, .connecting, .pairing: return "arrow.triangle.2.circlepath"
        case .error: return "exclamationmark.triangle"
        }
    }
}

struct HomeDetailView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "iphone.radiowaves.left.and.right")
                .font(.system(size: 64))
                .foregroundColor(.accentColor)

            Text("Bridg")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text(appState.connectionState.displayText)
                .font(.title3)
                .foregroundColor(.secondary)

            PhonePicker()
                .environmentObject(appState)
                .frame(maxWidth: 320)

            if let qr = appState.pairingQRCode, appState.connectionState.isConnected {
                PairingQRView(qr: qr)
                    .environmentObject(appState)
            }

            if appState.connectionState.isConnected {
                HStack(spacing: 30) {
                    FeatureCard(
                        icon: "rectangle.inset.filled.and.person.filled",
                        title: "Mirror",
                        subtitle: "Screen mirroring"
                    )
                    FeatureCard(
                        icon: "bell",
                        title: "Notifications",
                        subtitle: "Phone alerts"
                    )
                    FeatureCard(
                        icon: "doc.on.clipboard",
                        title: "Clipboard",
                        subtitle: "Sync copy/paste"
                    )
                    FeatureCard(
                        icon: "arrow.up.arrow.down.circle",
                        title: "Files",
                        subtitle: "Transfer files"
                    )
                }
                .padding(.top, 20)

                if appState.nowPlaying != nil {
                    NowPlayingView()
                        .environmentObject(appState)
                        .frame(maxWidth: 520)
                }
            } else if let qr = appState.pairingQRCode {
                PairingQRView(qr: qr)
                    .environmentObject(appState)
            } else if !appState.hasPairedDevice {
                Button("Start Pairing") {
                    appState.startPairing()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }

            // Dialling works over Bluetooth even when the Wi-Fi link is down, so
            // the actions show whenever a phone is paired, not only when connected.
            if appState.pairedDeviceName != nil {
                PhoneActionsView()
                    .environmentObject(appState)
                    .padding(12)
                    .frame(maxWidth: 520, alignment: .leading)
                    .background(Color(nsColor: .controlBackgroundColor))
                    .cornerRadius(12)
            }

            Spacer()
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

struct FeatureCard: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title)
                .foregroundColor(.accentColor)
            Text(title)
                .font(.headline)
            Text(subtitle)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(width: 120, height: 120)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(12)
    }
}

struct NotificationHistoryView: View {
    @EnvironmentObject var appState: AppState
    @State private var replyingTo: String?
    @State private var replyText: String = ""

    var body: some View {
        List(appState.notificationHistory) { item in
            VStack(alignment: .leading, spacing: 6) {
                Text(item.title)
                    .font(.headline)
                Text(item.text)
                    .font(.body)
                    .foregroundColor(.secondary)
                Text(item.appLabel)
                    .font(.caption)
                    .foregroundColor(.secondary)

                actionRow(for: item)

                if replyingTo == item.id {
                    HStack {
                        TextField("Reply…", text: $replyText)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { send(item) }
                        Button("Send") { send(item) }
                            .disabled(replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .navigationTitle("Notification History")
        .toolbar {
            Button("Clear All") {
                for item in appState.notificationHistory {
                    appState.dismissNotification(id: item.id)
                }
            }
            .disabled(appState.notificationHistory.isEmpty)
        }
    }

    @ViewBuilder
    private func actionRow(for item: NotificationItem) -> some View {
        HStack {
            if item.isCall {
                Button("Answer") { appState.sendCallControl(.answer) }
                Button("Decline") { appState.sendCallControl(.reject) }
                    .tint(.red)
            }
            if item.hasReplyAction {
                Button(replyingTo == item.id ? "Cancel" : "Reply") {
                    replyingTo = (replyingTo == item.id) ? nil : item.id
                    replyText = ""
                }
            }
            if let code = Self.verificationCode(in: item.text) {
                Button("Copy Code") { appState.copyToClipboard(code) }
            }
            Spacer()
            // Clears it on the phone too, so the same alert isn't waiting when
            // you pick the phone back up.
            Button("Delete") { appState.dismissNotification(id: item.id) }
                .tint(.red)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    private func send(_ item: NotificationItem) {
        let text = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        appState.sendNotificationReply(id: item.id, text: text)
        replyingTo = nil
        replyText = ""
    }

    /// First 4–8 digit run in the text — the common one-time-code shape.
    static func verificationCode(in text: String) -> String? {
        guard let range = text.range(of: #"\b\d{4,8}\b"#, options: .regularExpression) else { return nil }
        return String(text[range])
    }
}

struct ClipboardHistoryView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack {
            if let content = appState.lastClipboardContent {
                Text(content)
                    .padding()
            } else {
                Text("No clipboard content synced yet")
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle("Clipboard History")
    }
}

struct FileTransferView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack {
            if let error = appState.lastTransferError {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                    Text(error)
                        .font(.caption)
                    Spacer()
                    Button("Dismiss") { appState.lastTransferError = nil }
                        .buttonStyle(.plain)
                        .font(.caption)
                }
                .padding(8)
                .background(Color.red.opacity(0.1))
                .cornerRadius(6)
            }

            if appState.activeTransfers.isEmpty {
                // The whole window already accepts drops (see ShareDropTarget);
                // this is the visible cue that this pane is the place for it.
                VStack(spacing: 10) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary)
                    Text("No active transfers")
                        .font(.headline)
                    Text("Drag files anywhere in this window to send them to \(appState.selectedPhone?.name ?? "your phone")")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(appState.activeTransfers) { transfer in
                    HStack {
                        Image(systemName: transfer.direction == .outgoing ? "arrow.up.circle" : "arrow.down.circle")
                            .foregroundColor(.secondary)
                        Text(transfer.filename)
                        Spacer()
                        ProgressView(value: transfer.progress)
                            .frame(width: 100)
                        Text("\(Int(transfer.progress * 100))%")
                    }
                }
            }

            Button("Send File") {
                let panel = NSOpenPanel()
                panel.allowsMultipleSelection = true
                panel.canChooseDirectories = false
                if panel.runModal() == .OK {
                    appState.sendFiles(panel.urls)
                }
            }
            .disabled(!appState.connectionState.isConnected)
        }
        .padding(.top, appState.lastTransferError != nil ? 8 : 0)
        .navigationTitle("File Transfer")
    }
}

/// Drop anywhere in the app window to share with the selected phone:
/// files and images transfer as files, web links open on the phone, and
/// plain text is wrapped in a .txt and transferred.
struct ShareDropTarget: ViewModifier {
    @EnvironmentObject var appState: AppState
    @State private var isTargeted = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if isTargeted {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14)
                            .fill(.ultraThinMaterial)
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [10]))
                            .padding(6)
                        VStack(spacing: 10) {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 44))
                                .foregroundStyle(Color.accentColor)
                            Text(dropHint)
                                .font(.headline)
                        }
                    }
                    .padding(10)
                    // The overlay must not swallow the drag; let it flow to
                    // the drop target underneath.
                    .allowsHitTesting(false)
                }
            }
            .onDrop(
                of: [UTType.fileURL, UTType.data, UTType.url, UTType.plainText],
                isTargeted: $isTargeted,
                perform: handleDrop
            )
    }

    private var dropHint: String {
        if let phone = appState.selectedPhone, phone.connected {
            return "Drop to send to \(phone.name)"
        }
        return "Drop to share"
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers {
            // Order matters: a file usually also advertises plain-text and
            // data representations, so prefer the richest one.
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                accepted = true
                loadFile(provider)
            } else if provider.hasItemConformingToTypeIdentifier(UTType.data.identifier) {
                accepted = true
                loadData(provider)
            } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                accepted = true
                loadURL(provider)
            } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                accepted = true
                loadText(provider)
            }
        }
        return accepted
    }

    /// A file from Finder or another app's window.
    private func loadFile(_ provider: NSItemProvider) {
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            guard let url = ShareDropTarget.fileURL(from: item) else { return }
            Task { @MainActor in self.appState.sendFiles([url]) }
        }
    }

    /// Raw data (e.g. an image copied out of a photo library). The temp URL
    /// only survives inside the callback, so copy before handing it over.
    private func loadData(_ provider: NSItemProvider) {
        let type = provider.registeredTypeIdentifiers.first {
            UTTypeConformsTo($0 as CFString, UTType.data.identifier as CFString)
        } ?? UTType.data.identifier
        provider.loadFileRepresentation(forTypeIdentifier: type) { url, _ in
            guard let url else { return }
            let dest = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(Int(Date().timeIntervalSince1970)) \(url.lastPathComponent)")
            try? FileManager.default.removeItem(at: dest)
            guard (try? FileManager.default.copyItem(at: url, to: dest)) != nil else { return }
            Task { @MainActor in self.appState.sendFiles([dest]) }
        }
    }

    /// A web link — open it on the phone instead of sending a file.
    private func loadURL(_ provider: NSItemProvider) {
        provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { item, _ in
            let url = (item as? URL)
                ?? (item as? Data).flatMap { try? URL(dataRepresentation: $0, relativeTo: nil) }
                ?? (item as? String).flatMap { URL(string: $0) }
            guard let url else { return }
            Task { @MainActor in
                if !self.appState.openOnPhone(url: url.absoluteString),
                   !self.appState.connectionState.isConnected {
                    self.appState.lastTransferError = "No phone connected — connect a phone, then try again."
                }
            }
        }
    }

    private func loadText(_ provider: NSItemProvider) {
        provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
            let text = (item as? String) ?? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
            guard let text, !text.isEmpty else { return }
            Task { @MainActor in self.appState.sendTextToPhone(text) }
        }
    }

    /// fileURL items can arrive as a URL, a string, file-url data, or a
    /// security-scoped bookmark.
    static func fileURL(from item: Any?) -> URL? {
        if let url = item as? URL { return url }
        if let data = item as? Data {
            if let url = URL(dataRepresentation: data, relativeTo: nil), url.isFileURL { return url }
            var stale = false
            if let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) { return url }
        }
        if let string = item as? String, let url = URL(string: string), url.isFileURL { return url }
        return nil
    }
}

extension View {
    func shareDropTarget() -> some View {
        modifier(ShareDropTarget())
    }
}

/// Everything about the link to the phone, in one place: who is paired, what
/// state the connection is in, and how to get out of a stuck one.
struct ConnectionView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Form {
            Section("Status") {
                HStack {
                    Text("State")
                    Spacer()
                    Text(appState.connectionState.displayText)
                        .foregroundColor(appState.connectionState.isConnected ? .green : .secondary)
                }
            }

            Section("Device") {
                HStack {
                    Text("This Mac")
                    Spacer()
                    Text(Host.current().localizedName ?? "Mac")
                        .foregroundColor(.secondary)
                }
                HStack {
                    Text("Phone")
                    Spacer()
                    PhonePicker()
                        .environmentObject(appState)
                        .frame(maxWidth: 240)
                }
            }

            Section {
                Button(appState.hasPairedDevice ? "Pair Another Phone" : "Show Pairing QR Code") { appState.startPairing() }
                if let phone = appState.selectedPhone {
                    Button("Unpair \(phone.name)") { appState.unpair(phone.id) }
                        .foregroundColor(.red)
                }
            }

            Section {
                Label {
                    Text("If there is some connection issue, completely restart both apps :)")
                } icon: {
                    Image(systemName: "lightbulb")
                        .foregroundColor(.yellow)
                }
                .font(.callout)
            }

            if appState.pairingQRCode != nil, let qr = appState.pairingQRCode {
                Section("Pair a Phone") {
                    HStack {
                        Spacer()
                        VStack(spacing: 8) {
                            Image(nsImage: qr)
                                .resizable()
                                .interpolation(.none)
                                .aspectRatio(1, contentMode: .fit)
                                .frame(width: 200, height: 200)
                            Text("Open Bridg on your phone and tap \"Pair a new computer\"")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Connection")
    }
}

/// Transport controls for whatever the phone is playing (Spotify, Apple Music,
/// YouTube…). Driven by the phone's MediaSession, not by its notification —
/// which is why the player no longer spams the notification list.
struct NowPlayingView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        if let media = appState.nowPlaying {
            HStack(spacing: 16) {
                Image(systemName: "music.note")
                    .font(.title2)
                    .foregroundColor(.accentColor)

                VStack(alignment: .leading, spacing: 2) {
                    Text(media.title)
                        .font(.headline)
                        .lineLimit(1)
                    Text(media.artist.isEmpty ? media.appLabel : "\(media.artist) — \(media.appLabel)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Button { appState.sendMediaCommand(.previous) } label: {
                    Image(systemName: "backward.fill")
                }
                Button { appState.sendMediaCommand(.playPause) } label: {
                    Image(systemName: media.isPlaying ? "pause.fill" : "play.fill")
                }
                Button { appState.sendMediaCommand(.next) } label: {
                    Image(systemName: "forward.fill")
                }
            }
            .buttonStyle(.bordered)
            .padding(12)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(12)
        }
    }
}

/// Phone actions shared by the menu bar popover and the main window: open the
/// copied link on the phone, ring it (and stop), and dial.
struct PhoneActionsView: View {
    @EnvironmentObject var appState: AppState

    /// http(s) link currently on the Mac clipboard, refreshed when the view
    /// appears. NSPasteboard is not observable, and polling it on a timer to
    /// keep one button enabled is not worth the wakeups.
    @State private var copiedLink: String?
    @State private var dialNumber = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // The link you want on your phone is nearly always the one you just
            // copied, so read the pasteboard rather than asking for a text field.
            Button(action: { appState.openOnPhone(url: copiedLink ?? "") }) {
                Label("Open Copied Link on Phone", systemImage: "safari")
            }
            .disabled(!appState.connectionState.isConnected || copiedLink == nil)
            .help(copiedLink ?? "Copy an http(s) link first")

            Button(action: { appState.ringPhone(!appState.isRinging) }) {
                Label(
                    appState.isRinging ? "Stop Ringing" : "Ring Phone",
                    systemImage: appState.isRinging ? "bell.slash" : "bell.and.waves.left.and.right"
                )
            }
            .disabled(!appState.connectionState.isConnected)

            // Dialling rides Bluetooth, not the Wi-Fi link, so it is not gated on
            // the connection state like the actions above.
            HStack {
                TextField("Call a number", text: $dialNumber)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { appState.dial(dialNumber) }
                Button(action: { appState.dial(dialNumber) }) {
                    Image(systemName: "phone.fill")
                }
                .disabled(PhoneDialer.dialable(dialNumber).isEmpty)
                .help("Place the call on your phone over Bluetooth")
            }
            if let status = appState.dialStatus {
                Text(status)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .onAppear { copiedLink = AppState.urlOnPasteboard() }
    }
}

/// Which phone the buttons act on. Shown only once there is a choice.
struct PhonePicker: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        if appState.phones.count > 1 {
            Picker("Phone", selection: Binding(
                get: { appState.selectedPhone?.id ?? "" },
                set: { appState.selectedPhoneID = $0 }
            )) {
                ForEach(appState.phones) { phone in
                    Text(phone.connected ? phone.name : "\(phone.name) (offline)").tag(phone.id)
                }
            }
            .labelsHidden()
        }
    }
}

struct PairingQRView: View {
    @EnvironmentObject var appState: AppState
    let qr: NSImage
    @State private var copied = false

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: qr)
                .resizable()
                .interpolation(.none)
                .aspectRatio(1, contentMode: .fit)
                .frame(width: 260, height: 260)
            Text("Open Bridg on your phone and tap \"Pair a new computer\"")
                .font(.callout)
                .foregroundColor(.secondary)

            // Cameraless phones and handheld consoles cannot scan; the pairing
            // payload is plain text, so they can type or paste it instead.
            if let content = appState.pairingContent {
                VStack(spacing: 6) {
                    Text("No camera on your phone? Pair manually instead")
                        .font(.callout.weight(.medium))
                    Text(content)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                        .textSelection(.enabled)
                        .lineLimit(3)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    Button(copied ? "Copied" : "Copy Pairing Code") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(content, forType: .string)
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            copied = false
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(.top, 4)
            }

            if appState.hasPairedDevice {
                Button("Cancel") { appState.cancelPairing() }
            }
        }
    }
}

/// Every device in the ecosystem: this Mac, its phones, and what those phones
/// report being linked to (the Windows PC, another Mac).
struct DevicesView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Form {
            Section("This Mac") {
                DeviceRow(info: AppState.selfInfo, status: "This device")
            }

            Section("Phones") {
                if appState.phones.isEmpty {
                    Text("No phone paired yet").foregroundColor(.secondary)
                }
                ForEach(appState.phones) { phone in
                    HStack(alignment: .top) {
                        DeviceRow(
                            info: phone.asPeer.info,
                            status: phone.connected ? "Connected" : "Not connected",
                            connected: phone.connected,
                            battery: phone.battery
                        )
                        Spacer()
                        if appState.phones.count > 1 {
                            Button("Use") { appState.selectedPhoneID = phone.id }
                                .disabled(appState.selectedPhone?.id == phone.id)
                        }
                        Button("Unpair") { appState.unpair(phone.id) }
                            .foregroundColor(.red)
                    }
                }
                Button("Pair Another Phone") { appState.startPairing() }
            }

            let others = ecosystem
            if !others.isEmpty {
                Section {
                    ForEach(others, id: \.peer.info.id) { entry in
                        DeviceRow(
                            info: entry.peer.info,
                            status: entry.peer.connected ? "Connected to \(entry.via)" : "Paired with \(entry.via), offline",
                            connected: entry.peer.connected,
                            battery: entry.peer.batteryPercent >= 0
                                ? BatteryState(percent: Int(entry.peer.batteryPercent), isCharging: entry.peer.charging, isLow: false)
                                : nil
                        )
                    }
                } header: {
                    Text("Also in your ecosystem")
                } footer: {
                    Text("Reported by your phones. Pair them with this Mac to use them from here.")
                }
            }

            if let qr = appState.pairingQRCode {
                Section("Pair a Phone") {
                    HStack { Spacer(); PairingQRView(qr: qr).environmentObject(appState); Spacer() }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Devices")
    }

    /// Devices the phones are linked to that this Mac is not: one hop out,
    /// deduplicated by id, preferring a report that says "connected".
    private var ecosystem: [(peer: BridgProtoPeer, via: String)] {
        let known = Set([AppState.selfInfo.id] + appState.phones.map(\.tag))
        var seen: [String: (peer: BridgProtoPeer, via: String)] = [:]
        for phone in appState.phones where phone.connected {
            for peer in phone.peers where !known.contains(peer.info.id) {
                if seen[peer.info.id] == nil || (peer.connected && seen[peer.info.id]?.peer.connected == false) {
                    seen[peer.info.id] = (peer, phone.name)
                }
            }
        }
        return seen.values.sorted { $0.peer.info.name < $1.peer.info.name }
    }
}

struct DeviceRow: View {
    let info: BridgProtoDeviceInfo
    let status: String
    var connected = true
    var battery: BatteryState?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: info.platform.symbol)
                .font(.title2)
                .frame(width: 30)
                .foregroundColor(connected ? .accentColor : .secondary)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(info.name).font(.headline)
                    if let battery {
                        Label("\(battery.percent)%", systemImage: battery.symbolName)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                Text(status)
                    .font(.caption)
                    .foregroundColor(connected ? .green : .secondary)
                Text(details)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .textSelection(.enabled)
            }
        }
        .padding(.vertical, 2)
    }

    private var details: String {
        [info.platform.label, info.osVersion, info.model, info.appVersion.isEmpty ? "" : "Bridg \(info.appVersion)"]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
}

extension BridgProtoDeviceInfo.Platform {
    var label: String {
        switch self {
        case .android: return "Android"
        case .macos: return "Mac"
        case .windows: return "Windows"
        case .linux: return "Linux"
        case .ios: return "iPhone"
        default: return "Device"
        }
    }

    var symbol: String {
        switch self {
        case .android, .ios: return "iphone"
        case .macos: return "laptopcomputer"
        case .windows, .linux: return "desktopcomputer"
        default: return "questionmark.square.dashed"
        }
    }
}
