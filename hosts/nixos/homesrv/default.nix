{
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./hardware.nix
    ./users.nix
    ./permissions.nix
    ./network.nix
    ./priorities.nix
  ]
  ++ (import ./services);

  boot = {
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
      timeout = 1;
    };
    kernel.sysctl = {
      # Swap is zram, so swapping idle memory out costs less than reading
      # evicted page cache back from disk.
      "vm.swappiness" = 100;
      # Swap readahead (8 pages by default) only helps on seeking disks; on zram
      # it decompresses seven pages nobody asked for on every fault.
      "vm.page-cluster" = 0;
      # ClickHouse and Postgres churn the page cache at ~200 MB/s. With the
      # default (10) kswapd only starts once ~100 MB is free and cannot keep up,
      # so every process ends up reclaiming inside its own allocations
      # (allocstall was in the tens of millions). This wakes kswapd at ~550 MB
      # free and has it reclaim up to ~1 GB.
      "vm.watermark_scale_factor" = 150;
      # Postgres' shared memory needs 2108 pages (`SHOW
      # shared_memory_size_in_huge_pages`); raise this with shared_buffers or
      # huge_pages = try silently falls back to normal pages.
      "vm.nr_hugepages" = 2200;
    };
    tmp = {
      useTmpfs = true;
      tmpfsSize = "50%";
    };
  };

  zramSwap = {
    enable = true;
    memoryPercent = 100;
  };

  # intel_pstate: sets the energy preference to performance, so cores do not
  # ramp up from a low frequency when a media or game packet wakes them.
  powerManagement.cpuFreqGovernor = "performance";

  time.timeZone = "UTC";

  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      intel-media-driver
      intel-vaapi-driver
      vpl-gpu-rt # QSV runtime for Gen12+, without it MFX session creation fails
      libva-vdpau-driver
      libvdpau-va-gl
      intel-compute-runtime # OpenCL filter support (hardware tonemapping and subtitle burn-in)
    ];
  };

  nixpkgs.config.packageOverrides = pkgs: {
    intel-vaapi-driver = pkgs.intel-vaapi-driver.override { enableHybridCodec = true; };
  };

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "iHD";
  }; # Force intel-media-driver

  security = {
    sudo.wheelNeedsPassword = false;
    sudo.execWheelOnly = true;
    rtkit.enable = true;
  };

  services = {
    xserver.videoDrivers = [ "intel" ];

    openssh = {
      enable = true;
      ports = [ 38126 ];
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
      };
      openFirewall = true;
    };

    udev.enable = true;

    smartd.enable = true;

    vnstat.enable = true;

    jellyfin = {
      enable = true;
      hardwareAcceleration = {
        enable = true;
        type = "qsv";
        device = "/dev/dri/renderD128";
      };
      # encoding.xml already exists, so without this the options below are never applied
      forceEncodingConfig = true;
      transcoding = {
        enableHardwareEncoding = true;
        enableIntelLowPowerEncoding = true; # HuC is loaded and authenticated
        # UHD 730 (Alder Lake): no VP8 decode, no AV1 encode
        hardwareDecodingCodecs = {
          h264 = true;
          hevc = true;
          mpeg2 = true;
          vc1 = true;
          vp9 = true;
          av1 = true;
          hevcRExt10bit = true;
          hevcRExt12bit = true;
        };
        # no hevc encoding: low-power hevc turns dark film grain into blocks at streaming bitrates
        # (needs ~4x the bitrate of low-power h264 to look as good)
      };
    };

    postgresql = {
      enable = true;
      enableTCPIP = true;
      settings = {
        shared_preload_libraries = "pg_stat_statements";
        # the defaults size Postgres for a small VM on spinning disks; this host has 31 GB and NVMe
        shared_buffers = "4GB";
        effective_cache_size = "12GB";
        work_mem = "16MB";
        maintenance_work_mem = "512MB";
        random_page_cost = 1.1;
        effective_io_concurrency = 200;
        # lurkology rewrites ~150k rows every 5 minutes; checkpoints that often log most pages it
        # touches in full, and WAL volume was forcing a third of them
        checkpoint_timeout = "15min";
        max_wal_size = "16GB";
        wal_compression = "lz4";
      };
    };

    mysql = {
      enable = true;
      package = pkgs.mariadb;
    };

    clickhouse.enable = true;
  };

  programs.nix-ld.enable = true;

  environment.etc."clickhouse-server/config.xml".source =
    lib.mkForce ./etc/clickhouse-server/config.xml;

  system.stateVersion = "23.11";
}
