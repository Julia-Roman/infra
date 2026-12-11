{
  pkgs,
  ...
}:
{
  networking = {
    interfaces.enp2s0.wakeOnLan.enable = true;
    # Privacy addresses pile up, a new pair whenever the old one is deprecated, and
    # lurkology-ingest advertises each one as an ICE candidate.
    tempAddresses = "disabled";
    nftables.enable = true;

    firewall = {
      # Other ports might be opened by services (openFirewall = true)
      enable = true;
      allowedTCPPorts = [
        80
        443
        57386 # bittorrent
        25565 # Minecraft
        1935 # RTMP (lurkology-ingest)
        7817 # WebRTC over TCP (lurkology-ingest)
        8554 # RTSP
        30120 # FiveM
        30169 # FiveM staging
      ];
      allowedUDPPorts = [
        80
        443
        57386 # bittorrent
        8080 # srt-relay
        7817 # WebRTC (lurkology-ingest)
        8189 # WebRTC (ICE)
        8890 # SRT
        24454 # Minecraft (voicechat)
        30120 # FiveM
        30169 # FiveM staging
        16261 # PZ game data
        16262 # PZ direct connection
      ];
    };
  };

  systemd.services.enp2s0-flow-control-off = {
    description = "Disable Ethernet flow control on enp2s0";
    wantedBy = [ "multi-user.target" ];
    bindsTo = [ "sys-subsystem-net-devices-enp2s0.device" ];
    after = [ "sys-subsystem-net-devices-enp2s0.device" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.ethtool}/bin/ethtool -A enp2s0 rx off tx off";
      # ethtool exits 80 when the setting is already in place
      SuccessExitStatus = 80;
    };
  };

  boot.kernel.sysctl = {
    "net.core.rmem_max" = 8388608; # 8 MiB
    # QUIC stacks (MoQ, HTTP/3) ask for ~7.5 MB send buffers and silently get
    # the cap instead.
    "net.core.wmem_max" = 8388608;
    # Live streams over TCP (RTMP, RTSP, HLS) send in bursts with idle gaps;
    # by default every gap resets the congestion window to its initial size.
    "net.ipv4.tcp_slow_start_after_idle" = 0;
    # Keep at most 128 KiB of unsent data per socket in the kernel, so a
    # stream that falls behind is noticed by the application instead of
    # queueing seconds of stale video in the send buffer.
    "net.ipv4.tcp_notsent_lowat" = 131072;
  };
}
