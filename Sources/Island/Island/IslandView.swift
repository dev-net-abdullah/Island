import AppKit
import SwiftUI

struct IslandView: View {
    @ObservedObject var viewModel: IslandViewModel
    @ObservedObject var settings: AppSettings
    let metrics: IslandMetrics
    @Namespace private var glassNamespace
    @Namespace private var artworkNamespace

    private var scale: CGFloat { settings.pillSize.scale }
    private var progress: CGFloat { viewModel.expansion }
    private var cornerRadius: CGFloat { metrics.cornerRadius(progress: progress) }

    private var detailOpacity: CGFloat {
        min(1, max(0, (progress - 0.25) / 0.45))
    }

    private var panelSize: CGSize {
        CGSize(
            width: metrics.panelWidth(
                hasNotification: viewModel.hasNotificationBadge,
                notificationPreviewExpanded: viewModel.isNotificationPreviewExpanded,
                notificationsEnabled: settings.systemNotificationsEnabled
            ),
            height: metrics.panelHeight
        )
    }

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            musicPill
                .frame(width: metrics.width(progress: progress), height: metrics.height(progress: progress))

            if let notification = viewModel.activeSystemNotification {
                NotificationOrbView(
                    notification: notification,
                    isPreviewExpanded: viewModel.isNotificationPreviewExpanded,
                    scale: scale
                )
                .frame(
                    width: metrics.notificationPreviewWidth,
                    height: metrics.notificationBadgeSize,
                    alignment: .leading
                )
                .padding(.leading, metrics.notificationGap)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            } else if settings.systemNotificationsEnabled {
                Color.clear
                    .frame(width: metrics.notificationSlotWidth(previewExpanded: false), height: 1)
                    .allowsHitTesting(false)
            }
        }
        .padding(.top, metrics.panelVerticalInset)
        .frame(width: panelSize.width, height: panelSize.height, alignment: .top)
        .animation(IslandAnimation.morph, value: progress)
        .animation(IslandAnimation.morph, value: viewModel.isNotificationPreviewExpanded)
        .animation(IslandAnimation.morph, value: viewModel.hasNotificationBadge)
        .onChange(of: viewModel.isExpanded) { _, expanded in
            if viewModel.animateExpansion {
                withAnimation(IslandAnimation.morph) {
                    viewModel.expansion = expanded ? 1 : 0
                }
            } else {
                viewModel.expansion = expanded ? 1 : 0
            }
        }
    }

    @ViewBuilder
    private var musicPill: some View {
        let pill = islandContent
            .padding(.horizontal, 10 * scale + 4 * scale * progress)
            .padding(.vertical, 6 * scale + 4 * scale * progress)

        Group {
            if #available(macOS 26.0, *) {
                GlassEffectContainer {
                    pill
                        .glassEffect(islandGlass, in: .rect(cornerRadius: cornerRadius))
                        .glassEffectID("island-pill", in: glassNamespace)
                }
            } else {
                pill
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                    }
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    @available(macOS 26.0, *)
    private var islandGlass: Glass {
        if settings.themeFromArtwork, viewModel.hasActiveTrack {
            return .regular.tint(viewModel.accentColor.opacity(0.45)).interactive()
        }
        return .regular.interactive()
    }

    private var islandContent: some View {
        ZStack {
            if progress > 0.2, settings.blurredArtworkBackground, let artwork = viewModel.nowPlaying?.artwork {
                ArtworkImage(nsImage: artwork)
                    .blur(radius: 20)
                    .scaleEffect(1.35)
                    .opacity(0.18 * progress)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                    .allowsHitTesting(false)
            }

            VStack(spacing: 8 * scale * progress) {
                mainRow

                if viewModel.hasActiveTrack {
                    mediaProgressSection
                        .opacity(detailOpacity)
                        .frame(height: metrics.expandedHeight * 0.3 * progress)
                        .clipped()
                }
            }
        }
    }

    private var mainRow: some View {
        HStack(spacing: 8 * scale + 4 * scale * progress) {
            artworkView

            trackInfo
                .opacity(detailOpacity)
                .frame(width: max(0, 150 * scale * progress), alignment: .leading)
                .clipped()

            if settings.audioWaveEnabled,
               viewModel.nowPlaying?.isPlaying == true,
               progress < 0.65 {
                AudioWaveView(
                    isAnimating: true,
                    color: viewModel.accentColor,
                    scale: scale
                )
                .opacity(1 - detailOpacity)
                .frame(width: 22 * scale)
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }

            Spacer(minLength: 0)

            if viewModel.hasActiveTrack {
                transportControls(compact: progress < 0.55)
            } else if progress < 0.5 {
                Text(currentTimeString)
                    .font(.system(size: 11 * scale, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }

    @ViewBuilder
    private var artworkView: some View {
        let artSize = 24 * scale + 22 * scale * progress
        let artCorner = 12 * scale + (10 * scale - 12 * scale) * progress

        if let artwork = viewModel.nowPlaying?.artwork {
            ArtworkImage(nsImage: artwork)
                .matchedGeometryEffect(id: "artwork", in: artworkNamespace)
                .frame(width: artSize, height: artSize)
                .clipShape(RoundedRectangle(cornerRadius: artCorner, style: .continuous))
        } else {
            Image(systemName: "music.note")
                .font(.system(size: 11 * scale + 7 * scale * progress, weight: .semibold))
                .foregroundStyle(.secondary)
                .symbolRenderingMode(.hierarchical)
                .frame(width: artSize, height: artSize)
        }
    }

    private var trackInfo: some View {
        VStack(alignment: .leading, spacing: 2 * scale) {
            Text(viewModel.nowPlaying?.title ?? "Not Playing")
                .font(.system(size: 13 * scale, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
            Text(viewModel.nowPlaying?.artist ?? "Start Apple Music or Spotify")
                .font(.system(size: 11 * scale))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func transportControls(compact: Bool) -> some View {
        HStack(spacing: compact ? 4 * scale : 8 * scale) {
            TransportButton(
                systemName: "backward.fill",
                size: compact ? 9 * scale : 11 * scale,
                buttonSize: compact ? 24 : 30
            ) {
                viewModel.previous()
            }

            TransportButton(
                systemName: viewModel.nowPlaying?.isPlaying == true ? "pause.fill" : "play.fill",
                size: compact ? 11 * scale : 14 * scale,
                buttonSize: compact ? 28 : 32,
                accent: viewModel.accentColor,
                prominent: true
            ) {
                viewModel.togglePlayPause()
            }

            TransportButton(
                systemName: "forward.fill",
                size: compact ? 9 * scale : 11 * scale,
                buttonSize: compact ? 24 : 30
            ) {
                viewModel.next()
            }
        }
    }

    private var mediaProgressSection: some View {
        let duration = max(viewModel.nowPlaying?.duration ?? 0, 1)
        let progressValue = min(max(viewModel.displayPosition / duration, 0), 1)

        return VStack(spacing: 4 * scale) {
            ScrubberView(
                value: Binding(
                    get: { progressValue },
                    set: { newValue in
                        viewModel.displayPosition = newValue * duration
                    }
                ),
                tint: viewModel.accentColor,
                trackHeight: 4 * scale,
                thumbSize: 12 * scale
            ) { editing in
                viewModel.isHoveringProgress = editing
                if !editing {
                    viewModel.seek(to: viewModel.displayPosition)
                }
            }

            HStack {
                Text(formatTime(viewModel.displayPosition))
                Spacer()
                Text(formatTime(duration))
            }
            .font(.system(size: 9 * scale, weight: .medium, design: .monospaced))
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
    }

    private var currentTimeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm"
        return formatter.string(from: Date())
    }

    private func formatTime(_ interval: TimeInterval) -> String {
        guard interval.isFinite, interval >= 0 else { return "0:00" }
        let total = Int(interval.rounded(.down))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

private struct ArtworkImage: View {
    let nsImage: NSImage

    var body: some View {
        Image(nsImage: nsImage)
            .resizable()
            .aspectRatio(contentMode: .fill)
    }
}

private struct TransportButton: View {
    let systemName: String
    var size: CGFloat = 12
    var buttonSize: CGFloat = 28
    var accent: Color = .primary
    var prominent: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(prominent ? accent : .primary)
                .frame(width: buttonSize, height: buttonSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
