# AGENTS.md Template

This repository is intended to be used with non-interactive coding agents.

## Repository Purpose

Describe the product, service, or system in 2-4 sentences.

## Allowed Work

- Implement the scoped task described in the provided spec
- Modify files only in approved directories
- Add or update tests that directly support the task
- Run approved verification commands

## Forbidden Work

- Do not modify secrets, credentials, or environment files
- Do not change deployment or infrastructure config unless the spec explicitly requires it
- Do not introduce unrelated refactors
- Do not change public APIs unless the spec explicitly allows it
- Do not install new dependencies unless explicitly allowed below

## Editable Areas

- List directories the agent may modify
- Example: `src/`
- Example: `tests/`
- Example: `docs/`

## Protected Areas

- List directories or files the agent must not modify
- Example: `infra/`
- Example: `migrations/`
- Example: `.github/workflows/`

## Verification Commands

Agents must use the repository verification script first:

```bash
bash ./.ralph-loop/verify-project.sh
```

If needed, list secondary commands:

```bash
pnpm lint
pnpm test
pnpm build
```

## Dependency Policy

- State whether adding dependencies is allowed
- State whether lockfiles may be updated
- State whether package manager changes are allowed

## Network And Permissions Policy

- State whether network access is allowed
- State whether external downloads are allowed
- State whether database migrations are allowed
- State whether deployment commands are allowed

## Task Execution Rules

- Read the task spec before editing
- Respect owner requirements
- Prefer the smallest valid change that satisfies the spec
- Keep changes easy to verify
- Do not leave placeholders or partial work if claiming completion

## Review Standard

A task should be considered complete only if:

1. The requested behavior exists in the repository
2. Verification passes
3. The implementation matches the spec and owner requirements
4. No forbidden areas were modified
