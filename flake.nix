{
  description = "NixOS Development Workstation";

  # Determinate Nix is built from nix-src. The nixConfig below names the substituter
  # and key that Determinate's advanced installation guide gives for upgrading to it.
  # Without them, a machine that is not yet on Determinate may build Nix itself on its
  # first build. The default output, the unattended ISO (x86_64-linux only), is built
  # from the option defaults, because in a git checkout a flake reads only tracked files and installer/
  # is git-ignored, so a host's own ISO comes from its host repository. Booting that
  # default ISO on a machine where it finds no bootloader on a partition labelled ESP or boot erases
  # /dev/nvme0n1, the default diskDevice, after a 10-second countdown. Nothing in this flake's NixOS configuration, the Determinate NixOS module, micro-desktop or the install helper sets the Determinate cache or its key on a host, so a host built from here starts without them. A developer's machine may already have them in its own Nix configuration. Nix still
  # asks about each of the two nixConfig settings unless the answer is already saved,
  # and after each answer whether to remember it. docs/install-new-host.md, step 2,
  # says what to answer.
  nixConfig = {
    extra-substituters = [ "https://install.determinate.systems" ];
    extra-trusted-public-keys = [
      "cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    determinate = {
      url = "https://flakehub.com/f/DeterminateSystems/determinate/*";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-common = {
      url = "github:Avunu/nixos-common/release";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-micro-desktop = {
      url = "github:Avunu/nixos-micro-desktop";
      inputs.nixpkgs.follows = "nixpkgs";
      # Both import its modules, and two copies would declare each option twice.
      inputs.nixos-common.follows = "nixos-common";
    };
    rclone-nix = {
      url = "github:Avunu/rclone-nix";
      # inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-install-helper = {
      url = "github:Avunu/nixos-install-helper";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Rakazo's desktop app, command-line client and connectors (services.rakazo.client).
    rakazo-nix = {
      url = "github:Avunu/rakazo-nix/release";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The AutoCraft Task Runner (services.autocraft-task-runner).
    autocraft-nix = {
      url = "github:Avunu/autocraft-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      ...
    }:
    let
      lib = nixpkgs.lib;
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: lib.genAttrs supportedSystems f;

      # This repository's own installer: a generic workstation whose identity
      # is chosen at install time, living on as a small /etc/nixos flake that
      # imports devWorkstation from here. Started in an empty directory, its
      # wizard instead bootstraps a repository for one machine, whose flake
      # calls lib.mkHost with `repo` (nixos-install-helper's lib.mkHost).
      template = self.lib.mkHost {
        inherit self;
        upstream = "github:Avunu/nixos-dev-workstation";
      };
    in
    {
      # nixos-install-helper's lib.mkHost with this project filled in: what this
      # flake's own installer is built from, and the one call a host repo's
      # flake makes.
      lib.mkHost =
        args:
        inputs.nixos-install-helper.lib.mkHost (
          {
            inherit nixpkgs;
            module = self.nixosModules.devWorkstation;
            optionRoot = "devWorkstation";
            installer.hints.diskDevice = "disk-device";
            # New host repos: suggested owner, and keys every one's secrets are
            # also encrypted to, beside the machine's own sshKeys.
            defaultOwner = "Avunu";
            adminKeys = [
              # kevin
              "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOv4SpIhHJqtRaYBRQOin4PTDUxRwo7ozoQHTUFjMGLW"
              # gideon
              "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHZ2QESOCg6FpzUrq/7dmsFZV9WjUWOE/YA8ywNj4xJb"
            ];
            # Determinate Nix may not be in cache.nixos.org, so without this, a host
            # repo built from a machine not yet on Determinate may compile Nix.
            nixConfig = {
              extra-substituters = [ "https://install.determinate.systems" ];
              extra-trusted-public-keys = [
                "cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM="
              ];
            };
          }
          // args
        );

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            packages = [
              pkgs.mcp-nixos
            ];
          };
        }
      );
      # Installer artifacts (x86_64): settingsSchema + unattended/guided ISOs,
      # default = the unattended ISO. The old install-dev-workstation wrapper is
      # superseded by `nix run` (the wizard).
      packages.x86_64-linux = template.packages.x86_64-linux // {
        default = template.packages.x86_64-linux.installerIso;
      };

      nixosModules.devWorkstation =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        with lib;
        let
          cfg = config.devWorkstation;

          # Installed from, and tracking, its own host repository (lib.mkHost).
          repoManaged = config.installHelper.enable && config.installHelper.flakeStyle == "repo";

          # Chromium-family hardware acceleration flags.
          #
          # Every Chromium and Electron app on this workstation ships with
          # VA-API off. The hardware is there — on Kaby Lake, `vainfo` reports
          # the iHD driver with H.264, HEVC, VP8, VP9 and JPEG decode plus
          # H.264/HEVC encode, and a VA-API transcode of the same clip costs
          # 69% of one CPU against 293% for the software path — but nothing
          # reaches for it. Reading drm-engine-video out of /proc/*/fdinfo
          # across every browser and Electron process on a machine that had
          # been up 22 hours returned exactly zero nanoseconds: not one frame
          # had ever been decoded on the video engine. Every video these apps
          # play is decoded on a CPU that is already the bottleneck.
          #
          # The Vaapi* features are listed together because Chromium's own
          # gate has moved between them across releases and it ignores names
          # it does not recognise, so naming several is safe and naming one is
          # a bet on a version. WaylandWindowDecorations is repeated from the
          # nixpkgs wrappers' own NIXOS_OZONE_WL block: a second
          # --enable-features overrides the first rather than merging with it,
          # so anything that block would have set has to be restated here.
          #
          # --ignore-gpu-blocklist is aimed at Claude Desktop specifically
          # (see claudeDesktop below) and is inert where the GPU is already in
          # use, which for Chrome and VSCode it demonstrably is — 55 s and
          # 302 s of render-engine time respectively over that same 22 hours.
          chromiumGpuFlags = concatStringsSep " " [
            "--ignore-gpu-blocklist"
            "--enable-zero-copy"
            "--enable-features=VaapiVideoDecodeLinuxGL,VaapiVideoDecoder,VaapiVideoEncoder,VaapiIgnoreDriverChecks,WaylandWindowDecorations"
          ];

          # Claude Desktop, with the flags above.
          #
          # Unlike its Electron siblings it does no GPU work at all: zero
          # nanoseconds on every engine across all of its processes over 22
          # hours, while VSCode — same Chromium, same session — accumulated
          # 302 s on the render engine. Its live GPU process carried
          # --use-gl=disabled, which a freshly-created profile does not, so
          # the app is falling back to software compositing at some point
          # during a session rather than being configured that way.
          #
          # --ignore-gpu-blocklist is the standard remedy for that fallback
          # and it does change what the GPU process is launched with. It has
          # NOT been shown to restore GPU compositing here, because the
          # fallback takes hours to reproduce and a short run renders nothing
          # measurable either way. Treat this one as a mitigation to verify in
          # normal use, not as a fix already demonstrated:
          #
          #   grep -H drm-engine /proc/$(pgrep -f 'claude-desktop.*gpu-process')/fdinfo/* \
          #     | grep -v ':\s*0 ns'
          #
          # A wrapper rather than an override because the package comes from
          # the llm-agents flake and takes no commandLineArgs argument. The
          # .desktop files launch it as bare `claude-desktop` off PATH, so
          # they pick this up without needing to be rewritten.
          claudeDesktop =
            let
              base = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-desktop;
            in
            pkgs.symlinkJoin {
              name = "claude-desktop-accelerated";
              paths = [ base ];
              nativeBuildInputs = [ pkgs.makeWrapper ];
              postBuild = ''
                wrapProgram $out/bin/claude-desktop \
                  --add-flags ${escapeShellArg chromiumGpuFlags}
              '';
              inherit (base) meta;
            };

          # Obsidian registers app:// with codeCache, so Chromium keeps V8
          # bytecode for app.js in ~/.config/obsidian/Code Cache. When nixpkgs
          # bumps the Electron underneath it (seen on 43.7.11 -> 43.8.3), the
          # stale cache is not rejected: the renderer's own webFrame bootstrap
          # throws "Cannot read properties of undefined (reading
          # 'defineProperty')" and every vault window opens blank. Deleting
          # the cache is the only fix, so do it whenever the package changes.
          #
          # The stamp is the obsidian store path, which changes with any
          # Electron or Obsidian bump. If an instance is already running, the
          # new launch just hands off to it; leave the stamp stale so the
          # next cold start clears the cache instead of pulling it out from
          # under the live process. The .desktop file launches bare
          # `obsidian` off PATH, so it picks this wrapper up as-is.
          obsidianWrapped =
            let
              base = pkgs.obsidian;
              clearStaleCodeCache = pkgs.writeShellApplication {
                name = "obsidian-clear-stale-code-cache";
                runtimeInputs = [ pkgs.coreutils ];
                text = ''
                  dir="''${XDG_CONFIG_HOME:-$HOME/.config}/obsidian"
                  stamp="$dir/.nix-code-cache-stamp"
                  [ "$(cat "$stamp" 2>/dev/null)" = "${base}" ] && exit 0
                  if lock=$(readlink "$dir/SingletonLock" 2>/dev/null) && kill -0 "''${lock##*-}" 2>/dev/null; then
                    exit 0
                  fi
                  rm -rf "$dir/Code Cache"
                  mkdir -p "$dir"
                  printf '%s' "${base}" > "$stamp"
                '';
              };
            in
            pkgs.symlinkJoin {
              name = "obsidian-${base.version}";
              paths = [ base ];
              nativeBuildInputs = [ pkgs.makeWrapper ];
              postBuild = ''
                wrapProgram $out/bin/obsidian \
                  --run ${escapeShellArg "${lib.getExe clearStaleCodeCache} || true"}
              '';
              inherit (base) meta;
            };

          # One Noctalia plugin from ./noctalia-plugins, at the path a `path` plugin
          # source reads: /run/current-system/sw/share/noctalia-plugins.
          noctaliaPlugin =
            name:
            pkgs.runCommand "noctalia-plugin-${name}" { } ''
              mkdir -p $out/share/noctalia-plugins
              cp -r ${./noctalia-plugins + "/${name}"} $out/share/noctalia-plugins/${name}
            '';

          customDistroIcon = (
            pkgs.runCommand "custom-distro-icon" { } ''
              install -D ${./logo.svg} $out/share/icons/hicolor/scalable/apps/distributor-logo.svg
            ''
          );

          editRcloneConfig = pkgs.writeShellApplication {
            name = "edit-rclone-config";
            runtimeInputs = with pkgs; [
              inputs.agenix.packages.${system}.default
              rclone
            ];
            text = ''
              set -euo pipefail
              TMPCONF="$(mktemp --suffix=.conf)"
              trap 'rm -f "$TMPCONF"' EXIT
              # A checkout of the machine's host repo when run from one;
              # otherwise the local install's /etc/nixos.
              if [ ! -f secrets.nix ]; then
                cd /etc/nixos
              fi

              SECRET="secrets/rclone.age"
              IDENTITY_FLAG=""

              while getopts "i:" opt; do
                case "$opt" in
                  i) IDENTITY_FLAG="-i $OPTARG" ;;
                  *) echo "Usage: edit-rclone-config [-i key-file]" >&2; exit 1 ;;
                esac
              done

              if [ -f "$SECRET" ]; then
                echo "Decrypting rclone config..."
                # shellcheck disable=SC2086
                agenix $IDENTITY_FLAG -d "$SECRET" > "$TMPCONF"
              else
                echo "No existing secret found, starting with empty config."
                touch "$TMPCONF"
              fi

              chmod 600 "$TMPCONF"
              echo "Launching rclone config..."
              ${pkgs.rclone}/bin/rclone --config "$TMPCONF" config

              echo "Re-encrypting to $SECRET..."
              # shellcheck disable=SC2086
              agenix $IDENTITY_FLAG -e "$SECRET" < "$TMPCONF"
              echo "Done. Secret updated."
            '';
          };

          # Build our global npm utilities cleanly from the lockfile
          globalNpmTools = pkgs.buildNpmPackage {
            pname = "global-npm-tools";
            version = "1.0.0";

            # Only the manifests; keeps a local `npm install` in
            # ./global-npm-tools from leaking node_modules into the build, which
            # would make npm consider the tree "up to date" and skip unpacking.
            src = lib.fileset.toSource {
              root = ./global-npm-tools;
              fileset = lib.fileset.unions [
                ./global-npm-tools/package.json
                ./global-npm-tools/package-lock.json
              ];
            };

            npmDeps = pkgs.importNpmLock {
              npmRoot = ./global-npm-tools;
            };

            npmConfigHook = pkgs.importNpmLock.npmConfigHook;

            # This prevents Nix from attempting to run a production bundler
            # since we only care about the CLI binaries inside node_modules
            dontNpmBuild = true;

            # The `bun` npm package ships a placeholder bin/bun.exe and a
            # postinstall (`node install.js`) that resolves
            # @oven/bun-<platform>/bin/bun and then *executes* it with
            # `--version` to validate it before moving it into place. That
            # prebuilt ELF wants /lib64/ld-linux-x86-64.so.2, which exists
            # neither in the build sandbox nor on NixOS, so the exec fails and
            # install.js reports the misleading
            # `Failed to find package "@oven/bun-linux-x64"` before trying to
            # re-download it over the (sandboxed, offline) network.
            # Skip install scripts and do the postinstall's job below instead.
            npmRebuildFlags = [ "--ignore-scripts" ];

            nativeBuildInputs = [ pkgs.autoPatchelfHook ];
            buildInputs = [ pkgs.openssl ];

            # Promote the platform binary that install.js would have installed,
            # and repoint the `bun` package's placeholders at it so anything
            # resolving through node_modules/.bin also works.
            postInstall = ''
              pkgdir="$out/lib/node_modules/global-npm-tools"
              install -Dm755 "$pkgdir/node_modules/@oven/bun-linux-x64/bin/bun" "$out/bin/bun"
              ln -s bun "$out/bin/bunx"
              # Symlink rather than ship a second 80 MB copy of the binary.
              ln -sf "$out/bin/bun" "$pkgdir/node_modules/@oven/bun-linux-x64/bin/bun"
              ln -sf "$out/bin/bun" "$pkgdir/node_modules/bun/bin/bun.exe"
              ln -sf "$out/bin/bun" "$pkgdir/node_modules/bun/bin/bunx.exe"
            '';
          };

          # config.nix.package, not pkgs.nix: the Nix the daemon is running (Determinate
          # Nix), not nixpkgs'.
          systemOptimize = pkgs.writeShellApplication {
            name = "system-optimize";
            runtimeInputs = [
              config.nix.package
            ];
            text = ''
              nix-env --delete-generations old
              sudo nix-env -p /nix/var/nix/profiles/system --delete-generations old
              sudo nix-collect-garbage -d
              rm -rf ~/.cache/nix
              rm -rf ~/.cache/nix-eval-cache
              sudo nix-store --optimize
            '';
          };

          # Both run from any project or directory, so they are installed on
          # every machine rather than in one dev shell. The logic lives in
          # scripts/ as plain shell; writeShellApplication puts the runtime
          # tools on PATH and runs shellcheck over it when the system builds.
          updateFlake = pkgs.writeShellApplication {
            name = "update-flake";
            runtimeInputs = [
              config.nix.package
              pkgs.coreutils
              pkgs.git
            ];
            text = builtins.readFile ./scripts/update-flake.sh;
          };

          updateRepos = pkgs.writeShellApplication {
            name = "update-repos";
            runtimeInputs = [
              pkgs.findutils
              pkgs.git
            ];
            text = builtins.readFile ./scripts/update-repos.sh;
          };
        in
        {
          imports = [
            # Swaps nix.package for Determinate Nix and runs the daemon as
            # determinate-nixd, which owns /etc/nix/nix.conf; everything NixOS
            # generates from nix.settings (here and in microDesktop) moves to
            # nix.custom.conf, which it includes. `determinate.enable = false` backs
            # it out.
            inputs.determinate.nixosModules.default
            inputs.nixos-common.nixosModules.default
            inputs.nixos-micro-desktop.nixosModules.microDesktop
            inputs.rclone-nix.nixosModules.default
            inputs.agenix.nixosModules.default
            # Rakazo's desktop app, command-line client, connectors and meeting
            # transcription, all off until a host repository turns them on under
            # services.rakazo.client (docs/rakazo.md). It sets no container option.
            inputs.rakazo-nix.nixosModules.client
            # For installHelper.flakeStyle/repo, read below. mkProject imports
            # the same file into its install systems; the module system
            # de-duplicates it by path.
            inputs.nixos-install-helper.nixosModules.installHelper
            inputs.autocraft-nix.nixosModules.task-runner
          ];

          options.devWorkstation = {
            hostName = mkOption {
              type = types.strMatching "[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?";
              default = "nixos";
              description = "1 to 63 lowercase letters, digits and hyphens, not starting or ending with a hyphen.";
            };
            diskDevice = mkOption {
              type = types.str;
              default = "/dev/nvme0n1";
              description = "Disk device for installation";
            };
            bootMode = mkOption {
              type = types.enum [
                "uefi"
                "legacy"
              ];
              default = "uefi";
              description = "Boot mode: uefi (systemd-boot) or legacy (GRUB)";
            };
            timeZone = mkOption {
              type = types.str;
              default = "America/New_York";
              description = "System timezone";
            };
            locale = mkOption {
              type = types.str;
              default = "en_US.UTF-8";
              description = "System locale";
            };
            username = mkOption {
              type = types.str;
              default = "user";
              description = "Primary user name";
            };
            initialPassword = mkOption {
              type = types.str;
              default = "password";
              description = "Initial password for the user";
            };
            rootFilesystem = mkOption {
              type = types.enum [
                "btrfs"
                "f2fs"
              ];
              default = "f2fs";
              description = "Root filesystem type";
            };
            sshKeys = mkOption {
              type = types.listOf types.str;
              default = [ ];
              description = "SSH public keys for user and root";
            };
            stateVersion = mkOption {
              type = types.str;
              default = "25.11";
              description = "NixOS state version";
            };
            swapSizeGiB = mkOption {
              type = types.ints.unsigned;
              default = 32;
              description = "Swap size in GiB";
            };
            extraPackages = mkOption {
              type = types.listOf types.package;
              default = [ ];
              description = "Additional packages to install";
            };
            enableVpn = mkOption {
              type = types.bool;
              default = false;
              description = "Enable VPN support";
            };
            windowManager = mkOption {
              type = types.nullOr (
                types.enum [
                  "niri"
                  "umbriel"
                ]
              );
              default = null;
              description = ''
                The window manager the Noctalia shell runs on, passed to
                microDesktop.windowManager. `null` (the default) is umbriel,
                the compositor Noctalia is built for. `niri` runs it on niri
                with the Noctalia keybinds.
              '';
              # Hidden from the installer wizard, as microDesktop.windowManager
              # is: a host opts in from host.nix.
              visible = false;
            };
            autocraftTaskRunner = mkOption {
              type = types.bool;
              # autocraft-nix builds for x86_64-linux only.
              default = pkgs.stdenv.hostPlatform.system == "x86_64-linux";
              defaultText = literalExpression ''pkgs.stdenv.hostPlatform.system == "x86_64-linux"'';
              description = ''
                Run an AutoCraft Task Runner for the primary user, with the
                llm-agents Claude Code as its harness. It stays stopped until
                the user logs it in to an AutoCraft server and stores a
                Claude login (`autocraft login <url> --runner`, then
                `autocraft harness claude --config-dir`).
              '';
              visible = false;
            };
          };

          config = {
            services.autocraft-task-runner = mkIf cfg.autocraftTaskRunner {
              enable = true;
              user = cfg.username;
              claudePackage = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code;
            };

            # The pre-provisioned identity first: a host repo keeps it as
            # secrets/key.age and every install path writes it here, so a
            # reinstall (new disk, new SSH host key) decrypts the same secrets
            # without a re-key. The SSH host keys stay as a fallback for
            # machines whose secrets were encrypted to them. agenix skips
            # paths that don't exist.
            age.identityPaths = mkForce (
              [ config.installHelper.agenixKey ]
              ++ map (k: k.path) (
                filter (k: k.type == "ed25519" || k.type == "rsa") config.services.openssh.hostKeys
              )
            );

            # disable the determinate nix garbage collector
            # since it has a performance overhead and we don't need it
            # Configure Determinate Nixd directly
            environment.etc."determinate/config.json".text = builtins.toJSON {
              garbageCollector.strategy = "disabled";
            };

            # Software built against OpenSSL's compiled-in defaults looks for the
            # CA bundle at /etc/ssl/cert.pem, which NixOS does not create (it only
            # writes /etc/ssl/certs). uv-managed CPython does, so HTTPS fetches
            # through it fail with "unable to get local issuer certificate", e.g.
            # actionlint-py's sdist build. Point it at the bundle NixOS already
            # generates, which also carries any security.pki certificates.
            environment.etc."ssl/cert.pem".source =
              config.environment.etc."ssl/certs/ca-certificates.crt".source;

            # Inert unless something turns it on: mkProject does (its install
            # systems), the /etc/nixos flake of a local install does not.
            installHelper = {
              enable = mkDefault false;
              # Where every install path puts a host repo's agenix identity
              # (secrets/key.age). Also keeps its mode root-only. A host repo's
              # GitHub token reaches nix and git through
              # installHelper.githubTokenFile, which lib.mkHost sets.
              agenixKey = inputs.nixos-install-helper.lib.agenixKeyPath;
              # micro-desktop's system-upgrade timer is the upgrade mechanism
              # (it waits for an idle, unmetered machine); point it at the repo
              # rather than running system.autoUpgrade beside it.
              repo.autoUpgrade = mkIf repoManaged false;
            };

            # Determinate's module points the nixpkgs registry entry at its own
            # weekly nixpkgs tarball. It does so at priority 750, which beats
            # the mkDefault pin NixOS puts on the nixpkgs this system was built
            # from (nixpkgs.flake.setFlakeRegistry), so without this `nixpkgs#foo`
            # and <nixpkgs> would quietly stop meaning "the revision I am
            # running". Same pin as before, at a priority between the two.
            # Deleting it takes Determinate's weekly nixpkgs instead, and lets
            # go of the ~210 MB source tree this pin keeps in the closure.
            nix.registry.nixpkgs.to = mkIf config.nixpkgs.flake.setFlakeRegistry (
              mkOverride 500 {
                type = "path";
                path = config.nixpkgs.flake.source;
              }
            );

            # llm-agents
            nix.settings = {
              extra-substituters = [ "https://cache.numtide.com" ];
              extra-trusted-public-keys = [
                "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
              ];
            };
            # nixpkgs' vscode (nixos-unstable, 1.129.x) ships the vsce-sign
            # extension-signature verifier without its execute bit. VSCode
            # execFile()s node_modules/@vscode/vsce-sign/bin/vsce-sign to check
            # signatures, hits EACCES, and every extension install fails unless the
            # user manually clicks "Install anyway" (donotVerifySignature). The
            # binary is a correctly patchelf'd native executable (clean ldd, runs
            # fine once +x is restored) - so fixing the permission bit REPAIRS
            # signature verification rather than disabling it.
            nixpkgs.overlays = [
              (final: prev: {
                # Both browsers take their launch flags through the
                # commandLineArgs override argument, which the nixpkgs wrappers
                # append to the exec line. See chromiumGpuFlags above for what
                # is being passed and why.
                google-chrome = prev.google-chrome.override {
                  commandLineArgs = chromiumGpuFlags;
                };
                vscode =
                  (prev.vscode.override {
                    commandLineArgs = chromiumGpuFlags;
                  }).overrideAttrs
                    (old: {
                      postFixup = (old.postFixup or "") + ''
                        find "$out/lib/vscode/resources/app" \
                          -path '*/@vscode/vsce-sign/bin/vsce-sign' \
                          -exec chmod +x {} +
                      '';
                    });
              })
            ];

            # Python, Node, direnv, `devsh` and the usual commands.
            nixosCommon.devTools = {
              enable = true;
              containers = true;
              node.package = pkgs.nodejs_26;
              python.packages =
                ps: with ps; [
                  cffi
                  installer
                  pkgconfig
                  poetry-core
                  pycparser
                  ruff
                  setuptools
                  ty
                  uv
                  wheel
                ];
            };

            microDesktop = {
              bootMode = cfg.bootMode;
              bootSplash = "bootvine";
              diskDevice = cfg.diskDevice;
              enableFileIndexing = mkDefault true;
              enablePackageKit = false;
              enableSsh = true;
              enableVpn = cfg.enableVpn;
              hostName = cfg.hostName;
              initialPassword = cfg.initialPassword;
              locale = cfg.locale;
              rootFilesystem = cfg.rootFilesystem;
              sshPasswordAuth = false;
              sshRootLogin = "prohibit-password";
              stateVersion = cfg.stateVersion;
              swapSizeGiB = cfg.swapSizeGiB;
              timeZone = cfg.timeZone;
              upgradeFlake = mkIf repoManaged config.installHelper.repo.flakeRef;
              username = cfg.username;
              windowManager = cfg.windowManager;
            };

            boot = {
              # kernelPackages = pkgs.linuxPackages_zen;
              # Read only when microDesktop.bootSplash is "plymouth".
              plymouth.logo = ./logo.png;
              # The kernel default (16384 queued events per inotify instance)
              # overflows when a build, npm install or git checkout touches
              # thousands of files at once under a recursive watcher, e.g.
              # Odoo's `--dev=reload` ("Inotify queue overflowed; reconciling
              # recursive watches"). max_user_watches/instances are already
              # 524288 on NixOS; only the queue needs raising. The cost is
              # kernel memory for events actually queued, not a reservation.
              kernel.sysctl."fs.inotify.max_queued_events" = 524288;
            };

            environment = {
              # Only some share/ folders reach /run/current-system/sw by default.
              pathsToLink = [ "/share/noctalia-plugins" ];
              sessionVariables = {
                PATH = [ "$HOME/.local/bin" ];
              };
              variables = {
                EDITOR = "${pkgs.msedit}/bin/edit";
                SSH_AUTH_SOCK = "/home/${cfg.username}/.bitwarden-ssh-agent.sock";
              };
              systemPackages =
                with pkgs;
                lib.flatten [
                  inputs.agenix.packages.${system}.default
                  inputs.llm-agents.packages.${system}.claude-code
                  inputs.llm-agents.packages.${system}.opencode2
                  inputs.llm-agents.packages.${system}.opencode2-desktop
                  claudeDesktop
                  customDistroIcon
                  editRcloneConfig
                  obsidianWrapped
                  systemOptimize
                  updateFlake
                  updateRepos
                  # globalNpmTools
                  [
                    age
                    age-plugin-yubikey
                    appimage-run
                    baobab
                    beeper
                    bitwarden-desktop
                    cacert
                    cloudflared
                    coreutils
                    curtail
                    dmidecode
                    dnslookup
                    file
                    findutils
                    firefox
                    gimp
                    git-lfs
                    github-desktop
                    gnome-disk-utility
                    gnome-logs
                    gnome-text-editor
                    gnugrep
                    gnused
                    google-chrome
                    gthumb
                    inkscape
                    jq
                    killall
                    libreoffice-stable
                    msedit
                    # nirimod
                    nixd
                    nushell
                    openlogi
                    openssl
                    p7zip
                    paper-clip
                    pciutils
                    pcsc-tools
                    pkg-config
                    podman-desktop
                    powershell
                    pre-commit
                    rclone
                    remmina
                    ripgrep
                    rustdesk-flutter
                    scrcpy
                    screen
                    service-wrapper
                    stdenv.cc
                    switcheroo
                    thunderbird-latest
                    typescript
                    unzip
                    usbutils
                    usbutils
                    vips
                    vlc
                    vscode
                    which
                    wl-mirror
                    yubioath-flutter
                  ]
                  # The bar button for rakazo-nix's meeting-record. hiPrio: the rakazo-nix
                  # releases that still ship their own copy of it must not collide.
                  (lib.optional (
                    config.services.rakazo.client.meetings.enable
                    && config.services.rakazo.client.meetings.recorder.enable
                  ) (lib.hiPrio (noctaliaPlugin "meeting-recorder")))
                  cfg.extraPackages
                ];
            };

            hardware.logitech.wireless.enable = true;

            programs = {
              appimage.enable = true;
              fuse = {
                enable = true;
              };
              git = {
                config.safe.directory = [ "/etc/nixos" ];
              };
              mosh = {
                enable = true;
              };
              nautilus-open-any-terminal = {
                enable = true;
                terminal = lib.getExe pkgs.ghostty;
              };
              nix-ld = {
                enable = true;
                libraries = with pkgs; [
                  alsa-lib
                  at-spi2-atk
                  at-spi2-core
                  bison
                  brotli
                  bzip2
                  cairo
                  cups
                  curl
                  dbus
                  dbus-glib
                  dri-pkgconfig-stub
                  expat
                  ffmpeg
                  flac
                  fontconfig
                  freetype
                  fuse3
                  gdk-pixbuf
                  glib
                  glibc
                  gperf
                  gtk3
                  gtk4
                  harfbuzz
                  khronos-ocl-icd-loader
                  libaio
                  libappindicator
                  libappindicator-gtk3
                  libayatana-appindicator
                  libcap
                  libdmx
                  libdrm
                  libepoxy
                  libevdev
                  libevent
                  libffi
                  libfontenc
                  libFS
                  libgbm
                  libGL
                  libGLU
                  libICE
                  libjpeg
                  libkrb5
                  libnotify
                  libopus
                  libpciaccess
                  libpng
                  libpthreadstubs
                  libpulseaudio
                  libsecret
                  libSM
                  libsoup_3
                  libunwind
                  libusb1
                  libva
                  libwebp
                  libX11
                  libXau
                  libXaw
                  libxcb
                  libXcomposite
                  libxcrypt
                  libxcrypt-legacy
                  libXcursor
                  libxcvt
                  libXdamage
                  libXdmcp
                  libXext
                  libXfixes
                  libXfont2
                  libXft
                  libXi
                  libXinerama
                  libxkbcommon
                  libxkbfile
                  libxml2
                  libXmu
                  libXp
                  libXpm
                  libXpresent
                  libXrandr
                  libXrender
                  libXres
                  libXScrnSaver
                  libxshmfence
                  libxslt
                  libXt
                  libXtst
                  libXv
                  libXvMC
                  minizip
                  nasm
                  ncurses5
                  nspr
                  nss
                  numactl
                  openssl
                  pango
                  pciutils
                  pcre2
                  pipewire
                  polkit
                  polkit_gnome
                  protobuf
                  re2
                  snappy
                  speechd-minimal
                  speex
                  systemd
                  unzip
                  util-linux
                  vips
                  wayland
                  webkitgtk_4_1
                  zlib-ng
                ];
              };
              yubikey-manager = {
                enable = true;
              };
              yubikey-touch-detector = {
                enable = true;
                libnotify = true;
              };
            };

            services = {
              # enable smart card readers
              pcscd.enable = true;
              # Remote access. A machine joins no network until someone runs
              # `tailscale up` on it (docs/remote-access.md).
              tailscale.enable = mkDefault true;
            };

            # overrides to allow rootless distrobox containers
            system.activationScripts.subuid-persist = {
              text = ''
                echo "${cfg.username}:100000:65536" > /etc/subuid
                echo "${cfg.username}:100000:65536" > /etc/subgid
                chmod 644 /etc/subuid /etc/subgid
              '';
              deps = [ "users" ];
            };

            users = {
              users = {
                ${cfg.username} = {
                  extraGroups = [
                    "input"
                    "networkmanager"
                    "wheel"
                    "podman"
                  ];
                  openssh.authorizedKeys.keys = cfg.sshKeys;
                };
                root.openssh.authorizedKeys.keys = cfg.sshKeys;
              };
            };

            virtualisation = {
              containers.enable = true;
              oci-containers.backend = "podman";
              podman = {
                autoPrune.enable = true;
                defaultNetwork.settings.dns_enabled = true;
                dockerCompat = true;
                dockerSocket.enable = true;
                enable = true;
              };
            };

          };
        };

      # ================================================================
      # TEMPLATE CONFIG — used only to pre-populate the ISO Nix store.
      # Packages are content-addressed; hostname/username don't affect
      # the package closure, so any valid values work here.
      # ================================================================
      # install / installTemplate systems (the latter pre-populates the offline
      # ISO closure, replacing the old devWorkstationTemplate).
      nixosConfigurations = template.nixosConfigurations;

      # configure / install / deploy / bootstrap / wizard (`nix run`) apps.
      apps = template.apps;
    };
}
