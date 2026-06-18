import SwiftUI

struct ScrubberView: View {
    @Binding var value: Double
    var tint: Color = .white
    var trackHeight: CGFloat = 4
    var thumbSize: CGFloat = 11
    var onEditingChanged: (Bool) -> Void = { _ in }

    @State private var isDragging = false
    @State private var isHovering = false

    private var activeThumbSize: CGFloat {
        (isDragging || isHovering) ? thumbSize + 3 : thumbSize
    }

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let clamped = min(max(value, 0), 1)
            let thumbX = width * clamped

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.12))
                    .frame(height: trackHeight)

                Capsule()
                    .fill(tint)
                    .frame(width: max(thumbX, trackHeight), height: trackHeight)

                Circle()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.28), radius: 2.5, y: 1)
                    .overlay {
                        Circle()
                            .strokeBorder(Color.black.opacity(0.08), lineWidth: 0.5)
                    }
                    .frame(width: activeThumbSize, height: activeThumbSize)
                    .offset(x: thumbX - activeThumbSize / 2)
                    .animation(.spring(response: 0.22, dampingFraction: 0.78), value: activeThumbSize)
            }
            .frame(maxHeight: .infinity, alignment: .center)
            .contentShape(Rectangle().inset(by: -8))
            .onHover { hovering in
                isHovering = hovering
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        if !isDragging {
                            isDragging = true
                            onEditingChanged(true)
                        }
                        let fraction = min(max(gesture.location.x / width, 0), 1)
                        value = fraction
                    }
                    .onEnded { _ in
                        isDragging = false
                        onEditingChanged(false)
                    }
            )
        }
        .frame(height: max(thumbSize + 6, trackHeight + 6))
    }
}
