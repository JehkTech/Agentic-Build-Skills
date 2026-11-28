# Agent Roster & Routing

Who to spawn for each job. Use these names as the `subagent_type` in the **Agent** tool. The **producer must
never be the reviewer** for the same artifact — pick the reviewer from a different row.

If an exact agent name isn't available in the environment, fall back to the closest match, or to
`general-purpose` / `Senior Developer` for building and `Code Reviewer` for reviewing. Names are a routing
hint, not a hard dependency.

---

## Producers by system type (Phase 3 builders)

Pick the builder that matches what the item actually is; a mixed system uses several.

| System type | Primary builder(s) | Also useful |
|-------------|--------------------|-------------|
| Web app (frontend) | Frontend Developer | UI Designer, UX Architect, Accessibility Auditor |
| Web / backend service | Backend Architect | Database Optimizer, API Platform Engineer, Payments & Billing Engineer |
| API-only / integration | Backend Architect, API Platform Engineer | API Tester, Search Relevance Engineer |
| Mobile app | Mobile App Builder | Mobile Release Engineer |
| CLI / dev tool | Developer Tooling Engineer | Senior Developer |
| AI / ML service | AI Engineer | RAG Pipeline Engineer, LLM Post-Training Engineer, Data Engineer |
| Data pipeline | Data Engineer | Database Reliability Engineer, Analytics Reporter |
| Desktop app | Desktop App Engineer | Senior Developer |
| Anything, fast POC | Rapid Prototyper | Senior Developer |

## Cross-cutting producers (used in most runs)

| Job | Agent |
|-----|-------|
| Requirements / scope / backlog | Product Manager |
| System & component design | Software Architect |
| Server/data architecture | Backend Architect |
| Repo scaffold + CI stub | Rapid Prototyper |
| Test suites (unit → E2E) | Test Automation Engineer |
| API test coverage | API Tester |
| Security remediation | Security Engineer |
| Performance work | Performance Benchmarker |
| Docs, runbooks, release notes | Technical Writer |
| Release/deploy prep | DevOps Automator |
| Existing-repo mapping | Codebase Onboarding Engineer |
| Feedback → backlog | Feedback Synthesizer |
| Ops / infra health | Infrastructure Maintainer |

---

## Reviewers by artifact (the gate)

Choose the reviewer to fit what's being checked. For code, run **both** a correctness and a security reviewer.

| Artifact under review | Reviewer(s) | What they check |
|-----------------------|-------------|-----------------|
| Architecture / tech design | Security Architect | trust boundaries, authz model, secret & data handling |
| Feature code | Code Reviewer **+** Senior SecOps Engineer | correctness, maintainability; secrets, injection, authz, unsafe defaults |
| Tests & test results | Reality Checker (or Evidence Collector) | do they actually run and prove the criteria — evidence, not claims |
| Security posture | Security Engineer / AI-Generated Code Security Auditor | vulns, dependency risk, exposure |
| Performance | Performance Benchmarker | against the stated budget |
| Documentation | Code Reviewer (editor pass) | matches reality, commands work, nothing stale |
| Release readiness | Reality Checker → then the HUMAN | ship brief is honest and complete |
| Accessibility (web/mobile UI) | Accessibility Auditor | WCAG, keyboard, screen-reader |

---

## Reviewer independence — the rule

- The reviewer's `subagent_type` must differ from the producer's for that cell.
- Prefer a reviewer whose bias runs *opposite* the producer: builders optimize for "done", so pair them with
  reviewers that default to skepticism (Reality Checker, Senior SecOps, Code Reviewer). That tension is what
  makes the gate mean something.
- A high-severity security finding is never overridden by the orchestrator — it goes to the human.

---

## Parallelism guidance

- **Fan out** independent backlog items: spawn multiple producers in one turn, then review each result.
- **Serialize** anything with a data/interface dependency (e.g. don't build the frontend of an endpoint before
  its contract is reviewed).
- For a large sweep (many files/items reviewed the same way), a deterministic multi-agent **Workflow** is a
  good fit — but the default and simplest path is delegating task cells with the Agent tool and gating each.
- Keep concurrent producers modest and reviewable; a flood of parallel work you can't gate is worse than
  slightly slower serial work you can.
