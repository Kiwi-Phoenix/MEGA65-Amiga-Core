# Memory stall profiling

The active build uses folded indexing and different-set hit-under-fill
on both memory backends, with no memory profiler or ILA. The
[profiling snapshot](../../CORE/src/archive/memory-profiling-2026-11-18/README.md)
preserves the original modules, probe helpers and tests. The procedures
below refer to that snapshot and the isolated R6 comparison builds, not
the current active tree.

## R6 tuning results at a glance

Hardware run: Kickstart 1.3, 512 KiB Chip RAM + 512 KiB Slow RAM, using
`Desire-BaconofHoper.adf`. Held time is the share of active main-clock cycles
with the actual chipset hold asserted. These are measurements from the
profiling images, not from a new build of the cleaned tree.

| Metric | SDRAM linear index | SDRAM folded | SDRAM tuned | HyperRAM folded | HyperRAM tuned |
|---|---:|---:|---:|---:|---:|
| Whole capture (~76 s), held | 1.94% | 0.60% | 0.57% | 0.70% | 0.66% |
| Peak ~1 s, held | 20.70% | 2.48% | 2.44% | 2.82% | 2.78% |
| Peak ~5 s, held | 11.67% | 1.95% | 1.85% | 2.27% | 2.17% |
| Workload-aligned heavy DMA (~26 s), held | 5.415% | 1.454% | **1.391%** | 1.6955% | **1.6316%** |
| Line fills in that heavy-DMA window | 1,732,948 | 478,620 | 478,730 | 478,689 | 478,431 |
| Whole-capture completed line fills | 1,804,079 | 571,255 | 571,222 | 571,549 | 558,155 |
| Whole-capture mean first / last word (main clocks) | 11.59 / 26.59 | 11.54 / 26.54 | 11.55 / 26.55 | 15.44 / 30.44 | 15.44 / 30.44 |

Tuned means folded indexing plus hit-under-fill. Folded indexing reduced
SDRAM heavy-DMA holds by 73.2% and line fills by 72.4%. Hit-under-fill
then cut another 4.30% off the remaining SDRAM holds and 3.77% off the
remaining HyperRAM holds, with essentially unchanged matched-window fill
counts and response latency.

Capture order in the table: `iladata.csv`, `cache-index-profile-350.csv`,
`sdram-hit-under-fill-profile.csv`, `hyperram-owner-profile.csv`, and
`hyperram-hit-under-fill-profile.csv`. Whole-capture and short-peak figures
describe each recording independently; the heavy-DMA comparisons were
workload-aligned separately for each backend, not frame-locked. The 1.5%
threshold applies to the SDRAM heavy-DMA window, not to HyperRAM's result
or to every shorter interval.

| Hardware check | SDRAM folded | SDRAM tuned | HyperRAM folded | HyperRAM tuned |
|---|---|---|---|---|
| Boot and reset | Cold/warm passed | Boot and cold/warm reset passed | Cold/warm passed | Demo ran; separate cold/warm qualification not reported |
| Error-free diagnostic rounds | 135 combined, 15 Chip, 18 Slow | 22 reported | 130 combined, 20 Chip, 27 Slow | Extended diagnostics not reported |
| Listening check | Improvement over linear index | No noticeable drop in sound quality | Initially indistinguishable from SDRAM in the demo; slight slowdown later noted on external RAM under heavy DMA | Sound improved; difficult to distinguish from BRAM |

The cleaned source passed nine Vivado simulation snapshots, including
cache and bank mapping, HyperRAM with/without cache, and both SDRAM
timing corners with/without cache. Full routed timing and hardware QA of
the cleaned build, including the OSM configuration matrix, are separate
from the profiling results.

## Archived profiling procedure

The archived `G_MEMORY_PROFILE` generic on `MEGA65_Core` enables
main-clock counters for the shared Chip/Slow RAM path. The default in
that snapshot is `false`. No QNICE monitor access or firmware changes
were needed during measurement.

The counters observe `Amiga_Clk`'s actual hold, not every asserted memory
`waitrequest`. CPU/DMA means the bus owner **during the stall**, not necessarily
the requester responsible for the outstanding cache fill.

### Profiling build

[Vivado BASIC](https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/vivado/vivado-buy.html)
supports one ILA with up to five probes, each up to 1024 bits. This design
uses the supported IP-catalog flow with five probes: 1008 counter bits,
eight status bits, one sampling tick, a 544-bit transaction/owner trace and
seven trigger flags. The original counter-only image used the first three
probes; the earlier read-trace images had a 128-bit probe 3. The extended
layout requires regenerated ILA IP and a newly matched BIT/LTX pair.
The legacy `create_debug_core`
netlist-insertion command is rejected by the installed BASIC license.

Use a separate copy of the R6 project and top. Set `G_MEMORY_PROFILE => true`
in the top's `MEGA65_Core` generic map. Keep the hardware-qualified SDRAM
selection, 125 MHz controller clock, +135-degree sample phase and SDRAM
constraints. Do not overwrite the known-good non-profiled BIT.

Ensure `CORE\src\RTL\vhdl\memory_profile.vhd` is included as VHDL 2008;
some project copies predate this optional source. Before synthesis, generate
the ILA in the isolated project, running this command from the repository root:

```tcl
source {CORE\src\scripts\create_memory_profile_ila.tcl}
```

Use a fresh five-probe IP, not the original three-probe IP or its LTX.
The RTL instantiates the generated five-probe IP only when profiling is
enabled. Synthesize the IP and design, then implement through bitstream
generation. There is no debug-insertion hook. After routing, export the
matching probes:

```tcl
open_run impl_1
write_debug_probes -force {memory-profile.ltx}
```

On Windows, keep the implementation run path short: Vivado's debug-hub
generator rejects temporary directory paths longer than 146 characters.
An isolated project can retain its completed synthesis while launching
implementation into a shorter directory with `launch_runs impl_1 -dir
{D:\Retro\Builds\memory-profile} -to_step write_bitstream -jobs 4`.

Check full setup/hold, SDRAM input setup/hold, CDC bus skew and route completion
again. Instrumentation changes placement; a successful non-profiled route does
not qualify the profiling image.

The original 2026-11-15 R6 counter-only profiling build passes routing with
setup/hold slack +0.113/+0.033 ns and BRAM usage 270/365 tiles (241 without profiling).
All 76,690 routable nets are routed, with zero routing errors and no
unconstrained internal endpoints. All 16 SDRAM read bits retain the 11 ns/3 ns
requirements, with worst read setup/hold +0.185/+0.162 ns; CDC bus-skew checks
pass. The controller remains at 125 MHz with a +135-degree sample phase.
Nine memory simulations and both CPU boot tests pass. The instrumented image
has since booted on R6 and produced a validated hardware capture; see the
results below.

