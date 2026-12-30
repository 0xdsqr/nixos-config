# Bump the pinned versions/hashes of agent packages and tracked flake inputs.
#   update-pins [claude-code|codex|opencode|pi|t3code|hermes|tyto|skills|inputs|all]

const FAKE = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="

const SKILL_INPUTS = ["i-have-adhd" "effect-skills"]

# Flake inputs that should always track upstream: the skill inputs, Rex,
# Helium, and the Homebrew/Datadog taps that pin cask and brew versions
# (Grok Bot, Claude, ChatGPT, CodexBar, ...). Everything else (nixpkgs,
# home-manager, ...) moves through the update-flakes PR.
const TRACKED_INPUTS = [
  "i-have-adhd"
  "effect-skills"
  "rex"
  "helium"
  "homebrew-core"
  "homebrew-cask"
  "datadog-lapdog"
  "datadog-pup"
]

def repo-root [] { ^git rev-parse --show-toplevel | str trim }

def gh-json [path: string] {
  let token = ($env.GH_TOKEN? | default "")
  if ($token | is-empty) {
    http get $"https://api.github.com/($path)"
  } else {
    http get --headers { Authorization: $"Bearer ($token)" } $"https://api.github.com/($path)"
  }
}

# First `key = "value"` string in a nix file.
def nix-field [file: string, key: string] {
  open --raw $file
  | lines
  | where {|ln| ($ln | str trim) | str starts-with $"($key) = \""}
  | get 0
  | parse --regex '"(?<v>[^"]*)"'
  | get v.0
}

# Replace the first `key = "..."` string in a nix file.
def replace-field [file: string, key: string, val: string] {
  let ls = (open --raw $file | lines)
  let idx = ($ls | enumerate | where {|r| ($r.item | str trim) | str starts-with $"($key) = \""} | get index.0)
  let newline = ($ls | get $idx | str replace --regex '"[^"]*"' $"\"($val)\"")
  $"($ls | update $idx $newline | str join "\n")\n" | save --force --raw $file
}

# Pull `got: sha256-...` out of a nix fixed-output hash-mismatch error.
def parse-got [text: string] {
  let matches = ($text
  | lines
  | where {|ln| $ln =~ 'got:'}
  | parse --regex 'got:\s*(?<h>sha256-[A-Za-z0-9+/=]*)')
  if ($matches | is-empty) {
    error make { msg: "Nix did not report a fixed-output hash mismatch" }
  }
  $matches | get h.0
}

# fetchFromGitHub hash via nix-prefetch-github (on PATH via the package wrapper).
def gh-prefetch [owner: string, repo: string, rev: string] {
  ^nix-prefetch-github --rev $rev $owner $repo | from json | get hash
}

# Build an attr with a fake hash in place and recover the real one from the error.
def build-got [attr: string] {
  let res = (do { ^nix build $"(repo-root)#($attr)" --no-link } | complete)
  let output = ($res.stdout + $res.stderr)
  try {
    parse-got $output
  } catch {
    # Show why the build failed instead of only saying no hash came back.
    let tail = ($output | lines | last 25 | str join "\n")
    error make { msg: $"Nix did not report a fixed-output hash mismatch for ($attr):\n($tail)" }
  }
}

def update-claude-code [] {
  let file = $"(repo-root)/packages/agents/claude-code/package.nix"
  let base = "https://downloads.claude.ai/claude-code-releases"
  let latest = (http get $"($base)/latest" | into string | str trim)
  let current = (nix-field $file "version")
  if $latest == $current {
    print $"claude-code up to date \(($current)\)"
  } else {
    print $"claude-code ($current) -> ($latest)"
  }
  let manifest = (http get $"($base)/($latest)/manifest.zst.json")
  for plat in [darwin-arm64 darwin-x64 linux-arm64 linux-x64] {
    let entry = ($manifest.platforms | get $plat)
    if $entry.binary != "claude.zst" {
      error make { msg: $"Unexpected Claude artifact for ($plat): ($entry.binary)" }
    }
    replace-field $file $plat $entry.checksum
  }
  replace-field $file "version" $latest
}

