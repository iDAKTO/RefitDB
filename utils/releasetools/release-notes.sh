#!/bin/sh
# Write the notes of a RefitDB release to the standard output, from the commit
# messages (Conventional Commits). Needs git-cliff (pip install git-cliff) and
# the full git history.
#
# Usage: utils/releasetools/release-notes.sh <tag> [<commit>]
#
# <commit> (default: the tag) allows a preview before the tag exists. The notes
# start from the previous release. Those of a final release skip its
# pre-releases, so that they list everything new since the last final one.
set -eu

tag=${1:?usage: $0 <tag> [<commit>]}
commit=${2:-$tag}
# The last commit of KeyDB before the fork: the notes of the first release
# start there, as the history has no KeyDB tag.
fork=603ebb27fb82a27fb98b0feb6749b0f7661a1c4b

cd "$(dirname "$0")/../.."
case "$tag" in
*-*) final= ;;
*) final=--exclude=*-* ;;
esac
# Not from the tag itself, in case it exists already.
previous=$(git describe --tags --abbrev=0 --match 'v*' --exclude "$tag" \
    ${final:+"$final"} "$commit" 2>/dev/null) || previous=$fork

# Without --ignore-tags, the notes of a final release would have one set of
# sections for each of its pre-releases.
git-cliff --offline --config utils/releasetools/cliff.toml --tag "$tag" \
    ${final:+--ignore-tags=-} \
    "$previous..$(git rev-parse "$commit^{commit}")"
echo
if [ "$previous" = "$fork" ]; then
    echo "All the changes since the fork of KeyDB."
else
    echo "All the changes since $previous."
fi
