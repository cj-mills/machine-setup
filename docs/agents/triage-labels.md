# Triage Labels

The skills speak in terms of five canonical triage roles. This file maps those roles to the actual label strings used in this repo's issue tracker.

| Label in mattpocock/skills | Label in our tracker | Meaning                                  |
| -------------------------- | -------------------- | ---------------------------------------- |
| `needs-triage`             | `needs-triage`       | Maintainer needs to evaluate this issue  |
| `needs-info`               | `needs-info`         | Waiting on reporter for more information |
| `ready-for-agent`          | `ready-for-agent`    | Fully specified, ready for an AFK agent  |
| `ready-for-human`          | `ready-for-human`    | Requires human implementation            |
| `wontfix`                  | `wontfix`            | Will not be actioned                     |

When a skill mentions a role (e.g. "apply the AFK-ready triage label"), use the corresponding label string from this table.

Edit the "Label in our tracker" column to match whatever vocabulary you actually use.

## The next session

Every open issue carries exactly one label that names its next session. Label each issue you file, or relabel one you've just moved on, with the row that matches what happens next:

| Label | The issue is | Open the session with |
| ----- | ------------ | --------------------- |
| `needs-triage` | raw incoming: a bug report or request nobody has evaluated | `/triage` |
| `needs-info` | waiting on the reporter | nothing until they answer |
| `decision:grilling` | a decision ticket outside a map, settled in conversation with the user | `/grill-with-docs` |
| `decision:research` | a decision ticket outside a map, waiting on facts from outside the repo | `/research` |
| `decision:prototype` | a decision ticket outside a map, settled by reacting to a rough artifact | `/prototype` |
| `ready-for-agent` | build work, fully specified | `/implement`, or `/implement-spec` for a spec already split into tickets |
| `ready-for-human` | build work only the user can do | the user does it |
| `wayfinder:*` | a ticket on an open wayfinder map | `/wayfinder` |

An issue filed from a resolved decision, or by `/to-tickets`, is already triaged: it gets a `decision:*` or `ready-for-*` label, never `needs-triage`. A decision ticket carries no triage label; what it spawns does.
