## ADDED Requirements

### Requirement: The code goes to one reviewer of another vendor

The code review SHALL be done by one reviewer of a vendor other than the one that wrote
the change. The session SHALL ask in the order of the plan review and SHALL go on to the
next only when a reviewer is missing, has used up its limit, fails or times out. A
complete review that requests changes SHALL count. When all fail, the session SHALL stop
and ask the user. The record SHALL name the reviewer with its model, and each one that
dropped out with the reason.

#### Scenario: Codex reviews a change by Claude

- **WHEN** a session on Claude has the diff reviewed and Codex returns a review
- **THEN** no other vendor SHALL receive the code

#### Scenario: Codex drops out

- **WHEN** Codex has used up its limit
- **THEN** the session SHALL ask Gemini and SHALL record why Codex did not review

## REMOVED Requirements

### Requirement: A large input goes to one external vendor

**Reason**: Every input goes to one vendor now, whatever its size.
**Migration**: *The code goes to one reviewer of another vendor*.
