# AGENT INSTRUCTIONS

This repository contains [my](https://github.com/guhcampos) dotfiles, used to provision all my
workstations for sofware development and daily usage.

## RULES

### 1. README **is** the spec

The [`README.md`](./README.md) file **is** the source of truth for this reporitory. Use it as the
specification of how features should work, and raise questions to the user if you find
inconsistencies.

**Never** make changes to `README.md` - you may **suggest** changes, but not edit it directly.

### 2. Makefile **is** the interface

All user interaction happens through `make`

### 3. Zero Private Information

This is **public** repository: *best-practices* regarding **public** repositories apply:

- **Never** add secrets, credentials and otherwise sensitive information to this repository.
- **Never** add Personally Identifiable Information (PII) to this repository.
- **Never** reference real project or employer names: we use codenames as described on [`README.md`](./README.md).

### 3. Humans First

This is a **human** owned repository: _some_ limitations to agent behavior apply:

- **Do not** be proactive: this repository is highly personal and opinionated, **all** changes
  **must** be approved by the user.
- **Never** make changes to `AGENTS.md` or `README.md`.
- You may **suggest** additions or changes to agent skills, but never do them yourself.


## WHEN MAKING CHANGES

- **Always** suggest changes to documentation when your changes invalidate existing docs.
- **Always** strive for simplicity: is not an application repository, if a feature becomes
  unreasonably complex, it does not belong here.
