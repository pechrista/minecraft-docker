# Behavior Packs

Each direct subdirectory is an independently versioned Bedrock behavior pack. Its folder
name is the release identifier and its `manifest.json` header version is the package
version.

## Package locally

```bash
./scripts/package-behavior-pack.sh home-commands dist
```

This creates `dist/home-commands-<version>.mcpack`.

## Publish a release

Push a tag using this format:

```text
behavior-pack-<folder>-v<manifest-version>
```

For example:

```bash
git tag behavior-pack-home-commands-v1.1.0
git push origin behavior-pack-home-commands-v1.1.0
```

The behavior-pack workflow validates the tag against `manifest.json`, packages only that
pack, generates a SHA-256 checksum, and publishes both files to a GitHub release.

## Reference a published pack

GitHub release assets have stable, versioned URLs:

```text
https://github.com/pechrista/minecraft-docker/releases/download/behavior-pack-home-commands-v1.1.0/home-commands-1.1.0.mcpack
```

A Bedrock Dedicated Server cannot reference the URL directly. Download and extract the
archive into its `behavior_packs` directory, add the header UUID and version to the
world's `world_behavior_packs.json`, and grant any required script modules under the BDS
`config` directory.

The Docker image continues to copy packs from this repository so an image build and its
pack source always come from the same commit.
