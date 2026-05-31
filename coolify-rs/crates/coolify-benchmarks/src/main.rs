use coolify_docker::summarize_manifest;
use std::time::Instant;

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

fn main() {
    let iterations = 25_000_u32;
    let started = Instant::now();

    for _ in 0..iterations {
        summarize_manifest(MANIFEST).expect("benchmark fixture parses");
    }

    let elapsed = started.elapsed();
    let nanos_per_parse = elapsed.as_nanos() / u128::from(iterations);

    println!("docker_manifest_iterations={iterations}");
    println!("docker_manifest_total_ms={}", elapsed.as_millis());
    println!("docker_manifest_ns_per_parse={nanos_per_parse}");
}
