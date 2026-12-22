#!/bin/bash
# Test harness for packaging/libexec/asus-fan-mode-persist.
set -uo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
helper="$root/packaging/libexec/asus-fan-mode-persist"
tmp_root=""
cleanup() {
  if [[ -n $tmp_root && -d $tmp_root ]]; then
    chmod -R u+rwX -- "$tmp_root" 2>/dev/null || true
    rm -rf -- "$tmp_root" 2>/dev/null || true
  fi
}
trap cleanup EXIT

tmp_root="$(mktemp -d "${TMPDIR:-/tmp}/asus-fan-mode-persist-test.XXXXXX")" || {
  printf 'failed to create temporary directory\n' >&2
  exit 1
}
if [[ ! -x $helper ]]; then
  printf 'helper not found or not executable: %s\n' "$helper" >&2
  exit 1
fi

pass_count=0
fail_count=0
pass() {
  pass_count=$((pass_count + 1))
  printf 'ok - %s\n' "$1"
}
fail() {
  fail_count=$((fail_count + 1))
  printf 'not ok - %s\n' "$1" >&2
}

helper_status=0
stdout_file="$tmp_root/helper.stdout"
stderr_file="$tmp_root/helper.stderr"
attr_path=""
state_dir=""
case_dir=""
case_index=0

run_helper() {
  local attr=$1 state=$2
  shift 2
  : >"$stdout_file"
  : >"$stderr_file"
  helper_status=0
  ASUS_FAN_BOOST_MODE_PATH="$attr" STATE_DIRECTORY="$state" \
    "$helper" "$@" >"$stdout_file" 2>"$stderr_file" || helper_status=$?
}

start_case() {
  local name=$1
  case_index=$((case_index + 1))
  case_dir="$tmp_root/case-$case_index-$name"
  mkdir -p -- "$case_dir"
  attr_path="$case_dir/fan_boost_mode"
  state_dir="$case_dir/state"
}

assert_status() {
  local expected=$1 desc=$2
  if [[ $helper_status -eq $expected ]]; then
    pass "$desc"
  else
    fail "$desc (expected exit $expected, got $helper_status; stderr: $(cat -- "$stderr_file" 2>/dev/null))"
  fi
}

assert_nonzero_status() {
  local desc=$1
  if [[ $helper_status -ne 0 ]]; then
    pass "$desc"
  else
    fail "$desc (expected non-zero exit, got 0)"
  fi
}

assert_file_eq() {
  local desc=$1 expected=$2 path=$3 actual
  if [[ ! -f $path ]]; then
    fail "$desc (file missing: $path)"
    return
  fi
  actual="$(cat -- "$path" 2>/dev/null; printf x)"
  actual=${actual%x}
  if [[ $actual == "$expected" ]]; then
    pass "$desc"
  else
    fail "$desc (expected $(printf '%q' "$expected"), got $(printf '%q' "$actual"))"
  fi
}

assert_contains() {
  local desc=$1 needle=$2 file=$3
  if grep -Fq -- "$needle" "$file" 2>/dev/null; then
    pass "$desc"
  else
    fail "$desc (missing '$needle' in: $(cat -- "$file" 2>/dev/null))"
  fi
}

assert_stdout_empty() {
  local desc=$1
  if [[ ! -s $stdout_file ]]; then
    pass "$desc"
  else
    fail "$desc (unexpected stdout: $(cat -- "$stdout_file" 2>/dev/null))"
  fi
}

assert_not_exists() {
  local desc=$1 path=$2
  if [[ ! -e $path && ! -L $path ]]; then
    pass "$desc"
  else
    fail "$desc (exists: $path)"
  fi
}

assert_is_dir() {
  local desc=$1 path=$2
  if [[ -d $path ]]; then
    pass "$desc"
  else
    fail "$desc (not a directory: $path)"
  fi
}

assert_dir_empty() {
  local desc=$1 dir=$2
  if [[ -d $dir ]] && [[ -z "$(ls -A -- "$dir" 2>/dev/null)" ]]; then
    pass "$desc"
  else
    fail "$desc (directory missing or not empty: $dir)"
  fi
}

assert_path_mode() {
  local desc=$1 path=$2 expected=$3 actual
  if [[ ! -e $path ]]; then
    fail "$desc (missing: $path)"
    return
  fi
  actual="$(stat -c '%a' -- "$path" 2>/dev/null)"
  if [[ $actual == "$expected" ]]; then
    pass "$desc"
  else
    fail "$desc (expected mode $expected, got ${actual:-none})"
  fi
}

