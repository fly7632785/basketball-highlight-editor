"""Local JSONL engine for Basketball Highlight Editor."""

try:
    import onnxruntime
except (ImportError, OSError):
    # Keep the engine available for runtime diagnostics if the native library fails to load.
    pass
else:
    onnxruntime.disable_telemetry_events()

__version__ = "0.1.18"


ANALYSIS_ALGORITHM_VERSION = "python-v2.20-rim-crossing-event-dedupe"
