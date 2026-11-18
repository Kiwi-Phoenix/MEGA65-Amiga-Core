# R6 memory-profiling source snapshot

This is the pre-cleanup instrumentation snapshot, not an active Vivado
source set or a standalone project. Paths below this directory are relative
to `CORE` in the original tree. It preserves the profiler, ILA generation
and capture Tcl, requester and cache trace wiring, and the matching
project entries and regression sources.

To revisit the measurements, use an isolated copy of the project and
restore the affected sources together, or port the instrumentation to that
copy. Do not add these duplicate entities to the normal source sets. In
this snapshot, `G_MEMORY_PROFILE` and `G_HIT_UNDER_FILL` both default off;
the measured hit-under-fill images enabled both. Regenerate the ILA and use
a matching BIT/LTX pair for any new profiling build.

See the [capture procedure and hardware results](../../../../doc/developers/memory-profile.md)
for the probe layout, test conditions, and comparisons.
