---
id: TASK-1235
title: >-
  One click does one thing: the 40-odd places where an inner control's tap also
  fires the row or card around it
status: To Do
assignee: []
created_date: '2026-12-27T00:38:00Z'
labels:
  - bug
  - accessibility
  - qml
  - input
dependencies: []
priority: high
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
A click on a control that sits inside a clickable row or card runs both actions when the inner TapHandler keeps the default gesture policy (TapHandler.DragThreshold). TASK-1217's check (tools/lint/qml_nested_taps.py) found 123 such places in 28 files; its baseline keeps new ones out, this task fixes the ones that do harm. The usual fix is gesturePolicy: TapHandler.ReleaseWithinBounds on the inner handler.

The places, worst first (desktop/qml, lines at 07b85002e):

1. A bot gets a reply or a link opens that nobody asked for: Conversation 5060, PostBody 116 (closing the card's response bar runs the hero card's tap); AdaptiveCard 668 (a column's action also runs the column set's).
2. The wrong place opens, a selection or a colour is lost: ActivityView 520 (Call or Chat also opens the entry); OneDriveView 1141 (a row's select circle clears the other selections); SettingsView 4050 (a swatch also picks the colour under the bar).
3. A file, folder or filter opens with the menu: SearchView 1513, ChannelFiles 212, FileActions 2223, OneDriveView 805.
4. A selection or the order is lost: OneDriveView 1221, 1227, 1229, 2109 (a row's tools reset the selection); ChatList 2734, 3357, 3465 (the reorder buttons open the chat or channel, or fold the team).
5. Two right-click menus at once: ChannelPosts 1096, 1472, 1807, 1843; PostThread 894, 1183, 1237, 1271; DiscoverView 687.
6. By touch only (a hover guard covers the mouse): CallsView 826, 852; EffectTile 125, 157; ChatList 3785, 3800.
7. A small extra action, or a fragile guard: OneDriveView 1172, 2040, 2052; SettingsView 6272; MeetingPeoplePicker 117; UrlPreviewCard 95, 104; ChannelPosts 1022, 1031, 1422, 1430; TitleBar 2060.

To judge, each with its reason:

8. The same value set twice: ChannelNotifyDialog 201, 202, 207, 208, 209; AiInterpreterModeDialog 130, 132.
9. Kept apart by code or geometry today: ActivityView 478; ChatDetailsPane 360; PersonalPeopleView 106; ChatList 2262, 2893, 3372, 3516, 3645; MenuPopup 814; WhoReacted 139; PreJoin 2071, 2100; the other ChannelPosts places.
10. The outer handler only moves the focus or starts a timer: ComposeBox (11 places); CallsDialPane 190; ShareFileDialog 256; the other ChatList places.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Every place of groups 1 to 7 does one thing on one click (and one tap): the inner control's own action, never the row's or card's too; the touch-only ones of group 6 by touch as well
- [ ] #2 Each of these places has a test that clicks the inner control and checks that the outer action didn't run, and that the outer one still runs beside it; each red without its fix
- [ ] #3 tools/lint/qml-nested-taps-baseline.json shrinks by exactly the places fixed, and by nothing else
- [ ] #4 Groups 8 to 10 are judged place by place: fixed, or listed here (or marked '// nested-tap: <why>' at the place) with the reason why both handlers may act
<!-- AC:END -->
