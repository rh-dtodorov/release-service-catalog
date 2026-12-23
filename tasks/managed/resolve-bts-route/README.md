# resolve-bts-route

Classify a release using a managed BTS policy and a Trusted Artifact produced by the managed verifier. This Task does not verify attestations. Do not connect verifiedFactsArtifact to Release-supplied data.

## Parameters

| Name                  | Description                                                                   | Optional | Default value |
|-----------------------|-------------------------------------------------------------------------------|----------|---------------|
| operation             | Validated import or promote operation from the managed pipeline               | No       | -             |
| verifiedFactsArtifact | Trusted Artifact containing verified-bts-facts.json from the managed verifier | No       | -             |
| policyConfigMap       | Managed ConfigMap populated from the versioned BTS package policy             | No       | -             |
| routingImage          | Digest-pinned release-service-utils image containing the BTS route resolver   | No       | -             |
| taskGitUrl            | Catalog repository URL for the Trusted Artifact StepAction                    | No       | -             |
| taskGitRevision       | Catalog revision for the Trusted Artifact StepAction                          | No       | -             |
