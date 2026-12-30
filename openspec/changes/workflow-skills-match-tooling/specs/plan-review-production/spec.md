# plan-review-production

## ADDED Requirements

### Requirement: The review skill leaves the record to the producer

The `openspec-change-review` skill SHALL have the agent run `run-plan-review.sh` with
the implementing host named, and SHALL NOT have it build the prompt, call a vendor CLI
or write `REVIEWS.md` by hand. It SHALL NOT pin a model name.

After the run the agent SHALL add a resolution for every HIGH and MEDIUM finding, and for
every finding the reviewer gave no severity: what changed, or why nothing does. The
skill SHALL say that this text goes above the trailer and that the trailer is never
edited. It SHALL say that the text holds no verdict line, no `## Reviewer:` heading and
no unclosed code fence, because the gate reads it as part of the last review.

#### Scenario: An agent reviews a change by the skill

- **WHEN** an agent follows the skill and a reviewer returns a complete review
- **THEN** `REVIEWS.md` is the producer's file with its trailer as the last content
- **AND** the resolution stands above that trailer
- **AND** the gate counts the reviewer while the reviewed artifacts are unchanged

#### Scenario: A finding leads to a repair of the spec delta

- **WHEN** the agent changes a reviewed artifact because of a finding
- **THEN** the trailer stays as the producer wrote it
- **AND** the gate notes that the artifacts changed since the review, and does not block

#### Scenario: Nobody returned a complete review

- **WHEN** the producer exits non-zero because every reviewer dropped out
- **THEN** the agent stops and asks the user, and writes no `REVIEWS.md` itself
