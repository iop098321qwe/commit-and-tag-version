#!/usr/bin/env bash

################################################################################
# COMMIT-AND-TAG-VERSION
################################################################################

alias ver='npx commit-and-tag-version'
alias veras='npx commit-and-tag-version --release-as'

function _verg_heading() {
  gum style --border rounded --border-foreground '#b4befe' \
    --foreground '#b4befe' --bold --margin '1 0' --padding '0 2' -- "$@"
}

function _verg_message() {
  local color="$1"
  shift
  gum style --foreground "$color" --padding '0 2' -- "$@"
}

# Select a dedicated browser, never a web-app desktop entry or a shell command
# from $BROWSER. Native URL handling keeps the launch in the normal profile.
function _verg_open_draft() {
  local url="$1" desktop browser browser_class clients address
  local -a candidates browser_args
  if command -v omarchy-cmd-default-browser >/dev/null 2>&1; then
    desktop=$(omarchy-cmd-default-browser) || return 1
  else
    desktop=$(xdg-settings get default-web-browser) || return 1
  fi
  case "$desktop" in
    brave-origin.desktop) candidates=(brave-origin); browser_class=brave-origin ;;
    brave-browser.desktop|brave.desktop)
      candidates=(brave brave-browser); browser_class=brave-browser ;;
    chromium.desktop|chromium-browser.desktop)
      candidates=(chromium chromium-browser); browser_class=chromium ;;
    google-chrome.desktop)
      candidates=(google-chrome-stable google-chrome); browser_class=google-chrome ;;
    microsoft-edge.desktop)
      candidates=(microsoft-edge-stable microsoft-edge); browser_class=microsoft-edge ;;
    firefox.desktop|org.mozilla.firefox.desktop)
      candidates=(firefox); browser_class=firefox ;;
    *)
      _verg_message '#f38ba8' "Error: Unsupported default browser: $desktop. Open the draft URL manually." >&2
      return 1
      ;;
  esac
  for browser in "${candidates[@]}"; do
    command -v "$browser" >/dev/null 2>&1 && break
  done
  if ! command -v "$browser" >/dev/null 2>&1; then
    _verg_message '#f38ba8' 'Error: The default browser executable was not found.' >&2
    return 1
  fi

  # Chromium can create a window when the last active normal-profile window
  # is an app, even if a tabbed window exists. Focus an exact browser class
  # first; prefix matches also select installed web apps. Do not focus private
  # windows. Native non-private URL handling is the final privacy boundary,
  # since compositor titles alone cannot establish a window's privacy mode.
  if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] ||
    ! command -v hyprctl >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
    _verg_message '#f38ba8' 'Error: Safe browser-window selection requires Hyprland, hyprctl, and jq. Open the draft URL manually.' >&2
    return 1
  fi
  if ! clients=$(hyprctl clients -j); then
    _verg_message '#f38ba8' 'Error: Could not inspect browser windows. Open the draft URL manually.' >&2
    return 1
  fi
  address=$(jq -er --arg class "$browser_class" '
    if type != "array" then error("Invalid browser window inventory") else
      [.[] | select(.mapped == true)
        | select((.class | ascii_downcase) == $class)
        | select(((.initialTitle // "") + " " + (.title // "")
          | test("private|incognito|inprivate|guest"; "i")) | not)]
      | sort_by(.focusHistoryID // 2147483647)
      | first | .address // ""
    end' <<< "$clients") || return 1
  if [[ -n "$address" ]]; then
    [[ $address =~ ^0x[[:xdigit:]]+$ ]] || return 1
    if ! hyprctl dispatch "hl.dsp.focus({ window = \"address:$address\" })" >/dev/null 2>&1 &&
      ! hyprctl dispatch focuswindow "address:$address" >/dev/null; then
      _verg_message '#f38ba8' 'Error: Could not focus the browser window. Open the draft URL manually.' >&2
      return 1
    fi
    browser_args=(--new-tab)
  else
    browser_args=(--new-window)
  fi
  _verg_run 'Opening GitHub draft...' 'Draft opened in browser.' \
    'Could not open the browser. The draft already exists; use the URL below.' \
    "$browser" "${browser_args[@]}" "$url"
}

function _verg_run() (
  local title="$1" completed="$2" failure="$3"
  shift 3
  local status output_file
  output_file=$(mktemp) || return 1
  trap 'rm -f "$output_file"' EXIT
  # Gum passes command output through when stdout is not a terminal. Capture
  # it explicitly so successful operations stay quiet in every environment.
  if gum spin --spinner dot --spinner.foreground '#b4befe' \
    --title.foreground '#b4befe' --padding '0 2' \
    --title "$title" --show-error -- \
    bash -c 'output=$1; shift; exec "$@" > "$output" 2>&1' _ "$output_file" "$@"; then
    _verg_message '#a6e3a1' "$completed" || true
    return 0
  else
    status=$?
    _verg_message '#f38ba8' "Error: $failure" >&2
    if [[ -s "$output_file" ]]; then
      gum style --foreground '#cdd6f4' --padding '0 2' < "$output_file" >&2
    fi
    return "$status"
  fi
)

# Capture and render the dry run in a subshell so cleanup cannot change caller traps.
function _verg_preview() (
  set -o pipefail
  local preview_file
  preview_file=$(mktemp) || return 1
  trap 'rm -f "$preview_file"' EXIT

  local -a preview_args=("$@")
  local option_count=0 arg
  for arg in "$@"; do
    [[ "$arg" == -- ]] && break
    option_count=$((option_count + 1))
  done

  # Leave npm's stdout and stdin alone for install prompts. Redirect only
  # the release tool, after npm has resolved the package and launched Bash.
  _verg_message '#cdd6f4' 'Preparing release preview...' || return 1
  if ! npx --package=commit-and-tag-version -- bash -c \
    'output=$1; shift; exec commit-and-tag-version "$@" > "$output"' \
    _ "$preview_file" "${preview_args[@]:0:option_count}" \
    --dry-run --skip.commit --skip.tag "${preview_args[@]:option_count}"; then
    if [[ -s "$preview_file" ]]; then
      gum style --foreground '#f38ba8' --padding '0 2' < "$preview_file" >&2
    fi
    _verg_message '#f38ba8' 'Error: Preview failed. Release creation was not attempted.' >&2
    return 1
  fi

  # The tool wraps its Markdown preview in standalone delimiters. Keep any
  # unrecognized messages visible and preserve delimiters inside the notes.
  local -a sections=()
  local section content
  for section in changes notes; do
    content=$(awk -v section="$section" '
      {
        gsub(sprintf("%c", 27) "\\[[0-9;]*m", "")
        lines[NR]=$0
        if ($0 == "---") {
          if (!first) first=NR
          last=NR
        }
      }
      END {
        for (i=1; i<=NR; i++) {
          in_notes=(first && last>first && i>first && i<last)
          if (section == "notes") {
            if (in_notes) print lines[i]
          } else if (!in_notes && !(last>first && (i==first || i==last))) {
            line=lines[i]
            if (line ~ /bumping version in /) {
              sub(/^.*bumping version in /, "Bump version in ", line)
            } else if (line ~ /outputting changes to /) {
              sub(/^.*outputting changes to /, "Update ", line)
            }
            if (line ~ /[^[:space:]]/) print line
          }
        }
      }
    ' "$preview_file") || return 1
    sections+=("$content")
  done

  gum style --foreground '#b4befe' --bold --padding '0 2' -- 'Planned changes' || return 1
  if [[ -n "${sections[0]}" ]]; then
    _verg_message '#cdd6f4' "${sections[0]}" || return 1
  else
    _verg_message '#9399b2' 'No changes reported by the release tool.' || return 1
  fi
  _verg_heading 'Release Notes Preview' || return 1
  if [[ -n "${sections[1]}" ]]; then
    printf '%s\n' "${sections[1]}" | gum format --type markdown || return 1
  else
    _verg_message '#9399b2' 'No release notes reported by the release tool.' || return 1
  fi
)

function _verg_release_prompt() (
  export CLICOLOR_FORCE=1
  local -a buttons=(Release Options Cancel) active=() inactive=() row
  local label selected_button unselected_button selected=0 key sequence choice
  local size columns padding='0 3'
  size=$(stty size 2>/dev/null) || size='24 80'
  columns=${size##* }
  [[ "$columns" -ge 43 || "$columns" -eq 0 ]] || padding='0 1'
  for label in "${buttons[@]}"; do
    selected_button=$(gum style --padding "$padding" \
      --foreground '#1e1e2e' --background '#b4befe' -- "$label" </dev/null) || return 1
    unselected_button=$(gum style --padding "$padding" \
      --foreground "${GUM_CONFIRM_UNSELECTED_FOREGROUND-254}" \
      --background "${GUM_CONFIRM_UNSELECTED_BACKGROUND-235}" \
      -- "$label" </dev/null) || return 1
    active+=("$selected_button")
    inactive+=("$unselected_button")
  done

  local prompt help='' separator part hint action
  local help_text='←→ toggle • enter submit • y Release • o Options • n Cancel'
  prompt=$(gum style --foreground '#b4befe' \
    --background "${GUM_CONFIRM_PROMPT_BACKGROUND-}" \
    -- 'Create this release?' </dev/null) || return 1
  if [[ ${GUM_CONFIRM_SHOW_HELP:-true} != false &&
        ( "$columns" -ge ${#help_text} || "$columns" -eq 0 ) ]]; then
    separator=$(gum style --foreground '#3c3c3c' -- ' • ' </dev/null) || return 1
    for part in '←→ toggle' 'enter submit' 'y Release' 'o Options' 'n Cancel'; do
      hint=$(gum style --foreground '#626262' -- "${part%% *}" </dev/null) || return 1
      action=$(gum style --foreground '#4a4a4a' -- "${part#* }" </dev/null) || return 1
      help+="${help:+$separator}$hint $action"
    done
  fi

  printf ' %s\n\n' "$prompt" >&2
  if [[ -n "$help" ]]; then
    printf '\n\n%s\033[2A\r' "$help" >&2
  fi
  # The cursor stays on the button row, two lines below the prompt.
  trap 'printf "\r\033[2A\033[J" >&2' EXIT
  while true; do
    row=("${inactive[@]}")
    row[selected]=${active[selected]}
    printf '\r\033[2K %s  %s  %s' "${row[@]}" >&2
    IFS= read -rsn1 key || return 1
    case "$key" in
      '') choice=${buttons[selected]}; break ;;
      y|Y) choice=Release; break ;;
      o|O) choice=Options; break ;;
      n|N) choice=Cancel; break ;;
      $'\t') selected=$(((selected + 1) % 3)) ;;
      $'\e')
        IFS= read -rsn2 -t 0.1 sequence || sequence=''
        case "$sequence" in
          '[D'|'OD'|'[Z') selected=$(((selected + 2) % 3)) ;;
          '[C'|'OC') selected=$(((selected + 1) % 3)) ;;
          '') return 1 ;;
        esac
        ;;
    esac
  done
  printf '%s\n' "$choice"
)

