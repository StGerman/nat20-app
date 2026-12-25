# AGENTS.md

Read `CLAUDE.md`, `docs/brief.md` and `docs/quality-gates.md` for shared project rules, the Swift client boundary and the required checks. This file adds Codex-specific review guidance.

## Code Review Rules

- Flag client/server wire incompatibilities, stale or duplicated events, incorrect turn/seat ownership, invalid reconnect/resume transitions and state loss. The client must not resolve engine rules.
- Flag async tasks that outlive a session, unsafe actor isolation, UI state races, unhandled failures, broken navigation or accessibility that prevents a player from completing an interaction.
- Flag leakage of auth tokens, player transcripts, hidden information or sensitive data in logs, telemetry or persisted state.
- Flag missing regression coverage for changed user behavior, hand-edited generated wire types, and CI or review-gate bypasses. Evaluate concrete defects rather than subjective visual preferences.
