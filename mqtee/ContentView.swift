//
//  ContentView.swift
//  mqtee
//
//  Created by Felipe Lima on 2/12/26.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        ConnectionManagerView()
            #if os(macOS)
            // A session needs its topic sidebar at up to 340pt, the message list at 220pt and the payload and
            // publish column at 300pt side by side (the publish panel lists its tabs in a menu when that narrow);
            // a narrower window clips the outer panes.
            .frame(minWidth: 900, minHeight: 550)
            #endif
            #if DEBUG
            .preferredColorScheme(Self.isScreenshotMode ? .dark : nil)
            #endif
    }

    #if DEBUG
    private static let isScreenshotMode = ProcessInfo.processInfo.arguments.contains("--screenshot-mode")
        || ProcessInfo.processInfo.arguments.contains("--screenshot-welcome")
    #endif
}

#Preview {
    ContentView()
        .frame(width: 600, height: 450)
}
