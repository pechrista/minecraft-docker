# Repository Guidance

## Behavior packs

- Keep each independently releasable pack under `behavior_packs/<pack-name>/`.
- Treat `manifest.json` as the source of truth for the pack version.
- When pack behavior changes, update both the header version and every module version.
- Keep installer references synchronized with the manifest. For Home Commands, update
  `PACK_VERSION` in `entrypoint.sh` whenever its manifest version changes.
- Include a working default configuration in the pack archive. Runtime-specific installers
  may overwrite that configuration after copying the pack.
- Keep Docker builds pointed at the local pack source so the image and behavior pack come
  from the same commit.

Validate a pack before committing:

```bash
./scripts/package-behavior-pack.sh <pack-name> dist <manifest-version>
```

After the change is merged to `master`, publish it with a tag matching:

```text
behavior-pack-<pack-name>-v<manifest-version>
```

Example:

```bash
git tag behavior-pack-home-commands-v1.1.0
git push origin behavior-pack-home-commands-v1.1.0
```

The behavior-pack workflow publishes the `.mcpack` and its SHA-256 checksum as GitHub
release assets. Do not create the release tag from an unmerged feature branch.