def update-codex [] {
  let file = $"(repo-root)/packages/agents/codex/cli.nix"
  let targets = {
    aarch64-darwin: "aarch64-apple-darwin"
    x86_64-linux: "x86_64-unknown-linux-musl"
    aarch64-linux: "aarch64-unknown-linux-musl"
  }
  # Newest stable release whose prebuilt packages are already uploaded for every target.
  let assets = ($targets | values | each {|t| $"codex-package-($t).tar.gz"})
  let latest = (
    gh-json "repos/openai/codex/releases?per_page=30"
    | where {|r| (not $r.prerelease) and ($r.tag_name =~ '^rust-v[0-9]+\.[0-9]+\.[0-9]+$')}
    | where {|r| $assets | all {|a| $a in ($r.assets | get name)}}
    | get tag_name
    | each {|t| $t | str replace 'rust-v' ''}
    | sort --natural
    | last
  )
  let current = (nix-field $file "version")
  if $latest == $current {
    print $"codex up to date \(($current)\)"
    return
  }
  print $"codex ($current) -> ($latest)"
  replace-field $file "version" $latest
  $targets | transpose system target | each {|row|
    let url = $"https://github.com/openai/codex/releases/download/rust-v($latest)/codex-package-($row.target).tar.gz"
    replace-field $file $row.system (^nix store prefetch-file --json $url | from json | get hash)
  } | ignore
}

def update-pi [] {
  let pkg = $"(repo-root)/packages/agents/pi/package.nix"

  let tag = (gh-json "repos/earendil-works/pi/releases/latest" | get tag_name)
  let version = ($tag | str replace --regex '^v' '')
  let cur = (nix-field $pkg "version")
  if $version == $cur {
    print $"pi-coding-agent up to date \(($cur)\)"
  } else {
    print $"pi-coding-agent ($cur) -> ($version)"
    replace-field $pkg "version" $version
    replace-field $pkg "hash" (gh-prefetch "earendil-works" "pi" $tag)
    let model_data_url = $"https://registry.npmjs.org/@earendil-works/pi-ai/-/pi-ai-($version).tgz"
    let model_data_hash = (^nix store prefetch-file --json $model_data_url | from json | get hash)
    replace-field $pkg "modelDataHash" $model_data_hash
    replace-field $pkg "npmDepsHash" $FAKE
    replace-field $pkg "npmDepsHash" (build-got "pi")
  }
}

def update-opencode [] {
  let system = (^nix eval --impure --raw --expr builtins.currentSystem | str trim)
  if $system != "aarch64-darwin" {
    error make { msg: $"OpenCode pin refresh requires aarch64-darwin, got ($system)" }
  }
  print "updating OpenCode upstream flake"
  ^nix flake update --flake (repo-root) opencode
  let file = $"(repo-root)/packages/agents/opencode/pins.nix"
  let latest = (^nix eval --raw $"(repo-root)#packages.aarch64-darwin.opencode.version" | str trim)
  let current = (nix-field $file "version")
  if $latest == $current {
    print $"opencode up to date \(($current)\)"
    return
  }
  print $"opencode ($current) -> ($latest)"
  replace-field $file "version" $latest
  replace-field $file "hash" $FAKE
  replace-field $file "hash" (build-got "packages.aarch64-darwin.opencode")
}

def update-t3code [] {
  let file = $"(repo-root)/packages/agents/t3code/package.nix"
  # Follow the nightly channel: the newest published release, prereleases
  # included. GitHub lists releases newest first.
  let tag = (gh-json "repos/pingdotgg/t3code/releases?per_page=20" | where draft == false | first | get tag_name)
  let latest = ($tag | str replace --regex '^v' '')
  let current = (nix-field $file "version")
  if $latest == $current {
    print $"t3code up to date \(($current)\)"
    return
  }

  print $"t3code ($current) -> ($latest)"
  let original = (open --raw $file)
  try {
    replace-field $file "version" $latest
    replace-field $file "hash" (gh-prefetch "pingdotgg" "t3code" $tag)
    # Build the pnpm this release pins; nixpkgs' pnpm can lag behind it.
    let manifest = (http get --raw $"https://raw.githubusercontent.com/pingdotgg/t3code/($tag)/package.json" | from json)
    let pnpm = ($manifest.packageManager | str replace --regex '^pnpm@' '' | split row '+' | first)
    if $pnpm != (nix-field $file "pnpmVersion") {
      print $"t3code pnpm -> ($pnpm)"
      replace-field $file "pnpmVersion" $pnpm
      replace-field $file "pnpmSrcHash" (gh-prefetch "pnpm" "pnpm" $"v($pnpm)")
      replace-field $file "pnpmCargoHash" $FAKE
      replace-field $file "pnpmCargoHash" (build-got "t3code.pnpm.cargoDeps")
    }
    replace-field $file "pnpmDepsHash" $FAKE
    replace-field $file "pnpmDepsHash" (build-got "t3code.unwrapped.pnpmDeps")
    replace-field $file "cargoHash" $FAKE
    replace-field $file "cargoHash" (build-got "t3code.resourceMonitor.cargoDeps")
  } catch {|err|
    $original | save --force --raw $file
    error make { msg: $"T3 Code update failed; restored previous pins: ($err.msg)" }
  }
}

