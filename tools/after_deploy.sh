#!/bin/sh
# What a deploy builds that is not in git. The host's deploy hook runs this
# after it has moved the checkout to origin/main (docs/HANDOVER.md §1):
#
#   sh tools/after_deploy.sh
#
# First Spinel for lesson 45 and Fluxpinel for the lesson after it
# (tools/build_spinel.rb with tools/build_fluxpinel.rb, into
# html/assets/spinel/; Fluxpinel's native half needs git, cc and make, which
# the host and the ruby:4.0 image have): a no-op while tools/spinel.json and the tool are
# unchanged, a few minutes when they changed (downloads, the wasmtime gem and
# compiled objects are kept in .cache/spinel/). With Ruby 3.3 or later on the
# host it runs there, otherwise in a ruby:4.0 container (docker-compose.yml,
# profile "build").
#
# A failed build does not undo the deploy: the rest of the course is served
# as it is, and lesson 45 says that Spinel could not be loaded - so this
# exits with the build's status, for the hook's log, and changes nothing else.
#
# Then the JRuby lesson's runtimes (docs/HANDOVER.md §6t), nothing built:
# tools/vendor_jruby.rb (TeaVM JRuby + the USGS data, html/assets/jruby/)
# and tools/vendor_jruby_swing.rb (the bonus's jars, html/assets/jruby-swing/)
# copy pinned, SHA-256-checked files into place - no-ops while they are
# current. They take TeaVM's build and two jruby-cheerpj jars from this
# host's .cache/ (stocked once with --from, before main gets the lesson).
# When one fails, the lesson says JRuby could not be loaded and the rest is
# unaffected - but this script then fails too (status 3 if Spinel was fine):
# the hook keeps its retry marker and runs it again on its next round, so
# stocking the cache by hand later is enough, no new commit needed. (The
# hook publishes to letsruby.com only after a success.)
#
# Then the IronRuby lesson's runtime (docs/HANDOVER.md §6s), nothing built:
# tools/vendor_ironruby.rb copies the pinned, SHA-256-checked .NET/IronRuby
# bundle from this host's .cache/ironruby/ (stocked once with --from) and
# the NuGet DLLs into html/assets/ironruby/ - a no-op while it is current.
# When it fails, the lesson says IronRuby could not be loaded and the rest
# is unaffected: a warning, not this script's status.
#
# Then the TruffleRuby lesson's runtime (docs/HANDOVER.md §6z):
# tools/vendor_truffleruby.rb fetches what tools/truffleruby.json pins
# (unkernel from npm, TruffleRuby's release, Debian's glibc - into
# .cache/truffleruby/, SHA-256-checked), builds the disk image there once
# (mkfs.erofs, reproducible: checked against its pinned SHA-256 too) and
# puts it all into html/assets/truffleruby/ - a no-op while it is current.
# It needs erofs-utils on this host. When it fails, the lesson says
# TruffleRuby could not be loaded and the rest is unaffected: a warning,
# not this script's status.
#
# Last, who may put embed.html in an iframe (docs/HANDOVER.md §6k):
# tools/embed_frame_ancestors.rb writes $EMBED_FRAME_ANCESTORS (or that line
# of .env; unset: https://idogawa.com) into nginx/embed-frame-ancestors.inc,
# and when the file changed nginx reloads - only if `nginx -t` passes. A
# wrong entry leaves the old file and policy in place: a warning, not this
# script's status.
set -u
cd "$(dirname "$0")/.." || exit 1

# the wasmtime gem comes prebuilt for Ruby 3.3, 3.4 and 4.0
ruby_version=$(ruby -v 2>/dev/null | sed -n 's/^ruby \([0-9]*\)\.\([0-9]*\).*/\1\2/p')
if [ -n "$ruby_version" ] && [ "$ruby_version" -ge 33 ]; then
  ruby tools/build_spinel.rb
else
  docker compose --profile build run --rm spinel-build
fi
status=$?
[ "$status" -eq 0 ] || echo "after_deploy: the Spinel build failed (status $status); lesson 45 cannot compile until it succeeds" >&2

for tool in vendor_jruby vendor_jruby_swing; do
  if command -v ruby >/dev/null 2>&1; then
    ruby "tools/$tool.rb"
  else
    docker compose --profile build run --rm spinel-build ruby "tools/$tool.rb"
  fi || {
    echo "after_deploy: tools/$tool.rb failed; the JRuby lesson cannot load that part until it succeeds" >&2
    [ "$status" -ne 0 ] || status=3
  }
done
if command -v ruby >/dev/null 2>&1; then
  ruby tools/vendor_ironruby.rb ||
    echo "after_deploy: tools/vendor_ironruby.rb failed; the IronRuby lesson cannot load until it succeeds" >&2
else
  docker compose --profile build run --rm spinel-build ruby tools/vendor_ironruby.rb ||
    echo "after_deploy: tools/vendor_ironruby.rb failed; the IronRuby lesson cannot load until it succeeds" >&2
fi

if command -v ruby >/dev/null 2>&1; then
  ruby tools/vendor_truffleruby.rb ||
    echo "after_deploy: tools/vendor_truffleruby.rb failed; the TruffleRuby lesson cannot load until it succeeds" >&2
else
  echo "after_deploy: no ruby on this host; tools/vendor_truffleruby.rb (it needs mkfs.erofs too) did not run" >&2
fi

ancestors=nginx/embed-frame-ancestors.inc
before=$(cat "$ancestors" 2>/dev/null)
if command -v ruby >/dev/null 2>&1; then
  ruby tools/embed_frame_ancestors.rb
else
  docker compose --profile build run --rm -e EMBED_FRAME_ANCESTORS spinel-build ruby tools/embed_frame_ancestors.rb
fi || echo "after_deploy: tools/embed_frame_ancestors.rb refused EMBED_FRAME_ANCESTORS; embed.html keeps its old frame-ancestors" >&2
if [ "$(cat "$ancestors" 2>/dev/null)" != "$before" ]; then
  if docker exec chunkybacon nginx -t; then
    docker exec chunkybacon nginx -s reload
  else
    echo "after_deploy: nginx -t failed with the new $ancestors; nginx keeps its old config" >&2
  fi
fi
exit "$status"
