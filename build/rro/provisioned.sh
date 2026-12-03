#!/bin/sh
# Leaves the packages in holtdroid-excluded-packages.xml out of user 0 and
# replaces Provision with an overlay that makes SettingsProvider start the
# device provisioned. Both need the user-type allowlist to be enforced.
set -eu
mode=$(aapt2 dump resources /in/framework-res.apk | grep -A1 'integer/config_userTypePackageWhitelistMode$' | sed -n 's/^ *() \([0-9][0-9]*\)$/\1/p')
[ -n "$mode" ]
[ $((mode & 1)) = 1 ]
mkdir -p /out/system/etc/sysconfig
cp /sysconfig/holtdroid-excluded-packages.xml /out/system/etc/sysconfig/
aapt2 dump resources /in/SettingsProvider.apk > /w/settings.txt
grep -q ' bool/def_device_provisioned$' /w/settings.txt
grep -q ' bool/def_user_setup_complete$' /w/settings.txt
[ "$(aapt2 dump packagename /in/SettingsProvider.apk)" = com.android.providers.settings ]
[ -z "$(aapt2 dump overlayable /in/SettingsProvider.apk)" ]
rm /w/settings.txt
sh /rro/overlay.sh /rro/provisioned.xml HoltdroidProvisioned /rro/provisioned-res
cp /sysconfig/holtdroid-no-provision.xml /out/system/etc/sysconfig/
chmod 644 /out/system/etc/sysconfig/*.xml