assert_no_leftovers() {
  local desc=$1 dir=$2 entry name
  local -a leftovers=()
  if [[ -d $dir ]]; then
    for entry in "$dir"/* "$dir"/.*; do
      [[ -e $entry || -L $entry ]] || continue
      name=${entry##*/}
      [[ $name == . || $name == .. || $name == mode ]] && continue
      leftovers+=("$name")
    done
  fi
  if [[ ${#leftovers[@]} -eq 0 ]]; then
    pass "$desc"
  else
    fail "$desc (unexpected entries: ${leftovers[*]})"
  fi
}

test_save_valid() {
  start_case save-valid-0
  printf '0\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" save
  assert_status 0 "save 0: exits 0"
  assert_stdout_empty "save 0: stdout is empty"
  assert_file_eq "save 0: state contains 0" $'0\n' "$state_dir/mode"
  assert_path_mode "save 0: state file mode is 644" "$state_dir/mode" "644"
  assert_contains "save 0: logs saved mode" "saved mode 0" "$stderr_file"
  assert_no_leftovers "save 0: no temporary leftovers" "$state_dir"

  start_case save-valid-1
  mkdir -p -- "$state_dir"
  printf '2\n' >"$state_dir/mode"
  printf ' \t1 \t\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" save
  assert_status 0 "save 1 with whitespace: exits 0"
  assert_stdout_empty "save 1 with whitespace: stdout is empty"
  assert_file_eq "save 1 with whitespace: state contains 1" $'1\n' "$state_dir/mode"
  assert_path_mode "save 1 with whitespace: state file mode is 644" "$state_dir/mode" "644"
  assert_contains "save 1: logs saved mode" "saved mode 1" "$stderr_file"
  assert_no_leftovers "save 1: no temporary leftovers" "$state_dir"

  start_case save-valid-2
  printf '\t2  \n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" save
  assert_status 0 "save 2 with whitespace: exits 0"
  assert_stdout_empty "save 2 with whitespace: stdout is empty"
  assert_file_eq "save 2 with whitespace: state contains 2" $'2\n' "$state_dir/mode"
  assert_path_mode "save 2 with whitespace: state file mode is 644" "$state_dir/mode" "644"
  assert_contains "save 2: logs saved mode" "saved mode 2" "$stderr_file"
  assert_no_leftovers "save 2: no temporary leftovers" "$state_dir"
}

test_save_noop_and_replace_invalid() {
  start_case save-noop
  mkdir -p -- "$state_dir"
  printf '1\n' >"$state_dir/mode"
  printf '1\n' >"$attr_path"
  local inode_before inode_after
  inode_before="$(stat -c '%i' -- "$state_dir/mode")"
  run_helper "$attr_path" "$state_dir" save
  inode_after="$(stat -c '%i' -- "$state_dir/mode")"
  assert_status 0 "save no-op: exits 0"
  assert_stdout_empty "save no-op: stdout is empty"
  assert_file_eq "save no-op: state unchanged" $'1\n' "$state_dir/mode"
  assert_contains "save no-op: logs already saved" "already saved" "$stderr_file"
  if [[ $inode_before == "$inode_after" ]]; then
    pass "save no-op: state file was not rewritten"
  else
    fail "save no-op: state file was rewritten (inode $inode_before -> $inode_after)"
  fi
  assert_no_leftovers "save no-op: no temporary leftovers" "$state_dir"

  start_case save-replace-invalid
  mkdir -p -- "$state_dir"
  printf 'bogus\n' >"$state_dir/mode"
  printf '2\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" save
  assert_status 0 "save invalid state: exits 0"
  assert_stdout_empty "save invalid state: stdout is empty"
  assert_file_eq "save invalid state: replaced with 2" $'2\n' "$state_dir/mode"
  assert_path_mode "save invalid state: state file mode is 644" "$state_dir/mode" "644"
  assert_contains "save invalid state: logs saved mode" "saved mode 2" "$stderr_file"
  assert_no_leftovers "save invalid state: no temporary leftovers" "$state_dir"
}

test_save_retries_until_latest_is_stable() {
  start_case save-retry
  mkdir -p -- "$state_dir" "$case_dir/bin"
  printf '1\n' >"$attr_path"
  local real_mv marker="$case_dir/flipped" bin_dir="$case_dir/bin"
  real_mv="$(command -v mv)"
  cat >"$bin_dir/mv" <<EOF
#!/bin/bash
"$real_mv" "\$@" || exit \$?
if [[ ! -e $(printf '%q' "$marker") ]]; then
  : >$(printf '%q' "$marker")
  printf '2\n' >$(printf '%q' "$attr_path")
fi
EOF
  chmod +x -- "$bin_dir/mv"
  helper_status=0
  ASUS_FAN_BOOST_MODE_PATH="$attr_path" STATE_DIRECTORY="$state_dir" \
    PATH="$bin_dir:$PATH" "$helper" save >"$stdout_file" 2>"$stderr_file" || \
    helper_status=$?
  assert_status 0 "save retry: exits 0"
  assert_stdout_empty "save retry: stdout is empty"
  assert_file_eq "save retry: saved latest mode 2" $'2\n' "$state_dir/mode"
  assert_contains "save retry: logs saved mode 2" "saved mode 2" "$stderr_file"
  assert_no_leftovers "save retry: no temporary leftovers" "$state_dir"
}

test_save_creates_state_dir() {
  start_case save-create-dir
  printf '1\n' >"$attr_path"
  assert_not_exists "save create dir: state dir starts missing" "$state_dir"
  run_helper "$attr_path" "$state_dir" save
  assert_status 0 "save create dir: exits 0"
  assert_stdout_empty "save create dir: stdout is empty"
  assert_is_dir "save create dir: state dir exists" "$state_dir"
  assert_path_mode "save create dir: state dir mode is 755" "$state_dir" "755"
  assert_file_eq "save create dir: state contains 1" $'1\n' "$state_dir/mode"
  assert_path_mode "save create dir: state file mode is 644" "$state_dir/mode" "644"
  assert_no_leftovers "save create dir: no temporary leftovers" "$state_dir"
}

test_save_invalid_attribute() {
  local i raw label
  local -a invalid=("3" "01" "1.0" "-1" "" $'  \t\n' $'1\n2\n')
  local -a labels=("3" "01" "1.0" "-1" "empty" "whitespace-only" "multi-line")
  for i in "${!invalid[@]}"; do
    raw=${invalid[$i]}
    label=${labels[$i]}
    start_case "save-invalid-$label"
    mkdir -p -- "$state_dir"
    printf '2\n' >"$state_dir/mode"
    printf '%s' "$raw" >"$attr_path"
    run_helper "$attr_path" "$state_dir" save
    assert_status 1 "save invalid ($label): exits 1"
    assert_stdout_empty "save invalid ($label): stdout is empty"
    assert_file_eq "save invalid ($label): state unchanged" $'2\n' "$state_dir/mode"
    assert_contains "save invalid ($label): logs warning" "warning" "$stderr_file"
    assert_no_leftovers "save invalid ($label): no temporary leftovers" "$state_dir"
  done
}

test_save_missing_attribute() {
  start_case save-missing-attr
  mkdir -p -- "$state_dir"
  printf '1\n' >"$state_dir/mode"
  run_helper "$attr_path" "$state_dir" save
  assert_status 1 "save missing attr: exits 1"
  assert_stdout_empty "save missing attr: stdout is empty"
  assert_file_eq "save missing attr: state unchanged" $'1\n' "$state_dir/mode"
  assert_contains "save missing attr: logs warning" "warning" "$stderr_file"
  assert_no_leftovers "save missing attr: no temporary leftovers" "$state_dir"

  start_case save-missing-attr-no-state
  run_helper "$attr_path" "$state_dir" save
  assert_status 1 "save missing attr without state: exits 1"
  assert_stdout_empty "save missing attr without state: stdout is empty"
  assert_not_exists "save missing attr without state: state dir not created" "$state_dir"

  if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
    start_case save-unreadable-attr
    mkdir -p -- "$state_dir"
    printf '1\n' >"$state_dir/mode"
    printf '2\n' >"$attr_path"
    chmod 000 -- "$attr_path"
    run_helper "$attr_path" "$state_dir" save
    chmod 0644 -- "$attr_path"
    assert_status 1 "save unreadable attr: exits 1"
    assert_stdout_empty "save unreadable attr: stdout is empty"
    assert_file_eq "save unreadable attr: state unchanged" $'1\n' "$state_dir/mode"
    assert_contains "save unreadable attr: logs warning" "warning" "$stderr_file"
    assert_no_leftovers "save unreadable attr: no temporary leftovers" "$state_dir"
  fi
}

test_save_failures() {
  start_case save-parent-file
  printf '1\n' >"$attr_path"
  local blocker="$case_dir/blocker"
  local bad_state="$blocker/state"
  printf 'not a directory\n' >"$blocker"
  run_helper "$attr_path" "$bad_state" save
  assert_status 1 "save parent-is-file: exits 1"
  assert_stdout_empty "save parent-is-file: stdout is empty"
  assert_contains "save parent-is-file: logs warning" "warning" "$stderr_file"
  assert_not_exists "save parent-is-file: state not created" "$bad_state"

  start_case save-state-target-dir
  mkdir -p -- "$state_dir/mode"
  printf '1\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" save
  assert_status 1 "save state-target-is-dir: exits 1"
  assert_stdout_empty "save state-target-is-dir: stdout is empty"
  assert_contains "save state-target-is-dir: logs warning" "warning" "$stderr_file"
  assert_dir_empty "save state-target-is-dir: directory untouched" "$state_dir/mode"
  assert_no_leftovers "save state-target-is-dir: no temporary leftovers" "$state_dir"

  if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
    start_case save-unwritable-state
    mkdir -p -- "$state_dir"
    printf '0\n' >"$state_dir/mode"
    printf '2\n' >"$attr_path"
    chmod 0555 -- "$state_dir"
    run_helper "$attr_path" "$state_dir" save
    chmod 0755 -- "$state_dir"
    assert_status 1 "save unwritable state: exits 1"
    assert_stdout_empty "save unwritable state: stdout is empty"
    assert_file_eq "save unwritable state: state unchanged" $'0\n' "$state_dir/mode"
    assert_contains "save unwritable state: logs warning" "warning" "$stderr_file"
    assert_no_leftovers "save unwritable state: no temporary leftovers" "$state_dir"

    start_case save-unwritable-parent
    printf '1\n' >"$attr_path"
    local parent="$case_dir/readonly-parent"
    local missing_state="$parent/state"
    mkdir -p -- "$parent"
    chmod 0555 -- "$parent"
    run_helper "$attr_path" "$missing_state" save
    chmod 0755 -- "$parent"
    assert_status 1 "save unwritable parent: exits 1"
    assert_stdout_empty "save unwritable parent: stdout is empty"
    assert_contains "save unwritable parent: logs warning" "warning" "$stderr_file"
    assert_not_exists "save unwritable parent: state dir not created" "$missing_state"
  fi
}

test_restore_valid() {
  start_case restore-valid-0
  mkdir -p -- "$state_dir"
  printf '0\n' >"$state_dir/mode"
  printf '1\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" restore
  assert_status 0 "restore 0: exits 0"
  assert_stdout_empty "restore 0: stdout is empty"
  assert_file_eq "restore 0: attribute set to 0" $'0\n' "$attr_path"
  assert_contains "restore 0: logs restored mode" "restored mode 0" "$stderr_file"
  assert_file_eq "restore 0: state unchanged" $'0\n' "$state_dir/mode"
  assert_no_leftovers "restore 0: no temporary leftovers" "$state_dir"

  start_case restore-valid-1
  mkdir -p -- "$state_dir"
  printf ' \t1 \t\n' >"$state_dir/mode"
  printf '0\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" restore
  assert_status 0 "restore 1 with whitespace: exits 0"
  assert_stdout_empty "restore 1 with whitespace: stdout is empty"
  assert_file_eq "restore 1 with whitespace: attribute set to 1" $'1\n' "$attr_path"
  assert_contains "restore 1: logs restored mode" "restored mode 1" "$stderr_file"
  assert_no_leftovers "restore 1: no temporary leftovers" "$state_dir"

  start_case restore-valid-2
  mkdir -p -- "$state_dir"
  printf '\t2  \n' >"$state_dir/mode"
  printf '1\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" restore
  assert_status 0 "restore 2 with whitespace: exits 0"
  assert_stdout_empty "restore 2 with whitespace: stdout is empty"
  assert_file_eq "restore 2 with whitespace: attribute set to 2" $'2\n' "$attr_path"
  assert_contains "restore 2: logs restored mode" "restored mode 2" "$stderr_file"
  assert_no_leftovers "restore 2: no temporary leftovers" "$state_dir"
}

test_restore_invalid_state() {
  local i raw label
  local -a invalid=("3" "01" "1.0" "-1" "" $'  \t\n' $'1\n2\n')
  local -a labels=("3" "01" "1.0" "-1" "empty" "whitespace-only" "multi-line")
  for i in "${!invalid[@]}"; do
    raw=${invalid[$i]}
    label=${labels[$i]}
    start_case "restore-invalid-$label"
    mkdir -p -- "$state_dir"
    printf '%s' "$raw" >"$state_dir/mode"
    printf '0\n' >"$attr_path"
    run_helper "$attr_path" "$state_dir" restore
    assert_status 1 "restore invalid ($label): exits 1"
    assert_stdout_empty "restore invalid ($label): stdout is empty"
    assert_file_eq "restore invalid ($label): attribute unchanged" $'0\n' "$attr_path"
    assert_contains "restore invalid ($label): logs warning" "warning" "$stderr_file"
    assert_no_leftovers "restore invalid ($label): no temporary leftovers" "$state_dir"
  done
}

test_restore_missing_state() {
  start_case restore-missing-state
  mkdir -p -- "$state_dir"
  printf '1\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" restore
  assert_status 0 "restore missing state: exits 0"
  assert_stdout_empty "restore missing state: stdout is empty"
  assert_file_eq "restore missing state: attribute unchanged" $'1\n' "$attr_path"
  assert_contains "restore missing state: logs warning" "warning" "$stderr_file"
  assert_no_leftovers "restore missing state: no temporary leftovers" "$state_dir"

  start_case restore-missing-state-dir
  printf '1\n' >"$attr_path"
  assert_not_exists "restore missing state dir: state dir starts missing" "$state_dir"
  run_helper "$attr_path" "$state_dir" restore
  assert_status 0 "restore missing state dir: exits 0"
  assert_stdout_empty "restore missing state dir: stdout is empty"
  assert_file_eq "restore missing state dir: attribute unchanged" $'1\n' "$attr_path"
  assert_contains "restore missing state dir: logs warning" "warning" "$stderr_file"
  assert_not_exists "restore missing state dir: state dir not created" "$state_dir"

  if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
    start_case restore-unreadable-state
    mkdir -p -- "$state_dir"
    printf '2\n' >"$state_dir/mode"
    chmod 000 -- "$state_dir/mode"
    printf '1\n' >"$attr_path"
    run_helper "$attr_path" "$state_dir" restore
    chmod 0644 -- "$state_dir/mode"
    assert_status 1 "restore unreadable state: exits 1"
    assert_stdout_empty "restore unreadable state: stdout is empty"
    assert_file_eq "restore unreadable state: attribute unchanged" $'1\n' "$attr_path"
    assert_contains "restore unreadable state: logs warning" "warning" "$stderr_file"
    assert_no_leftovers "restore unreadable state: no temporary leftovers" "$state_dir"
  fi
}

test_restore_missing_attribute() {
  start_case restore-missing-attr
  mkdir -p -- "$state_dir"
  printf '1\n' >"$state_dir/mode"
  run_helper "$attr_path" "$state_dir" restore
  assert_status 1 "restore missing attribute: exits 1"
  assert_stdout_empty "restore missing attribute: stdout is empty"
  assert_not_exists "restore missing attribute: attribute still absent" "$attr_path"
  assert_contains "restore missing attribute: logs warning" "warning" "$stderr_file"
  assert_no_leftovers "restore missing attribute: no temporary leftovers" "$state_dir"
}

test_restore_unwritable_attribute() {
  if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
    printf 'skip - restore unwritable attribute requires non-root\n'
    return 0
  fi
  start_case restore-unwritable-attr
  mkdir -p -- "$state_dir"
  printf '2\n' >"$state_dir/mode"
  printf '1\n' >"$attr_path"
  chmod 0444 -- "$attr_path"
  run_helper "$attr_path" "$state_dir" restore
  chmod 0644 -- "$attr_path"
  assert_status 1 "restore unwritable attribute: exits 1"
  assert_stdout_empty "restore unwritable attribute: stdout is empty"
  assert_file_eq "restore unwritable attribute: attribute unchanged" $'1\n' "$attr_path"
  assert_contains "restore unwritable attribute: logs warning" "warning" "$stderr_file"
  assert_no_leftovers "restore unwritable attribute: no temporary leftovers" "$state_dir"
}

test_restore_directory_attribute() {
  start_case restore-directory-attr
  mkdir -p -- "$state_dir"
  printf '2\n' >"$state_dir/mode"
  mkdir -p -- "$attr_path"
  run_helper "$attr_path" "$state_dir" restore
  assert_status 1 "restore directory attribute: exits 1"
  assert_stdout_empty "restore directory attribute: stdout is empty"
  assert_is_dir "restore directory attribute: directory kept" "$attr_path"
  assert_dir_empty "restore directory attribute: directory untouched" "$attr_path"
  assert_contains "restore directory attribute: logs warning" "warning" "$stderr_file"
  assert_no_leftovers "restore directory attribute: no temporary leftovers" "$state_dir"
}

test_restore_late_attribute() {
  start_case restore-late-attr
  mkdir -p -- "$state_dir"
  printf '1\n' >"$state_dir/mode"
  (
    sleep 0.3
    printf '0\n' >"$attr_path"
  ) &
  local bg_pid=$!
  run_helper "$attr_path" "$state_dir" restore
  wait "$bg_pid" 2>/dev/null || true
  assert_status 0 "restore late attribute: exits 0"
  assert_stdout_empty "restore late attribute: stdout is empty"
  assert_file_eq "restore late attribute: attribute set to 1" $'1\n' "$attr_path"
  assert_contains "restore late attribute: logs restored mode" "restored mode 1" "$stderr_file"
  assert_no_leftovers "restore late attribute: no temporary leftovers" "$state_dir"
}

test_unknown_subcommand() {
  start_case unknown-subcommand
  printf '1\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" bogus
  assert_nonzero_status "unknown subcommand: exits non-zero"
  assert_stdout_empty "unknown subcommand: stdout is empty"
  assert_contains "unknown subcommand: prints usage" "usage" "$stderr_file"
  assert_not_exists "unknown subcommand: does not touch state" "$state_dir"

  start_case missing-subcommand
  printf '1\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir"
  assert_nonzero_status "missing subcommand: exits non-zero"
  assert_stdout_empty "missing subcommand: stdout is empty"
  assert_contains "missing subcommand: prints usage" "usage" "$stderr_file"
  assert_not_exists "missing subcommand: does not touch state" "$state_dir"
}

test_extra_arguments() {
  start_case extra-arg-save
  mkdir -p -- "$state_dir"
  printf '2\n' >"$state_dir/mode"
  printf '1\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" save extra
  assert_nonzero_status "save extra argument: exits non-zero"
  assert_stdout_empty "save extra argument: stdout is empty"
  assert_contains "save extra argument: prints usage" "usage" "$stderr_file"
  assert_file_eq "save extra argument: state unchanged" $'2\n' "$state_dir/mode"
  assert_file_eq "save extra argument: attribute unchanged" $'1\n' "$attr_path"

  start_case extra-arg-restore
  mkdir -p -- "$state_dir"
  printf '2\n' >"$state_dir/mode"
  printf '1\n' >"$attr_path"
  run_helper "$attr_path" "$state_dir" restore extra
  assert_nonzero_status "restore extra argument: exits non-zero"
  assert_stdout_empty "restore extra argument: stdout is empty"
  assert_contains "restore extra argument: prints usage" "usage" "$stderr_file"
  assert_file_eq "restore extra argument: state unchanged" $'2\n' "$state_dir/mode"
  assert_file_eq "restore extra argument: attribute unchanged" $'1\n' "$attr_path"
}

test_save_valid
test_save_noop_and_replace_invalid
test_save_retries_until_latest_is_stable
test_save_creates_state_dir
test_save_invalid_attribute
test_save_missing_attribute
test_save_failures
test_restore_valid
test_restore_invalid_state
test_restore_missing_state
test_restore_missing_attribute
test_restore_unwritable_attribute
test_restore_directory_attribute
test_restore_late_attribute
test_unknown_subcommand
test_extra_arguments

printf '\n%d passed, %d failed\n' "$pass_count" "$fail_count"
if (( fail_count > 0 )); then
  exit 1
fi
exit 0
