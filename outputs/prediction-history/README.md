# Frozen forecast history

`pre-format-v2-20261128/` contains 54 original files: committed forecasts and cards,
untouched by schema conversion. `manifest.csv` records original paths, byte lengths,
and SHA-256 checksums. Preserve these bytes. The snapshot is outside settlement discovery.

Readable schema-2 copies live in the normal prediction tree. They retain all saved
prices and original forecast times, with explicit later-context labels. Fresh Blend
runs for the four upcoming cards preserve those converted predecessors in timestamped
directories. Each normal-tree directory is one scoreable forecast, not another copy
of the frozen snapshot.

The one-time migration script is an audit/recovery tool, not a routine race-week command.
It refuses to run again after a completed migration marker. Do not remove that guard
to regenerate reports; use the current metadata and saved values instead.
