# Automating Security Checks in Terraform Cloud Infrastructure

GitHub Actions runs Checkov against Terraform source and Conftest against a
generated Terraform plan. The demo provisions one VPC, one security group,
and one empty S3 bucket with explicit AES-256 encryption and public access blocked.

## Security checks

Open **Actions → Terraform security checks** to see the checks and download the
`security-checks` log artifact. CI also runs on pushes and pull requests to
`main`. It plans from empty local state with dummy AWS credentials and skips AWS
identity lookups. Dependency installation requires internet access.

| Test | Expected result |
| --- | --- |
| Secure configuration | Terraform validates, selected Checkov controls pass, and Conftest accepts the plan |
| Public SSH over IPv4 and IPv6 | Checkov flags SSH and Conftest reports `PUBLIC_SSH` for both CIDRs |
| Missing explicit S3 encryption and unencrypted EBS | Conftest reports `S3_ENCRYPTION` and `EBS_ENCRYPTION` |
| Encryption configured for a different bucket | Rego unit test requires a denial for the unmatched bucket |
| Public RDP, PostgreSQL or all-protocol ingress | Rego unit tests require a `PUBLIC_INGRESS` denial; VPC-scoped SSH is allowed |

The negative test changes a temporary copy and generates its own plan. The EBS
volume exists only in that test. Run the same tests locally with Terraform 1.12.2,
Python, Checkov 3.2.495 and Conftest 0.71.1 on your PATH using
`bash scripts/test-security.sh` from the repository root.

## Scope of the checks

The Checkov profile runs a deliberately small, named set of controls: EBS
encryption and four S3 public-access-block settings (`CKV_AWS_24`,
`CKV_AWS_53`-`56`). This keeps the demo output focused and deterministic. The
trade-off is that a new resource type is not scanned until its check is added, so
for a larger estate you would instead run Checkov's full ruleset and `--skip-check`
the few you have reviewed and accepted, rather than allow-listing a handful.

The Conftest/OPA policies are custom and cover three controls, each mapped to
ISO/IEC 27001:2022 for the research report: S3 and EBS encryption (Annex A.8.24),
and public network exposure (Annex A.8.20). The exposure policy flags public SSH
by name (`PUBLIC_SSH`) and any other sensitive admin or database port open to
`0.0.0.0/0` or `::/0` (`PUBLIC_INGRESS`: RDP, PostgreSQL, MySQL, MSSQL, MongoDB,
Redis, Elasticsearch, Telnet). What it does not do: it does not evaluate egress,
drift after deployment, or runtime state, and the environment is a single VPC,
security group and bucket, so the policies show method, not full coverage.

## Supply chain

Every GitHub Action is pinned to a full commit SHA with the version in a comment,
not to a mutable tag, so a repointed tag cannot change what the workflow runs. The
`conftest` binary is downloaded and verified against its published SHA-256 checksum
before use, and Terraform, the AWS provider, Checkov and Conftest are pinned to
exact versions.

## AWS demo

The deployment workflow runs manually from `main`, repeats security tests,
and uses the `aws-demo` environment. Follow the [deployment setup](docs/deployment.md)
before enabling AWS access. See the [recording script](docs/demo.md) for a
short demonstration and evidence checklist.
