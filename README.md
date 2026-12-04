<p align="center">
  <a href="https://holtdroid.dev/configuration/emulator/"><img src="https://github.com/holtdroid/.github/raw/main/profile/assets/social-holtdroid-redroid.png" alt="Redroid images — Android in a container for Holtdroid sessions"></a>
</p>

<p align="center">
  Part of <a href="https://github.com/holtdroid/holtdroid"><b>Holtdroid</b></a> ·
  <a href="https://holtdroid.dev/configuration/emulator/">Documentation</a> ·
  <a href="https://github.com/holtdroid">All repositories</a>
</p>

[redroid](https://github.com/remote-android/redroid-doc) (Android in a
container) prepared for [Holtdroid](https://github.com/holtdroid/holtdroid)
sessions, one image per Android version:

| Tag | Platforms | redroid base (amd64 / arm64) | ARM64 translation (amd64 only) |
|-----|-----------|------------------------------|--------------------------------|
| `16` | `linux/amd64`, `linux/arm64` | `16.0.0-latest` / `16.0.0_64only-latest` | `x86_64-36_r07` (`libndk_translation` + berberis) |
| `15` | `linux/amd64`, `linux/arm64` | `15.0.0-latest` / `15.0.0_64only-latest` | `x86_64-35_r09` (`libndk_translation` + berberis) |
| `14` | `linux/amd64`, `linux/arm64` | `14.0.0-latest` / `14.0.0_64only-latest` | `x86_64-34_r14` (`libndk_translation`) |
| `13` | `linux/amd64`, `linux/arm64` | `13.0.0-latest` / `13.0.0_64only-latest` | `x86_64-33_r15` (`libndk_translation`; r16 and later ship no translation) |
| `12` | `linux/amd64`, `linux/arm64` | `12.0.0-latest` / `12.0.0_64only-latest` | `x86_64-32_r08` (`libndk_translation`) |
| `11` | `linux/amd64` | `11.0.0-latest` | `x86_64-30_r16` (`libndk_translation`; the image has no `ro.ndk_translation.version`) |

Each is published as `ghcr.io/holtdroid/holtdroid-redroid:<version>` and
`:<version>-<commit sha>`; `:main` is the same as `:15`. The pins (base image
digest, system image zip and SHA-1) live in `versions/<version>.env` and are
passed to the Dockerfile as build args: `make image ANDROID=14`.

What the image changes on top of redroid:

- **adbd runs as root from boot** (`service.adb.root=1` in the vendor
  build.prop), so Holtdroid's `adb root` is a no-op instead of a restart.
  On Android 11 the restart crash-looped on `Could not install *smartsocket*
  listener: Address already in use` (the old listener's TIME_WAIT; that
  adbd sets no `SO_REUSEADDR`).

- **Video encoders without DMA heaps.** Stock redroid disables Codec2 unless
  the kernel has `/dev/dma_heap/system` or `/dev/ion`, so scrcpy finds no
  encoder. This image always enables Codec2, allocates linear blocks as
  gralloc BLOBs (`debug.stagefright.c2-poolmask=851968`) and uses the
  minigbm gralloc (`cros`), because the default `gbm` one crashes on BLOBs.
  Android 11 keeps `gbm` (`GRALLOC=gbm` in `versions/11.env`): it has no
  Codec2 video encoders, only `OMX.google.h264.encoder` in a 32-bit
  `media.codec`, which can't lock screen buffers through `cros`, so scrcpy
  got its codec header and then no frames.
  Encoders are software (`c2.android.avc.encoder`, HEVC, AV1). redroid's
  `_64only` bases switch Codec2 on in their vendor `build.prop`
  (`ro.boot.use_redroid_c2=1`) and the ones with 32-bit ABIs don't, so the
  image adds it (`CODEC2=off` in `versions/11.env` keeps Android 11 on OMX).
  The Android 12 base also lacks `redroid.c2.rc`, which runs the switch, so
  the image brings its own (`vendor/etc/init/holtdroid-c2.rc`).
  Software rendering (`androidboot.redroid_gpu_mode=guest`) uses redroid's
  own gralloc, which can't allocate BLOBs either (`fetch linear block
  err = 14`, an empty stream), so there `redroid.c2.sh` drops the BLOB pool
  (`debug.stagefright.c2-poolmask=327680`) when the container has
  `/dev/dma_heap/system`, and the ION pool allocates from that heap.
  Holtdroid's providers pass the heap with software rendering.
- **ARM64 translation.** `libndk_translation` from the Google APIs emulator
  system image of the same API level, so APKs with only `arm64-v8a`
  libraries run. Executing ARM binaries as separate processes
  (`ro.enable.native.bridge.exec`) is off: binfmt_misc is not namespaced and
  registering it would change the host.
- **Google WebView as a provider.** A static overlay
  (`build/rro/webview.xml`) lists `com.google.android.webview` in
  `config_webview_packages` after `com.android.webview`, not available by
  default: the built-in WebView stays the default, and Holtdroid installs
  Google's WebView from its catalog and switches to it with
  `cmd webviewupdate set-webview-implementation`, which Android refuses for
  a package missing from the list.
- **32-bit x86 apps.** Every version is built on redroid's base with 32-bit
  ABIs (`zygote64_32`), not the `_64only` one: Google Chrome's x86 builds
  run their browser in 32 bits (`use32bitAbi`) and abort on a 64-bit-only
  Android ("WebView cannot be started with a browser process type"). The
  emulator images carry no 32-bit ARM translation, so `armeabi-v7a` and
  `armeabi` are dropped from the vendor and ODM ABI lists, and
  `ro.dalvik.vm.isa.arm` with them: on Android 12 to 15 an app with only
  32-bit ARM libraries fails to install instead of crashing. Android 11's
  system `build.prop` sets the ABI list itself and still names them.
- **The built-in WebView is re-signed with Chromium's public debug key**
  (`build/chromium-debug.keystore`, from
  `chromium/src/build/android/chromium-debug.keystore`, alias
  `chromiumdebugkey`, password `chromium`). Chromium's snapshot builds of
  `SystemWebView.apk` (`com.android.webview`) are signed with that key, so
  Holtdroid installs any of them as an update of the built-in WebView, and
  `pm uninstall com.android.webview` goes back to the factory one. redroid
  ships it signed with AOSP's test key, which no snapshot matches. The
  APK's contents are unchanged.
- **Newer Vulkan drivers** (`VULKAN=mesa`, in `versions/15.env` and
  `versions/16.env`). redroid ships Mesa 24.0.8 built with `android-strict`, which on its
  API level advertises Vulkan 1.1 and hides `VK_KHR_pipeline_library`,
  `dynamic_rendering`, `synchronization2` and more. Chromium 157 and later
  need them (ANGLE and Skia run on Vulkan, with no GL fallback) and abort
  with "GPU process isn't usable". The `mesa-build` stage cross-compiles
  Mesa (`MESA_VERSION`) with the Android NDK and `-Dandroid-strict=false`:
  first `mesa_clc` and the Intel shader precompiler for the build machine,
  then radv and anv for `x86_64-linux-android30`, with libdrm and expat
  linked in statically so the drivers need only Android's own libraries
  (the build fails otherwise). They replace `vulkan.radeon.so` and
  `vulkan.intel.so`; EGL and GLES stay redroid's. Verified on Intel UHD 630
  (Chromium 158 and the built-in WebView 128 render WebGL at 60 fps on
  Vulkan 1.4); AMD (radv) is built the same way.
- **No Bluetooth on Android 13 and 14** (`BLUETOOTH=off` in their
  `versions/*.env`). redroid's simulated Bluetooth HAL
  (`android.hardware.bluetooth@1.1-service.sim`, rootcanal) aborts as soon
  as the stack resets the controller: a CFI check in
  `LinkLayerController::Reset` on 13, `Invalid address` on 14. Android
  enables Bluetooth at boot, so `com.android.bluetooth` and the HAL crash a
  few times each and Bluetooth ends up off and unusable anyway. The image
  drops the `android.hardware.bluetooth` feature from
  `handheld_core_hardware.xml`, so system_server starts no Bluetooth service
  ("Bluetooth Hardware Not Present") and apps see a device without
  Bluetooth. The idle HAL stays. Android 11, 12 and 15 keep a working one.
- **The mark-compact GC on Android 14** (`UFFD_GC=on` in
  `versions/14.env`): the base image sets
  `ro.dalvik.vm.enable_uffd_gc=false` in the product `build.prop`, so ART
  uses the concurrent-copying GC, whose heap reservation is twice
  `dalvik.vm.heapsize`: 1 GiB in each of the two zygotes. Frida 17 looks for
  zygote's `setArgV0` slot by reading every unnamed `rw-p` mapping in full,
  heap first (kernels without `CONFIG_ANON_VMA_NAME` leave ART's mappings
  unnamed), both zygotes at once, so frida-server peaked at 2.2 GiB and the
  session went over its 3 GiB limit. With the flag flipped to `true`, as on
  15 and 16, the heap reservation is 512 MiB and the peak about 1 GiB.
- **A camera on Android 13 to 16** (`CAMERA=on` in their
  `versions/*.env`). `build/camera/hal.cpp` is an AIDL camera provider
  (`ICameraProvider/holtdroid/0`, V1) built with the NDK against the image's
  own `libbinder_ndk`, `libnativewindow` and `liblog`, with the AIDL stubs
  generated from AOSP's frozen interfaces and AOSP's `camera_metadata`
  compiled in. It offers one LIMITED back camera (sensor at 90°) with YUV and
  JPEG streams up to 1920×1080, written by the CPU, so no GPU path is
  involved. On Android 15 and 16 it is lazy (`CAMERA_LAZY=on`): it starts once at
  boot so cameraserver finds it, exits a few seconds after the camera closes
  (`ro.camera.enableLazyHal`) and init starts it again on the next open.
  Android 13 and 14's cameraserver dereferences a null provider in
  `AidlProviderInfo::startProviderInterface` when a lazy one isn't running
  (on `dumpsys media.camera` and on opening the camera), so there the HAL
  stays up, idle, with no CPU use until an app opens the camera. Its frames come from
  Holtdroid's agent on the abstract socket `@holtdroid-camera`, which the
  Pod's containers share; Android's eBPF firewall refuses TCP from the
  cameraserver uid. Without the agent it shows color bars. Android 11 and
  12 only take HIDL camera providers and have no camera.

- **Android 16 on a mainline kernel** (`KERNEL_COMPAT=on`, only in
  `versions/16.env`). Android 16 expects an Android Common Kernel and stops
  booting on a mainline one in three places; the `kernel-compat` stages
  patch them in the image and change nothing on the node:
  - netbpfload accepts only the LTS branches it knows ("Android V+ only
    supports LTS kernels"), so 6.18 is refused, the network BPF programs
    aren't loaded and netd aborts. init.rc runs `holtdroid_netbpfload`
    instead of `bpfloader`: the same service, started with
    `libholtdroid_uname.so` preloaded, whose `uname()` reports 6.12 when the
    kernel is newer. Only netbpfload sees it.
  - netd creates a BPF map when it starts. The node keeps
    `kernel.unprivileged_bpf_disabled=2`, and the init wrapper hides the
    sysctl from Android, so creating one needs `CAP_BPF`, which netd's
    `capabilities` gain.
  - libcutils uses memfd for ashmem only when the kernel answers ashmem's
    ioctls on a memfd (an ACK patch) and falls back to `/dev/ashmem`, gone
    from mainline since 5.18. system_server then aborts ("Failed to create
    ashmem") and the Codec2 encoders get no buffers.
    `libholtdroid_ashmem.so` answers those ioctls on memfds the way ACK
    does (size from `fstat`, `ftruncate`, write protection as
    `F_SEAL_FUTURE_WRITE`, pinning as a no-op) and passes every other ioctl
    on. Init exports it as `LD_PRELOAD` by its absolute
    `/system/lib64` path, which the system and every APEX linker namespace
    may load; services from `/vendor` load the copy in `/vendor/lib64` by
    name instead, 32-bit system services the one in `/system/lib`, and init's
    `exec` of vendor binaries goes through `env` for the same reason. The
    library removes `LD_PRELOAD` from the environment when it loads, so
    apps and child processes don't see it.

  `/holtdroid-redroid-init` runs before Android's `/init`:
  - it moves itself into a child cgroup, unshares the cgroup namespace and
    remounts `/sys/fs/cgroup`. Without it Android's init can't create
    process groups and netd can't attach its BPF programs next to systemd's.
    In a container with its own cgroup namespace (an unprivileged Pod, or
    plain `docker run`) it first mounts a fresh, writable cgroup2 there,
    since the runtime's is read-only, and makes `/sys/devices/virtual/block`
    writable under a read-only `/sys` (sysfs's superblock becomes writable,
    `/sys` itself stays a read-only mount), because APEX activation fails
    unless it can set its loop devices' queue settings;
  - it keeps Android off the node's sysctls. A privileged container writes
    straight into the host's `/proc/sys`, and Android's init.rc disables
    `kernel.modprobe` and `kernel.sysrq`, lowers `vm.mmap_min_addr`, retunes
    hung-task, scheduler and VM watermark settings, while `netbpfload` sets
    `kernel.unprivileged_bpf_disabled` to 0 and reboots Android when that
    write fails. The build strips every `write /proc/sys/...` outside
    `/proc/sys/net` from `init.rc` and `redroid.common.rc` (the `rc` stage,
    guarded by greps), and the wrapper forks a guard that waits for init's
    own procfs mount on `/proc` and bind-mounts a plain file over each
    remaining target (`unprivileged_bpf_disabled`, `modprobe`, `sysrq`, the
    hung-task, `sched_schedstats`, `perf_event_paranoid` and watermark
    sysctls, `mmap_min_addr`), so the binaries' writes land in a file instead
    of the kernel. A read-only bind under the wrapper's `/proc/sys` would be
    hidden by that fresh procfs, and a read-only `/proc/sys/kernel` makes
    init abort: it insists on raising `kptr_restrict` (and `mmap_rnd_bits`),
    the two sysctls that stay real because raising them only hardens the
    node. Verified on a k3s node by diffing `sysctl -a` around a boot: only
    `kernel.kptr_restrict` 1→2 remains.

- **Init services fit an unprivileged container**: the `caps` stage keeps
  in every `capabilities` line of `/system/etc/init` and `/vendor/etc/init`
  only the capabilities Holtdroid's unprivileged Android container has
  (`build/caps/strip-caps.sh`, the same list as Holtdroid's provider), since
  init refuses to start a service whose capabilities are outside the
  bounding set: logd asked for `SYSLOG` and `AUDIT_CONTROL`, the Wi-Fi HAL
  for `SYS_MODULE`, uprobestats for `PERFMON`. logd also raises those two
  itself unless `ro.logd.kernel` and `ro.logd.auditd` are off, which the
  vendor properties now say, so logcat has no kernel or audit lines.
- **A real Wi-Fi** when the host has `mac80211_hwsim` loaded with
  `radios=0` (Holtdroid decision #105). The Wi-Fi HAL, `libwifi-hal.so`,
  `wpa_supplicant` (and its init stanza) and `mac80211_create_radios` come
  from the emulator vendor image of the same system image zip, with the
  libraries they need that redroid's vendor partition lacks.
  `vendor/bin/holtdroid-wifi.sh` runs at `post-fs-data`: it creates two
  radios in the container's network namespace, moves the second into a
  private router namespace and runs hostapd (open `HoltdroidWifi`) and
  dnsmasq there, NATing over a veth (`wifiup`) into the container's
  namespace. A second veth, `eth1`, is a wired uplink through the same
  router (Holtdroid uses it as mobile data, `mobile0` is its router end,
  down by default). hostapd and nft are Alpine's with their musl
  libraries in `/vendor/holtdroid-net`: Android's hostapd is a HAL on
  14+, and its iptables needs legacy xtables, which mainline kernels may
  lack. A static overlay sets `config_ethernet_iface_regex` to `eth1`, so
  Android ignores the container's `eth0` (with Ethernet up it never joins
  Wi-Fi). Without the module there are no radios and `mobile0` stays up,
  so Android has `eth1` as plain Ethernet; `vendor.holtdroid.wifi=1` says the Wi-Fi is up and
  `/data/vendor/wifi/router.pid` holds a process in the router namespace.
  Radios are scoped to the network namespace that created them and go
  away with it.
  Once WifiService is up (on Android 11 and 12 only after boot completes:
  enabling Wi-Fi earlier crashes their system_server) the script turns Wi-Fi on and saves the open
  network itself (`cmd wifi`), retrying the enable until `cmd wifi status`
  says it is on, and reports `vendor.holtdroid.wifi.join` as `pending`,
  `done` or `failed`. Once `vendor.holtdroid.wifi` is `1` (set when netd
  is up, before boot completes), Holtdroid's agent waits for it instead of
  joining later. dnsmasq answers at once (`--no-ping --dhcp-authoritative`: its
  ping check of a new address held the first lease for about 2 s), and
  `wpa_supplicant.conf` gains `freq_list` for hostapd's channel (2437 for
  channel 6, derived from `holtdroid-wifi.sh` by `build/wifi/freq-list.sh`),
  so the supplicant's own connect scan covers one channel instead of 38
  (3.8 s). Framework scans, and the Wi-Fi list in Settings, are unchanged.
- **A plain home screen**: a static overlay replaces the framework's
  `default_wallpaper` with Holtdroid's logo on a dark background, so the
  home and lock screens show it, and another one turns Launcher3's
  `search_container_workspace` into an empty view, so the first home
  screen has no search bar. Holtdroid's agent clears the home screen and
  pins the app under test on it (Holtdroid decision #126).
- **Minimal system bars, on request**: the boot argument
  `androidboot.holtdroid_bars=minimal` hides the navigation bar
  (`qemu.hw.mainkeys=1`, set by `vendor/etc/init/holtdroid-bars.rc` before
  the framework starts), shrinks the status bar to 8 dp with a static overlay
  that only applies while `ro.boot.holtdroid_bars` is `minimal`
  (`build/rro/bars.xml`), and after boot disables the clock, the system and
  notification icons and the notification shade with
  `cmd statusbar send-disable-flag` (Android 12+). For hosts that draw their
  own controls; without the argument nothing changes.

- **Less work at boot.** Every session boots Android on a fresh `/data`,
  so first-boot costs come back each time:
  - **Packages left out of user 0**:
    `build/sysconfig/holtdroid-excluded-packages.xml` in
    `/system/etc/sysconfig` lists ManagedProvisioning, DeviceDiagnostics
    (trade-in mode), DynamicSystemInstallationService, OnDevicePersonalization
    and FederatedCompute, rkpd, NFC, the Health Connect
    controller, Traceur, WebView Shell (`Browser2`) and QuickSearchBox
    (Holtdroid sessions have Chromium and the WebView test browser, and
    the home screen's search bar is already gone) with
    `do-not-install-in` the `FULL` and
    `SYSTEM` user types. Android enforces the user-type allowlist
    (`config_userTypePackageWhitelistMode` 13, which the `rro` stage checks),
    and a `do-not-install-in` entry wins over any allow entry and over the
    implicit allowlist, so they stay on the system partition but are never
    installed for the user: no boot receivers, no cached processes (about
    65 MB PSS on 16). Packages a version doesn't have are ignored. Kept on
    purpose: statementservice (App Links verification), SecureElement (apps
    probing OMAPI expect its service), Settings, PermissionController,
    DocumentsUI, the photo picker, KeyChain, the print spooler, Phone,
    ExtServices and the providers, and the DeviceLock controller: Android
    14+'s system_server refuses to start without its service.
  - **No Provision app**: a static overlay on SettingsProvider
    (`build/rro/provisioned.xml`) sets `def_device_provisioned` and
    `def_user_setup_complete` to true, so the settings database starts
    provisioned, and `holtdroid-no-provision.xml` leaves
    `com.android.provision` out the same way. The `rro` stage
    (`build/rro/provisioned.sh`) builds both together and fails if
    SettingsProvider lacks the two resources or declares overlayable ones,
    so Provision is never dropped without the overlay.
  - **netd without legacy iptables.** Mainline kernels may lack legacy
    xtables (`CONFIG_NETFILTER_XTABLES_LEGACY`), and then every
    `iptables-restore` netd starts dies with "unable to initialize table",
    netd starts a new one for the next command (about 105 ms each), its
    init takes 4.6 s and system_server waits about 1.9 s for it.
    `iptables-restore` and `ip6tables-restore` now point at
    `build/netd/holtdroid-iptables-restore`: when
    `/proc/net/ip_tables_names` (`ip6_tables_names`) exists it runs the real
    multi-call `iptables` under its usual name (links in
    `/system/bin/holtdroid-xtables`), otherwise it stays alive, reads netd's
    commands and echoes the comment lines netd's `IptablesRestoreController`
    waits for (`#PING`). netd's iptables rules did nothing on such kernels
    before either; now they cost nothing. On kernels with the tables loaded
    nothing changes.
  - **`pm.dexopt.first-boot=skip`** in the vendor `build.prop` on Android
    12–16 (`build/boot-props.sh`; the system one says `verify`), so
    system_server's main thread doesn't spend about 1.1 s verifying 18
    APEX apps and WebView's 32-bit half before it goes on. Those apps
    verify on first start instead. Android 11 keeps `verify`: its package
    manager rejects `skip` as an unknown compiler filter and system_server
    would crash at startup. Being measured; drop the line to go back.
  - **servicemanager stops reloading `service_contexts`.** With SELinux
    disabled, libselinux's `selinux_status_updated()` reports a change on
    every call, so servicemanager reloaded five context files on almost
    every lookup (about 1.5 CPU-s per boot, and while idle).
    `libholtdroid_selinux.so` (`build/servicemanager`) returns 0 when
    `/sys/fs/selinux/status` doesn't exist and calls the real function
    otherwise; servicemanager's init stanza preloads it, after the ashmem
    shim on 16. hwservicemanager doesn't reload, and vndservicemanager
    doesn't run.

Android 12–16 publish `linux/amd64` and `linux/arm64` multi-arch images.
The `linux/arm64` builds use redroid's `_64only` base images (`arm64-v8a` only,
no `libndk_translation`, no Mesa Intel/AMD Vulkan drivers) so they boot on
modern 64-bit-only ARM64 CPUs without AArch32 EL0 support (Apple Silicon, AWS
Graviton 3/4, Ampere, Raspberry Pi 5). Android 11 is `linux/amd64` only because
AOSP 11's audio and media HALs are 32-bit ARM only. `/holtdroid-redroid-init`
also creates `/dev/loop0..511` when the container runtime did not pre-populate
them (Docker without an NRI plugin on hosts with lazy loop device creation).

## Running it

The host kernel needs binder (`CONFIG_ANDROID_BINDERFS`); for Wi-Fi,
`modprobe mac80211_hwsim radios=0` on the host first. ashmem isn't
needed (`androidboot.use_memfd=true`, the default arguments). For GPU
rendering pass the render node:

```sh
docker run -d --privileged -p 5555:5555 ghcr.io/holtdroid/holtdroid-redroid:15 \
  qemu=1 androidboot.hardware=redroid androidboot.use_memfd=true \
  androidboot.redroid_gpu_mode=host androidboot.redroid_gpu_node=/dev/dri/renderD128 \
  androidboot.redroid_width=720 androidboot.redroid_height=1600 \
  androidboot.redroid_dpi=320 androidboot.redroid_fps=60
```

In Kubernetes (containerd) the Pod also needs
`securityContext.supplementalGroupsPolicy: Strict` and the container
`runAsUser: 0` and `runAsGroup: 0`: Android's `/etc` is an absolute symlink,
which containerd refuses to resolve when it adds supplemental groups from
`/etc/group`. Mount an `emptyDir` (or a volume) on `/data`. The container
runs either `privileged: true` or, as Holtdroid does (its decision #173),
with the capabilities in `build/caps/strip-caps.sh` only, seccomp
`RuntimeDefault` and devices handed in by Holtdroid's `session-devices` NRI
plugin: binder (any minor), `/dev/loop-control` and loop devices, FUSE,
TUN, the render node, and `/dev/kmsg` as `/dev/null`.

## Known limits

- No WebGPU in WebView: Chromium reports `Vulkan not supported with in
  process gpu` (the same on the Android emulator). WebGL 1 and 2 run on the
  host GPU through Mesa.
- No hardware video encoders; a constantly changing 720p screen costs about
  one CPU core to encode.
- Android 16 needs ashmem, which mainline kernels no longer have.

## Licenses

The build scripts are Apache-2.0. The image contains redroid (Apache-2.0,
AOSP) and `libndk_translation` from the Android emulator system image,
which is distributed under the Android Software Development Kit License
Agreement.