## Capture on R6

1. Program the profiling BIT in Hardware Manager and associate its matching
   LTX. Use a JTAG frequency of 6 MHz (the debug hub uses the free-running
   Amiga master clock).
2. Confirm normal boot with the same ROM/settings as the working CAS-fixed
   image, then run `Desire-BaconofHoper.adf`.
3. Source the helper in Vivado's Tcl console:

   ```tcl
   source {D:\Retro\SourceTree\Repos\Amiga-Core\CORE\src\scripts\capture_memory_profile.tcl}
   ```

4. At approximately **3:50** in the demo, run:

   ```tcl
   capture_memory_profile {D:\Retro\memory-profile.csv}
   ```

   Choose an existing output directory and a new filename. The helper arms
   only the memory ILA; it does not program the FPGA or stop the Amiga.
   It waits up to 120 seconds and exports the capture.

Sampling stores one main-clock snapshot every `2^21` cycles, approximately
74 ms. A capture spans approximately 76 seconds and should include the
heavy-DMA section at **4:10-4:36**. Do not open the QNICE monitor, reset the
machine or change RAM settings during capture. Return the CSV with any
visible glitches and the approximate demo time at which capture was armed.
JTAG capture has been verified on R6 with the matching profiling BIT/LTX.

## Targeted read-stall capture

The baseline five-probe image adds cycle-by-cycle cache and backend observations
without changing cache behaviour, memory timing or the actual hold equation.
It requires its own BIT and matching LTX; the original counter-only image
cannot provide the new trace. The counter capture procedure above still
works with the new image.

The 2026-11-15 R6 five-probe build passes routing with setup/hold slack
+0.185/+0.017 ns and BRAM usage 273.5/365 tiles. All 77,443 routable nets
are routed with zero routing errors and no unconstrained internal endpoints.
SDRAM remains at 125 MHz with the +135-degree sample phase; all 16 read
bits retain their 11 ns/3 ns requirements, with worst read setup/hold
+0.185/+0.162 ns. CDC bus-skew checks and all nine memory simulations pass.
The exported LTX has exactly one ILA with widths 1008/8/1/128/4 and the
expected probe names and packed-bit ordering. Subsequent R6 captures validate
the raw trace path; see the targeted-capture findings below.

Program the targeted read-trace BIT/LTX in Hardware Manager, confirm normal
boot with the same ROM/settings and run the same demo. Source the same helper:

```tcl
source {D:\Retro\SourceTree\Repos\Amiga-Core\CORE\src\scripts\capture_memory_profile.tcl}
```

**Wait until the horizontal-tube scene is visible before arming.** Unlike
the approximately 76-second counter capture, this trace records only 1024
consecutive main clocks (approximately 36 us). Arming at 3:50 would capture an
earlier scene. Run these commands one at a time during the tube scene, using
an existing directory and a new filename for each capture:

```tcl
capture_memory_read_trace {D:\Retro\Data Capture\read-trace-dma.csv} dma
capture_memory_read_trace {D:\Retro\Data Capture\read-trace-other-line.csv} other_line
capture_memory_read_trace {D:\Retro\Data Capture\read-trace-no-strobe.csv} no_strobe
```

Return all three CSVs, identifying any capture taken outside that scene.
The helper records 256 pre-trigger clocks and 768 trigger/post-trigger clocks.
It does not qualify storage with the slow sampling tick, stop the Amiga, or
access QNICE. It waits up to two minutes for the selected condition; an absent
condition is not evidence that the hardware is stuck. Stop/rearm the ILA if
the scene ends before it triggers; do not treat a later-scene capture as a
tube-scene measurement.

Available trigger kinds, all gated by framework reset deasserted, active
Amiga, actual hold and cache state `ST_WAIT_DATA`:

| Kind | Trigger flag | Additional condition |
|---|---|---|
| `dma` (default) | 3 | DMA owner and gated Chip/Slow read strobe |
| `critical` | 0 | Read in the line being filled, requested offset not yet committed |
| `other_line` | 1 | Read outside the line being filled |
| `no_strobe` | 2 | Neither raw RAM read nor raw RAM write strobe |

`critical` is available for an additional focused same-line capture using
`capture_memory_read_trace {D:\Retro\Data Capture\read-trace-critical.csv} critical`.
The flags may overlap. They describe the sampled situation, not a proven
unnecessary hold or the original owner of the outstanding fill.

### Transaction trace map

Probe 3's original low 128 bits are sampled on the same rising main-clock edge
as the counters/status; it is not delayed by an extra diagnostic register.
Addresses are normalized **word addresses**, not 68000 byte addresses.
The three 24-bit cache address fields contain zero-extended 21-bit addresses
in the current wrapper. State-dependent fields must be interpreted with the
cache state, not as independent validity indications.

| Bits | Observation |
|---|---|
| 23:0 | Current cache request address |
| 47:24 | Original miss address, including its requested word offset |
| 71:48 | Address of the registered cache BRAM read |
| 79:72 | Number of committed fill words while waiting for data |
| 82:80 | Cache state: 0 invalidate, 1 idle, 2 hit response, 3 wait data, 4 bypass wait, 5 bypass response |
| 83 | Current address matches a valid cache tag |
| 84 | Normal cache hit's BRAM data is ready |
| 85 | Early-restart fill word is ready |
| 86 | Cache BRAM read is valid (no same-address write collision) |
| 87 | Current request and original miss are in the same line |
| 88 | Current word offset is below the committed-word count |
| 89, 90 | Gated cache request / read |
| 92:91 | Cache byte write enables |
| 93 | Cache bypass |
| 94, 95 | Backend read-valid / busy at the cache |
| 116:96 | Backend read address, aligned for a line fill |
| 117 | Actual selected-backend read request |
| 118, 119 | Selected-backend read-valid / busy |
| 120 | Backend write accepted into the main-side FIFO |
| 121 | Chip/Slow RAM address selected |
| 122, 123 | Actual RAM waitrequest / valid exported to the core |
| 124, 125, 126 | Amiga active / actual hold / DMA owner |
| 127 | Cold-boot scrub active |

