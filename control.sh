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
    launchctl enable "$svc"
    launchctl bootstrap "$dom" "$agent"
}
status(){
    launchctl print "$svc" 2>/dev/null | grep -E 'state =|pid =|last exit code' | head -3 || true
    if [ -e "$state/service.log" ]; then tail -4 "$state/service.log"; fi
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
install)
    if pgrep -u "$(id -u)" -f '/logioptionsplus_agent( |$)' >/dev/null; then fail 'Quit Options+ first.'; fi
    [ ! -e "$bak" ] || fail "Backup already exists: $bak. Move it aside before another upgrade."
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
        sleep 2
        status
        echo "MXSwipe 1.0 installed. Check the mouse icon and permissions."
    else
        if [ -d "$bak" ]; then restore; fi
        fail 'Installation failed.'
    fi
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
*) fail 'Use install, start, restart, stop, rollback, uninstall or status.';;
esac
