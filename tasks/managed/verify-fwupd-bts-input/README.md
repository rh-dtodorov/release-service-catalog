# verify-fwupd-bts-input

Verify the approved fwupd-efi build's Chains provenance with the managed public key. Bind the bundled deferral record to the attested upload result before publishing input for the BTS route Task.

## Parameters

| Name                  | Description                                                                       | Optional | Default value |
|-----------------------|-----------------------------------------------------------------------------------|----------|---------------|
| selectedBuildArtifact | Managed selection artifact containing selected-build.json and selected-bundle.txt | No       | -             |
| chainsConfigMap       | Managed ConfigMap providing chains.pub                                            | No       | -             |
| buildRepository       | Approved RPM build pipeline repository                                            | No       | -             |
| buildRevision         | Approved immutable RPM build pipeline revision                                    | No       | -             |
| builderIdentity       | Approved SLSA Chains builder identity                                             | No       | -             |
| buildEnvironmentImage | Approved digest-pinned RPM build environment image                                | No       | -             |
| verificationImage     | Digest-pinned release-service-utils image containing the verifier                 | No       | -             |
| ociStorage            | Managed Trusted Artifact repository                                               | No       | -             |
| taskGitUrl            | Catalog repository URL for Trusted Artifact StepActions                           | No       | -             |
| taskGitRevision       | Catalog revision for Trusted Artifact StepActions                                 | No       | -             |