Probe 4 (`prof_trigger`) contains the four trigger flags above in bits 3:0.
A fill-held read to another line with bit 83 asserted is particularly useful:
it distinguishes an otherwise tag-matching address from another cache miss.
The tag match alone does not establish a safe hit: a replacement way can
retain its victim tag while being overwritten. A match in a different cache
set is unaffected by that fill; same-set matches require care.
The trace addresses remain physical, not folded cache indices. Derive their
sets using the mapping of the image being tested; see the
[folded-index experiment](#folded-index-experiment).
Same-line waits with bit 88 asserted but bit 85 clear expose the BRAM
read/commit readiness separately from the external-memory response.

## Counter map

Every counter is 48 bits. Probe 0 contains the packed counters; counter `n`
occupies `prof_data((n+1)*48-1 downto n*48)`, with counter 0 in the low bits.
Counters reset on framework reset;
local Amiga reset only suppresses active/hold/busy accounting.

| Index | Counter |
|---|---|
| 0 | Elapsed main-clock cycles, including local Amiga reset |
| 1 | Active main-clock cycles |
| 2, 3 | CPU-owned / DMA-owned held cycles |
| 4, 5 | CPU-owned / DMA-owned hold episodes |
| 6, 7 | Longest CPU-owned / DMA-owned hold, in main-clock cycles |
| 8 | Issued 16-word line read requests |
| 9 | Issued single-word bypass read requests |
| 10 | Returned backend words |
| 11 | Backend writes accepted into the main-side command FIFO |
| 12 | Active cycles with the selected backend busy |
| 13 | First responses observed |
| 14, 15 | Sum / maximum request-to-first-response latency |
| 16 | Completed read bursts |
| 17, 18 | Sum / maximum request-to-last-response latency |
| 19, 20 | Held cycles with a RAM read / write strobe |

An episode starts on an active hold's first cycle or a CPU/DMA owner change.
Latencies are response edge minus request edge, in free-running main-clock
cycles, and include request buffering/CDC/backend time. Requests and accepted
writes are counted once at the real backend interface, not from held SRAM
strobes. A single-word read increments both response counts.

Probe 1 is the eight-bit status vector:
bit 0 HyperRAM selected; 1 cache bypass; 2 local Amiga reset; 3 actual hold;
4 DMA owner; 5 backend busy; 6 RAM read; 7 RAM write.
Probe 2 is the sampling tick, used for both trigger and capture qualification.

Use counter differences between samples:

- Held percentage: `100 * (delta(2) + delta(3)) / delta(1)`.
- Mean first response: `delta(14) / delta(13)`.
- Mean full burst: `delta(17) / delta(16)`.

An interval without active cycles or the relevant responses has no defined
percentage/mean. Use the separate response counts, not read-request counts:
requests may cross interval boundaries. Maxima are cumulative since framework
reset, **not interval maxima**; do not subtract them. These counters do not
provide a cache-hit ratio or prove which requester caused another bus owner's
stall.

## First R6 hardware capture

The supplied CSV matches the CSV embedded in the native ILA archive exactly.
All 1024 samples have the sampling tick asserted, consecutive sample indices
and elapsed-counter increments of exactly `2^21`. Active cycles equal elapsed
cycles throughout the capture; no counter discontinuity was found. All sampled
status values select SDRAM with the cache enabled and local reset deasserted.

The capture spans approximately 75.6 seconds using the nominal 28.375 MHz
main clock. Flicker-free clock switching can slightly change seconds and
microsecond conversions; cycle counts and percentages are unaffected.
The user confirmed normal boot and the same visible heavy-DMA behaviour in
`Desire-BaconofHoper.adf`. The scene with three images rolling around horizontal
tubes begins approximately 18 seconds after the trigger. Exact demo-time
alignment was not supplied, so times below are relative to the capture.

| Measurement | Result |
|---|---|
| Whole-capture held time | 1.94%: CPU-owned 0.51%, DMA-owned 1.43% |
| Worst approximately one-second window | 20.70%, at 18.77-19.81 s |
| Worst approximately five-second window | 11.67%, at 18.77-23.80 s |
| Worst approximately 26-second window | 5.42%, at 17.81-43.83 s |
| Mean backend request to first response | 11.595 main-clock cycles, approximately 0.41 us |
| Mean backend request to last response | 26.595 main-clock cycles, approximately 0.94 us |
| Completed 16-word reads | 1,804,079, returning exactly 28,865,264 words |
| Single-word bypass reads | 0 |

First-response latency remains approximately 11.6 cycles in the worst
one-second window, rather than rising with the stall percentage. Across the
capture, summed last-response latency exceeds summed first-response latency
by exactly 15 cycles per completed 16-word burst. Neither endpoint has an
outstanding read, so this accounts for complete bursts: returned words are
consecutive at one word per main-clock cycle, without response-stream gaps.
The existing cumulative latency maxima remain unchanged at 14/29 cycles;
these are not newly measured interval maxima.

Of the held cycles, 78.62% have a read strobe, 0.096% have a write strobe,
and 21.29% have neither. The last category does not by itself prove an
unnecessary hold: the counters do not record cache state or the data-phase
requirements of the outstanding access. Likewise, selected-backend busy
time is not physical SDRAM utilization; writes can remain queued downstream.

The averages therefore hide substantial short-duration stalls. The next
investigation should distinguish critical-word wait from blocking behind an
in-progress cache fill, including holds without a sampled RAM strobe.
The capture does not establish a cache-hit ratio, prove a cache bug, or
justify changing cache capacity, SDRAM clocks or the hardware-qualified
chipset hold equation.

## Targeted-capture findings

The successful R6 `dma`, `other_line` and `no_strobe` captures each contain
1024 consecutive main-clock samples with their trigger mark at sample 256.
All sampled cache/reset/backend flags, address/word-availability comparisons
and trigger predicates agree with the decoded trace. Counter differences
also agree exactly with the corresponding observed events. The earlier
missing-trigger upload error is not present in this set.

These are trigger-selected snapshots of approximately 36 us, not unbiased
workload averages. They establish two distinct sources of stalls:

1. **Conflict thrashing between three DMA address streams.** The baseline
   21-bit word address uses bits 15:4 as its 12-bit cache-set index; the
   cache has two ways. Normalized word addresses `0x000120`, `0x010120`
   and `0x020120` therefore all select set `0x012`, with different tags.
   The DMA capture repeatedly accesses the third stream between accesses
   to the first two, keeping it resident while the other two evict each
   other. Backend fills for `0x010120` and `0x000120` occur at samples
   208/247, then fills for `0x010121` and `0x000121` at 317/358, and so on:
   successive words cause the same 16-word lines to be fetched again.
   The other two captures confirm this pattern.
2. **Blocking behind the remaining fill tail.** In the `other_line`
   capture, samples 291-294 hold a read of word `0x024CA8` while a fill
   for `0x000132` finishes. The addresses select different cache sets;
   the requested tag matches and its BRAM data is already ready.
   Nevertheless, the cache's wait-data state keeps the core held until
   the fill completes. No-strobe holds also follow early restart, for
   example samples 256-265 in the `no_strobe` capture. Their presence
   alone still does not establish that changing chipset hold gating is safe.

Fully observed read bursts take 11-14 main clocks to their first word and
26-29 to their last; each returns 16 consecutive words without stream gaps.
The evidence points first to avoiding redundant cache fills, not to
increasing the SDRAM clock or response FIFO depth.

## Folded-index experiment

The shared cache now XORs tag bits into the set index. With the production
21-bit word address, 16-word lines and 4096 two-way sets:

```text
tag = word_address[20:16]
set = word_address[15:4] XOR (tag << 7)
```

The captured words `0x000120`, `0x010120` and `0x020120` therefore select
sets `0x012`, `0x092` and `0x112`, instead of all selecting `0x012`.
Smaller test geometries fold additional tag bits cyclically into the index.
The complete original tag is still compared and stored; backend addresses,
256 KiB capacity, both memory backends, Kickstart BRAM, clocks and the
hardware-qualified chipset hold equation are unchanged.

The four cache data arrays use `cascade_height = 1` to disable dedicated
BRAM cascading. Vivado 2026.1 otherwise duplicates equivalent folded ADDR15
logic onto distinct nets in a cascade pair and fails DRC `REQP-1962`.
Standalone synthesis verifies that the cache still uses 64 BRAMs, with no
dedicated cascades or violations of that check. This inference override does
not change the cache's cycle-level interface.

The capture-derived regression reads the three streams in their observed
interleaved order over all 16 offsets (64 reads). This is a request-order
reproduction, not a cycle-accurate replay of the Amiga bus. The original
linear index requires **33 backend fills** with this stimulus; the folded
index requires **3**, with every returned word and physical fill address
checked. A second sequence deliberately collides three full tags under the
new mapping and verifies two-way replacement without data aliasing.
All ten memory regression snapshots pass, including cached/bypass SDRAM and
HyperRAM, byte writes, reset/scrub, ROM sizing and the smaller cache geometry.

The separate 2026-11-15 R6 folded-index profiling image passes routed timing
with setup/hold slack **+0.097/+0.017 ns** and pulse-width slack +0.264 ns.
All 77,746 routable nets are routed, with zero routing errors, no unconstrained
internal endpoints and unchanged BRAM usage of 273.5/365 tiles. SDRAM remains
at 125 MHz with the +135-degree sample phase; all 16 read bits retain their
11 ns/3 ns requirements and worst read setup/hold +0.185/+0.162 ns.
CDC bus-skew checks pass. The exported five-probe LTX has the expected
1008/8/1/128/4 widths, names, types and descending packed-bit ordering.
The previous three hardware images remain unchanged.

The R6 image has now run the demo on hardware; the user reports a large
visual and audio improvement. The counter capture below confirms lower
observed stalls. This change targets redundant fills; other-line fill-tail
blocking remains unchanged.

### R6 folded-index hardware capture (2026-11-16)

The supplied `cache-index-profile.csv` contains 1024 consecutive samples,
with its trigger at sample 0, the sampling tick asserted throughout and
exactly `2^21` elapsed and active cycles between samples. Counters are
monotonic; all sampled status values select SDRAM, cache enabled and no
local reset. The nominal capture duration is 75.608 seconds.

**Alignment limitation:** the user confirms this capture was armed **during
the tube scene**. The baseline tube scene began about 18 seconds after its
trigger. These are therefore different demo windows, and the new capture
may omit the beginning of that scene. Peak values below are maxima within
each supplied capture, not a phase-aligned scene benchmark. Whole-capture
totals must not be used to claim an exact workload speedup.

| Measurement | Linear-index baseline | Folded index |
|---|---:|---:|
| Whole-capture held time | 1.937% | 0.648% |
| Whole-capture CPU-owned held time | 0.506% | 0.324% |
| Whole-capture DMA-owned held time | 1.432% | 0.324% |
| Worst 1.035-second window | 20.702% | 2.466% |
| Worst 5.026-second window | 11.672% | 1.950% |
| Completed 16-word reads | 1,804,079 | 619,367 |
| Mean first response, main clocks | 11.595 | 11.543 |
| Mean last response, main clocks | 26.595 | 26.543 |

The new one-second peak occurs 4.435-5.469 seconds after its trigger; its
five-second peak occurs at 10.717-15.742 seconds. Observed peak held time is
about 88% and 83% lower respectively, subject to the alignment limitation.
Backend first/full latency is essentially unchanged, consistent with
reducing redundant fills rather than accelerating SDRAM.

The new capture returns exactly 9,909,872 words for its 619,367 complete
line reads, with no bypass reads and no outstanding reads at either endpoint.
Summed last-response latency exceeds summed first-response latency by exactly
15 cycles per line, consistent with consecutive word returns without gaps.
The cumulative first/full latency maxima remain 14/29 clocks at both endpoints;
these are not newly observed interval maxima.

The new capture contains 13,903,560 held clocks: 9,624,807 with a read strobe,
65,185 with a write strobe and 4,213,568 with neither. Residual holds are not
proof that the authentic hold equation should be changed.

Capture SHA256:
`059106A81F742D564D72E63C3F1868003E15E25EDBDD1ABA392709817FA10329`.
The follow-up capture below covers the heavy-DMA section after repeating the
requested 3:50 arming procedure; no additional RTL change was required.

### Follow-up capture armed at 3:50 (2026-11-16)

The supplied `cache-index-profile-350.csv` passes the same 1024-sample
cadence, active/reset/backend, monotonic-counter and trigger checks. The
capture lasts 75.608 nominal seconds and includes the heavy-DMA section.
Both comparisons use the existing baseline and the same folded-index image.

| Measurement | Linear-index baseline | Folded index | Reduction |
|---|---:|---:|---:|
| Whole-capture held time | 1.937% | 0.596% | 69.2% |
| Held time, 17.812-43.828 s after trigger | 5.415% | 1.454% | 73.2% |
| Line fills in that 26.016-second window | 1,732,948 | 478,620 | 72.4% |
| Worst 1.035-second held time | 20.702% | 2.475% | 88.0% |
| Worst 5.026-second held time | 11.672% | 1.951% | 83.3% |
| Whole-capture completed line reads | 1,804,079 | 571,255 | 68.3% |
| Mean first response, main clocks | 11.595 | 11.543 | |
| Mean last response, main clocks | 26.595 | 26.543 | |

The 26.016-second comparison uses identical sample boundaries, 241-593,
in each capture. It is also the worst window of that duration in both.
The demo was manually timed, not frame-locked, so these are approximately
matched workload windows rather than identical bus transactions.
Peak one/five-second windows are selected independently in each capture:
the new peaks occur at 26.164-27.198 s and 32.446-37.472 s after its trigger.
The reductions describe **held-cycle fractions and fill counts**, not an
equivalent percentage increase in overall demo speed.

The new capture returns exactly 9,140,080 words for 571,255 completed
16-word reads, with no bypass reads or outstanding reads at either endpoint.
Its summed last-minus-first response latency is exactly 15 clocks per
completed line; cumulative first/full maxima stay at 14/29 clocks at both
endpoints. Backend latency remains essentially unchanged. Together with
the request-pattern regression and the reported visual/audio improvement,
these results support avoiding redundant cache fills as the source of the
improvement, rather than a faster SDRAM interface.

Capture SHA256:
`03BB312A82D6B32AB9AC3C9949B6CF432E69081DEF054C8EA4F905BEFA6B39D7`.
No further performance capture is needed to establish this improvement.

### R6 boot and RAM diagnostic qualification (2026-11-17)

Using Kickstart ROM 1.3 and the folded-index R6 image at 0.5 MB Chip RAM and
0.5 MB Slow RAM, the user confirmed:

- Cold boot: passed.
- Warm boot: passed.
- Combined Chip/Slow RAM diagnostic: 135 rounds, no errors.
- Chip-only diagnostic: 15 rounds, no errors.
- Slow-only diagnostic: 18 rounds, no errors.

This completes the reported cold/warm boot and extended RAM diagnostic
checks for the SDRAM folded-index image. The test report did not specify the
duration of the 135-round run.

## Archived profiler regression

The archived `CORE\src\tests\run_hyperram_tests.ps1 -IncludeSdram` included a focused profiler
test and enables the counters in both backend integration tests. It checks
actual phase-qualified holds, owner changes, active/busy gating, accepted
writes, gapped line/single-word responses, timestamp wrap, reset and sampling.
It also checks read-trace trigger/reset gating. The cache-fill test verifies
diagnostic addresses, word availability, early restart and other-line blocking.
The tests set `G_PROFILE_ILA => false` to test counters without vendor debug IP.
The existing CPU tests separately check that exporting the hold signal does
not change boot or stalled execution.
The captured-stride test also checks folded-index conflicts and complete
physical addresses, without changing the cache capacity.

## HyperRAM baseline profiling image

The separate R6 `HyperRAM-R6-memory-profile` image uses the same folded-index
cache and five-probe profiler, with `ram_hyperram_i` forced high in its
isolated test top. The production tree and OSM configuration are unchanged.
The R6 HyperRAM controller is retained at `hr_clk` = 100 MHz; its forwarded
clock is also 100 MHz. The SDRAM controller is not selected for machine RAM.

The 2026-11-17 HyperRAM-selected profile build passes full timing and routing:
setup/hold slack **+0.104/+0.036 ns**, pulse-width slack +0.264 ns, with
77,320/77,320 routable nets and zero routing errors. No internal endpoints
are unconstrained; CDC bus-skew checks pass. The HyperRAM `hr_clk` domain has
intra-clock setup/hold slack +0.479/+0.072 ns. Total BRAM remains 273.5/365
tiles. The five-probe LTX has the expected 1008/8/1/128/4 widths, names,
types and packed-bit ordering.

For a HyperRAM baseline:

1. Program `HyperRAM-R6-memory-profile.bit` with the matching LTX at 6 MHz
   JTAG. Use Kickstart ROM 1.3 and the same 0.5 MB Chip / 0.5 MB Slow RAM
   settings as the SDRAM qualification.
2. Confirm cold and warm boots, then run the same RAM diagnostics. Stop and
   report any boot failure or diagnostic errors before proceeding.
3. Run `Desire-BaconofHoper.adf` from the start. At approximately 3:50,
   capture the same 76-second counter window:

   ```tcl
   capture_memory_profile {D:\Retro\Data Capture\hyperram-profile-350.csv}
   ```

Use a new filename in an existing directory and do not reset or change memory
settings during the capture. Return the CSV with boot/diagnostic results and
the approximate arming time. The status probe's HyperRAM-selected bit should
remain set throughout; the capture validator will check this. Compare the
241-593 sample interval and the peak windows with the folded-index SDRAM
capture. Keep the SDRAM image for A/B rollback.

### R6 HyperRAM baseline results (2026-11-17)

The user reports successful cold and warm boots, 130 rounds of combined
Chip/Slow diagnostics, 20 Chip-only rounds and 27 Slow-only rounds, all
without reported errors. The demo showed no noticeable difference from
SDRAM. The user confirms capture was armed at approximately 3:50.

The capture contains 1024 consecutive samples, trigger at sample 0, with
the sampling tick asserted and `2^21` elapsed and active clocks between
samples. Counters are monotonic, and sampled status consistently indicates
HyperRAM selected, cache enabled and no local reset. As with the SDRAM
capture, manually timed runs are not frame-locked.

| Measurement | Folded-index SDRAM | Folded-index HyperRAM |
|---|---:|---:|
| Whole-capture held time | 0.596% | 0.709% |
| Held time, samples 241-593 (26.016 s) | 1.454% | 1.643% |
| Worst 26.016-second held time | 1.454% | 1.697% |
| Line fills in each worst 26.016-second window | 478,620 | 478,128 |
| Worst 1.035-second held time | 2.475% | 2.821% |
| Worst 5.026-second held time | 1.951% | 2.272% |
| Whole-capture mean first response, main clocks | 11.543 | 15.423 |
| Whole-capture mean last response, main clocks | 26.543 | 30.423 |

The worst 26-second windows were selected independently: SDRAM starts
17.812 s after its trigger and HyperRAM 19.290 s after its trigger. The
1.478-second offset and similar line-fill counts suggest these windows
cover comparable work, but they do not prove frame-accurate alignment.
HyperRAM's worst-window held fraction is 0.243 percentage points higher
(about 16.7% relative), not a 16.7% overall demo slowdown.

The HyperRAM capture issued and completed 579,759 line reads, returning
9,276,144 words; no bypass reads or outstanding reads occur at either
endpoint. Summed last-minus-first response latency is exactly 15 clocks per
completed line. The cumulative first/last maxima are 214/229 clocks at both
endpoints, so they predate the capture and cannot be attributed to this
interval. The counters alone cannot isolate arbitration, CDC, or physical
HyperRAM latency as the cause of the higher mean.

Capture SHA256:
`8AAA26368E7FC78350140EA4DE2890B5CE7BC6A1A629F8951753400E3F578878`.
The next targeted read-stall traces should be armed during the tube scene,
using the same HyperRAM BIT/LTX and `capture_memory_read_trace` helper; these
sample cache/backend handshakes but do not by themselves reveal the physical
HyperRAM arbiter's internal state.

### HyperRAM targeted traces (2026-11-17)

The user supplied `hyperram-trace-dma.csv` and
`hyperram-trace-other-line.csv`. Both contain 1024 consecutive active
main-clock samples with HyperRAM selected, cache enabled, and a trigger
marker at sample 256. Trace predicates, status, and one-cycle counter
changes agree with the recorded signals.

The DMA capture's marker matches its requested trigger (DMA owner, held
read while filling). One fully observed 16-word read starts at sample 255,
reaches its first response after 13 clocks and its last after 28; the words
arrive consecutively. Its held samples include 13 critical-word waits and
10 no-strobe waits. These are trigger-selected samples, not a workload
average, and one burst cannot establish a latency distribution or isolate
the HyperRAM arbiter.

