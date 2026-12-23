#!/usr/bin/env bash
# Do the tests notice when a control gets weaker? This breaks one control at a
# time, runs that module's tests, and fails if they still pass.
# Run "terraform init -backend=false" in terraform/ and each module first.
set -euo pipefail
cd "$(dirname "$0")/.."

backup="$(mktemp)"
target=""
restore() { if [[ -n "$target" ]]; then cp "$backup" "$target"; target=""; fi; }
trap restore EXIT

missed=0
sabotage() {
  local what="$1" dir="$2" edit="$3" output

  target="$dir/main.tf"
  cp "$target" "$backup"
  perl -0pi -e "$edit" "$target"
  if cmp -s "$target" "$backup"; then
    echo "BROKEN  $what: the edit no longer matches the code"
    missed=1
  else
    output="$(terraform -chdir="$dir" test -no-color 2>&1 || true)"
    if grep -q "Test assertion failed" <<< "$output"; then
      echo "CAUGHT  $what"
    else
      echo "MISSED  $what"
      tail -n 20 <<< "$output"
      missed=1
    fi
  fi
  restore
}

m=terraform/modules
sabotage "Google APIs resolve to the wrong range"       $m/network              's/"199\.36\.153\.4", /"199.36.153.8", /'
sabotage "image registries go over the internet"        $m/network              's/    pkg-dev .*\n//'
sabotage "flow logs are gone"                           $m/network              's/  log_config \{\n    aggregation_interval.*?\n  \}\n//s'
sabotage "signing key sits in software"                 $m/kms                  's/(EC_SIGN_P256_SHA256"\n\s*protection_level = )var\.protection_level/$1"SOFTWARE"/'
sabotage "nodes run as the default service account"     $m/gke-autopilot        's/      service_account   = .*\n//'
sabotage "nodes get the Editor role"                    $m/gke-autopilot        's/roles\/container\.defaultNodeServiceAccount/roles\/editor/'
sabotage "nodes get public IPs"                         $m/gke-autopilot        's/enable_private_nodes    = true/enable_private_nodes    = false/'
sabotage "other Google Cloud customers reach the API"   $m/gke-autopilot        's/gcp_public_cidrs_access_enabled = false/gcp_public_cidrs_access_enabled = true/'
sabotage "anonymous requests are allowed"               $m/gke-autopilot        's/mode = "LIMITED"/mode = "ENABLED"/'
sabotage "roles can go to everyone with a login"        $m/gke-autopilot        's/(system_authenticated\s+= )false/$1true/'
sabotage "Secrets are stored without your key"          $m/gke-autopilot        's/state    = "ENCRYPTED"/state    = "DECRYPTED"/'
sabotage "any image may run"                            $m/binary-authorization 's/"REQUIRE_ATTESTATION"/"ALWAYS_ALLOW"/'
sabotage "model server can overwrite the weights"       $m/ai-workload          's/storage\.objectViewer/storage.objectAdmin/'
sabotage "every Pod can read the weights"               $m/ai-workload          's/subject\/ns\/\$\{var\.namespace\}\/sa\/\$\{var\.service_account\}/*/'
sabotage "any repository can sign images"               $m/image-pipeline       's/    "assertion\.repository_id == .*\n//'
sabotage "pull requests can sign images"                $m/image-pipeline       's/    "assertion\.ref == .*\n//'
sabotage "image tags can move"                          $m/image-pipeline       's/immutable_tags = true/immutable_tags = false/'
sabotage "prompt injection filter is off"               $m/prompt-screening     's/(pi_and_jailbreak_filter_settings \{\n\s+filter_enforcement = )"ENABLED"/$1"DISABLED"/'
sabotage "bad prompts are only recorded"                $m/prompt-screening     's/var\.enforce \? "INSPECT_AND_BLOCK" : //'
sabotage "prompts end up in the logs"                   $m/prompt-screening     's/log_sanitize_operations(\s+)= var\.log_prompts/log_sanitize_operations$1= true/'
sabotage "nobody hears about breakglass"                $m/security-alerts      's/    breakglass = \{.*?\n    \}\n//s'
sabotage "bucket writes aren't logged"                  $m/security-alerts      's/log_type = "DATA_WRITE"/log_type = "DATA_READ"/'

if [[ $missed -ne 0 ]]; then
  echo "At least one weakened control went unnoticed."
  exit 1
fi
echo "Every weakened control was caught."
