#!/usr/bin/env bash
# Publishes the web build of Kalkar Kompakt to kalkar-it.de/kompakt/app/
# (kalkar-it.de/kompakt/ itself is the teaser page of the landing page).
#
# This pushes the build to the branch kompakt-build of
# Kalkar-IT-Solutions/landing-page (one commit, force-pushed, so the
# history does not grow) together with the small workflow that starts the
# deploy to do.de on main.
#
#   tool/deploy/publish_web.sh            build and publish
#   tool/deploy/publish_web.sh <dir>      publish an existing build in <dir>
#
# Needs push access to the landing page (your git credentials, or the
# deploy key in CI; see docs/betrieb.md).
set -euo pipefail
cd "$(dirname "$0")/../.."
repo=${LANDING_REMOTE:-git@github.com:Kalkar-IT-Solutions/landing-page.git}
build=${1:-}
if [[ -z $build ]]; then
  flutter build web --release --no-web-resources-cdn --base-href /kompakt/app/
  build=build/web
fi
[[ -f $build/index.html ]] || { echo "no web build in $build" >&2; exit 1; }
grep -q '<base href="/kompakt/app/">' "$build/index.html" ||
  { echo "the build must use --base-href /kompakt/app/" >&2; exit 1; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R "$build"/. "$work"/
mkdir -p "$work/.github/workflows"
cp tool/deploy/landing-dispatch.yml "$work/.github/workflows/kompakt-build.yml"
version=$(git rev-parse --short HEAD 2>/dev/null || echo unknown)
git -C "$work" init -q -b kompakt-build
git -C "$work" add -A
git -C "$work" -c user.name="Kalkar Kompakt" -c user.email="hi@kalkar-it.de" \
  commit -q -m "Web build of Kalkar Kompakt ($version)"
git -C "$work" push -q --force "$repo" kompakt-build
echo "published $version to kompakt-build; the landing page deploys it now"
