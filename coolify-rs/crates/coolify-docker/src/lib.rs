use serde::Deserialize;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum DockerManifestError {
    #[error("docker manifest json is invalid: {0}")]
    InvalidJson(#[from] serde_json::Error),
    #[error("docker manifest must include at least one layer")]
    MissingLayers,
}

#[derive(Debug, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub struct Descriptor<'a> {
    pub media_type: &'a str,
    pub digest: &'a str,
    pub size: u64,
}

#[derive(Debug, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub struct DockerManifest<'a> {
    pub schema_version: u8,
    pub media_type: &'a str,
    pub config: Descriptor<'a>,
    #[serde(borrow)]
    pub layers: Vec<Descriptor<'a>>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ManifestSummary<'a> {
    pub media_type: &'a str,
    pub config_digest: &'a str,
    pub layer_count: usize,
    pub total_layer_bytes: u64,
}

pub fn parse_manifest(input: &[u8]) -> Result<DockerManifest<'_>, DockerManifestError> {
    let manifest: DockerManifest<'_> = serde_json::from_slice(input)?;
    if manifest.layers.is_empty() {
        return Err(DockerManifestError::MissingLayers);
    }

    Ok(manifest)
}

pub fn summarize_manifest(input: &[u8]) -> Result<ManifestSummary<'_>, DockerManifestError> {
    let manifest = parse_manifest(input)?;
    let total_layer_bytes = manifest.layers.iter().map(|layer| layer.size).sum();

    Ok(ManifestSummary {
        media_type: manifest.media_type,
        config_digest: manifest.config.digest,
        layer_count: manifest.layers.len(),
        total_layer_bytes,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    const MANIFEST: &[u8] = br#"{
      "schemaVersion": 2,
      "mediaType": "application/vnd.oci.image.manifest.v1+json",
      "config": {
        "mediaType": "application/vnd.oci.image.config.v1+json",
        "digest": "sha256:config",
        "size": 7023
      },
      "layers": [
        {
          "mediaType": "application/vnd.oci.image.layer.v1.tar+gzip",
          "digest": "sha256:layer-one",
          "size": 32654
        },
        {
          "mediaType": "application/vnd.oci.image.layer.v1.tar+gzip",
          "digest": "sha256:layer-two",
          "size": 16724
        }
      ]
    }"#;

    #[test]
    fn summarizes_manifest_without_copying_string_payloads() {
        let summary = summarize_manifest(MANIFEST).expect("manifest parses");

        assert_eq!(summary.layer_count, 2);
        assert_eq!(summary.config_digest, "sha256:config");
        assert_eq!(summary.total_layer_bytes, 49_378);
    }

    #[test]
    fn rejects_manifest_without_layers() {
        let result = summarize_manifest(
            br#"{
              "schemaVersion": 2,
              "mediaType": "application/vnd.oci.image.manifest.v1+json",
              "config": {
                "mediaType": "application/vnd.oci.image.config.v1+json",
                "digest": "sha256:config",
                "size": 7023
              },
              "layers": []
            }"#,
        );

        assert!(matches!(result, Err(DockerManifestError::MissingLayers)));
    }
}
