#!/bin/sh
# Puts holtdroid-iptables-restore in front of iptables-restore and
# ip6tables-restore, which are links to the multi-call iptables in /bin-in.
set -eu
mkdir -p /out/system/bin/holtdroid-xtables
for n in iptables-restore ip6tables-restore; do
  [ "$(readlink "/bin-in/$n")" = iptables ]
  ln -s holtdroid-iptables-restore "/out/system/bin/$n"
  ln -s /system/bin/iptables "/out/system/bin/holtdroid-xtables/$n"
done
[ -f /bin-in/iptables ]
[ ! -e /bin-in/holtdroid-xtables ]
cp /netd/holtdroid-iptables-restore /out/system/bin/
chmod 755 /out/system/bin /out/system/bin/holtdroid-xtables /out/system/bin/holtdroid-iptables-restore
