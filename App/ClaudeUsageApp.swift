import SwiftUI

@main
struct ClaudeUsageApp: App {
    @StateObject private var fetcher = UsageFetcher()

    var body: some Scene {
        MenuBarExtra {
            MenuContentView(fetcher: fetcher)
        } label: {
            menuBarLabel
        }
        .menuBarExtraStyle(.window)
    }

    private var menuBarLabel: some View {
        let pct = fetcher.snapshot.session.map { Int($0.percent.rounded()) }
        return HStack(spacing: 3) {
            Image(systemName: "asterisk")
            Text(pct.map { "\($0)%" } ?? "–")
                .monospacedDigit()
        }
        .task { fetcher.start() }
    }
}

struct MenuContentView: View {
    @ObservedObject var fetcher: UsageFetcher

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Claude usage")
                    .font(.headline)
                Spacer()
                if fetcher.isRefreshing {
                    ProgressView().controlSize(.small)
                } else {
                    Button {
                        Task { await fetcher.refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.borderless)
                    .help("Obnoviť teraz")
                }
            }

            if let session = fetcher.snapshot.session {
                UsageRow(title: "Session (5 h)", window: session, tint: .orange)
            }
            if let week = fetcher.snapshot.week {
                UsageRow(title: "Týždeň", window: week, tint: .blue)
            }
            if let opus = fetcher.snapshot.weekOpus {
                UsageRow(title: "Týždeň – Opus", window: opus, tint: .purple)
            }
            if fetcher.snapshot.session == nil && fetcher.snapshot.week == nil {
                Text("Zatiaľ žiadne dáta")
                    .foregroundStyle(.secondary)
            }

            if let error = fetcher.snapshot.error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(3)
            }

            Divider()

            HStack {
                if fetcher.snapshot.fetchedAt > .distantPast {
                    Text("Aktualizované \(fetcher.snapshot.fetchedAt, style: .relative) dozadu")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Ukončiť") { NSApp.terminate(nil) }
                    .font(.caption)
            }
        }
        .padding(14)
        .frame(width: 300)
    }
}

struct UsageRow: View {
    let title: String
    let window: UsageWindow
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                Text("\(Int(window.percent.rounded())) %")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
            }
            ProgressView(value: min(window.percent, 100), total: 100)
                .tint(window.percent >= 90 ? .red : tint)
            if let resets = window.resetsAt {
                Text("Reset o \(resets, style: .relative) (\(resets.formatted(date: .omitted, time: .shortened)))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
