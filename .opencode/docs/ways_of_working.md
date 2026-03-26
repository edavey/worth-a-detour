# Coding agents: ways of working

This document provides project-level instructions and context for coding agents, ensuring adherence to company development standards and practices.

## Core Principles

- **Secure by Design**: Prioritize security at every stage. Follow OWASP Top Ten guidelines.
- **High Quality**: Deliver stable, readable, and well-tested code.
- **Transparency**: Use clear commit messages, detailed PRs, and document architectural decisions.

## Workflow Overview

Work proceeds through four phases: Requirements, Acceptance Tests, Implementation, and Review.

### 1. Requirements Phase

Requirements are documented in `.opencode/docs/working/requirements.md`.

**Process:**
1. User drafts or updates requirements and commits them
2. User explicitly asks the agent to analyse requirements (e.g., "please analyse requirements")
3. Agent follows the process in `.opencode/docs/analysing_requirements.md`:
   - Checks for omissions, ambiguities, contradictions, and security concerns
   - Asks ONE clarifying question at a time with specific options
   - Waits for user response before proceeding
4. Agent proposes changes to `requirements.md` (leaving them **unstaged**)
5. User reviews proposed changes and commits when satisfied
6. Cycle repeats until requirements are complete and clear

### 2. Acceptance Test Phase

Acceptance tests are written in Cucumber (Gherkin syntax) and live in `features/`.

**Process:**
1. User writes Gherkin scenarios in `.feature` files based on the agreed requirements
2. Agent implements step definitions in `features/step_definitions/`
3. Agent may propose additional scenarios if gaps are identified

**Note:** As we establish conventions and preferences for our Cucumber scenarios, we may revisit who drafts the initial scenarios.

### 3. Implementation Phase

- **Planning**: Use TodoWrite tool to create a structured task list breaking down complex work into small, testable increments.
- **Small Steps**: Work in very small increments. Each increment should:
  - Be independently testable
  - Result in a green test suite
  - Be suitable for an atomic commit
  - Take no more than a few minutes to complete
- **TDD (Test-Driven Development)**:
  - Develop code and tests concurrently
  - Aim for full test coverage
  - Ensure the test suite passes before every commit
- **Test Strategy**:
  - **Cucumber**: Acceptance/feature tests (user-facing behaviour)
  - **RSpec**: Unit and integration tests (implementation details)

### 4. Review Phase

- Agent creates a Pull Request when the task is complete
- User reviews the full changeset via PR
- Standard code review practices apply (see Code Review section below)

## Branching

- Always create a new branch for each task.
- Naming convention: `[ticket-number]/[short-description]` or `[type]/[ticket-number]-[short-description]` (e.g., `123/add-login-validation`).
- Avoid using personal names in branch identifiers.

## Commit Process

### For Implementation (Code Changes)

The agent commits autonomously to the feature branch:

1. Agent implements changes and writes/updates tests
2. Agent runs the test suite to verify all tests pass. Lint with rubocop.
3. Agent commits with an atomic, well-described commit message
4. Cycle repeats for each small increment
5. User reviews the complete changeset via Pull Request

### For Requirements Changes

Requirements changes follow a different process to ensure user ownership:

1. Agent proposes changes but leaves them **unstaged**
2. User reviews the proposed changes
3. User stages and commits when satisfied

## Version Control (Git)

- **Atomic Commits**: Make small, focused, and self-contained commits.
- **Commit Messages**:
  - Use the imperative mood (e.g., "Add validation" not "Added validation").
  - Explain _what_, _why_, and _how_.
  - Reference ticket numbers if available.
- **History Management**:
  - Regularly rebase on the main development branch.
  - Tidy up commit history (e.g., via interactive rebase) before requesting a code review.
  - Prevent accidental commitment of sensitive data (API keys, credentials).

## Documentation

- **ADRs**: Document significant architectural decisions using Architectural Decision Records (ADRs).

---

## Code Style

### Line Length

While not enforced by RuboCop, prefer the following:

- **Multi-line blocks**: Wrap by column 85
- **Single-line expressions**: Allow up to column 100

The goal is readability - wrap early enough to avoid horizontal scrolling
while avoiding unnecessary line breaks that hurt clarity.

When staging changes, always consider whether formatting adjustments belong
in the current commit or should be applied to earlier commits via interactive
rebase to maintain atomic, self-contained commits.

---

## Agent-Specific Instructions

When working in this repository, you **must**:

1. **Research First**: Always analyze existing tests and code style before implementing changes.
2. **Test Everything**: Do not consider a task complete until you have added or updated tests that verify the change and ensure no regressions.
3. **Lint Source Files**: After creating or modifying code e.g. Ruby, JS, HAML or ERB, always lint the files with the appropriate linter, using the "autocorrect" option.
4. **Commit Atomically**: Do not bundle unrelated changes. We an unanticipated changes is required always consider whether this belongs in an earlier commit, in its own commit or is logically part of the current commit.
5. **Rebase Frequently**: Before proposing a change, ensure your branch is rebased on the latest `main`.
6. **Detailed Explanations**: When explaining your work, focus on the "why" and "how" behind your technical decisions.
7. **Security Audit**: Proactively check for OWASP Top Ten vulnerabilities in any code you write or modify.
8. **No Secrets**: Never output or commit anything that looks like a secret or credential.
9. **Requirements Discipline**: When proposing changes to `.opencode/working/requirements.md`, always leave them unstaged for user review.
10. **Progress journal**: When compacting, ending a session or at other important intervals and milestones, append a journal entry to the file at `./opencode/working/progress.md`. This should summarise our progress and status on the current task and the overall mission. Use this to "remember" where we are
11. **Refine ways of working**: As we identify improvements to our ways of working, record these in our progress journal. From time to time suggest edits to the `./.opencode/instructions.md`, ./.opencode/docs/ways_of_working.md` or other documentation files.
12. **Record transcript**: Record each exchange (something I say, something you say) in the transcript (see instructions.md)
