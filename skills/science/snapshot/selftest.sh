#!/usr/bin/env bash
# Self-test of the plugin's bin/create-snapshot and bin/submit, with fake pixi and sbatch: a
# throwaway git repo, no network, no cluster. Run: bash skills/science/snapshot/selftest.sh
set -euo pipefail

bin=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../bin" && pwd)
tmp=$(cd "$(mktemp -d)" && pwd -P)  # git reports the resolved path (macOS /private/var)
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

# Fake pixi: `install` fails if another install runs at the same time, and records its arguments.
mkdir "$tmp/fake"
cat > "$tmp/fake/pixi" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == install ]] || exit 0
mkdir "$FAKE_DIR/installing" 2>/dev/null || { echo "concurrent install" >&2; exit 1; }
echo "$*" >> "$FAKE_DIR/installs"
sleep 1
rmdir "$FAKE_DIR/installing"
EOF
# Fake sbatch: records its arguments and the job script, prints a job ID.
cat > "$tmp/fake/sbatch" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$FAKE_DIR/sbatch.args"
cat > "$FAKE_DIR/sbatch.script"
echo 4242
EOF
chmod +x "$tmp/fake/pixi" "$tmp/fake/sbatch"
export FAKE_DIR="$tmp" PATH="$tmp/fake:$PATH"

repo="$tmp/repo"
git init -q "$repo" && cd "$repo"
echo '[workspace]' > pixi.toml && echo 'lock' > pixi.lock && echo 'print(1)' > run.py
git add . && git -c user.name=t -c user.email=t@t commit -qm init
echo 'DATA_DIR=/abs/data' > .env
commit=$(git rev-parse HEAD)

# Two calls at once: one builds, the other waits and reuses it.
"$bin/create-snapshot" --log a > "$tmp/out1" & "$bin/create-snapshot" --log b > "$tmp/out2"; wait
snap="$repo/.snapshots/$commit"
[[ "$(tail -1 "$tmp/out1")" == "$snap" && "$(tail -1 "$tmp/out2")" == "$snap" ]] || fail "snapshot path"
(( $(wc -l < "$tmp/installs") == 1 )) || fail "expected one install, got $(cat "$tmp/installs")"
grep -qx 'install --all --locked' "$tmp/installs" || fail "first install: $(cat "$tmp/installs")"
[[ -f "$snap/snapshot.yaml" && -f "$snap/.env" && -d "$repo/.logs/$commit/a" && -d "$repo/.logs/$commit/b" ]] \
    || fail "layout"
[[ ! -e "$repo/.snapshots/.lock-$commit" ]] || fail "lock not released"

# --environment on a finished snapshot installs only that environment.
"$bin/create-snapshot" --environment gpu > /dev/null
[[ "$(tail -1 "$tmp/installs")" == 'install -e gpu --frozen' ]] || fail "env install: $(tail -1 "$tmp/installs")"

# A lock of a dead process on this host is reported, not taken over.
other=$(git commit -q --allow-empty -m two && git rev-parse HEAD)
mkdir -p "$repo/.snapshots/.lock-$other"
echo "$(hostname) 999999 x" > "$repo/.snapshots/.lock-$other/owner"
if "$bin/create-snapshot" 2> "$tmp/err" > /dev/null; then fail "stale lock accepted"; fi
grep -q 'stale lock' "$tmp/err" || fail "stale lock message: $(cat "$tmp/err")"
rm -r "$repo/.snapshots/.lock-$other"

# submit: snapshot of the named commit, logs pinned, the caller's sbatch flags passed through.
job=$("$bin/submit" --name train --environment gpu --commit "$commit" --time=1:00:00 \
    -- python run.py --msg 'a b')
[[ "$job" == 4242 ]] || fail "job id: $job"
args=$(cat "$tmp/sbatch.args")
for want in "--chdir=$snap" --job-name=train "--output=$repo/.logs/$commit/train/%j-%x.out" \
    --export=NONE --time=1:00:00; do
    grep -qxF -- "$want" <<<"$args" || fail "sbatch lacks $want: $args"
done
grep -qxF "exec pixi run --frozen --no-install -e gpu python run.py --msg a\ b" "$tmp/sbatch.script" \
    || fail "job script: $(cat "$tmp/sbatch.script")"
[[ -d "$repo/.logs/$commit/train" ]] || fail "log folder"

# submit refuses the flags it sets itself.
if "$bin/submit" --name x --chdir=/tmp -- true 2> /dev/null; then fail "--chdir accepted"; fi

# Inside a snapshot: the job runs there, and a missing environment is refused.
cd "$snap" && mkdir -p .pixi/envs/gpu
"$bin/submit" --name eval --environment gpu -- python run.py > /dev/null
grep -qxF -- "--chdir=$(pwd -P)" "$tmp/sbatch.args" || fail "in-snapshot chdir"
if "$bin/submit" --name eval --environment cpu -- true 2> /dev/null; then fail "missing env accepted"; fi

echo "selftest passed"
