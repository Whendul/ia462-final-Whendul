# Supply-chain checks for Release Check

The [security pipeline](../../.github/workflows/security-pipeline.yml) runs on pull requests to main and pushes to main or section5-security-pipeline. A manual run repeats the read-only checks. The workflows under .github are active. The YAML files in this folder are review copies. Keep them in sync when updating an action or changing a policy.

## What stops a release

1. Build the Section 3 Dockerfile using the final directory as context. The image must run as appuser and pass both Flask tests without network access. Each downstream image job checks the SHA-256 of the same Docker archive.
2. Trivy checks OS and library packages, including unfixed findings. HIGH or CRITICAL findings fail the job. Syft produces both SPDX and CycloneDX inventories from that archive.
3. pip-audit checks direct declarations without installing them, then the full hash-locked dependency set. The workflow also compares direct pins with the lock. Updating the requirements file alone cannot silently change the image.
4. The pipeline calls the secret scan and infrastructure workflows. Gitleaks checks for exposed credentials. Checkov inspects the Dockerfile. OPA tests the final USER, pinned base images, build stages, health check and COPY policy. The Rego rules target the syntax of this Dockerfile.
5. Dependency Review separately checks pull requests for new high or critical findings and prohibited GPL-2.0 and AGPL-3.0 licenses. Dependabot checks Python, Docker and GitHub Actions weekly. Review updates and regenerate the hash lock before merging dependency changes.

## Release and verification

Publishing runs only on a push to main after the pipeline checks pass. The sign job publishes the tested image to GitHub Container Registry with a commit-specific tag, signs its registry digest through GitHub OIDC and verifies the expected workflow identity and issuer. The provenance job uses that same digest for an SLSA build attestation. These two jobs should be skipped on pull requests. The archive checksum, image manifest digest and source commit identify different objects.

Use the run for the desired main commit. Download the sbom, trivy-report, cosign-verification and slsa-provenance artifacts from that run. Extract the two provenance files into final/section5/attestations/. The .intoto.jsonl file contains the signed DSSE envelope. Keep the .sigstore.json file for verification material. The pipeline checks the statement subject against the published digest. For independent verification with a current GitHub CLI and registry access, set REF to the exact image reference printed by the sign job, including @sha256 and the digest, and run from the repository root.

```bash
gh attestation verify "oci://$REF" --repo Whendul/ia462-final-Whendul \
  --bundle final/section5/attestations/provenance.sigstore.json
cosign verify --certificate-identity 'https://github.com/Whendul/ia462-final-Whendul/.github/workflows/security-pipeline.yml@refs/heads/main' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com "$REF"
```

## Evidence to collect

Use the actual job names displayed in the PR checks list when setting required checks on main. Require the PR checks, including dependency review, the scan jobs, tests, audit and policy checks. Keep the required approval, resolved conversations and no bypass. The publishing jobs run after merge.

For the demonstration, create a separate branch from the protected main branch. Change only the Flask declaration in final/requirements.txt to flask==2.0.0. Leave requirements.lock untouched. Open a pull request to main. Confirm the dependency-audit log names Flask and its advisory, and the required check prevents merging. Capture the blocked PR and close it without merging. The test uses a declaration only and never installs the downgraded dependency.

| File under screenshots/ | What the image must show |
| --- | --- |
| 19-pipeline-green.png | Successful main run including sign and provenance |
| 20-blocked-pr.png | Required check failure and blocked merge on the separate demonstration PR |
| 21-cosign-verify.png | Sign job showing the verified workflow identity and digest |
| 22-slsa-attestation.png | Provenance job showing the statement predicate and matching subject |
| 23-opa-policy-check.png | Infrastructure job showing the OPA tests and allow decision |

Commit the reviewed evidence in a follow-up PR. The full Docker archive is a temporary CI artifact. Keep it out of Git.
