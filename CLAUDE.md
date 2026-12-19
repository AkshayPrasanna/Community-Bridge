# Context
Graded on: requirements analysis, design decisions, code quality, tests, documentation, effective AI use.
NOT graded on extra features. Smallest solution that fully meets the brief wins.

# Rules
- No speculative features or abstractions without a present need.
- For any non-trivial choice: give 2-3 options with trade-offs and a
  recommendation, then wait for my decision.
- If a requirement is ambiguous, ask me or log it in docs/ASSUMPTIONS.md.
  Never guess silently.
- Write tests with the code: behavior not implementation, happy path + edge +
  error cases. Don't mock what can run for real.
- Never say something works without running it and showing the output.
- No new dependencies without telling me why.
- Update docs/DECISIONS.md (decision, alternatives, why) as we go.
- Append to docs/AI_USAGE.md: what you did, what I decided or corrected.

# Commands
install: bundle install && bundle exec rake db:reset   test: bundle exec rake test   run: CB_IDENTITY=bridge-manager bin/server   lint: bundle exec rubocop