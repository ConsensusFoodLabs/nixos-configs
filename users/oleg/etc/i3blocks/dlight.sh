# Desk lamp at home, through its web API (BLOCK_INSTANCE, or
# http://dlight.ronove). Hidden whenever the API can't be reached - i.e.
# anywhere but at home or on the home VPN.
#   left click    toggle on/off
#   scroll        brightness up / down
#   right click   open the web control page

url="${BLOCK_INSTANCE:-http://dlight.ronove}"
step=10

api() {
  curl -sf -m 3 "$@"
}

state=$(api "$url/api/state") || exit 0

case "${BLOCK_BUTTON:-}" in
  1)
    state=$(api -X POST "$url/api/toggle") || exit 0
    ;;
  3)
    setsid -f xdg-open "$url/" >/dev/null 2>&1
    ;;
  4 | 5)
    brightness=$(jq -r '.brightness' <<<"$state")
    if [[ ${BLOCK_BUTTON} == 4 ]]; then
      new=$((brightness + step))
    else
      new=$((brightness - step))
    fi
    # Not down to 0: an "on" lamp at 0% looks off. Setting brightness also
    # switches the lamp on; its firmware does that.
    ((new > 100)) && new=100
    ((new < 1)) && new=1
    state=$(api -X POST -H 'Content-Type: application/json' \
      -d "{\"brightness\": $new}" "$url/api/state") || exit 0
    ;;
esac

if [[ $(jq -r '.on' <<<"$state") == true ]]; then
  level=$(jq -r '.brightness' <<<"$state")
  echo "LAMP ${level}%"
  echo "${level}%"
else
  echo "LAMP off"
  echo "off"
fi
