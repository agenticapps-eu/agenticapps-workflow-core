# decision-records

## ADDED Requirements

### Requirement: A design belongs to its change

The workflow skill SHALL say that a design written by a bound skill, such as
`brainstorming`, goes into the change directory `openspec/changes/<id>/` and not into
that skill's own default directory. This overrides the bound skill's default. A
repository SHALL NOT gain a `docs/superpowers/specs/` through the workflow.

#### Scenario: brainstorming finishes a design

- **WHEN** `brainstorming` has an approved design and would save it to
  `docs/superpowers/specs/`
- **THEN** the design is written to `openspec/changes/<id>/design.md`
- **AND** `docs/superpowers/specs/` is not created
