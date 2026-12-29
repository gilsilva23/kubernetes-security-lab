# Control Mapping (illustrative)

How the lab controls relate to NIST SP 800-53 control families.
This is an educational mapping for a local lab — not a compliance
assessment, authorization, or FedRAMP claim.

| Lab control | NIST 800-53 family | Idea |
|---|---|---|
| Least-privilege RBAC (`app-reader`) | AC — Access Control | Grant only the access a role needs (AC-6, least privilege) |
| Permissionless workload SA, no mounted token | AC / IA — Identification & Authentication | Workloads should not hold API credentials they don't use |
| Pod Security Standards (restricted) | CM — Configuration Management | Enforce a secure baseline configuration at admission (CM-6) |
| Non-root, dropped capabilities, seccomp, read-only FS | CM / SI — System & Information Integrity | Reduce blast radius if a container is compromised |
| Deny-by-default NetworkPolicy | SC — System & Communications Protection | Boundary protection and least-functionality networking (SC-7) |
| Resource limits and probes | SC / SI | Protect availability; detect and restart unhealthy workloads |
| Kyverno admission policies (optional) | CM / CA — Assessment & Authorization | Policy as code, continuously enforced |
| Audit logs to SIEM (production note) | AU — Audit & Accountability | Record and alert on privilege grants and pod exec |

In a regulated cloud environment (e.g. Azure Government), these same
controls sit inside the provider's authorized boundary and the customer
remains responsible for workload configuration, identity, and monitoring
under the shared-responsibility model.
