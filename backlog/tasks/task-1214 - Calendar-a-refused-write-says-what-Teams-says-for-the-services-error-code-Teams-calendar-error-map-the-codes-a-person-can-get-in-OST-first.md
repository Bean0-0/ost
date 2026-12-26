---
id: TASK-1214
title: >-
  Calendar: a refused write says what Teams says for the service's error code
  (Teams' calendar error map), the codes a person can get in OST first
status: To Do
assignee: []
created_date: '2026-12-26T12:59:00Z'
updated_date: '2026-12-26T13:00:00Z'
labels:
  - calendar
  - reliability
dependencies: []
priority: medium
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
TASK-1174 shows Teams' sentence for the write that failed, and Teams' overload sentence for ApplicationThrottled. Teams 26334 (bundle, services-io-calendar) maps about 30 more error codes from the service's answer (errorCode) to their own sentences before it falls back to the action's: among them CalendarEventEndDateIsEarlierThanStartDate / ErrorCalendarEndDateIsEarlierThanStartDate ("Start time can't be after end time."), ErrorCalendarIsCancelledFor* ("This event has been canceled."), CalendarEventNotFound / ErrorItemNotFound ("This meeting is no longer available, or you don't have permission to view it."), ErrorQuotaExceeded / QuotaExceeded ("Due to limited storage, this meeting could not be updated. Contact your IT admin to resolve this.", titled "Limited storage"), ErrorCalendarIsOrganizerFor* ("This event is already in your calendar."), ErrorInvalidRecipients, ErrorNonExistentMailbox, ErrorTimeZone, ErrorOccurrenceCrossingBoundary, ErrorCalendarIsNotOrganizer, ErrorInSchedulingServiceOutdatedEvent ("This event has been changed. Refresh your calendar to get the latest."), InvalidExchangeId / InvalidICalUid, ErrorOccurrenceTimeSpanTooBig. ApplicationThrottled, ErrorQuotaExceeded and QuotaExceeded also get a modal title. First: which of them a person can really get through OST's writes (end before start, cancelled, not found, quota), from a live answer or the bundle.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The codes a person can get through OST's writes are listed with how each was found (a live answer or the code path), end before start, cancelled, not found and quota first
- [ ] #2 Each listed code shows Teams' sentence for it by its calendar id, the action's sentence staying the fallback; ApplicationThrottled and the quota codes with Teams' title where Teams shows one
- [ ] #3 A test per listed code with the answer's shape as the service sends it (the middle tier's errorCode, Graph's and Outlook's error.code)
<!-- AC:END -->
