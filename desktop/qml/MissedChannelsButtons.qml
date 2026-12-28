// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import com.ost.desktop

// Under your post that some of its channels didn't get (MissedChannels):
// "Retry post in 2 channels", only while a retry may help, and "Cancel post
// in 2 channels", which takes the words away and asks the service nothing;
// after an edit "Retry for ..." and "Cancel for ...". As Teams 26334's code
// has them, not seen in Teams: transparent buttons with an icon in the
// post's row of actions (TASK-1335).
Item {
    id: root
    /// The window's theme, typed: read it as root.th.<token> (TASK-0666).
    readonly property Theme th: theme
    /// MessageHost.missedChannels(post): null when there's nothing to say.
    property var missed: null
    /// Where the buttons start.
    property real inset: 0
    readonly property int count: missed ? missed.channels.length : 0
    visible: !!missed
    height: visible ? buttons.height + 8 : 0

    component MissedButton: Rectangle {
        id: button
        required property string icon
        required property string label
        signal clicked()
        implicitWidth: words.x + words.implicitWidth + 12; implicitHeight: 32
        width: implicitWidth; height: implicitHeight
        radius: 4
        color: hover.hovered ? root.th.hover : "transparent"
        border.width: activeFocus ? 2 : 0; border.color: root.th.text
        FluentIcon { x: 8; anchors.verticalCenter: parent.verticalCenter; name: button.icon; size: 20; color: root.th.onFill(button, root.th.text) }
        Text {
            id: words
            x: 34; anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: button.label
            font.family: root.th.font; font.pixelSize: 14; font.weight: Font.DemiBold
            color: root.th.onFill(button, root.th.text)
        }
        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: button.clicked() }
        activeFocusOnTab: true
        Keys.onReturnPressed: button.clicked()
        Keys.onSpacePressed: button.clicked()
        Accessible.role: Accessible.Button
        Accessible.name: button.label
        Accessible.onPressAction: button.clicked()
    }

    Flow {
        id: buttons
        x: root.inset; width: root.width - x - 12
        spacing: 8
        MissedButton {
            visible: !!root.missed && root.missed.can_retry
            icon: "arrow-clockwise-20"
            label: !root.missed ? "" : root.missed.edit ? qsTr("Retry for %n channels", "channels:k5oh315jc_mf", root.count) : qsTr("Retry post in %n channels", "channels:kbc1dry0v_mf", root.count)
            onClicked: Backends.chat.retryMissedChannels(root.missed.id)
        }
        MissedButton {
            icon: "dismiss-20"
            label: !root.missed ? "" : root.missed.edit ? qsTr("Cancel for %n channels", "channels:kca1esh8y_mf", root.count) : qsTr("Cancel post in %n channels", "channels:klonlunx_mf", root.count)
            onClicked: Backends.chat.dismissMissedChannels(root.missed.id)
        }
    }
}
