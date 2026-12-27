---
id: TASK-1250
title: 'Tests: no unit test sends a request to Microsoft''s services'
status: To Do
assignee:
  - '@coverage-agent'
created_date: '2026-12-27T02:13:00Z'
labels:
  - tests
dependencies: []
priority: medium
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
During the full ost-desktop and teams-cli unit test run on main, 5 connections go to amer.ng.msg.teams.microsoft.com (seen independently by two cloud runs, whose proxy refused them, 2026-12-27). On CI and the build boxes they would really go out (without a token, but still). A test's requests go to its own local server only on the thread that set it up (token_hosts::test_route is per thread), so a request made on another thread, or by a test with no server, goes to the real host.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The tests that sent them are found (named here) and send nothing outside the machine: answered by a test server, or no request made
- [ ] #2 A unit test that asks for any host without a test server fails, naming the test and the host, before anything is resolved or sent; a red drill shows it
- [ ] #3 If app code turned out to send where it shouldn't, that is fixed or has its own task
<!-- AC:END -->
