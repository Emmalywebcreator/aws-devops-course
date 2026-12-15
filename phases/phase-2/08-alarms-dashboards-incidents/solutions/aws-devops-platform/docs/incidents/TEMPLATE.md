# Incident: <one line: what users experienced>

**Date:** <YYYY-MM-DD> · **Environment:** dev · **Written by:** <you> · **Status:** resolved

## Summary
<Two or three sentences: what happened to users, for how long, why, and how it was fixed.>

## Impact
- **Who/what was affected:** <e.g. every request to /orders>
- **How bad:** <e.g. all requests failed with 503/504, or timed out>
- **Duration:** <start> to <end> (UTC) = <minutes>

## Timeline (UTC)
| Time | What happened |
|---|---|
| <hh:mm> | <the change that started it (if known)> |
| <hh:mm> | Alarm `<name>` went to ALARM; email received |
| <hh:mm> | <each thing you checked, and what it showed> |
| <hh:mm> | Fix applied: <what> |
| <hh:mm> | Alarm back to OK; users served again |

**Time to detect** (start → alarm): <min> · **Time to fix** (alarm → OK): <min>

## Root cause
<What broke, and why it broke users. Describe the system and the process, not a person: "a security group rule
could be deleted by hand with nothing to stop it or flag it", not "Sam deleted a rule".>

## What went well / what didn't
- Went well: <e.g. the alarm fired within 3 minutes>
- Didn't: <e.g. the drift check only runs daily, so it would have found this hours later>

## Actions
| Action | Why | Owner | Done? |
|---|---|---|---|
| <e.g. ...> | <which part of the root cause it removes> | <name> | <no> |
