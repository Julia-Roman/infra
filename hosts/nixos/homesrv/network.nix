{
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

  boot.kernel.sysctl."net.core.rmem_max" = 8388608; # 8 MiB
}
