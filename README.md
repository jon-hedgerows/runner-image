# debian runner images

## image

this repo builds a runner image based on debian, derived in most part from [Gitea Runner Images](https://gitea.com/gitea/runner-images).

images: `ghcr.io/jon-hedgerows/runner-image-<base>:latest`

where the matrix of bases is set up in the workflow. at time of writing it's just `trixie`.

## base image

We start with buildpack-deps images, and add runner tools in exactly the same was as the official gitea runner images.
