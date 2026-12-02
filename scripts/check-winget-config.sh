#!/usr/bin/env bash
# Usage: scripts/check-winget-config.sh [configuration.winget ...]

set -euo pipefail

files=("$@")
[ ${#files[@]} -gt 0 ] || files=("$(dirname "$0")/../windows/machine-setup/configuration.winget")

perl -ne '
  if (/\{\s*description:\s*([^"\x27\s].*?)\s*(?:,\s*(?:securityContext|allowPrerelease|dependsOn):.*)?\}\s*$/
      && (my $d = $1) =~ /,|:\s/) {
    print STDERR "$ARGV:$.: description \"$d\" sits in a { } mapping, where a comma ends it",
                 " and a colon breaks parsing. Quote it: description: \"$d\"\n";
    $bad = 1;
  }
  close ARGV if eof;
  END { exit($bad ? 1 : 0) }
' "${files[@]}"
