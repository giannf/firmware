# Kit

This directory builds and checks the camera kit; the publication process for this project is not written yet. Image
signing lives in `tools/release/sign_image.sh`.

A kit contains only OpenLSC's own files (ARM binaries built here, overlay scripts, licences). It never contains a camera
image or any vendor content: the user supplies their own APP dump. User-facing description:
[docs/manual/kit.md](../docs/manual/kit.md).

## Kit (`make_kit.sh`)

`OPENLSC_KIT_VERSION=X.Y.Z kit/make_kit.sh --model ID` (output `dist/kit/`). It builds the binaries, runs the
time64 gate, writes `MANIFEST.txt` and `SHA256SUMS`, and packs `openlsc-kit-<model>-X.Y.Z.tar.xz`. A kit built from a
dirty tree, with `--no-build` or with a gate override is stamped `kit_grade=test` in `MANIFEST.txt`, and
`verify_kit.sh` refuses it unless `--allow-test-kit` is given.

A release kit is signed with the project's kit key, which is kept outside the repository
([keys/README.md](../keys/README.md)):

```sh
tools/release/sign_kit.sh            # signs dist/kit/SHA256SUMS (writes SHA256SUMS.sig), then verifies the kit
```

`verify_kit.sh` checks the signature (principal and namespace `openlsc-release`) against `keys/allowed_signers`, or
against `--allowed-signers FILE` when one is given. An unsigned kit needs `--allow-unsigned` (checksum-only trust).

## Camera models (`models/`)

One file per camera model: its stock firmware fingerprints and their status. The kit of a model carries its file as
`supported_hardware.txt` and its id as `model=<id>`. A record becomes `validated` only after an OpenLSC image for that
fingerprint was flashed and run on real hardware. Anything not marked validated may not work or may brick the camera:
the build asks for an explicit flag, and a different MTD layout is refused.

## Files

| File | Role |
|---|---|
| `make_kit.sh` | build, gate, MANIFEST, SHA256SUMS, tarball of ONE model's kit |
| `verify_kit.sh` | user-side verification (checksums, optional signature, MANIFEST, `kit_format`, `--expect-model`) |
| `image_files.txt` | single list of the OpenLSC files installed into the image |
| `models/<id>.txt` | the camera model registry: stock firmware fingerprints and their status |
| `firmware_version` | the firmware version of the tree |

`kit_format` stays 1. Bump `KIT_FORMAT` in `make_kit.sh` and `SUPPORTED_KIT_FORMATS` in `verify_kit.sh` together when
the kit layout changes incompatibly.
