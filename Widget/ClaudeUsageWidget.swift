import WidgetKit
import SwiftUI

@main
struct ClaudeUsageWidgetBundle: WidgetBundle {
    var body: some Widget {
        ClaudeUsageWidget()
    }
}

struct UsageEntry: TimelineEntry {
    let date: Date
    let snapshot: UsageSnapshot

    static var placeholder: UsageEntry {
        UsageEntry(
            date: Date(),
            snapshot: UsageSnapshot(
                fetchedAt: Date(),
                session: UsageWindow(percent: 42, resetsAt: Date().addingTimeInterval(3600 * 2)),
                week: UsageWindow(percent: 17, resetsAt: Date().addingTimeInterval(3600 * 24 * 3)),
                weekOpus: nil,
                error: nil
            )
        )
    }
}

struct UsageProvider: TimelineProvider {
    func placeholder(in context: Context) -> UsageEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        if context.isPreview {
            completion(.placeholder)
        } else {
            completion(UsageEntry(date: Date(), snapshot: SharedStore.load() ?? .empty))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        let entry = UsageEntry(date: Date(), snapshot: SharedStore.load() ?? .empty)
        let timeline = Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(5 * 60)))
        completion(timeline)
    }
}

struct ClaudeUsageWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ClaudeUsageWidget", provider: UsageProvider()) { entry in
            UsageWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Claude usage")
        .description("Aktuálne využitie Claude limitov a čas do resetu.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct UsageWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: UsageEntry

    var body: some View {
        if entry.snapshot.session == nil && entry.snapshot.week == nil {
            VStack(spacing: 6) {
                Image(systemName: "asterisk")
                    .font(.title2)
                Text("Spusti appku Claude Usage")
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
        } else if family == .systemSmall {
            smallView
        } else {
            mediumView
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "asterisk").font(.caption)
                Text("Claude").font(.caption.weight(.semibold))
                Spacer()
            }
            if let session = entry.snapshot.session {
                Gauge(value: min(session.percent, 100), in: 0...100) {
                    Text("5 h")
                } currentValueLabel: {
                    Text("\(Int(session.percent.rounded()))%")
                        .font(.system(.title3, design: .rounded).weight(.bold))
                }
                .gaugeStyle(.accessoryCircular)
                .tint(tint(session.percent))
                .frame(maxWidth: .infinity)
            }
            if let session = entry.snapshot.session, let resets = session.resetsAt {
                Text("Reset \(resets, style: .relative)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "asterisk").font(.caption)
                Text("Claude usage").font(.caption.weight(.semibold))
                Spacer()
                Text("aktual. \(entry.snapshot.fetchedAt, style: .relative)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            if let session = entry.snapshot.session {
                bar(title: "Session (5 h)", window: session)
            }
            if let week = entry.snapshot.week {
                bar(title: "Týždeň", window: week)
            }
            if let opus = entry.snapshot.weekOpus {
                bar(title: "Opus", window: opus)
            }
        }
    }

    private func bar(title: String, window: UsageWindow) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.caption)
                Spacer()
                if let resets = window.resetsAt {
                    Text("reset \(resets, style: .relative)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text("\(Int(window.percent.rounded()))%")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
            }
            ProgressView(value: min(window.percent, 100), total: 100)
                .tint(tint(window.percent))
        }
    }

    private func tint(_ percent: Double) -> Color {
        switch percent {
        case ..<70: .green
        case ..<90: .orange
        default: .red
        }
    }
}