function _verg_confirm_release() {
  _verg_release_prompt </dev/tty
}

function _verg_release_option() {
  local choice version
  local number='(0|[1-9][0-9]*)'
  local prerelease="($number|[0-9]*[a-zA-Z-][0-9a-zA-Z-]*)"
  local semver="^v?$number\.$number\.$number"
  semver+="(-$prerelease(\.$prerelease)*)?(\+[0-9a-zA-Z-]+(\.[0-9a-zA-Z-]+)*)?$"

  while choice=$(gum choose --header 'Release options' \
    --header.foreground '#b4befe' --cursor.foreground '#b4befe' \
    'Exact version' Major Minor Patch Back); do
    case "$choice" in
      'Exact version')
        while version=$(gum input --header 'Enter the release version' \
          --placeholder '1.2.3' --header.foreground '#b4befe'); do
          if [[ "$version" =~ $semver ]]; then
            printf '%s\n' "$version"
            return 0
          fi
          _verg_message '#f38ba8' 'Enter a valid semantic version (e.g. 1.2.3).' >&2
        done
        ;;
      Major) printf '%s\n' major; return 0 ;;
      Minor) printf '%s\n' minor; return 0 ;;
      Patch) printf '%s\n' patch; return 0 ;;
      *) return 1 ;;
    esac
  done
  return 1
}

