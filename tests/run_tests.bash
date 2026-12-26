#!/bin/bash
# ==============================================================================
# nanosecond - Automated Verification & Test Suite
# Run: bash tests/run_tests.bash
# ==============================================================================
set -u

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

ok()   { echo -e "  \033[1;32mPASS\033[0m  $1"; ((PASS++)); }
fail() { echo -e "  \033[1;31mFAIL\033[0m  $1"; ((FAIL++)); }

assert_eq() {
    local actual="$1" expected="$2" label="$3"
    if [[ "$actual" == "$expected" ]]; then
        ok "$label"
    else
        fail "$label (expected '$expected', got '$actual')"
    fi
}

assert_contains() {
    local haystack="$1" needle="$2" label="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        ok "$label"
    else
        fail "$label (missing '$needle')"
    fi
}

echo "================================================================"
echo "  nanosecond Automated Test Suite ($REPO_DIR)"
echo "================================================================"

# 1. Syntax check every bash file
echo -e "\n[1] Bash Syntax Verification (bash -n)"
syntax_bad=0
for f in "$REPO_DIR"/bashrc "$REPO_DIR"/installbash.bash "$REPO_DIR"/LSCOLORS \
         "$REPO_DIR"/lib/*.bash "$REPO_DIR"/commands/*.bash "$REPO_DIR"/lscolors_themes/*.lscolors; do
    if ! bash -n "$f" 2>/dev/null; then
        fail "Syntax error in $f"
        ((syntax_bad++))
    fi
done
(( syntax_bad == 0 )) && ok "All bash scripts, libs, and LS_COLORS files pass bash -n"

# 2. Check no hardcoded ~/GIT/nanosecond or $(reset) remain in active code
echo -e "\n[2] Static Hygiene Checks"
if grep -rn '~/GIT/nanosecond' "$REPO_DIR/bashrc" "$REPO_DIR/lib" "$REPO_DIR/commands" "$REPO_DIR/installbash.bash" 2>/dev/null \
   | grep -v 'commands/nanodoctor.bash:'; then
    fail "Found leftover hardcoded ~/GIT/nanosecond paths"
else
    ok "Zero hardcoded ~/GIT/nanosecond paths in active scripts"
fi

if grep -rn '\$(reset)' "$REPO_DIR/lib" "$REPO_DIR/commands" "$REPO_DIR/ps1_themes" 2>/dev/null \
   | grep -v 'commands/ps1_manager.bash:'; then
    fail "Found leftover legacy \$(reset) calls"
else
    ok "Zero legacy \$(reset) calls across lib/, commands/, and all ps1_themes/"
fi

# 3. Interactive shell bootstrap, speed, and symbol presence
echo -e "\n[3] Interactive Bootstrap & Loaded Commands"
TMP_HOME="$(mktemp -d)"
trap 'rm -rf "$TMP_HOME"' EXIT

boot_out=$(HOME="$TMP_HOME" NANOSECOND_QUIET=1 bash -i -c "
    source '$REPO_DIR/bashrc'
    echo \"NANOSECOND_DIR=\$NANOSECOND_DIR\"
    echo \"RESET_TYPE=\$(type -t reset)\"
    echo \"CRESET_TYPE=\$(type -t creset)\"
    for fn in installstuff rebash debinstall unlockdpkg system_backup_and_restore \
              ps1 ps1_select ps1_create ps1_edit ps1_lint makeusb unlockdrive \
              make_it_so lsa lsb lsc lsd forcefsck catgrapple dirgrapple \
              colorconv rgb2cmyk extract compress encoder lamer ducolor networkinfo \
              psa fighead title_figlet subhead_figlet \
              apt-branch apt-audit apt-snapshot grimoire nanodoctor nanosync nanodeploy \
              ns-help lscolors_studio swatch drivehealth spacehog portkill quickbak; do
        type -t \"\$fn\" >/dev/null || { echo \"MISSING_FN=\$fn\"; exit 1; }
    done
    echo 'ALL_FUNCTIONS_LOADED=yes'
" 2>&1)

assert_contains "$boot_out" "NANOSECOND_DIR=$REPO_DIR" "Dynamic NANOSECOND_DIR resolved"
assert_contains "$boot_out" "ALL_FUNCTIONS_LOADED=yes" "All 43+ refactored & new functions loaded cleanly"
if grep -qx 'RESET_TYPE=function' <<< "$boot_out"; then
    fail "/usr/bin/reset is still shadowed by a function!"
else
    ok "/usr/bin/reset is NOT shadowed (creset used instead)"
fi

# 4. PS1 Theme Linter (all 87 themes!) & Dynamic PROMPT_COMMAND Hooks
echo -e "\n[4] PS1 Theme Linter & Dynamic PROMPT_COMMAND Hooks"
lint_out=$(HOME="$TMP_HOME" NANOSECOND_QUIET=1 bash -i -c "
    source '$REPO_DIR/bashrc'
    ps1 lint
" 2>&1)
if [[ $? -eq 0 ]]; then
    ok "ps1 lint passed on all themes ($(grep -oE '[0-9]+ themes' <<< "$lint_out" | head -n1))"
else
    fail "ps1 lint failed: $lint_out"
fi

hook_out=$(HOME="$TMP_HOME" NANOSECOND_QUIET=1 bash -i -c "
    source '$REPO_DIR/bashrc'
    source '$REPO_DIR/ps1_themes/lcars_stardate.ps1'
    cd '$REPO_DIR'
    (exit 42); _ns_prompt_command
    echo \"EXIT=\$NS_LAST_EXIT BADGE=\$NS_EXIT_BADGE SD=\$CURRENT_STARDATE GIT=\$NS_GIT_STATUS\"
" 2>&1)
assert_contains "$hook_out" "EXIT=42" "PROMPT_COMMAND captured non-zero exit code 42"
assert_contains "$hook_out" "BADGE=✗ 42" "NS_EXIT_BADGE rendered failure marker"
assert_contains "$hook_out" "SD=SD " "Lazy juliantime-stardate hook populated CURRENT_STARDATE"
assert_contains "$hook_out" "GIT= git:(master" "Lazy git hook populated NS_GIT_STATUS"

# 5. Color Library & colorconv (including pure black divide-by-zero regression!)
echo -e "\n[5] Colorize & colorconv / rgb2cmyk Tests"
color_out=$(HOME="$TMP_HOME" NANOSECOND_QUIET=1 bash -i -c "
    source '$REPO_DIR/bashrc'
    colorconv 0 0 0
    colorconv '#FF00FF'
    swatch test 00F5FF 140A28
" 2>&1)
assert_contains "$color_out" "K=100.0%" "colorconv handles pure black (0,0,0) without divide-by-zero"
assert_contains "$color_out" "#FF00FF" "colorconv converts Hex -> RGB/CMYK/ANSI-256"
assert_contains "$color_out" "WCAG Contrast" "swatch test computes WCAG contrast ratio"

# 6. USB Helper Tests (spaces in MODEL + root disk exclusion + mmcblk0p1!)
echo -e "\n[6] USB Helper Safety Tests"
usb_out=$(HOME="$TMP_HOME" NANOSECOND_QUIET=1 bash -i -c '
    source "'"$REPO_DIR"'/bashrc"
    mock_json="{\"blockdevices\":[
        {\"name\":\"/dev/sda\",\"tran\":\"sata\",\"size\":\"500G\",\"model\":\"Samsung SSD 870\",\"type\":\"disk\"},
        {\"name\":\"/dev/sdb\",\"tran\":\"usb\",\"size\":\"64G\",\"model\":\"SanDisk Ultra Fit\",\"type\":\"disk\"},
        {\"name\":\"/dev/sdc\",\"tran\":\"usb\",\"size\":\"128G\",\"model\":\"Live OS Boot USB\",\"type\":\"disk\"}
    ]}"
    declare -a found=()
    _ns_list_usb_drives found "$mock_json" "/dev/sdc"
    echo "COUNT=${#found[@]}"
    echo "ITEM0=${found[0]:-}"
    echo "PART_SD=$(_ns_partition_path /dev/sdb 1)"
    echo "PART_MMC=$(_ns_partition_path /dev/mmcblk0 1)"
' 2>&1)
assert_contains "$usb_out" "COUNT=1" "USB helper excludes SATA & root OS USB disk (/dev/sdc)"
assert_contains "$usb_out" "ITEM0=/dev/sdb | 64G | SanDisk Ultra Fit" "USB helper preserves spaces in drive model name"
assert_contains "$usb_out" "PART_SD=/dev/sdb1" "Partition path handles /dev/sdb -> /dev/sdb1"
assert_contains "$usb_out" "PART_MMC=/dev/mmcblk0p1" "Partition path handles /dev/mmcblk0 -> /dev/mmcblk0p1"

# 7. Tarbomb Shield in extract & quickbak round-trip
echo -e "\n[7] Tarbomb Protection (extract) & quickbak Round-Trip"
work_tmp="$TMP_HOME/work"
mkdir -p "$work_tmp/src" "$work_tmp/out"
echo "a" > "$work_tmp/src/one.txt"
echo "b" > "$work_tmp/src/two.txt"
tar czf "$work_tmp/out/bomb.tar.gz" -C "$work_tmp/src" one.txt two.txt

ext_out=$(HOME="$TMP_HOME" NANOSECOND_QUIET=1 bash -i -c "
    source '$REPO_DIR/bashrc'
    cd '$work_tmp/out'
    extract bomb.tar.gz
    [ -f bomb/one.txt ] && [ -f bomb/two.txt ] && [ ! -f one.txt ] && echo 'TARBOMB_SHIELDED=yes'
    echo 'v1' > demo.conf
    quickbak demo.conf
    echo 'v2' > demo.conf
    quickbak --diff demo.conf
    printf 'y\n' | quickbak --restore demo.conf
    echo \"RESTORED=\$(cat demo.conf)\"
" 2>&1)
assert_contains "$ext_out" "TARBOMB_SHIELDED=yes" "extract wraps multi-file tarbomb cleanly into ./bomb/"
assert_contains "$ext_out" "RESTORED=v1" "quickbak backup, diff, and restore round-trip succeeds"

# 8. installstuff dry-run & profiles, installbash --dry-run, grimoire, ns-help, apt-snapshot, apt-audit, nanodoctor
echo -e "\n[8] Functional Smoke Tests for New & Refactored Commands"
smoke_out=$(HOME="$TMP_HOME" NANOSECOND_QUIET=1 bash -i -c "
    source '$REPO_DIR/bashrc'
    echo '---PROFILES---'
    installstuff --list-profiles
    echo '---DRYRUN---'
    installstuff --profile minimal --dry-run
    echo '---GRIMOIRE---'
    grimoire --list netselect
    echo '---NSHELP---'
    ns-help apt-branch
    echo '---LSABCD---'
    lsb '$REPO_DIR/sources' | head -n 5
    echo '---DUCOLOR---'
    ducolor '$REPO_DIR/sources'
    echo '---SNAPSHOT---'
    apt-snapshot create test-baseline
    apt-snapshot diff
    echo '---AUDIT---'
    apt-audit
    echo '---LSCOLORS---'
    lscolors_studio preview | head -n 4
    echo '---DOCTOR---'
    nanodoctor
" 2>&1)

assert_contains "$smoke_out" "workstation" "installstuff --list-profiles lists profiles"
assert_contains "$smoke_out" "Applying profile: minimal (DRY-RUN)" "installstuff --profile minimal --dry-run works"
assert_contains "$smoke_out" "netselect-apt" "grimoire --list indexes & searches the 2,196-line Grimoire"
assert_contains "$smoke_out" "FrankenDebian blast-radius" "ns-help auto-scrapes command metadata"
assert_contains "$smoke_out" "sourcestopper" "lsb forwards target directory arguments"
assert_contains "$smoke_out" "Snapshot saved" "apt-snapshot creates dpkg version snapshot"
assert_contains "$smoke_out" "No package differences!" "apt-snapshot diff compares cleanly against live system"
assert_contains "$smoke_out" "Hybrid Debian Health Audit" "apt-audit runs cleanly"
assert_contains "$smoke_out" "Toolkit Doctor" "nanodoctor runs cleanly"

# 9. installbash.bash --no-apt --dry-run safety check
echo -e "\n[9] Installer Dry-Run & Idempotency Test"
inst_out=$(HOME="$TMP_HOME" bash "$REPO_DIR/installbash.bash" --no-apt --dry-run 2>&1)
assert_contains "$inst_out" "Skipped /etc/apt modifications (--no-apt)" "installbash.bash --no-apt --dry-run leaves /etc/apt untouched"

HOME="$TMP_HOME" bash "$REPO_DIR/installbash.bash" --no-apt >/dev/null 2>&1
HOME="$TMP_HOME" bash "$REPO_DIR/installbash.bash" --no-apt >/dev/null 2>&1
rc_hits=$(grep -Fc "$REPO_DIR/bashrc" "$TMP_HOME/.bashrc")
assert_eq "$rc_hits" "1" "installbash.bash is idempotent (only 1 source line after running twice)"

echo ""
echo "================================================================"
echo -e "  Results: \033[1;32m$PASS passed\033[0m, \033[1;31m$FAIL failed\033[0m"
echo "================================================================"
(( FAIL == 0 ))
