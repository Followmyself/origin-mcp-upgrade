from __future__ import annotations

from typing import Any

from ._shared import (
    _mcp_tool,
    _ok,
    _wrap,
    client,
)


@_mcp_tool()
def origin_run_labtalk(script: str, capture_log: bool = True) -> dict[str, Any]:
    """Execute LabTalk script text inside Origin and optionally return captured output."""

    return _wrap(
        lambda: _ok(
            "Executed LabTalk script.",
            **client.run_labtalk(script, capture_log=capture_log),
        )
    )


@_mcp_tool()
def origin_quit() -> dict[str, Any]:
    """Close Origin/OriginPro."""

    return _wrap(lambda: _ok("Closed Origin.", **client.quit()))


@_mcp_tool()
def origin_detach() -> dict[str, Any]:
    """Release the external Origin automation connection without closing Origin."""

    return _wrap(lambda: _ok("Released Origin automation connection.", **client.detach()))


@_mcp_tool()
def origin_release() -> dict[str, Any]:
    """Alias for origin_detach."""

    return origin_detach()


@_mcp_tool()
def origin_force_quit() -> dict[str, Any]:
    """Ask the bridge to force-close Origin/OriginPro."""

    return _wrap(lambda: _ok("Force-closed Origin.", **client.force_quit()))


# ── Error recovery tools ────────────────────────────────────────────


@_mcp_tool()
def origin_undo() -> dict[str, Any]:
    """Undo the last operation in Origin (equivalent to Ctrl+Z / Edit→Undo).

    Uses Origin's built-in undo stack. Note that not all operations are
    undoable — some complex analyses, LabTalk scripts, or project-level
    changes may not be reversible through the standard undo mechanism.

    For critical workflows, use ``origin_save_snapshot`` before running
    complex analyses so you can revert to a known-good state.
    """
    return _wrap(lambda: _ok("Undid last Origin operation.", **client.undo()))


@_mcp_tool()
def origin_save_snapshot(
    snapshot_name: str | None = None,
) -> dict[str, Any]:
    """Save a temporary project snapshot for recovery.

    Snapshots are saved to ``%TEMP%/origin-mcp/snapshots/<name>.opju``.
    If ``snapshot_name`` is omitted, an auto-generated name is used.

    Use this before running complex analyses or batch operations so you can
    revert to a known-good state with ``origin_restore_snapshot`` if something
    goes wrong.

    Use ``origin_list_snapshots`` to list all saved snapshots and
    ``origin_delete_snapshot`` to clean up old ones.
    """
    return _wrap(
        lambda: _ok(
            "Saved Origin project snapshot.",
            **client.save_snapshot(snapshot_name=snapshot_name),
        )
    )


@_mcp_tool()
def origin_restore_snapshot(
    snapshot_name: str,
) -> dict[str, Any]:
    """Restore a previously saved project snapshot, replacing the current project.

    Pass the snapshot name (without the ``.opju`` extension) as shown by
    ``origin_list_snapshots``.

    WARNING: This replaces the current Origin project with the snapshot.
    Save your current work first if needed.
    """
    return _wrap(
        lambda: _ok(
            f"Restored snapshot: {snapshot_name}.",
            **client.restore_snapshot(snapshot_name=snapshot_name),
        )
    )


@_mcp_tool()
def origin_list_snapshots() -> dict[str, Any]:
    """List all saved Origin project snapshots, most recent first."""
    return _wrap(lambda: _ok("Listed Origin project snapshots.", **client.list_snapshots()))


@_mcp_tool()
def origin_delete_snapshot(
    snapshot_name: str,
) -> dict[str, Any]:
    """Delete a previously saved snapshot by name."""
    return _wrap(
        lambda: _ok(
            f"Deleted snapshot: {snapshot_name}.",
            **client.delete_snapshot(snapshot_name=snapshot_name),
        )
    )