The other-line file is internally consistent, but its marker at sample 256
has no trigger flags asserted. There is no `other_line` trigger event
anywhere in that capture. It therefore cannot establish an other-line
stall or the cause of the unexpected trigger. Its only fully observed
16-word read takes 14 clocks to first response and 29 to last, also with
consecutive words. The console confirms the helper was armed with
`other_line`; an earlier DMA upload reported a missing trigger mark and
corrupted readback, followed by a successful DMA capture. Neither the
reason for this mismatch nor any connection to that earlier error is known.

The retry `hyperram-trace-other-line-retry.csv` passes the same checks and
has the expected `other_line` flag at its sample 256 marker. Samples 256-259
show a DMA read of word `0x000000`, whose tag and data are ready in set
`0x000`, held while a fill for word `0x113D56` in set `0xB55` completes.
The hold clears at sample 260. This is the same kind of different-set
fill-tail blocking observed in the earlier SDRAM trace, although these
trigger-selected snapshots do not establish its workload-wide cost. The
retry's single complete 16-word burst takes 13 clocks to first response
and 28 to last, with no gaps.

The DMA and other-line CSV SHA256 values are respectively
`7821D95ED63B70323D202270F1C214548986794E0A66E8B3B2B1CA0B48B98CF0`
and `C67DC30D168F89831F0C937C970B4F344770B9FBAADE7DDA63D56DF15A7B7F4B`.
The retry SHA256 is
`2E3D1B932778928EB430BF97BF02E16F1D19D1106BB79B4E483691DC26491D95`.

