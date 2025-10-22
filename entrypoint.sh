#!/usr/bin/env bash
# 1) chown the mount (e.g. /app) so appuser can write:
chown -R appuser:appgroup /cases

# 2) drop privileges into appuser for whatever comes next:
exec gosu appuser "$@"
