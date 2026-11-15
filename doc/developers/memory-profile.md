# Memory stall profiling

The optional `G_MEMORY_PROFILE` generic on `MEGA65_Core` enables main-clock
counters for the shared Chip/Slow RAM path. Its default is `false`; normal
builds contain neither the counters nor an ILA. Kickstart, cache size, clocks,
memory arbitration and the actual chipset hold equation are unchanged.
No QNICE monitor access or firmware changes are needed during measurement.

The counters observe `Amiga_Clk`'s actual hold, not every asserted memory
`waitrequest`. CPU/DMA means the bus owner **during the stall**, not necessarily
the requester responsible for the outstanding cache fill.

## Profiling build

[Vivado BASIC](https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/vivado/vivado-buy.html)
supports one ILA with up to five probes, each up to 1024 bits. This design
uses the supported IP-catalog flow with five probes: 1008 counter bits,
eight status bits, one sampling tick, a 128-bit transaction trace and four
trigger flags. The original counter-only image used the first three probes.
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

Probe 3 (`prof_trace[127:0]`) is sampled on the same rising main-clock edge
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

Probe 4 (`prof_trigger[3:0]`) contains the four trigger flags above.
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

Hardware testing is still pending. This change targets redundant fills;
other-line fill-tail blocking remains unchanged. No hardware stall reduction
is claimed until a matching demo capture is compared with the baseline.

### Hardware comparison

1. Program `SDRAM-R6-125MHz-cache-index.bit` with its matching LTX at 6 MHz
   JTAG. Keep the previous images for A/B comparison.
2. Confirm cold/warm boot and run a RAM diagnostic with the same ROM and
   memory settings.
3. Run `Desire-BaconofHoper.adf` and compare the horizontal-tube scene.
4. Source the capture helper as above and arm the **counter capture at 3:50**:

   ```tcl
   capture_memory_profile {D:\Retro\Data Capture\cache-index-profile.csv}
   ```

Use an existing output directory and a new filename. This is the approximately
76-second capture, not one of the instantaneous raw read-stall triggers.
Return the CSV with the arming time and any visible differences. Compare
held-cycle percentages and issued fills over matching scene windows; raw
trigger-selected snapshot counts are not workload averages.

## Regression

`CORE\src\tests\run_hyperram_tests.ps1 -IncludeSdram` includes a focused profiler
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
