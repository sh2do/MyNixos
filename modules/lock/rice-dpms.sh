# rice-dpms: switch the monitors off or on in whichever session is running.
#
#   rice-dpms off|on
#
# mango sets $MANGO_INSTANCE_SIGNATURE and switches outputs through
# wlr-output-power-management (wlopm); anything else is taken to be niri. niri
# wakes the monitors on input by itself, so "on" does nothing there.

case "${1:-}" in
  off | on) ;;
  *)
    echo "usage: rice-dpms off|on" >&2
    exit 2
    ;;
esac

if [ -n "${MANGO_INSTANCE_SIGNATURE:-}" ]; then
  exec wlopm "--$1" '*'
elif [ "$1" = off ]; then
  exec niri msg action power-off-monitors
fi
