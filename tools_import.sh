#!/bin/sh
# Re-import assets, then print only real problems.
godot --headless --path "$(dirname "$0")" --import 2>&1 | grep -E "ERROR|Error|error|WARNING" | grep -v -i "leaked\|still in use" | head -20
