#!/usr/bin/env bash
# Builds the web app for release, with a strict Content Security Policy.
#
#   tool/build_web.sh [output folder]    (default: apps/kinfold/build/web)
#
# The policy lets the page load only its own files: no other website, no
# inline scripts, no eval and no script URLs outside Flutter's loader. It
# is added here, after the build, rather than in
# apps/kinfold/web/index.html, because `flutter run -d chrome` (debug)
# needs inline scripts and other things that the policy blocks.
#
# Checked with Chromium on a build made by this script: the app starts,
# shows saved photos, picks a photo and takes typing, with no console
# errors and no requests to other sites. See docs/release/security-review.md.
#
# Needs Flutter on PATH (or FLUTTER_ROOT set).
set -euo pipefail
if [ -n "${FLUTTER_ROOT:-}" ]; then export PATH="$FLUTTER_ROOT/bin:$PATH"; fi
root="$(cd "$(dirname "$0")/.." && pwd)"
out="${1:-$root/apps/kinfold/build/web}"
case "$out" in /*) ;; *) out="$PWD/$out" ;; esac

# 'wasm-unsafe-eval' lets CanvasKit compile its WebAssembly; inline styles
# are how Flutter positions its elements; data: and blob: images are photos
# chosen on the web; workers are the service worker. Trusted Types allow
# only Flutter's own loader policy to create script URLs.
csp="default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; \
style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; \
font-src 'self' data: blob:; connect-src 'self' data: blob:; \
worker-src 'self' blob:; manifest-src 'self'; base-uri 'self'; \
form-action 'none'; object-src 'none'; \
require-trusted-types-for 'script'; trusted-types flutter-js"

cd "$root/apps/kinfold"
# Everything the app needs is served with it, so nothing comes from a CDN.
flutter build web --release --no-web-resources-cdn -o "$out"

index="$out/index.html"
tag="<meta http-equiv=\"Content-Security-Policy\" content=\"$csp\">"
awk -v tag="$tag" '{ print } /<meta charset="UTF-8">/ { print "  " tag }' \
  "$index" > "$index.tmp" && mv "$index.tmp" "$index"
grep -q 'Content-Security-Policy' "$index" \
  || { echo "Could not add the Content Security Policy to $index"; exit 1; }
echo "Built $out with a Content Security Policy."
