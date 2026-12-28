// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtTest
import com.ost.desktop
import "../qml" as Ost

// Camera's flyout while your avatar is your video: "Turn off Avatars" is one
// step of the backend's (TASK-1367). As two (your video off, then your
// camera as the camera) the second still saw the video on and started your
// real camera. Offscreen (tools/ci/qml-tests.sh).
Item {
    id: top
    width: 500; height: 500
    Ost.Theme { id: theme }
    CallBackend {
        id: callBackend
        mockReturns: ({ videoDevices: JSON.stringify({ devices: [{ path: "/dev/video-yours", name: "Yours" }], current: "/dev/video-yours" }), videoBackgrounds: "[]", videoUploads: "[]", videoBackgroundPolicy: "{}", videoTenantBackgrounds: "{}", videoFilters: "{}" })
    }
    SettingsBackend { id: settingsBackend; mockReturns: ({ setting: key => key === "avatarLastUsed" ? JSON.stringify({ filterId: "a1" }) : "" }) }
    QtObject {
        id: avatarHost
        property var app: ({ url: "https://avatars.invalid/" })
        property bool listed: true
        property var avatars: [{ id: "a1", name: "One" }]
        property var backgrounds: []
        signal itemsChanged()
        function select(id, background) { }
    }
    Ost.VideoEffectsState { id: videoEffects }
    Component { id: flyout; Ost.VideoFlyout { cameraOn: true } }
    SignalSpy { id: turnedOn; signalName: "turnOnVideo" }

    TestCase {
        name: "TurnOffAvatars"
        when: windowShown

        function button(item, name) {
            if (item.Accessible.name === name && item.visible) return item
            for (let i = 0; i < item.children.length; ++i) {
                const found = button(item.children[i], name)
                if (found) return found
            }
            return null
        }

        function test_one_step_and_nothing_starts_your_camera() {
            videoEffects.setAvatarCamera(true)
            const f = createTemporaryObject(flyout, top)
            turnedOn.target = f
            f.open()
            tryCompare(f, "opened", true)
            verify(f.avatarOn)
            const off = button(f.contentItem, "Turn off Avatars")
            verify(off)
            waitForRendering(off)
            callBackend.mockCalls = []
            mouseClick(off)
            compare(callBackend.mockCalls.map(c => c[0]).filter(n => /camera|avatar/i.test(n)), ["turnOffAvatar"])
            verify(!videoEffects.avatarCamera)
            tryCompare(f, "opened", false)
            compare(turnedOn.count, 0)
        }
    }
}
