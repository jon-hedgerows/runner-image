# Debian Runner Images

## Runner Images

This repo builds runner images based on debian, derived in most part from [Gitea Runner Images](https://gitea.com/gitea/runner-images).

```text
ghcr.io/jon-hedgerows/runner-image:<base>
ghcr.io/jon-hedgerows/runner-image:<base>-yyyymmdd
```

where the matrix of bases is set up in the workflow.

## Base image

This starts with buildpack-deps images with the appropriate debian tag, and adds runner tools in almost the same way as the official gitea runner images. There are variations to allow for a debian base vs an ubuntu base.

## Local Test Builds

Build all variants:

```sh
for base in trixie bookworm ; do docker buildx build --build-arg BASE_IMAGE_TAG=${base} -t runner-image:${base}-test . ; done
```

Build individual variants:
`docker buildx build --build-arg BASE_IMAGE_TAG=bookworm -t runner-image:bookworm-test .`
`docker buildx build --build-arg BASE_IMAGE_TAG=trixie -t runner-image:trixie-test .`
