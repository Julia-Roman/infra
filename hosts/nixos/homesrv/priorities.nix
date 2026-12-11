{ lib, ... }:
let
  # Realtime services: a stall of tens of milliseconds is audible or visible to
  # users, so they win CPU contention against the analytics workloads.
  realtime = [
    "mediamtx"
    "lurkology-ingest"
    "srt-stream-receiver"
    "fivem"
    "mc-supa"
  ];
  # Small enough to simply keep out of zram, where faulting a page back in is
  # exactly such a stall. The game servers set their own swap limits.
  noSwap = [
    "mediamtx"
    "lurkology-ingest"
    "srt-stream-receiver"
  ];
  # Throughput workloads that spike to all cores (queries, merges, backfills).
  batch = [
    "clickhouse"
    "bestlogs-rs"
  ];
  forAll = names: serviceConfig: lib.genAttrs names (_: { inherit serviceConfig; });
in
{
  # CPUWeight only matters while the CPU is saturated; the default is 100.
  systemd.services = lib.mkMerge [
    (forAll realtime { CPUWeight = 500; })
    (forAll noSwap { MemorySwapMax = 0; })
    (forAll [ "caddy" ] { CPUWeight = 300; })
    (forAll batch { CPUWeight = 50; })
  ];
}
