#!/system/bin/sh
# Restore recoverable "deleted" files on a Samsung/Android phone.
# Run in Termux (after `termux-setup-storage`) or via: adb shell sh /sdcard/restore_trashed.sh
#
# Usage:  sh restore_trashed.sh            # dry run: only lists what it would restore
#         sh restore_trashed.sh --apply    # actually restore
#
# Handles:
#  1. Android 11+ trashed media: files named .trashed-<expiry>-<original name>
#     -> renamed back to <original name> in the same folder.
#  2. Samsung trash folders (Gallery / My Files / Voice Recorder etc.):
#     <root>/Android/.Trash/<app>/...  -> copied to <root>/Restored_Trash/<app>/
#  3. Legacy .Trash / .trash / .recycle folders -> copied to Restored_Trash/
# Never overwrites an existing file. Cannot recover permanently wiped data.

APPLY=0
[ "$1" = "--apply" ] && APPLY=1
ROOT="${ROOT:-/storage/emulated/0}"
OUT="$ROOT/Restored_Trash"
n=0

say() { printf '%s\n' "$*"; }
[ -d "$ROOT" ] || { say "Storage not found at $ROOT (run termux-setup-storage?)"; exit 1; }
[ $APPLY -eq 1 ] && say "MODE: restore" || say "MODE: dry run (add --apply to restore)"

# 1. .trashed-* files
find "$ROOT" -type f -name '.trashed-*' 2>/dev/null | while IFS= read -r f; do
  dir=$(dirname "$f"); base=$(basename "$f")
  orig=${base#.trashed-}; orig=${orig#*-}      # strip ".trashed-" and expiry timestamp
  dest="$dir/$orig"
  [ -e "$dest" ] && dest="$dir/restored_$orig"
  say "RESTORE  $f -> $dest"
  [ $APPLY -eq 1 ] && mv -n "$f" "$dest"
done

# 2/3. trash folders
for t in "$ROOT/Android/.Trash" "$ROOT/.Trash" "$ROOT/.trash" "$ROOT/.recycle" \
         "$ROOT/DCIM/.Trash" "$ROOT/Pictures/.Trash"; do
  [ -d "$t" ] || continue
  find "$t" -type f 2>/dev/null | while IFS= read -r f; do
    rel=${f#"$t"/}; nm=$(basename "$t"); nm=${nm#.}; dest="$OUT/$nm/$rel"
    say "COPY     $f -> $dest"
    if [ $APPLY -eq 1 ]; then
      mkdir -p "$(dirname "$dest")" && { [ -e "$dest" ] || cp "$f" "$dest"; }
    fi
  done
done

say "Done. Also check: Gallery > Menu > Recycle bin; My Files > Trash; Google Photos > Bin;"
say "Samsung Cloud / Google Drive backups; Settings > Accounts and backup."
