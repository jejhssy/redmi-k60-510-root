#!/system/bin/sh
# su wrapper for the ghostlock 5.10.198 root daemon
if [ "$1" = "-c" ]; then
  shift
  exec /data/local/tmp/rsh "$*"
fi
exec /data/local/tmp/rsh "$@"
