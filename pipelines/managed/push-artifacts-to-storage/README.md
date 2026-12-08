# push-artifacts-to-storage pipeline

Tekton pipeline to push rpms into the artifact storage instance.
On import with a BTS recipe, the managed caller signs and reconstructs RPMs through
an InternalRequest and passes the returned artifact to Koji. An import without a
recipe uses the original reduced release data.
Set pushOptions.pushType to sign with a BTS recipe and a digest-pinned
pushOptions.signOnlyBundle to sign without Koji import or promotion.
For a full BTS test followed by Brew-stage draft import, set pushOptions.pushType to
sign-and-import with a recipe, a digest-pinned pushOptions.signAndImportBundle,
koji_profile set to brew-stage and koji_import_draft set to true.
Configure these settings in the ReleasePlanAdmission. Both paths expose the signed
reference in the bts-sign task's sourceDataArtifact result and skip promotion.
Promotion does not run BTS.

## Parameters

| Name                            | Description                                                                                                                        | Optional | Default value                                             |
|---------------------------------|------------------------------------------------------------------------------------------------------------------------------------|----------|-----------------------------------------------------------|
| release                         | The namespaced name (namespace/name) of the Release custom resource initiating this pipeline execution                             | No       | -                                                         |
| releasePlan                     | The namespaced name (namespace/name) of the releasePlan                                                                            | No       | -                                                         |
| releasePlanAdmission            | The namespaced name (namespace/name) of the releasePlanAdmission                                                                   | No       | -                                                         |
| releaseServiceConfig            | The namespaced name (namespace/name) of the releaseServiceConfig                                                                   | No       | -                                                         |
| snapshot                        | The namespaced name (namespace/name) of the snapshot                                                                               | No       | -                                                         |
| taskGitUrl                      | The url to the git repo where the release-service-catalog tasks to be used are stored                                              | Yes      | https://github.com/konflux-ci/release-service-catalog.git |
| taskGitRevision                 | The revision in the taskGitUrl repo to be used                                                                                     | No       | -                                                         |
| signingRepo                     | Repository containing the internal BTS pipeline and worker task                                                                    | Yes      | https://gitlab.cee.redhat.com/signing/signing.git         |
| signingRevision                 | Revision of the internal BTS pipeline and worker task                                                                              | Yes      | f250d4c865c3504da5ffb1f7dfa457232976ac22                  |
| enterpriseContractPolicy        | JSON representation of the EnterpriseContractPolicy                                                                                | Yes      | brew-rhel-sst-prod                                        |
| enterpriseContractExtraRuleData | Extra rule data to be merged into the policy specified in params.enterpriseContractPolicy. Use syntax "key1=value1,key2=value2..." | Yes      | pipeline_intention=release                                |
| ociStorage                      | The OCI repository where the Trusted Artifacts are stored                                                                          | Yes      | quay.io/konflux-ci/release-service-trusted-artifacts      |
| ociArtifactExpiresAfter         | Retention of BTS output artifacts; empty means no expiration                                                                       | Yes      | 1d                                                        |
| orasOptions                     | oras options to pass to Trusted Artifacts calls                                                                                    | Yes      | ""                                                        |
| trustedArtifactsDebug           | Flag to enable debug logging in trusted artifacts. Set to a non-empty string to enable                                             | Yes      | ""                                                        |
| dataDir                         | The location where data will be stored                                                                                             | Yes      | /var/workdir/release                                      |
