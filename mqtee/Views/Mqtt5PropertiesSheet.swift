import SwiftUI

/// Edits the publish tab's MQTT 5 properties on a draft: Apply writes them back, Cancel discards the edits.
struct Mqtt5PropertiesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var mqttContentType: String
    @Binding var responseTopic: String
    @Binding var correlationData: String
    @Binding var messageExpiryInterval: String
    @Binding var payloadFormatIndicator: PayloadFormatIndicatorOption
    @Binding var userProperties: [MQTTUserProperty]

    @State private var draftContentType: String
    @State private var draftResponseTopic: String
    @State private var draftCorrelationData: String
    @State private var draftExpiryInterval: String
    @State private var draftFormatIndicator: PayloadFormatIndicatorOption
    @State private var draftUserProperties: [MQTTUserProperty]

    init(
        mqttContentType: Binding<String>,
        responseTopic: Binding<String>,
        correlationData: Binding<String>,
        messageExpiryInterval: Binding<String>,
        payloadFormatIndicator: Binding<PayloadFormatIndicatorOption>,
        userProperties: Binding<[MQTTUserProperty]>
    ) {
        _mqttContentType = mqttContentType
        _responseTopic = responseTopic
        _correlationData = correlationData
        _messageExpiryInterval = messageExpiryInterval
        _payloadFormatIndicator = payloadFormatIndicator
        _userProperties = userProperties
        _draftContentType = State(initialValue: mqttContentType.wrappedValue)
        _draftResponseTopic = State(initialValue: responseTopic.wrappedValue)
        _draftCorrelationData = State(initialValue: correlationData.wrappedValue)
        _draftExpiryInterval = State(initialValue: messageExpiryInterval.wrappedValue)
        _draftFormatIndicator = State(initialValue: payloadFormatIndicator.wrappedValue)
        _draftUserProperties = State(initialValue: userProperties.wrappedValue)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("MQTT 5 Properties")
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            Form {
                Section("Publish Properties") {
                    TextField("Content Type", text: $draftContentType, prompt: Text("e.g. application/json"))
                        .autocorrectionDisabled()
                        #if !os(macOS)
                        .textInputAutocapitalization(.never)
                        #endif

                    TextField("Response Topic", text: $draftResponseTopic, prompt: Text("e.g. reply/topic"))
                        .autocorrectionDisabled()
                        #if !os(macOS)
                        .textInputAutocapitalization(.never)
                        #endif

                    TextField("Correlation Data", text: $draftCorrelationData, prompt: Text("Hex, e.g. DE AD BE EF"))
                        .autocorrectionDisabled()
                        #if !os(macOS)
                        .textInputAutocapitalization(.never)
                        #endif

                    TextField("Message Expiry Interval", text: $draftExpiryInterval, prompt: Text("Seconds"))
                        #if !os(macOS)
                        .keyboardType(.numberPad)
                        #endif

                    Picker("Payload Format Indicator", selection: $draftFormatIndicator) {
                        ForEach(PayloadFormatIndicatorOption.allCases, id: \.self) { option in
                            Text(option.localizedName).tag(option)
                        }
                    }
                }

                Section {
                    ForEach(Array(draftUserProperties.enumerated()), id: \.offset) { index, _ in
                        HStack(spacing: 4) {
                            TextField("Key", text: $draftUserProperties[index].key)
                                .autocorrectionDisabled()
                                #if !os(macOS)
                                .textInputAutocapitalization(.never)
                                #endif
                            TextField("Value", text: $draftUserProperties[index].value)
                                .autocorrectionDisabled()
                                #if !os(macOS)
                                .textInputAutocapitalization(.never)
                                #endif
                            Button {
                                draftUserProperties.remove(at: index)
                            } label: {
                                Label("Remove User Property", systemImage: "minus.circle")
                                    .labelStyle(.iconOnly)
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.borderless)
                        }
                    }

                    Button {
                        draftUserProperties.append(MQTTUserProperty(key: "", value: ""))
                    } label: {
                        Label("Add User Property", systemImage: "plus")
                    }
                } header: {
                    Text("User Properties")
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Apply") {
                    apply()
                    dismiss()
                }
                .buttonStyle(.glassProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        #if os(macOS)
        .frame(width: 480, height: 500)
        #endif
    }

    private func apply() {
        mqttContentType = draftContentType
        responseTopic = draftResponseTopic
        correlationData = draftCorrelationData
        messageExpiryInterval = draftExpiryInterval
        payloadFormatIndicator = draftFormatIndicator
        userProperties = draftUserProperties
    }
}

nonisolated final class XMLValidationDelegate: NSObject, XMLParserDelegate {}

final class XMLPrettifyDelegate: NSObject, XMLParserDelegate {
    var result = ""
    private var depth = 0
    private var currentCharacters = ""

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        flushCharacters()
        let indent = String(repeating: "    ", count: depth)
        var line = "\(indent)<\(elementName)"
        for (key, value) in attributes.sorted(by: { $0.key < $1.key }) {
            line += " \(key)=\"\(value)\""
        }
        line += ">"
        result += line + "\n"
        depth += 1
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName: String?) {
        let chars = currentCharacters.trimmingCharacters(in: .whitespacesAndNewlines)
        if !chars.isEmpty {
            // Inline text: remove last newline, append text + closing tag
            if result.hasSuffix("\n") {
                result.removeLast()
            }
            result += chars
            depth -= 1
            result += "</\(elementName)>\n"
        } else {
            currentCharacters = ""
            depth -= 1
            let indent = String(repeating: "    ", count: depth)
            result += "\(indent)</\(elementName)>\n"
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        currentCharacters += string
    }

    private func flushCharacters() {
        currentCharacters = ""
    }
}
