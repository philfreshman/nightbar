import SwiftUI

/// The content of the update window: the app and its version, what the update check found,
/// one button for the next step, old copies of Nightbar to clear away, and links to the project on GitHub.
struct UpdateView: View {
    let model: UpdateModel
    let oldCopies: OldCopiesModel

    var body: some View {
        VStack(spacing: 14) {
            header
            UpdateStatusLine(state: model.state)
            primaryButton
            OldCopiesSection(model: oldCopies)
            links
        }
        .padding(20)
        .frame(width: 300)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var header: some View {
        VStack(spacing: 4) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
            Text("Nightbar")
                .font(.headline)
            Text(versionText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var versionText: String {
        model.currentVersion.map { "Version \($0)" } ?? "Version unknown"
    }

    private var primaryButton: some View {
        let action = UpdatePrimaryAction(state: model.state)
        return Button(action.title) { perform(action) }
            .disabled(!action.isEnabled)
            .keyboardShortcut(.defaultAction)
            .controlSize(.large)
    }

    private func perform(_ action: UpdatePrimaryAction) {
        switch action {
        case .update: Task { await model.installUpdate() }
        case .restart: model.relaunch()
        case .tryAgain: Task { await model.check() }
        case .waiting, .updating: break
        }
    }

    private var links: some View {
        HStack(spacing: 16) {
            Link("GitHub", destination: NightbarLinks.repository)
            Link("Release Notes", destination: model.latestRelease?.pageURL ?? NightbarLinks.releases)
        }
        .font(.footnote)
    }
}

/// One line saying what the update window is doing or found.
private struct UpdateStatusLine: View {
    let state: UpdateModel.State

    var body: some View {
        Group {
            switch state {
            case .checking:
                progress("Checking for updates…")
            case .developmentBuild:
                Text("This is a development build, so it does not update itself.")
            case .upToDate:
                Label("You're up to date.", systemImage: "checkmark.circle.fill")
                    .symbolRenderingMode(.multicolor)
            case .updateAvailable(let release):
                Text("Nightbar \(release.version.description) is available.")
            case .installing(let release):
                progress("Installing Nightbar \(release.version.description)…")
            case .installed(let release):
                Text("Nightbar \(release.version.description) is installed. Restart to use it.")
            case .failed(let message):
                Text(message)
                    .foregroundStyle(.red)
            }
        }
        .font(.callout)
        .multilineTextAlignment(.center)
        .frame(minHeight: 20)
    }

    private func progress(_ title: String) -> some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            Text(title)
        }
    }
}

/// Lists old copies of Nightbar and offers to move them to the Trash, so macOS does not open one of them instead.
private struct OldCopiesSection: View {
    let model: OldCopiesModel

    var body: some View {
        switch model.state {
        case .none:
            EmptyView()
        case .found(let copies):
            list(copies, isRemoving: false)
        case .removing(let copies):
            list(copies, isRemoving: true)
        case .removed:
            note(Text("The other copies are in the Trash."))
        case .failed(let message):
            note(Text(message).foregroundStyle(.red))
        }
    }

    private func list(_ copies: [AppCopy], isRemoving: Bool) -> some View {
        VStack(spacing: 6) {
            Divider()
            Text(
                copies.count == 1
                    ? "Another copy of Nightbar is on this Mac:" : "Other copies of Nightbar are on this Mac:"
            )
            .font(.callout)
            ForEach(copies, id: \.url) { copy in
                Text(Self.description(of: copy))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Button("Move to Trash") { Task { await model.moveToTrash() } }
                .disabled(isRemoving)
        }
        .multilineTextAlignment(.center)
    }

    private func note(_ text: Text) -> some View {
        VStack(spacing: 6) {
            Divider()
            text.font(.callout).multilineTextAlignment(.center)
        }
    }

    /// The copy's place, with `~` for the home folder, and its version when it has one.
    private static func description(of copy: AppCopy) -> String {
        let location = (copy.url.path as NSString).abbreviatingWithTildeInPath
        return copy.version.map { "\(location) (\($0))" } ?? location
    }
}

/// What the update window's one button does in each state.
enum UpdatePrimaryAction: Equatable {
    case waiting
    case update
    case updating
    case restart
    case tryAgain

    init(state: UpdateModel.State) {
        switch state {
        case .checking, .developmentBuild, .upToDate: self = .waiting
        case .updateAvailable: self = .update
        case .installing: self = .updating
        case .installed: self = .restart
        case .failed: self = .tryAgain
        }
    }

    var title: String {
        switch self {
        case .waiting, .update: "Update"
        case .updating: "Updating…"
        case .restart: "Restart Nightbar"
        case .tryAgain: "Try Again"
        }
    }

    var isEnabled: Bool {
        switch self {
        case .update, .restart, .tryAgain: true
        case .waiting, .updating: false
        }
    }
}
