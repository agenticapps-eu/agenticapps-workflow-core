# decision-records

## ADDED Requirements

### Requirement: A plan is the tasks file of its change

The workflow skill SHALL say that a plan written by a bound skill, such as
`writing-plans`, is the change's `openspec/changes/<id>/tasks.md` and not a file in that
skill's own default directory. This overrides the bound skill's default. A repository
SHALL NOT gain a `docs/superpowers/plans/` through the workflow.

#### Scenario: writing-plans finishes a plan

- **WHEN** `writing-plans` has a finished plan and would save it to
  `docs/superpowers/plans/`
- **THEN** the plan is written to `openspec/changes/<id>/tasks.md`
- **AND** `docs/superpowers/plans/` is not created