function verg() {
  local repo_root
  repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || {
    _verg_message '#f38ba8' 'Error: Run verg inside a Git repository.' >&2
    return 1
  }

  local cwd
  cwd=$(pwd -P)
  if [[ "$cwd" != "$repo_root" ]]; then
    _verg_message '#f9e2af' 'Current directory is not the repository root.' "$repo_root"
    if ! gum confirm --prompt.foreground '#b4befe' \
      --selected.background '#b4befe' --selected.foreground '#1e1e2e' \
      --affirmative Continue --negative Cancel 'Continue from the repository root?'; then
      _verg_message '#9399b2' 'Release cancelled.'
      return 1
    fi
    if ! cd "$repo_root"; then
      _verg_message '#f38ba8' "Error: Could not change directory to $repo_root." >&2
      return 1
    fi
  fi

  local branch branch_choice
  branch=$(git branch --show-current) || return 1
  branch=${branch:-detached HEAD}
  if [[ "$branch" != main ]]; then
    _verg_message '#f9e2af' "Current branch: $branch" 'Releases normally run from main.'
    branch_choice=$(gum choose --header 'Choose how to continue' \
      --header.foreground '#b4befe' --cursor.foreground '#b4befe' \
      'Switch to main' "Run anyway on $branch" Cancel) || return 1
    case "$branch_choice" in
      'Switch to main')
        _verg_run 'Switching to main...' 'Using branch main.' \
          'Could not switch to main. Release creation was not attempted.' git switch main || return 1
        branch=main
        ;;
      "Run anyway on $branch") ;;
      *) _verg_message '#9399b2' 'Release cancelled.'; return 1 ;;
    esac
  fi

  _verg_heading 'Release Preview' "Repository  ${repo_root##*/}" "Branch      $branch" || return 1
  local -a args=("$@") base_args=() positional_args=()
  local release_override=0 option_index
  # Keep caller arguments intact until a menu choice replaces the override.
  for ((option_index = 0; option_index < ${#args[@]}; option_index++)); do
    case "${args[option_index]}" in
      --release-as|--releaseAs|-r)
        release_override=1
        option_index=$((option_index + 1))
        ;;
      --release-as=*|--releaseAs=*|-r=*) release_override=1 ;;
      --)
        positional_args=("${args[@]:option_index}")
        break
        ;;
      *) base_args+=("${args[option_index]}") ;;
    esac
  done
  if [[ "$release_override" -eq 0 ]] &&
    ! git describe --tags --abbrev=0 >/dev/null 2>&1; then
    args=("${base_args[@]}" --release-as 0.0.1 "${positional_args[@]}")
    _verg_message '#f9e2af' 'No reachable tag found; previewing version 0.0.1.'
  fi
  _verg_preview "${args[@]}" || return 1

  local zensical_config=zensical.toml zensical_cmd=zensical
  _verg_heading 'Ready To Release' || return 1
  if [[ -f "$zensical_config" ]]; then
    _verg_message '#cdd6f4' 'Build documentation and commit updated site output.'
  fi
  _verg_message '#cdd6f4' 'Create the release commit and tag, then push both.' \
    'Create a GitHub draft if changelog notes are available; do not publish it.'
  local release_choice release_version
  while true; do
    release_choice=$(_verg_confirm_release) || release_choice=Cancel
    case "$release_choice" in
      Release) break ;;
      Options)
        if release_version=$(_verg_release_option); then
          args=("${base_args[@]}" --release-as "$release_version"
            "${positional_args[@]}")
          _verg_preview "${args[@]}" || return 1
        fi
        ;;
      *)
        _verg_message '#9399b2' 'Release cancelled. No release was created.'
        return 0
        ;;
    esac
  done

  _verg_heading 'Release Progress' || return 1
  if [[ -f "$zensical_config" ]]; then
    if [[ -x .venv/bin/zensical ]]; then
      zensical_cmd=.venv/bin/zensical
    elif ! command -v zensical >/dev/null 2>&1; then
      _verg_message '#f38ba8' 'Error: Install Zensical or create .venv/bin/zensical before releasing.' >&2
      return 1
    fi
    _verg_run 'Building documentation...' 'Documentation built.' \
      'Documentation build failed. Release creation was not attempted.' \
      "$zensical_cmd" build --clean || return 1
    if [[ -n "$(git status --porcelain -- site)" ]]; then
      _verg_run 'Staging documentation...' 'Documentation staged.' \
        'Could not stage documentation. Release creation was not attempted.' \
        git add -A -- site || return 1
      _verg_run 'Committing documentation...' 'Documentation changes committed.' \
        'Could not commit documentation. Release creation was not attempted.' \
        git commit -m 'build(site): build zensical docs site' || return 1
    else
      _verg_message '#9399b2' 'Documentation up to date; no site commit needed.'
    fi
  fi

  local tags_before release_tags latest_tag tag
  tags_before=$(git tag --list) || return 1
  _verg_message '#cdd6f4' 'Creating release...' || return 1
  if npx --package=commit-and-tag-version -- commit-and-tag-version "${args[@]}"; then
    _verg_message '#a6e3a1' 'Release command completed.' || true
  else
    _verg_message '#f38ba8' \
      'Error: Release command failed. Pushes were not attempted; inspect local changes before retrying.' >&2
    return 1
  fi
  release_tags=$(git tag --points-at HEAD) || return 1
  latest_tag=''
  # Only select a tag created by this invocation on the release commit.
  while IFS= read -r tag; do
    [[ -n "$tag" ]] || continue
    if [[ $'\n'"$tags_before"$'\n' != *$'\n'"$tag"$'\n'* ]]; then
      if [[ -n "$latest_tag" ]]; then
        _verg_message '#f38ba8' 'Error: Multiple new release tags found. Pushes were not attempted.' >&2
        return 1
      fi
      latest_tag="$tag"
    fi
  done <<< "$release_tags"
  if [[ -z "$latest_tag" ]]; then
    _verg_message '#f38ba8' 'Error: No new release tag found on HEAD. Pushes were not attempted.' >&2
    return 1
  fi
  _verg_message '#a6e3a1' "Release tag: $latest_tag"
  _verg_run 'Pushing commits...' 'Commits pushed.' \
    "Commit push failed. Release $latest_tag exists locally; draft creation was not attempted." \
    git push || return 1
  _verg_run 'Pushing release tag...' "Release tag $latest_tag pushed." \
    'Tag push failed. The commit push completed; draft creation was not attempted.' \
    git -c push.followTags=false push origin "refs/tags/$latest_tag:refs/tags/$latest_tag" || return 1

  local changelog_file=CHANGELOG.md notes_file release_url_file
  local created_release_url='' release_edit_url='' line release_status=0
  if [[ ! -f "$changelog_file" ]]; then
    _verg_heading 'Release Pushed' "Tag  $latest_tag"
    _verg_message '#f9e2af' "$changelog_file not found; GitHub draft skipped."
    return 0
  fi
  notes_file=$(mktemp) || return 1
  if ! awk '
    BEGIN { found_release=0 }
    /^## / {
      if (!found_release) {
        if ($0 ~ /^## \[Unreleased\]/) { print; next }
        found_release=1
        print
        next
      }
      exit
    }
    { print }
    END { if (!found_release) exit 1 }
  ' "$changelog_file" > "$notes_file"; then
    _verg_heading 'Release Pushed' "Tag  $latest_tag"
    _verg_message '#f9e2af' "No release section found in $changelog_file; GitHub draft skipped."
    rm -f "$notes_file"
    return 0
  fi
  if [[ ! -s "$notes_file" ]]; then
    _verg_heading 'Release Pushed' "Tag  $latest_tag"
    _verg_message '#f9e2af' "No release notes found in $changelog_file; GitHub draft skipped."
    rm -f "$notes_file"
    return 0
  fi
  if ! release_url_file=$(mktemp); then
    rm -f "$notes_file"
    return 1
  fi

  if _verg_run 'Creating GitHub draft...' 'GitHub draft created; not published.' \
    'GitHub draft creation failed. The release commit and tag have already been pushed.' \
    bash -c 'exec gh release create "$1" --notes-file "$2" -d > "$3"' _ \
      "$latest_tag" "$notes_file" "$release_url_file"; then
    while IFS= read -r line; do
      case "$line" in
        https://*|http://*) created_release_url="$line" ;;
      esac
    done < "$release_url_file"
    case "$created_release_url" in
      */releases/tag/*) release_edit_url=${created_release_url/\/releases\/tag\//\/releases\/edit\/} ;;
      */releases/edit/*) release_edit_url="$created_release_url" ;;
      *)
        _verg_message '#f9e2af' 'Draft created, but its URL could not be determined. Browser opening skipped.' >&2
        release_status=1
        ;;
    esac
    if [[ -n "$release_edit_url" ]]; then
      if _verg_run 'Waiting to open draft...' 'Draft ready to open.' \
        'Could not wait to open the draft. The draft already exists.' sleep 4; then
        _verg_open_draft "$release_edit_url" || release_status=$?
      else
        release_status=$?
      fi
    fi
    if [[ "$release_status" -eq 0 ]]; then
      _verg_heading 'Release Complete' "Tag      $latest_tag" \
        'Commits  Pushed' 'Tag      Pushed' 'GitHub   Draft created'
    else
      _verg_heading 'Release Pushed' "Tag     $latest_tag" 'GitHub  Draft created'
    fi
    _verg_message '#9399b2' 'Draft saved; not published.'
    if [[ -n "$created_release_url" ]]; then
      _verg_message '#b4befe' "$created_release_url"
    fi
  else
    release_status=$?
  fi
  rm -f "$release_url_file" "$notes_file" || {
    [[ "$release_status" -ne 0 ]] || release_status=1
  }
  return "$release_status"
}
