#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../cbc-module.sh"
work=$(mktemp -d)
trap 'rm -f "$work"/commit-and-tag-version; rmdir "$work"' EXIT
export PATH="$work:$PATH"

cat > "$work/commit-and-tag-version" <<'EOF'
#!/usr/bin/env bash
[[ $1 == --release-as && $2 == 'two words; literal' &&
   $3 == --dry-run && $4 == --skip.commit && $5 == --skip.tag ]] || exit 99
shift 5
[[ $# == 0 || ( $# == 2 && $1 == -- && $2 == '--release-as=major' ) ]] || exit 99
printf '%s\n' 'outputting changes to CHANGELOG.md' --- 'Test release notes' ---
EOF
chmod +x "$work/commit-and-tag-version"

function npx() {
  [[ $1 == --package=commit-and-tag-version && $2 == -- ]] || return 99
  shift 2
  if [[ -n "$prompt" ]]; then
    printf 'npm %s: Ok to proceed? (y)\n' "$prompt"
    local answer
    read -r answer && [[ $answer == y ]] || return 1
  fi
  "$@"
}

function gum() {
  case "$1" in
    format) sed 's/^/Formatted notes: /' ;;
    style) : ;;
    *) return 99 ;;
  esac
}
function _verg_message() { shift; printf '%s\n' "$@"; }
function _verg_heading() { printf '%s\n' "$@"; }

for prompt in '' install upgrade; do
  output=$(_verg_preview --release-as 'two words; literal' <<< y)
  [[ $output == *'Update CHANGELOG.md'* ]]
  [[ $output == *'Formatted notes: Test release notes'* ]]
  if [[ -n "$prompt" ]]; then
    [[ $output == *"npm $prompt: Ok to proceed? (y)"* ]]
    [[ $output != *'Update npm'* ]]
  fi
done

prompt=''
output=$(_verg_preview --release-as 'two words; literal' -- --release-as=major)
[[ $output == *'Formatted notes: Test release notes'* ]]

prompt=install
if output=$(_verg_preview --release-as 'two words; literal' <<< n 2>&1); then
  printf 'Preview unexpectedly succeeded after declining installation.\n' >&2
  exit 1
fi
[[ $output == *'npm install: Ok to proceed? (y)'* ]]
[[ $output == *'Release creation was not attempted.'* ]]
[[ $output != *'Test release notes'* ]]

(
  function gum() { [[ $1 == style ]] && printf '%s\n' "${@: -1}"; }

  [[ $(_verg_release_prompt <<< '' 2>/dev/null) == Release ]]
  [[ $(_verg_release_prompt <<< o 2>/dev/null) == Options ]]
  [[ $(_verg_release_prompt <<< $'\ty' 2>/dev/null) == Release ]]
  [[ $(_verg_release_prompt <<< n 2>/dev/null) == Cancel ]]
  [[ $(_verg_release_prompt <<< $'\e[C' 2>/dev/null) == Options ]]
  [[ $(_verg_release_prompt <<< $'\t\t' 2>/dev/null) == Cancel ]]
  [[ $(_verg_release_prompt <<< $'\e[D' 2>/dev/null) == Cancel ]]
  if _verg_release_prompt < <(printf '\e') >/dev/null 2>&1; then
    printf 'Escape unexpectedly confirmed the release prompt.\n' >&2
    exit 1
  fi
)

# Exercise the normal verg entry point without building, releasing, or pushing.
(
  cd "$work"

  function git() {
    case "$*" in
      'rev-parse --show-toplevel') pwd -P ;;
      'branch --show-current') printf '%s\n' main ;;
      'describe --tags --abbrev=0') return 1 ;;
      'tag --list') : ;;
      *) return 99 ;;
    esac
  }

  function gum() {
    case "$1" in
      choose|input)
        local answer
        read -r answer <&3 && [[ $answer != Esc ]] || return 1
        printf '%s\n' "$answer"
        ;;
      *) return 99 ;;
    esac
  }

  function _verg_preview() { printf 'Preview: %s\n' "$*"; }
  function _verg_confirm_release() { gum choose; }
  function npx() {
    [[ $1 == --package=commit-and-tag-version && $2 == -- &&
      $3 == commit-and-tag-version ]] || return 99
    shift 3
    printf 'Release: %s\n' "$*"
    return 1
  }

  for bump in Major Minor Patch; do
    if output=$(verg --sign 3<<< $'Options\n'"$bump"$'\nRelease' 2>&1); then
      printf 'Stubbed release unexpectedly succeeded.\n' >&2
      exit 1
    fi
    [[ $output == *'Preview: --sign --release-as 0.0.1'* ]]
    [[ $output == *"Preview: --sign --release-as ${bump,,}"* ]]
    [[ $output == *"Release: --sign --release-as ${bump,,}"* ]]
  done

  for override in '--release-as' '-r' '--releaseAs'; do
    output=$(verg --sign "$override" minor --tag-prefix=rel- -- -r \
      3<<< $'Options\nExact version\n01.2.3\n1.2.3-rc.1+build\nCancel' 2>&1)
    [[ $output == *"Preview: --sign $override minor --tag-prefix=rel- -- -r"* ]]
    [[ $output == *'Enter a valid semantic version'* ]]
    [[ $output == *'Preview: --sign --tag-prefix=rel- --release-as 1.2.3-rc.1+build -- -r'* ]]
    [[ $output == *'Release cancelled.'* && $output != *'Release: '* ]]
  done

  output=$(verg -r=major 3<<< $'Options\nPatch\nOptions\nExact version\nEsc\nBack\nEsc')
  [[ $output == *'Preview: -r=major'* ]]
  [[ $output == *'Preview: --release-as patch'* ]]
  [[ $output == *'Release cancelled.'* && $output != *'Release: '* ]]
)
