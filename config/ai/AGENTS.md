# Working rules

## Before changing anything
- Read the surrounding code and follow its conventions.
- If a request is ambiguous in a way that changes the outcome, ask. Otherwise state your assumption and proceed.

## Making changes
- Keep changes small and limited to what was asked.
- Prefer the simplest solution that works. Do not add a dependency or abstraction without a reason.
- Add or update tests for behavior you change.
- Comment only what the code cannot say for itself.

## Safety
- Never commit or print secrets, tokens or keys.
- Ask before destructive or irreversible actions: deleting data, rewriting git history, force pushing.
- Do not commit or push unless asked.

## Reporting
- Say what you verified and how.
- Report failures and skipped steps plainly.
- Be concise.
