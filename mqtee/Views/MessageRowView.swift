import SwiftUI

enum MessageListDensity: String, CaseIterable {
    case compact
    case comfortable
}

struct MessageRowView: View, Equatable {
    var message: MQTTMessage
    var color: Color = .secondary
    var payloadLineLimit: Int = 2

    static func == (lhs: MessageRowView, rhs: MessageRowView) -> Bool {
        lhs.message.id == rhs.message.id &&
        lhs.color == rhs.color &&
        lhs.payloadLineLimit == rhs.payloadLineLimit
    }

    /// Sent messages sit on the trailing side on macOS. On iOS every row starts at the leading edge, so rows stay
    /// aligned in the narrow columns of a phone, a folded iPhone Duo, or an iPad window.
    private var alignsTrailing: Bool {
        #if os(macOS)
        message.sentByMe
        #else
        false
        #endif
    }

    var body: some View {
        VStack(alignment: alignsTrailing ? .trailing : .leading, spacing: 4) {
            Text(message.topic)
                .font(.subheadline)
                .fontWeight(.medium)
                .lineLimit(1)
                .truncationMode(.middle)

            Text(message.cachedPayloadPreview)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(payloadLineLimit)
                .multilineTextAlignment(alignsTrailing ? .trailing : .leading)

            // The full line at its natural width when it fits; otherwise without the size, then truncated. A
            // fixed-size line wider than the row would widen the row past the list and clip it at both edges.
            ViewThatFits(in: .horizontal) {
                metadataLine(includesSize: true)
                    .fixedSize()
                metadataLine(includesSize: false)
                    .fixedSize()
                metadataLine(includesSize: false)
                    .lineLimit(1)
            }
            .font(.system(.caption2, design: .monospaced))
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: alignsTrailing ? .trailing : .leading)
        .padding(.vertical, 4)
        .listRowBackground(message.sentByMe ? color.opacity(0.06) : nil)
        .listRowSeparator(message.sentByMe ? .hidden : .automatic)
    }

    private func metadataLine(includesSize: Bool) -> some View {
        HStack(spacing: 0) {
            if message.sentByMe {
                Image(systemName: "paperplane.fill")
                    .font(.caption2)
                Text(" \u{00B7} ")
                Text(message.qos.shortName)
                if message.retained {
                    Text(" \u{00B7} Retained")
                }
                if includesSize {
                    Text(" \u{00B7} \(message.formattedSize)")
                }
                Text(" \u{00B7} \(message.formattedTime)")
            } else {
                Text(message.formattedTime)
                if includesSize {
                    Text(" \u{00B7} \(message.formattedSize)")
                }
                if message.retained {
                    Text(" \u{00B7} Retained")
                }
                Text(" \u{00B7} ")
                Text(message.qos.shortName)
            }
        }
    }
}
