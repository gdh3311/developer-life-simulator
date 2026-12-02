# Development setup (for new hires)

1. Install Node.js 22 or newer. (The tests use `--experimental-strip-types`.)
2. Clone the repository: `git clone git@code.nexora.test:commerce/commerce-api.git`
3. Set your author info: `git config user.name "Name"`, `git config user.email "me@nexora.dev"`
4. Run the tests: `npm test`
5. Install the pre-commit hook: `git config core.hooksPath .githooks` (runs the tests before every commit)
6. Work on a branch: `git switch -c my-change` → push → PR

Stuck? Ask in #commerce.
