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
    fail 'Quit any other MXSwipe process first.'
}
unload(){
    if launchctl print "$svc" >/dev/null 2>&1; then launchctl bootout "$svc"; fi
    idle
}
start(){
    local offset=0 pid=''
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
restore(){
    [ -d "$bak/MXSwipe.app" ] && [ -f "$bak/agent.plist" ] || fail 'No complete backup.'
    unload
    saved=$(mktemp -d "$state/retired.XXXXXXXX")
    if [ -e "$app" ]; then mv "$app" "$saved/"; fi
    if [ -f "$agent" ]; then mv "$agent" "$saved/"; fi
    mv "$bak/MXSwipe.app" "$app"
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
    if [ -d "$app" ]; then
        mkdir "$bak"
        mv "$app" "$bak/"
        mv "$agent" "$bak/agent.plist" || { mv "$bak/MXSwipe.app" "$app"; rmdir "$bak"; exit 1; }
    fi
    if mv "$stage/MXSwipe.app" "$app" && mv "$stage/agent.plist" "$agent" && start; then
        rmdir "$stage"
        sleep 6
        status
        echo "MXSwipe 1.0 installed. Check the mouse icon and permissions."
    else
        if [ -d "$bak" ]; then restore; fi
        fail 'Installation failed.'
    fi
    ;;
doctor)
    [ -x "$app/Contents/MacOS/mxswipe" ] && [ -f "$agent" ] || fail 'Missing installed app or LaunchAgent.'
    codesign --verify --strict --verbose=2 "$app"
    plutil -lint "$agent"
    if pgrep -u "$(id -u)" -f '/logioptionsplus_agent( |$)' >/dev/null; then fail 'Options+ agent is running.'; fi
    echo 'Restarting the installed app without rebuilding it. Release the mouse button.'
    unload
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
rollback) restore ;;
uninstall)
    [ ! -e "$bak" ] || fail 'Use rollback to restore your previous version.'
    unload
    saved=$(mktemp -d "$state/retired.XXXXXXXX")
    if [ -d "$app" ]; then mv "$app" "$saved/"; fi
    if [ -f "$agent" ]; then mv "$agent" "$saved/"; fi
    echo "Moved installed files to $saved"
    ;;
*) fail 'Use doctor, permissions, input, install, upgrade, start, restart, stop, rollback, uninstall or status.';;
esac
