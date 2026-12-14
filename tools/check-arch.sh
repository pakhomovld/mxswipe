#!/bin/bash
set -euo pipefail
archs=$(xcrun lipo -archs "$1")
echo "MXSwipe architectures: $archs"
for required in arm64 x86_64; do
    case " $archs " in
        *" $required "*) ;;
        *) echo "Missing architecture: $required" >&2; exit 1 ;;
    esac
done
