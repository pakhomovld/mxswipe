#!/bin/bash
set -eu
cd "$(dirname "$0")"
umask 077
[ "$(uname -s)" = Darwin ] && [ "$(id -u)" != 0 ] || { echo 'Run as your macOS user, without sudo.'; exit 1; }
dom=gui/$(id -u)
name=local.mxswipe.agent
svc="$dom/$name"
app="$HOME/Applications/MXSwipe.app"
agent="$HOME/Library/LaunchAgents/$name.plist"
state="$HOME/Library/Application Support/MXSwipe"
bak="$state/previous"
mkdir -p "$state" "$HOME/Applications" "$HOME/Library/LaunchAgents"
fail(){ echo "$*" >&2; exit 1; }
idle(){
    for n in {1..30}; do
        if ! pgrep -u "$(id -u)" -x mxswipe >/dev/null; then return; fi
        sleep .2
    done
    pgrep -u "$(id -u)" -flx mxswipe 2>/dev/null || true
    fail 'Quit any other MXSwipe process first.'
}
unload(){
    if launchctl print "$svc" >/dev/null 2>&1; then launchctl bootout "$svc"; fi
    idle
}
start(){
    local offset=0 pid=''
    [ -d "$app" ] && [ ! -L "$app" ] && [ -f "$agent" ] && [ ! -L "$agent" ] || return 1
    [ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" = local.mxswipe.app ] || return 1
    codesign --verify --strict "$app" || return 1
    python3 tools/validate-agent.py "$agent" || return 1
    if [ -f "$state/service.log" ]; then offset=$(wc -c < "$state/service.log"); fi
    launchctl enable "$svc" || return 1
    launchctl bootstrap "$dom" "$agent" || return 1
    for n in {1..15}; do
        pid=$(current_pid)
        if [ -n "$pid" ]; then break; fi
        sleep .1
    done
    printf '%s %s\n' "${pid:-none}" "$offset" > "$state/launch.offset"
}
current_pid(){
    launchctl print "$svc" 2>/dev/null | awk '$1=="pid" && $2=="=" && $3~/^[0-9]+$/ {print $3;exit}'
}
status(){
    local pid tracked offset fresh=''
    pid=$(current_pid)
    if [ -z "$pid" ]; then echo 'MXSwipe is not running.'; return; fi
    echo "MXSwipe running (pid $pid)"
    if [ ! -f "$state/launch.offset" ] || ! read -r tracked offset < "$state/launch.offset" ||
       [ "$tracked" != "$pid" ] || ! [[ "$offset" =~ ^[0-9]+$ ]]; then
        echo 'No startup log for this PID. Run bash control.sh doctor.'
        return
    fi
    if [ -f "$state/service.log" ]; then
        fresh=$(tail -c "+$((offset+1))" "$state/service.log" | tail -6)
    fi
    if [ -n "$fresh" ]; then printf '%s\n' "$fresh"
    else echo 'No READY from this start. Check Accessibility, Input Monitoring and Bluetooth.'; fi
}
# A backup must not look like an app to Finder or Launch Services.
save_bundle(){
    local src="$1" dir="$2"
    [ ! -L "$src" ] && [ -d "$src/Contents" ] && [ ! -e "$dir/bundle.saved" ] || fail 'Unexpected backup layout.'
    mv "$src" "$dir/bundle.saved"
    mv "$dir/bundle.saved/Contents" "$dir/bundle.saved/payload" || {
        mv "$dir/bundle.saved" "$src"
        return 1
    }
}
check_backup(){
    local dir="$1" bundle="$1/bundle.saved" contents
    [ ! -L "$state" ] && [ ! -L "$dir" ] && [ ! -L "$bundle" ] || fail 'Unexpected backup link.'
    if [ -d "$bundle" ]; then
        contents="$bundle/payload"
        [ ! -e "$bundle/Contents" ] && [ ! -L "$bundle/Contents" ] || fail 'Ambiguous backup.'
    else
        bundle="$dir/MXSwipe.app"
        contents="$bundle/Contents"
    fi
    [ ! -L "$bundle" ] && [ ! -L "$contents" ] && [ -d "$contents" ] || fail 'Invalid backup layout.'
    [ ! -L "$contents/Info.plist" ] && [ ! -L "$contents/MacOS" ] && [ ! -L "$contents/MacOS/mxswipe" ] || fail 'Unexpected app link.'
    [ -x "$contents/MacOS/mxswipe" ] && [ "$(plutil -extract CFBundleIdentifier raw "$contents/Info.plist")" = local.mxswipe.app ] || fail 'Invalid backup app.'
    python3 tools/validate-agent.py "$dir/agent.plist" || fail 'Invalid backup LaunchAgent.'
}
recover_bundle(){
    local dir="$1"
    [ ! -e "$app" ] && [ ! -L "$app" ] || fail 'Destination exists.'
    if [ -d "$dir/bundle.saved/payload" ]; then
        mv "$dir/bundle.saved/payload" "$dir/bundle.saved/Contents"
        mv "$dir/bundle.saved" "$app" || {
            mv "$dir/bundle.saved/Contents" "$dir/bundle.saved/payload"
            return 1
        }
    else
        mv "$dir/MXSwipe.app" "$app"
    fi
}
migrate_backups(){
    local dir src
    for dir in "$state/previous" "$state"/upgrade.* "$state"/retired.*; do
        src="$dir/MXSwipe.app"
        [ -d "$src" ] && [ ! -L "$dir" ] && [ ! -L "$src" ] || continue
        [ "$(plutil -extract CFBundleIdentifier raw "$src/Contents/Info.plist" 2>/dev/null)" = local.mxswipe.app ] || continue
        save_bundle "$src" "$dir"
        echo "Preserved inactive backup: $dir"
    done
}
restore(){
    { [ -d "$bak/MXSwipe.app" ] || [ -d "$bak/bundle.saved/payload" ]; } && [ -f "$bak/agent.plist" ] || fail 'No complete backup.'
    check_backup "$bak"
    unload
    saved=$(mktemp -d "$state/retired.XXXXXXXX")
    if [ -e "$app" ]; then save_bundle "$app" "$saved"; fi
    if [ -f "$agent" ]; then mv "$agent" "$saved/"; fi
    recover_bundle "$bak"
    mv "$bak/agent.plist" "$agent"
    rmdir "$bak"
    start
}
case "${1:-status}" in
install|upgrade)
    if pgrep -u "$(id -u)" -f '/logioptionsplus_agent( |$)' >/dev/null; then fail 'Quit Options+ first.'; fi
    if [ -e "$bak" ]; then
        [ "$1" = upgrade ] || fail 'Backup exists. Use bash control.sh upgrade to keep it.'
        [ -d "$app" ] && [ -f "$agent" ] || fail 'Missing current installation.'
        bak=$(mktemp -d "$state/upgrade.XXXXXXXX")
        rmdir "$bak"
    fi
    if [ -e "$app" ] || [ -e "$agent" ]; then
        [ -d "$app" ] && [ -f "$agent" ] || fail 'Incomplete earlier installation. No changes.'
        [ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" = local.mxswipe.app ] || fail 'Different bundle ID.'
        [ "$(plutil -extract Label raw "$agent")" = "$name" ] || fail 'Different agent.'
    fi
    make test
    make -B all
    stage=$(mktemp -d "$state/stage.XXXXXXXX")
    ditto build/MXSwipe.app "$stage/MXSwipe.app"
    codesign --verify --strict "$stage/MXSwipe.app"
    python3 agent.py "$stage/agent.plist"
    plutil -lint "$stage/agent.plist"
    unload
    migrate_backups
    if [ -d "$app" ]; then
        mkdir "$bak"
        save_bundle "$app" "$bak"
        mv "$agent" "$bak/agent.plist" || { recover_bundle "$bak"; rmdir "$bak"; exit 1; }
    fi
    if mv "$stage/MXSwipe.app" "$app" && mv "$stage/agent.plist" "$agent" && start; then
        rmdir "$stage"
        sleep 6
        status
        echo "MXSwipe installed. Check the mouse icon and permissions."
    else
        if [ -d "$bak" ]; then restore; fi
        fail 'Installation failed.'
    fi
    ;;
doctor|repair)
    [ -x "$app/Contents/MacOS/mxswipe" ] && [ -f "$agent" ] || fail 'Missing installed app or LaunchAgent.'
    codesign --verify --strict --verbose=2 "$app"
    plutil -lint "$agent"
    if pgrep -u "$(id -u)" -f '/logioptionsplus_agent( |$)' >/dev/null; then fail 'Options+ agent is running.'; fi
    if [ "$1" = repair ]; then
        [ "$(plutil -extract ProgramArguments.0 raw "$agent")" = "$app/Contents/MacOS/mxswipe" ] || fail 'LaunchAgent points to a different executable.'
    fi
    echo 'Restarting the installed app without rebuilding it. Release the mouse button.'
    unload
    if [ "$1" = repair ]; then migrate_backups; fi
    start
    sleep 6
    status
    ;;