### Audio DMA ownership trace (2026-11-18)

The user reports slightly slower analog audio only under heavy DMA load,
with both SDRAM and HyperRAM; the earlier BRAM version sounded correct.
This is consistent with stretched chipset timing, but does not yet isolate
the audible cause or quantify how much each requester contributes.

The active local RTL routes audio as follows:

1. [Paula's audio controller](../../CORE/src/RTL/verilog/paula_audio.v)
   latches the four channels' data requests (`audio_dmal`) and pointer-restart
   requests (`audio_dmas`) at `strhor`. These are requests to Agnus, not a
   separate Paula-to-external-RAM port.
2. [Agnus's audio DMA engine](../../CORE/src/RTL/verilog/agnus_audiodma.v)
   selects the channel in its beam-position slot, maintains the sample
   pointers, and supplies the Chip RAM address and destination `AUDxDAT`
   register (`0x0AA`, `0x0BA`, `0x0CA`, `0x0DA`).
3. [Agnus's bus multiplexer](../../CORE/src/RTL/verilog/agnus.v) selects
   the audio engine when its `dma_aud` branch wins. The implemented branch
   order is disk, refresh, audio, bitplanes, sprites, copper, blitter, CPU.
   The audio branch asserts `dbr`, deasserts `dbwe`, and selects
   `address_aud`/`reg_address_aud`.
4. [The integration wiring](../../CORE/src/RTL/vhdl/minimig_m65A.vhd)
   connects Paula's request vectors to Agnus and Agnus's selected RAM
   address to Gary. [Gary](../../CORE/src/RTL/verilog/gary.v) routes DMA
   RAM data onto the custom data bus; Paula receives that data with
   Agnus's selected register address.
5. [Each Paula channel](../../CORE/src/RTL/verilog/paula_audio_channel.v)
   latches `AUDxDAT` on `clk7_en`; its sample-period counter advances on
   `clk7_en` with `cck`. [Amiga_Clk](../../CORE/src/RTL/vhdl/Amiga_Clk.vhd)
   pauses the derived timing during a RAM hold, regardless of which
   requester caused it. Consequently, graphics or CPU stalls can stretch
   audio timing even when all audio data fetches hit in cache.

The existing profiler receives only `ram_dma = agnus.dbr`, so it cannot
separate audio from other DMA. A future attribution trace should observe
the actual selected arbitration branch and audio channel, not merely
pending Paula requests. It must distinguish the current bus owner from
the initiator latched when a cache miss starts: a later audio read can be
held behind an earlier graphics fill. Counts should include all held time
alongside audio-owned held time; the latter alone does not measure audio
clock stretching.

No separate audio cache, arbitration change, or chipset-hold change is
justified by requester wiring alone. First measure ownership and/or test
safe different-set hits during a fill, retaining the hardware-qualified
hold equation.

### Requester-attribution profiling image

The extended profiler observes `dma_owner` assigned in Agnus's actual
arbitration branches. It does not change grants, RAM/cache behaviour,
clocks, or the hold equation. The owner and Paula request wires feed only
the optional profiler and are unused when `G_MEMORY_PROFILE = false`.
Five probes remain. The original requester image uses **1008/8/1/544/4**;
the corrected requester-trigger image uses **1008/8/1/544/7**. Use the
matching BIT/LTX pair. Probe 3 is data-only in both images.

Each five-bit owner value is `{audio_channel[1:0], owner_class[2:0]}`.
The channel is meaningful only for audio; other classes have channel zero.

| Class | Owner |
|---|---|
| 0 | CPU / Agnus bus not allocated |
| 1 | Refresh |
| 2 | Disk |
| 3 | Audio |
| 4 | Bitplanes |
| 5 | Sprites |
| 6 | Copper |
| 7 | Blitter |

The low 128 trace bits and original counters/trigger flags are unchanged.
In the corrected image, probe 4 bits 4, 5 and 6 mirror trace bits 147, 148
and 149, respectively, and are used for the owner triggers.
The appended fields are:

| Bits | Observation |
|---|---|
| 132:128 | Current selected owner |
| 137:133 | Initiator of the outstanding backend read |
| 138 | Backend read pending; qualifies the initiator field |
| 142:139 | Paula `audio_dmal[3:0]`, pending channel requests |
| 146:143 | Paula `audio_dmas[3:0]`, pointer-restart requests |
| 147 | Active held cycle owned by audio |
| 148 | Audio read of another line held in wait-data behind a non-audio-initiated read |
| 149 | Any active held cycle |
| 150 | Reserved zero |
| 153:151 | Owner-trace format marker, `001` |
| 159:154 | Reserved zero |
| 543:160 | Eight 48-bit held-cycle counters, class 0 at bits 207:160, class 7 at 543:496 |

The cache registers its backend read command. The profiler therefore
latches the **previous clock's owner** when that command is sampled, not
the owner of a later request. The initiator stays unchanged through early
restart and any subsequent owner changes until the burst completes.
It covers both line fills and single-word bypass reads.

Held counters increment for the currently selected class on every active
actual-hold edge, with or without a RAM strobe. They reset with the framework
reset, not a local Amiga reset, like the existing counters. Their deltas
must sum to the CPU-owned plus DMA-owned held-cycle deltas in probe 0.
They measure which bus owner is stalled, not which requester caused an
earlier fill. All eight categories stretch chipset timing, including audio.

For the hardware round, program the corrected requester-trigger
HyperRAM BIT and its matching LTX, check normal boot, and use the same
Kickstart/RAM/demo settings. Source the updated helper:

```tcl
source {D:\Retro\SourceTree\Repos\Amiga-Core\CORE\src\scripts\capture_memory_profile.tcl}
```

First, arm the approximately 76-second counter capture around demo time
**3:50**, as before. This also records the per-owner counters:

```tcl
capture_memory_profile {D:\Retro\Data Capture\hyperram-owner-profile.csv}
```

On subsequent runs, arm these one at a time **during the heavy-DMA tube
scene**, when the audio sounds slower:

```tcl
capture_memory_owner_trace {D:\Retro\Data Capture\hyperram-owner-audio.csv} audio
capture_memory_owner_trace {D:\Retro\Data Capture\hyperram-owner-audio-other-fill.csv} audio_other_fill
```

These are 1024 consecutive clocks with the marker at 256, not 76-second
captures. `audio` triggers on probe 4 bit 4; `audio_other_fill` on bit 5.
If the second condition
does not occur, it may time out after two minutes; return the console
output rather than treating an old or incomplete capture as a success.
The optional `held` kind triggers on probe 4 bit 6 when a general hold snapshot
is needed. Pending Paula requests alone do not trigger these captures.

Simulation covers all 128 combinations of Agnus's seven DMA selectors,
all four audio channels, and a blitter blocked by the slowdown counter.
The profiler regression checks a bitplane-initiated fill followed by audio
channel 2, per-owner held counts, inactive/reset gating and final-response
completion. The mocked Tcl test checks comparison bit positions, rejection
of data-only probes and older images for owner triggering, and timeout
propagation.

The separate R6 HyperRAM requester image completed implementation on
2026-11-18: setup slack **+0.101 ns**, hold slack **+0.036 ns**, pulse-width
slack +0.264 ns, zero failing timed endpoints, 79,462 fully routed nets and
zero routing errors. CDC bus-skew checks pass; HyperRAM remains at 100 MHz.
BRAM usage is 285.5/365 tiles. The existing external-I/O constraint coverage
warnings and TIMING-9/10 warnings remain the same as in the previous
HyperRAM profiling report; this is not a claim that every external port
has a specified input/output delay.

All eleven memory/cache/backend/Agnus simulation snapshots and the Tcl
helper regression pass. The exported LTX has exactly one ILA with widths
1008/8/1/544/4; all vector names and descending bit mappings were verified.
The previously delivered BIT/LTX hashes are unchanged.

New filenames and SHA256 values:

* `HyperRAM-R6-dma-owner-trace.bit`:
  `1D9C7A7B4F937B74D0BAE57F0F1AC6D3543ACEE9905955707BA58696C197373`
* `HyperRAM-R6-dma-owner-trace.ltx`:
  `8A2166D9DA44701FD52DC9C533DA0B34F6737D86CCB758C675F4064FDAFCD151`

#### First requester counter capture (2026-11-18)

`hyperram-owner-profile.csv` has 1024 samples, 1023 intervals, and one
trigger at sample zero. Backend, format, sampling cadence, and per-interval
CPU/DMA versus owner-counter totals agree. Across the capture, the
core was held for 0.7002% of active cycles. The highest-held 353-interval
window (samples 242–595, approximately 17.85–43.88 seconds after the marker)
has 12,551,693 held cycles, or 1.6955% of active cycles. Of the held cycles,
42.60% were CPU-owned, 39.57% bitplane-owned, 7.88% Copper-owned, 6.12%
blitter-owned and 3.63% audio-owned. These are current-owner counts, not
the cause of the hold. Audio-owned holds account for about 0.062% of
active time, while Paula's timing pauses on holds in all categories.

Both owner-trigger commands failed before arming: the original helper
attempted to set `TRIGGER_COMPARE_VALUE` on data-only probe 3. The existing
counter capture remains usable. The corrected probe-4 wiring and helper pass
targeted simulation and Tcl tests, but the first corrected R6 implementation
did not meet hold timing on the HyperRAM `hr_d_io[4]` input (setup +0.030 ns,
hold -0.031 ns). Do not program that build. The original requester image can
still capture general `dma` or `other_line` traces using
`capture_memory_read_trace`; these CSVs retain the owner fields but do not
specifically trigger on audio.
The helper reads trigger width from Hardware Manager's
`PROBE_PORT_BIT_COUNT` property; the displayed `prof_trigger` name need
not include a bit range.

#### Requester other-line capture (2026-11-18)

The revised helper saved `hyperram-owner-other-line.csv`. All 1024 cycles
are consecutive, and the captured status, trigger predicates, and
per-cycle counter changes are internally consistent. The ILA marker is at
sample 256, but `prof_trigger` is zero there and bit 1 is never asserted
in the entire window. This is not a confirmed `other_line` event; the
reason for the marker mismatch is unknown.

The window does contain a bitplane-initiated 16-word read at sample 740
for word address `0x0172B0`. First and last responses are 13 and 28
main-clock cycles after the request, with no response gaps. During that
same pending fill, 14 held cycles are bitplane-owned and 10 are CPU-owned
with neither RAM strobe asserted. No sample has audio selected as bus
owner. This demonstrates the distinction between the current bus owner
and the fill initiator, but cannot establish whether an audio read waits
behind a non-audio fill.

### Different-set hit-under-fill experiment

`G_HIT_UNDER_FILL` is off by default. When enabled, a selected, read-only
request with a valid tag and ready BRAM data can complete during
`ST_WAIT_DATA` if its folded set differs from the fill's set. Same-set
hits remain blocked because the old victim tag may still match data being
overwritten. Misses and writes still wait, and the existing same-line
early restart is unchanged. No second backend read is issued, and the
concurrent hit does not update LRU, so the fill can complete without
requiring a second metadata write port.

DMA arbitration and the chipset hold equation are unchanged. The focused
simulation reproduces the blocked read with the original cache, then
verifies that the enabled cache returns the ready data before the fill
ends, protects the victim and other same-set way, and completes the fill
with correct data. HyperRAM and SDRAM backend regressions also run with
the experiment enabled.

For a hardware A/B, use the same demo, Kickstart, memory configuration,
and analog audio setup. Arm the existing counter capture at the same
demo cue (around 3:50) and compare equivalent tube-scene windows against
the requester baseline: total held cycles per active cycle, per-owner
held counts, and line fills. Check cold/warm boot and RAM diagnostics
before judging the audio. The simulation establishes the cache behavior,
not the size of the demo improvement.

The isolated R6 HyperRAM comparison build is
`HyperRAM-R6-hit-under-fill.bit` with matching `HyperRAM-R6-hit-under-fill.ltx`.
It passed routed timing (setup +0.110 ns, hold +0.019 ns), DRC with zero
errors, and CDC bus-skew checks. The HyperRAM clock remains 100 MHz.
All eleven simulation snapshots passed. Hardware results are pending.
The earlier requester baseline BIT/LTX pair is unchanged.

For the first comparison, collect the long counter capture; a targeted
ILA trigger is not needed:

```tcl
source {D:\Retro\SourceTree\Repos\Amiga-Core\CORE\src\scripts\capture_memory_profile.tcl}
capture_memory_profile {D:\Retro\Data Capture\hyperram-hit-under-fill-profile.csv}
```

#### First hardware comparison (2026-11-18)

The first acquisition failed during ILA readback: Vivado reported a
completed window but could not find a trigger marker. The retry CSV passed
the 1024-sample marker, cadence, backend status, owner-counter, and trigger
consistency checks. The readback failure's cause is unknown.

The runs were not frame-locked. Correlating approximately one-second fill
and accepted-write deltas independently puts the best workload alignment
at 87 sample intervals (about 6.42 s later), rather than the estimated
manual start difference of 10 s. Over the resulting 26.03 s windows
(baseline samples 242-595, candidate samples 155-508):

| Metric | Baseline | Hit under fill |
|---|---:|---:|
| Held cycles | 12,551,693 | 12,078,576 |
| Held share of active cycles | 1.6955% | 1.6316% |
| Bitplane-owned held cycles | 4,967,036 | 4,612,616 |
| Audio-owned held cycles | 455,895 | 454,909 |
| Issued line fills | 478,689 | 478,431 |
| Mean first / last response (main clocks) | 15.347 / 30.347 | 15.336 / 30.336 |

Total held cycles fell by 3.77%; shifting the alignment one sample in
either direction gives a 3.75-3.87% reduction. The gain is primarily in
DMA-owned holds, with nearly unchanged fill volume and backend response
latency. The user reported slightly better audio. This is consistent
with less overall chipset hold time, not evidence that audio fetches
themselves improved. Keep the experiment opt-in pending repeatability
and hardware memory qualification.

#### R6 SDRAM confirmation build (2026-11-18)

The isolated comparison image `SDRAM-R6-hit-under-fill.bit` and its matching
`SDRAM-R6-hit-under-fill.ltx` force SDRAM for Chip/Slow RAM and enable
`G_HIT_UNDER_FILL`. The existing folded-index SDRAM baseline image is
unchanged. The comparison build retains 125 MHz SDRAM and the +135-degree
read-sampling phase. Routed setup/hold slack is +0.016/+0.022 ns overall
and +0.185/+0.162 ns at the SDRAM read inputs. Routing, DRC, and CDC
bus-skew checks passed.

Use the same Kickstart 1.3, 512 KiB Chip and 512 KiB Slow configuration
as the prior SDRAM run. Check cold boot, warm reset, and combined Chip/Slow
memory diagnostics, then capture the same demo with the same audio settings.
Arm at about 3:50 and record the actual cue if a retry is needed:

```tcl
source {D:\Retro\SourceTree\Repos\Amiga-Core\CORE\src\scripts\capture_memory_profile.tcl}
capture_memory_profile {D:\Retro\Data Capture\sdram-hit-under-fill-profile.csv}
```

Compare total held time, CPU/DMA held time, fill count, and response latency
against `cache-index-profile-350.csv` using workload-aligned windows.
The older capture lacks per-engine counters, so do not claim a per-engine
SDRAM A/B delta from it.

The R6 hardware run passed boot, cold/warm reset, and 22 memory-test rounds
without reported errors. The tester reported no noticeable drop in sound
quality. The counter capture armed at 3:50 without issue and passed
trigger, cadence, SDRAM status, and owner-counter consistency checks.
Its SHA256 is
`20A8D31E4BEE9B11E05CA304132202F67EBD903029CE0A97D5D145B21BC1CB4E`.

Fill and write activity both align best at zero sample offset. The runs
were not frame-locked, but the result is stable to a one-sample shift.
In the matched heavy-DMA window (samples 241-593, approximately 26 s):

| Metric | Folded-index baseline | Hit under fill |
|---|---:|---:|
| Held cycles | 10,730,720 | 10,269,298 |
| Held share of active cycles | 1.4536% | 1.3911% |
| DMA-owned held share of active cycles | 0.7856% | 0.7122% |
| CPU-owned held share of active cycles | 0.6680% | 0.6789% |
| Issued line fills | 478,620 | 478,730 |
| Mean first / last response (main clocks) | 11.550 / 26.550 | 11.553 / 26.553 |

Total held cycles fell by 4.30%, primarily through reduced DMA holds.
Fill volume and response latency were essentially unchanged. This
confirms the optimization on the tested R6 SDRAM image, not on all
boards or memory configurations.
