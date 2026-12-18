Name        : refitdb
Version     : 6.0.5
Release     : 1%{?dist}
Group       : Unspecified
License     : BSD-3-Clause AND BSD-2-Clause AND MIT AND Zlib AND CC0-1.0 AND LicenseRef-Fedora-Public-Domain AND (BSD-2-Clause OR BSL-1.0) AND (CC0-1.0 OR BSD-2-Clause) AND (Apache-2.0 OR GPL-2.0-only)
Packager    : iDAKTO

URL         : https://github.com/iDAKTO/RefitDB
Summary     : A persistent key-value database

Requires:          /bin/awk
Requires:          logrotate
Requires(pre):     shadow-utils
Requires(post):    systemd
Requires(preun):   systemd
Requires(postun):  systemd
Requires(post):    chkconfig
Requires(preun):   chkconfig
Requires(preun):   initscripts
Requires(postun):  initscripts

# scripts

#preinstall scriptlet (using /bin/sh):
%pre
getent group refitdb &> /dev/null || \
groupadd -r refitdb &> /dev/null
getent passwd refitdb &> /dev/null || \
useradd -r -g refitdb -d /var/lib/refitdb -s /sbin/nologin \
-c 'RefitDB Database Server' refitdb &> /dev/null
exit 0

#postinstall scriptlet (using /bin/sh):
%post
if [ $1 -eq 1 ] ; then 
        # Initial installation 
        systemctl preset refitdb.service >/dev/null 2>&1 || : 
fi 


if [ $1 -eq 1 ] ; then 
        # Initial installation 
        systemctl preset refitdb-sentinel.service >/dev/null 2>&1 || : 
fi

chown -R refitdb:refitdb /etc/refitdb
chown -R refitdb:refitdb /var/log/refitdb
chown -R refitdb:refitdb /var/lib/refitdb
chown -R refitdb:refitdb /usr/libexec/refitdb-shutdown

#preuninstall scriptlet (using /bin/sh):
%preun
if [ $1 -eq 0 ] ; then 
        # Package removal, not upgrade 
        systemctl --no-reload disable refitdb.service > /dev/null 2>&1 || : 
        systemctl stop refitdb.service > /dev/null 2>&1 || : 
fi 


if [ $1 -eq 0 ] ; then 
        # Package removal, not upgrade 
        systemctl --no-reload disable refitdb-sentinel.service > /dev/null 2>&1 || : 
        systemctl stop refitdb-sentinel.service > /dev/null 2>&1 || : 
fi

#postuninstall scriptlet (using /bin/sh):
%postun
systemctl daemon-reload >/dev/null 2>&1 || : 
if [ $1 -ge 1 ] ; then 
        # Package upgrade, not uninstall 
        systemctl try-restart refitdb.service >/dev/null 2>&1 || : 
fi 


systemctl daemon-reload >/dev/null 2>&1 || : 
if [ $1 -ge 1 ] ; then 
        # Package upgrade, not uninstall 
        systemctl try-restart refitdb-sentinel.service >/dev/null 2>&1 || : 
fi


%Description
RefitDB is an advanced key-value store. It is often referred to as a data
structure server since keys can contain strings, hashes, lists, sets and
sorted sets.

You can run atomic operations on these types, like appending to a string;
incrementing the value in a hash; pushing to a list; computing set
intersection, union and difference; or getting the member with highest
ranking in a sorted set.

In order to achieve its outstanding performance, RefitDB works with an
in-memory dataset. Depending on your use case, you can persist it either
by dumping the dataset to disk every once in a while, or by appending
each command to a log.

RefitDB also supports typical master-replica setups, active replica setups
and multi master setups.

Other features include Transactions, Pub/Sub, Lua scripting, Keys with a
limited time-to-live, and configuration settings to make RefitDB behave like
a cache.

You can use RefitDB from most programming languages also.

%files
/etc/logrotate.d/refitdb
/etc/systemd/system/refitdb.service.d/limit.conf
/etc/systemd/system/refitdb-sentinel.service.d/limit.conf
/usr/bin/*
/usr/lib/systemd/system/*
/usr/libexec/*
/usr/share/licenses/*
/usr/share/man/man1/*
/usr/share/man/man5/*
/var/lib/*
/var/log/*
/usr/lib64/redis/modules
%config(noreplace) /etc/refitdb/*