permissions)
    open -R "$app"
    open 'x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility'
    ;;
input)
    open -R "$app"
    open 'x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent'
    ;;
start|restart) unload; start; sleep 2; status ;;
stop) unload; launchctl disable "$svc" ;;
status) status ;;
retire)
    [ -d "$app" ] && [ ! -L "$app" ] && [ -f "$agent" ] && [ ! -L "$agent" ] || fail 'Missing legacy installation.'
    [ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" = local.mxswipe.app ] || fail 'Different bundle ID.'
    [ "$(plutil -extract Label raw "$agent")" = "$name" ] || fail 'Different LaunchAgent.'
    [ "$(plutil -extract ProgramArguments.0 raw "$agent")" = "$app/Contents/MacOS/mxswipe" ] || fail 'Unexpected executable.'
    unload
    migrate_backups
    saved=$(mktemp -d "$state/retired.XXXXXXXX")
    save_bundle "$app" "$saved"
    mv "$agent" "$saved/agent.plist" || { recover_bundle "$saved"; exit 1; }
    echo "Preserved installation in $saved"
    echo "Restore with bash control.sh resume ${saved##*/}"
    ;;
resume)
    [[ "${2:-}" =~ ^retired\.[A-Za-z0-9]+$ ]] || fail 'Specify the retired folder name.'
    saved="$state/$2"
    [ ! -L "$saved" ] && [ -f "$saved/agent.plist" ] && [ ! -e "$agent" ] && [ ! -e /Applications/MXSwipe.app ] || fail 'Remove the standalone installation first or check the backup.'
    check_backup "$saved"
    idle
    recover_bundle "$saved"
    mv "$saved/agent.plist" "$agent" || { save_bundle "$app" "$saved"; exit 1; }
    start
    ;;
rollback) restore ;;
uninstall)
    [ ! -e "$bak" ] || fail 'Use rollback to restore your previous version.'
    unload
    saved=$(mktemp -d "$state/retired.XXXXXXXX")
    if [ -d "$app" ]; then save_bundle "$app" "$saved"; fi
    if [ -f "$agent" ]; then mv "$agent" "$saved/"; fi
    echo "Moved installed files to $saved"
    ;;
*) fail 'Use retire, resume, doctor, repair, permissions, input, install, upgrade, start, restart, stop, rollback, uninstall or status.';;
esac
