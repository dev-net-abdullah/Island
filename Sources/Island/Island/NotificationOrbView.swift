import AppKit
import SwiftUI

struct NotificationOrbView: View {
    let notification: SystemNotification
    let isPreviewExpanded: Bool
    let scale: CGFloat

    private var orbHeight: CGFloat { 38 * scale }
    private var orbWidth: CGFloat {
        isPreviewExpanded ? IslandMetrics.make(scale: scale).notificationPreviewWidth : orbHeight
    }

    var body: some View {
        Group {
            if #available(macOS 26.0, *) {
                GlassEffectContainer {
                    orbContent
                        .glassEffect(.regular.interactive(), in: .capsule)
                }
            } else {
                orbContent
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                    }
            }
        }
        .frame(width: orbWidth, height: orbHeight)
        .animation(IslandAnimation.morph, value: isPreviewExpanded)
    }

    private var orbContent: some View {
        HStack(spacing: isPreviewExpanded ? 8 * scale : 0) {
            appIcon
                .frame(width: orbHeight - 8 * scale, height: orbHeight - 8 * scale)

            if isPreviewExpanded {
                VStack(alignment: .leading, spacing: 2 * scale) {
                    Text(notification.primaryLine)
                        .font(.system(size: 12 * scale, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let secondary = notification.secondaryLine {
                        Text(secondary)
                            .font(.system(size: 10 * scale))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(.opacity.combined(with: .move(edge: .leading)))
            }
        }
        .padding(.horizontal, isPreviewExpanded ? 10 * scale : 4 * scale)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var appIcon: some View {
        if let icon = notification.appIcon {
            Image(nsImage: icon)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .clipShape(Circle())
        } else {
            Image(systemName: "bell.fill")
                .font(.system(size: 14 * scale, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Circle().fill(Color.primary.opacity(0.08)))
        }
    }
}