def update-skills [] {
  print "updating agent skill inputs"
  ^nix flake update --flake (repo-root) ...$SKILL_INPUTS
}

# Hermes tracks its latest stable release tag (never `main` or canaries).
def update-hermes [] {
  let file = $"(repo-root)/flake.nix"
  let tag = (gh-json "repos/NousResearch/hermes-agent/releases/latest" | get tag_name)
  let pattern = 'github:NousResearch/hermes-agent(/[^"]*)?"'
  let source = (open --raw $file)
  let current = ($source | parse --regex 'github:NousResearch/hermes-agent/(?<tag>[^"]*)"' | get tag.0? | default "main")
  if $current == $tag {
    print $"hermes-agent up to date \(($current)\)"
  } else {
    print $"hermes-agent ($current) -> ($tag)"
    $source | str replace --regex $pattern $"github:NousResearch/hermes-agent/($tag)\"" | save --force --raw $file
  }
  ^nix flake update --flake (repo-root) hermes-agent
}

# Tyto tracks its latest release tag, so work on its `main` never lands here.
def update-tyto [] {
  let file = $"(repo-root)/flake.nix"
  let tag = (gh-json "repos/0xdsqr/tyto/releases/latest" | get tag_name)
  let source = (open --raw $file)
  let current = ($source | parse --regex 'github:0xdsqr/tyto/(?<tag>[^"]*)"' | get tag.0)
  if $current == $tag {
    print $"tyto up to date \(($current)\)"
    return
  }
  print $"tyto ($current) -> ($tag)"
  $source | str replace $"github:0xdsqr/tyto/($current)\"" $"github:0xdsqr/tyto/($tag)\"" | save --force --raw $file
  ^nix flake update --flake (repo-root) tyto
}

def update-inputs [] {
  print $"updating tracked flake inputs: ($TRACKED_INPUTS | str join ', ')"
  ^nix flake update --flake (repo-root) ...$TRACKED_INPUTS
}

# Run every updater. One broken package must not hold back the others, so a
# failure is recorded and the rest still run. With UPDATE_PINS_FAILURES set,
# the failed names are written there and the command exits cleanly, so CI can
# commit what did update and then fail the run; otherwise it errors at the end.
def update-all [] {
  let updaters = [
    { name: "claude-code", run: {|| update-claude-code } }
    { name: "codex", run: {|| update-codex } }
    { name: "opencode", run: {|| update-opencode } }
    { name: "pi", run: {|| update-pi } }
    { name: "t3code", run: {|| update-t3code } }
    { name: "hermes", run: {|| update-hermes } }
    { name: "tyto", run: {|| update-tyto } }
    { name: "inputs", run: {|| update-inputs } }
  ]
  let failed = ($updaters | each {|updater|
    try {
      do $updater.run
      null
    } catch {|err|
      print --stderr $"($updater.name) update failed: ($err.msg)"
      $updater.name
    }
  } | compact)

  if ($failed | is-empty) { return }
  let summary = $"updates failed: ($failed | str join ', ')"
  let report = ($env.UPDATE_PINS_FAILURES? | default "")
  if ($report | is-empty) {
    error make { msg: $summary }
  }
  $failed | str join "\n" | save --force $report
  print --stderr $summary
}

def main [pkg: string = "all"] {
  match $pkg {
    "claude-code" => { update-claude-code }
    "codex" => { update-codex }
    "opencode" => { update-opencode }
    "pi" => { update-pi }
    "t3code" => { update-t3code }
    "skills" => { update-skills }
    "hermes" => { update-hermes }
    "tyto" => { update-tyto }
    "inputs" => { update-inputs }
    "all" => { update-all }
    _ => {
      print "usage: update-pins [claude-code|codex|opencode|pi|t3code|hermes|tyto|skills|inputs|all]"
      exit 1
    }
  }
}
