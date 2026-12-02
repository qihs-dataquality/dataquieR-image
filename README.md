# dataquieR runtime image source

This repository is the public source snapshot for the hardened runtime layer
used by the [`dataquality/dataquier`](https://hub.docker.com/r/dataquality/dataquier)
container image. The separately published launcher layer is available from the
[`dataquieRLauncher`](https://github.com/qihs-dataquality/dataquieRLauncher)
mirror.

## Source and image correspondence

`SHA256SUMS` covers the exported build source. Its digest is stored in
`SOURCE_MANIFEST_SHA256` and in the runtime image label
`org.dataquier.runtime.source-manifest-sha256`.

`IMAGE_DIGEST` identifies the exact scanned runtime manifest. The `scan`
directory contains the matching Trivy JSON, SARIF, and CycloneDX reports. These
delivery-evidence files are deliberately excluded from the source manifest.
Publishing is gated on a successful Critical-severity Trivy check. This hard
gate applies to productive runtime images. Development and CI/build images
still produce reviewable Trivy evidence, but vulnerability findings alone do
not block those deliberately tool-heavy images.

GitLab is the publication source. GitHub receives the same commit and does not
build or publish a second image. The Docker Hardened Images base may require
registry access to reproduce the runtime build.

## License

The exported runtime build source is licensed under the GNU Affero General
Public License, version 3 or any later version. See [LICENSE](LICENSE).
