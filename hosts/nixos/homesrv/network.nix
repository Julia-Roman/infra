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
        51820 # WireGuard
        16261 # PZ game data
        16262 # PZ direct connection
      ];
    };

    wireguard.interfaces = {
      # franta
      wg0 = {
        ips = [ "10.2.0.2/24" ];
        listenPort = 51820;
        privateKeyFile = "/root/.wireguard/privatekey";
        peers = [
          {
            endpoint = "77.48.27.52:51821";
            publicKey = "3mY64NBkRi/CHbdIj3mAABUV1s3Ugf97H5UxpE11dHw=";
            allowedIPs = [ "10.2.0.1/32" ];
            persistentKeepalive = 25;
          }
        ];
      };
    };
  };

  boot.kernel.sysctl."net.core.rmem_max" = 8388608; # 8 MiB

  # A stale NAT/conntrack entry somewhere on the path can blackhole one exact
  # UDP port pair indefinitely, since keepalives keep refreshing it. Moving to
  # a fresh source port gets around it; the peer roams to the new endpoint.
  systemd.services.wg0-watchdog = {
    description = "Rotate wg0 listen port when the handshake goes stale";
    after = [ "wireguard-wg0.service" ];
    path = [ pkgs.wireguard-tools ];
    serviceConfig.Type = "oneshot";
    script = ''
      last=$(wg show wg0 latest-handshakes | cut -f2)
      if [ $(( $(date +%s) - last )) -lt 300 ]; then
        exit 0
      fi
      port=$(( 51821 + RANDOM % 100 ))
      echo "wg0 handshake stale, moving to port $port"
      wg set wg0 listen-port "$port"
    '';
  };

  systemd.timers.wg0-watchdog = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "5min";
      OnUnitActiveSec = "1min";
    };
  };
}
