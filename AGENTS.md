# holtdroid-redroid — instructions for coding agents

Single source of rules for AI coding agents and human contributors.
`CLAUDE.md` only imports it.

The redroid image Holtdroid runs its sessions on. Read `README.md` first:
it says what the image changes on top of redroid and why. Decisions about
how Holtdroid uses it live in Holtdroid's `design/decisions.md`.

## Layout

```
Dockerfile                        all patches to redroid, as build stages
cmd/holtdroid-redroid-init/       the entrypoint: cgroup isolation, then exec /init
build/lpunpack.py                 extracts a partition from an Android super image
vendor/bin/redroid.c2.sh          replaces redroid's Codec2 switch
vendor/etc/init/holtdroid-c2.rc   runs it (the Android 12 base has no redroid.c2.rc)
vendor/bin/holtdroid-wifi.sh      simulated Wi-Fi: hwsim radios, router namespace, access point
vendor/etc/init/holtdroid-wifi.rc its init service (wpa_supplicant's stanza is added from the emulator's)
vendor/etc/init/holtdroid-bars.rc minimal system bars behind androidboot.holtdroid_bars=minimal
build/rro/                        static overlays: no eth0, Google WebView as a provider, the logo wallpaper, no search bar on the home screen, a provisioned SettingsProvider, minimal system bars on request
build/wallpaper.svg               source of build/rro/wallpaper-res/…/default_wallpaper.png (rsvg-convert)
build/camera/                     the camera HAL (Android 13-16): hal.cpp, its init rc, VINTF manifest, camera feature, build.sh
build/kernel-compat/              Android 16 on a mainline kernel: uname and ashmem shims, netbpfload service, rc patching
build/caps/strip-caps.sh          trims init services' capabilities to the unprivileged container's set
build/wifi/freq-list.sh           limits wpa_supplicant's scans to hostapd's channel
build/sysconfig/                  packages left out of user 0 (user-type allowlist denials)
build/rro/overlay.sh              builds and signs one static overlay; provisioned.sh: the SettingsProvider one and the sysconfig files
build/netd/                       iptables-restore that is a no-op without legacy xtables
build/servicemanager/             selinux_status_updated shim preloaded into servicemanager
build/boot-props.sh               boot properties added to the vendor build.prop
```

## Rules

- Patch upstream files in a build stage with `sed`, guarded by a `grep` that
  fails the build when upstream changes, instead of committing copies.
- Pin every base image by digest and every download by checksum.
- Changing what the image needs from the host or the Pod spec means
  changing Holtdroid's provider and docs in the same step.
- Verify on a real node (Holtdroid's scratch namespace recipe), not only by
  building: boot, `scrcpy-server list_encoders`, an arm64-only APK, WebGL.
- Comments: almost none.
- Commits: Conventional Commits, one line, no body, no trailers.
