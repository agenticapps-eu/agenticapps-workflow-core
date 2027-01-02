## ADDED Requirements

### Requirement: A request to the user shows in the state

The workflow skill SHALL tell an agent whose work waits for an answer or an action of
the user not to end the turn with prose alone:

- A session SHALL ask with the question tool of its host, or through the channel that
  whoever dispatched it named for questions.
- A bot SHALL keep its item on "needs you" as long as a request is open.
- Where neither exists or the tool fails, as in an unattended run, the request SHALL
  be the last paragraph of the final answer, and the run SHALL NOT report itself as
  done where it can report a state.

A session SHALL first finish the work that does not depend on the answer, and SHALL
record the question where the repository keeps such a record. A closing offer or the
report of an open PR is not a request. The skill SHALL state this in one place and
SHALL name no host.

#### Scenario: A session cannot go on without an answer

- **WHEN** nothing is left that can go on without the user's answer
- **THEN** the session asks with its question tool instead of ending on a paragraph

#### Scenario: Other work is ready

- **WHEN** a question is open and other work does not depend on it
- **THEN** the session records the question, continues with that work and asks when
  none is left

#### Scenario: A bot has an open request

- **WHEN** a bot asked the user for something and has no answer yet
- **THEN** its item stays on "needs you"

#### Scenario: An unattended run has no question tool

- **WHEN** a run without a question tool needs an answer
- **THEN** its final answer ends with the request
- **AND** it reports itself as blocked, not as done, where it can report a state

#### Scenario: Nothing is needed

- **WHEN** the work is finished and only an offer or an open PR remains
- **THEN** the session reports it and asks nothing
