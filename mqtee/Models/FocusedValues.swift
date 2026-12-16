import SwiftUI

extension FocusedValues {
    @Entry var selectedConnection: Connection?
    @Entry var activeSession: SessionStore?
    @Entry var sidebarMode: Binding<SidebarMode>?
    @Entry var connectionCommands: ConnectionCommands?
    @Entry var selectedMessage: MQTTMessage?
    @Entry var selectedTopicNode: TopicNode?
    @Entry var showPublishPanel: Binding<Bool>?
}
