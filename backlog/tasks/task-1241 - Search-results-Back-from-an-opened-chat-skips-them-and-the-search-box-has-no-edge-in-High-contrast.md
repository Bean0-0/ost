---
id: TASK-1241
title: >-
  Search results: Back from an opened chat skips them, and the search box has no
  edge in High contrast
status: To Do
assignee: []
created_date: '2026-12-27T01:42:00Z'
labels:
  - search
  - parity
  - a11y
dependencies: []
priority: low
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Two faults read in main's code (70a4378c9) while TASK-0945 was reviewed. Neither has been looked at in the running app or beside Teams yet.

- Back's list: opening a chat from a search result first switches to Chat and then selects the chat (Main.qml, the results page's onOpenChat and onOpenChannel). The switch alone records the chat that was open before as a place of its own (navRecord). So Back from the opened chat goes to that old chat, and only a second Back to the results. Other places in Main.qml that switch to Chat and then select a chat (the search suggestions, Calendar, Activity) have the same two steps.
- High contrast: the title bar and its search box are both black, and the box has a border only while the keyboard is in it (TitleBar.qml, the search box's border.color). At rest nothing shows where the box is.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Back from a chat opened from a search result returns to the results, and one Back is enough from the other places that open a chat; a test covers it
- [ ] #2 In High contrast the search box's edge at rest looks as Teams' does (Teams read first)
<!-- AC:END -->
