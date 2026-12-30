# Design: skill-test-run-limits

## D1. A section of its own, not a line in Coding Discipline

*Coding Discipline* is reproduced verbatim from `spec/11-coding-discipline.md`,
and a changed or added sentence there makes the skill non-conformant. The rule
therefore stands after *Gates*. Putting it into section 11 was the alternative; it
would change the spec for every host to say something only the skill needs.

## D2. "The end" is step 5

Code review (step 4) comes before verification (step 5), and its fixes change the
code. A full run before the review would have to be repeated after it. Tiny and
small work has no step 5 of its own; there the end is
`verification-before-completion`, which both routes already name. A change that no
test can notice needs no run.

## D3. What the rule does not lift

- RED and GREEN each need a run that is seen to fail and to pass.
- A gate keeps the run its skill asks for. `finishing-a-development-branch` runs the
  full suite again and does not accept an earlier run of the session. Letting the run
  of step 5 count there would save one run, but it would change a gate, and that is
  not this change's to decide.
- Rule 4 asks for a measurement before and after performance work. "Benchmark only
  for performance work" leaves both in place.
- A gate, a git hook and CI run what they run.

## D4. No automated test

The rule governs how a session works, and nothing in a repository shows whether it
was followed. A test that greps the skill for its own words would only repeat them.
Checked by hand instead: the section 11 block is still verbatim, and the new text
names no host.
