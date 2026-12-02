#!/usr/bin/env sh
set -eu

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 /runtime-rootfs /path/to/scan [more paths...]" >&2
  exit 2
fi

root=$1
shift

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

for path in "$@"; do
  if [ -d "$path" ]; then
    find "$path" -type f \( -name '*.so' -o -perm -111 \) 2>/dev/null
  elif [ -e "$path" ]; then
    printf '%s\n' "$path"
  fi
done |
  while IFS= read -r file; do
    if ldd "$file" >/dev/null 2>&1; then
      ldd "$file" |
        awk '
          /=> \// { print $3 }
          /^[[:space:]]*\// { print $1 }
        '
    fi
  done |
  sort -u > "$tmp"

while IFS= read -r lib; do
  [ -n "$lib" ] || continue
  [ -e "$lib" ] || continue
  case "$lib" in
    /lib/*)
      dest="/usr/lib/${lib#/lib/}"
      ;;
    /lib64/*)
      dest="/usr/lib64/${lib#/lib64/}"
      ;;
    *)
      dest="$lib"
      ;;
  esac
  mkdir -p "$root$(dirname "$dest")"
  cp -aL "$lib" "$root$dest"
done < "$tmp"
