import SwiftUI

/// The publish form follows the size it is given, never the device: a panel too narrow for the tab list beside the
/// form lists the tabs in a menu above it, and one too short for the full form folds topic and format into one row,
/// with the editor taking what height is left and scrolling inside it.
extension PublishPanelContent {
    /// Narrowest panel that keeps the tab list beside a form whose controls still fit on their rows.
    static let tabListMinPanelWidth: CGFloat = 460

    var listsTabsInMenu: Bool {
        horizontalSizeClass == .compact || (panelWidth > 0 && panelWidth < Self.tabListMinPanelWidth)
    }

    /// The full form when its ideal height fits, else the short one. The short form is the last choice, so the
    /// panel's minimum height is the short form's and does not grow with the payload.
    var contentArea: some View {
        ViewThatFits(in: .vertical) {
            formContent(isShort: false)
            formContent(isShort: true)
        }
    }

    private func formContent(isShort: Bool) -> some View {
        VStack(alignment: .leading, spacing: isShort ? 6 : 10) {
            if isShort {
                HStack(spacing: 6) {
                    topicField
                    formatPicker(segmented: false)
                }
            } else {
                LabeledContent("Topic") { topicField }
                LabeledContent("Format") {
                    ViewThatFits(in: .horizontal) {
                        formatPicker(segmented: true)
                        formatPicker(segmented: false)
                    }
                }
            }

            // The editor sizes nothing: it takes the height the form leaves and scrolls its text inside it.
            Color.clear
                .frame(minHeight: isShort ? 44 : 100, maxHeight: .infinity)
                .overlay { payloadEditor }

            if isShort {
                HStack(spacing: 8) {
                    qosRetainRow
                    if session.connection.mqttVersion == .v5 {
                        mqtt5Button(iconOnly: true)
                    }
                }
            } else {
                qosRetainRow
                if session.connection.mqttVersion == .v5 {
                    mqtt5Button(iconOnly: false)
                }
            }
        }
        .padding(isShort ? 8 : 12)
    }

    private var topicField: some View {
        TextField("Topic", text: $topic, prompt: Text("e.g. sensors/temperature"))
            .textFieldStyle(.roundedBorder)
            .labelsHidden()
            .autocorrectionDisabled()
            #if !os(macOS)
            .textInputAutocapitalization(.never)
            #endif
    }

    @ViewBuilder
    private func formatPicker(segmented: Bool) -> some View {
        let picker = Picker("Format", selection: $payloadFormat) {
            ForEach(PublishPayloadFormat.allCases, id: \.self) { format in
                Text(format.localizedName).tag(format)
            }
        }
        .labelsHidden()
        #if os(macOS)
        if segmented {
            picker.pickerStyle(.segmented).fixedSize()
        } else {
            picker.pickerStyle(.menu).fixedSize()
        }
        #else
        picker.pickerStyle(.menu).fixedSize()
        #endif
    }

    private func mqtt5Button(iconOnly: Bool) -> some View {
        Button {
            showMqtt5Sheet = true
        } label: {
            HStack {
                if iconOnly {
                    Label("MQTT 5 Properties", systemImage: "list.bullet.rectangle")
                        .labelStyle(.iconOnly)
                } else {
                    Label("MQTT 5 Properties", systemImage: "list.bullet.rectangle")
                    Spacer()
                }
                if hasMqtt5PropertiesSet {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 6))
                        .foregroundStyle(.blue)
                }
            }
        }
        .buttonStyle(.glass)
        .controlSize(.small)
        .help("MQTT 5 Properties")
    }

    var hasMqtt5PropertiesSet: Bool {
        !mqttContentType.isEmpty || !responseTopic.isEmpty || !correlationData.isEmpty
            || !messageExpiryInterval.isEmpty || payloadFormatIndicator != .unspecified
            || !userProperties.isEmpty
    }
}
