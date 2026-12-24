# Environment and execution record — <PROJECT_NAME>

Status: NOT CONFIGURED / NOT TESTED. No credentials belong in this document.

| Target | Runtime / isolation / data / commands | Actual evidence |
|---|---|---|
| Local | <actual app/backend/database, versions, clean start, test seed/reset> | NOT RUN |
| Disposable CI | <clean checkout, no-cost eligibility, isolated real stack, timeout/cleanup> | NOT CONFIGURED |
| One production target | <no-cost eligibility, declarative deployment, secret references, safe smoke> | NOT AUTHORIZED / NOT DEPLOYED |

Keep test identities/data distinct from production. Record required tools' measured
checks in tool-inventory.md. Test external providers with authorized sandboxes or
bounded contract fixtures and identify remaining coverage gaps.

Plan backup/restore and rollback for stateful applications. Destructive tests use
scratch targets. Production actions need exact captain authorization.
