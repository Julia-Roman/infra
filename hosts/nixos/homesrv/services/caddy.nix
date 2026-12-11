{
  pkgs,
  config,
  ...
}:
{
  services.caddy = {
    enable = true;
    environmentFile = "/etc/caddy.env";
    email = "supa.codes@gmail.com";

    package = pkgs.caddy.withPlugins {
      plugins = [
        "github.com/mholt/caddy-ratelimit@v0.1.0"
      ];
      hash = "sha256-nYE5/88oJ9Od6ohlzfr3uybPlNnrqnPccmIqyn1Kz7E=";
    };

    # https://www.cloudflare.com/ips/ — strict mode takes the rightmost
    # untrusted X-Forwarded-For entry, since anything left of Cloudflare's
    # own is whatever the client chose to send. 2a06:98c0::/29 is listed
    # around 2a06:98c0:3600::/48, where every Cloudflare Worker's
    # subrequests come from: anyone can run a Worker, so that hop is the
    # client, not Cloudflare vouching for one.
    globalConfig = ''
      servers {
        trusted_proxies static 173.245.48.0/20 103.21.244.0/22 103.22.200.0/22 103.31.4.0/22 141.101.64.0/18 108.162.192.0/18 190.93.240.0/20 188.114.96.0/20 197.234.240.0/22 198.41.128.0/17 162.158.0.0/15 104.16.0.0/13 104.24.0.0/14 172.64.0.0/13 131.0.72.0/22 2400:cb00::/32 2606:4700::/32 2803:f800::/32 2405:b500::/32 2405:8100::/32 2a06:98c0::/35 2a06:98c0:2000::/36 2a06:98c0:3000::/38 2a06:98c0:3400::/39 2a06:98c0:3601::/48 2a06:98c0:3602::/47 2a06:98c0:3604::/46 2a06:98c0:3608::/45 2a06:98c0:3610::/44 2a06:98c0:3620::/43 2a06:98c0:3640::/42 2a06:98c0:3680::/41 2a06:98c0:3700::/40 2a06:98c0:3800::/37 2a06:98c0:4000::/34 2a06:98c0:8000::/33 2a06:98c1::/32 2a06:98c2::/31 2a06:98c4::/30 2c0f:f248::/32
        trusted_proxies_strict
      }
    '';

    virtualHosts = {
      "(static)" = {
        extraConfig = ''
          @static {
            file
            path *.ico *.css *.js *.gif *.webp *.avif *.jpg *.jpeg *.png *.svg *.woff *.woff2 *.mp4 *.webm
          }
          header @static Cache-Control max-age=5184000
          encode zstd gzip
        '';
      };

      "supa.codes" = {
        extraConfig = ''
          redir / https://supa.sh/ permanent
          root * /var/www/supa.codes
          file_server
          import static

          # twitch-clipper moved to s2, 308 keeps the POST
          @clipper path_regexp clipper ^/clipper(/.*)$
          redir @clipper https://clips.supa.sh/api{re.clipper.1}{?query} 308

          handle_path /twitch-clip-queue/* {
            root * /var/www/supa.codes/twitch-clip-queue
            try_files {path} /index.html
            file_server
          }
        '';
      };

      "supa.sh" = {
        extraConfig = ''
          root * /var/www/supa.sh
          file_server
          import static

          handle_errors {
            redir * https://tv.supa.sh{uri}
          }
        '';
      };

      "home.supa.sh" = {
        serverAliases = [ "supa.home.ro" ];
        extraConfig = ''
          redir * https://supa.sh/ permanent
        '';
      };

      "supa.gay" = {
        extraConfig = ''
          redir * https://bsky.app/profile/supa.gay
        '';
      };

      "zonian.is.supa.gay" = {
        extraConfig = ''
          redir * https://zonian.dev/ permanent
        '';
      };

      "pgp.supa.sh" = {
        extraConfig = ''
          redir * https://fi.supa.sh/supa_pgp.asc permanent
        '';
      };

      "probe.supa.codes" = {
        serverAliases = [ "probe.supa.sh" ];
        extraConfig = ''
          reverse_proxy :1890

          rate_limit {
            zone probe_cdn {
              match {
                not client_ip private_ranges 159.69.37.33
              }
              key    {client_ip}
              events 100
              window 60s
            }
          }
        '';
      };

      "api.lurkology.com" = {
        extraConfig = ''
          encode zstd gzip

          handle /firehose {
            # a client reading slower than the stream pins megabytes of
            # buffered chat per socket until it drains
            reverse_proxy :7814 {
              stream_timeout 12h
            }
          }

          reverse_proxy :7813
        '';
      };

      # Only the name the steering Worker's /whip* route sits on; the ingest
      # nodes have hostnames of their own.
      "ingest.lurkology.com" = {
        extraConfig = ''
          respond 404
        '';
      };

      "tv.supa.codes" = {
        extraConfig = ''
          redir https://tv.supa.sh{uri} permanent
        '';
      };

      "fi.supa.sh" = {
        serverAliases = [ "cf-fi.supa.sh" ];
        extraConfig = ''
          header Access-Control-Allow-Origin *

          # the clips moved to s2; redir runs before every handle, so link previewers follow it too
          @clips path_regexp clips ^/clips(/.*)$
          redir @clips https://clips.supa.sh{re.clips.1}{?query} permanent

          @jakeLocked {
            path /.archive/jake/*
            expression `{query.key} == "" || {query.key} != {env.JAKE_KEY}`
          }
          handle @jakeLocked {
            respond 401
          }

          @opengraph expression {path}.endsWith(".mp4") && ({header.User-Agent}.startsWith("chatterino-api-cache/") || {header.User-Agent}.contains("FFZBot/"))
          handle @opengraph {
            header >Cache-Control no-cache
            root * ${./caddy-templates}
            rewrite * /opengraph.html
            templates {
              root /var/www/fi.supa.sh
            }
            file_server
          }

          root * /var/www/fi.supa.sh
          file_server
          import static
        '';
      };

      "i.supa.sh" = {
        extraConfig = ''
          basic_auth /api/upload {
            supa $2a$14$UStJvpPMSVy9h7xXFEy6zuOTTOac3cPHf8fol0KuXvwdlCPf.A9jW
            kazimir33 $2a$14$ypyN8wUcb0oho91/7ltWMebaeMspdAGHxEygxNxmlLsxJnjU2oEqi
            soul $2a$14$eX2SOE3mF3MCt09AgxlnkeJ4U6Iwr3SWmERqG0TBCuFEN.pztAbAu
          }

          root * /var/www/i.supa.sh
          file_server

          header Access-Control-Allow-Origin *

          encode zstd gzip

          request_body {
            max_size 1024MB
          }

          redir / https://supa.sh/

          handle /api/* {
            reverse_proxy :7421
          }

          handle /robots.txt {
            respond <<EOF
            User-agent: *
            Disallow: /
            EOF 200
          }

          handle {
            try_files {path} {file.base}.*
          }

          @opengraph expression {header.User-Agent}.startsWith("chatterino-api-cache/") || {header.User-Agent}.contains("FFZBot/")
          handle @opengraph {
            header >Cache-Control no-cache
            templates
            try_files /templates/thumbnail.html
          }

          rate_limit {
            zone filehost {
              match {
                not remote_ip private_ranges
              }
              key    {client_ip}
              events 100
              window 60s
            }
          }
        '';
      };

      "attic.supa.sh" = {
        extraConfig = ''
          reverse_proxy ${config.services.atticd.settings.listen}
        '';
      };

      "jelly.supa.sh" = {
        extraConfig = ''
          reverse_proxy 127.0.0.1:8096
        '';
      };

      "qbt.supa.sh" = {
        extraConfig = ''
          reverse_proxy 127.0.0.1:8113
        '';
      };

      "pogly.supa.sh" = {
        extraConfig = ''
          import static

          @spacetime {
            path /identity/*
            path /database/*
            path /energy/*
          }

          handle @spacetime {
            reverse_proxy localhost:12661
          }

          handle {
            root * /var/www/pogly.supa.sh
            try_files {path} /index.html
            file_server
            header @static Cache-Control max-age=5184000
          }
        '';
      };

      "logs.supa.codes" = {
        extraConfig = ''
          handle /robots.txt {
            respond <<EOF
            User-agent: *
            Disallow: /
            EOF 200
          }

          reverse_proxy :8025
          encode zstd gzip

          rate_limit {
            zone logs {
              match {
                not remote_ip private_ranges
              }
              key    {client_ip}
              events 50
              window 10s
            }
          }
        '';
      };

      "chat.supa.codes" = {
        extraConfig = ''
          @trailing path_regexp trailing ^(.+)/$
          redir @trailing {re.trailing.1} permanent

          root * /var/www/chat.supa.codes
          try_files {path}.html
          file_server
          import static
        '';
      };

      "metrics.supa.codes" = {
        extraConfig = ''
          reverse_proxy :3133
        '';
      };

      "n8n.supa.codes" = {
        extraConfig = ''
          # files n8n workflows publish, see n8n.nix
          handle_path /files/* {
            root * /var/lib/n8n-public
            file_server
          }
          handle {
            reverse_proxy :5678
          }
        '';
      };

      "umami.supa.codes" = {
        serverAliases = [ "intel.supa.sh" ];
        extraConfig = ''
          reverse_proxy :1700
        '';
      };

      "live.supa.sh" = {
        extraConfig = ''
          reverse_proxy :8889
        '';
      };

      "mtx-hls.supa.sh" = {
        extraConfig = ''
          reverse_proxy :8888
        '';
      };

      "mc.supa.sh" = {
        extraConfig = ''
          redir /bluemap /bluemap/ permanent
          redir / /bluemap
          handle_path /bluemap/* {
            reverse_proxy :8100
          }
          encode zstd gzip
        '';
      };

      "txadmin.supa.codes" = {
        extraConfig = ''
          redir * https://tx.3pixeli.ro{uri} permanent
        '';
      };

      "rp.supa.sh" = {
        extraConfig = ''
          redir * https://discord.gg/pGp8RkxKdu
        '';
      };

      "tx.3pixeli.ro" = {
        extraConfig = ''
          reverse_proxy 127.0.0.1:40120
        '';
      };

      "staging-tx.3pixeli.ro" = {
        extraConfig = ''
          reverse_proxy 127.0.0.1:40121
        '';
      };

      "logs.zonian.dev" = {
        serverAliases = [ "bestlogs.supa.codes" ];
        extraConfig = ''
          reverse_proxy :10002
          encode zstd gzip
        '';
      };

      "bestlogs.lurkology.com" = {
        extraConfig = ''
          handle /robots.txt {
            respond <<EOF
            User-agent: *
            Disallow: /
            EOF 200
          }

          # bestlogs rate-limits on the last X-Forwarded-For entry, which
          # Caddy would otherwise set to the Cloudflare edge.
          reverse_proxy :10002 {
            header_up X-Forwarded-For {client_ip}
          }
          encode zstd gzip
        '';
      };
    };
  };
}
