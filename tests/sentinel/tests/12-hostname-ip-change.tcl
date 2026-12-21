# Sentinels monitor a master by hostname. The master goes down and its
# hostname stops resolving, then it comes back with a new IP address and
# its old configuration, still a master, as a Kubernetes pod restarted with
# a new IP: the failover must happen, and the old master must be turned
# into a replica of the new one.
#
# The instances run in user and mount namespaces in which /etc/hosts is a
# file of the test, so that the test can change what the hostname resolves
# to. The test is skipped where unprivileged user namespaces are not
# available.

set master_hostname "refitdb-test-master"
set hosts_file [file normalize hosts_ip_change]

# Write a hosts file where hostname resolves to ip, or to nothing if ip is
# empty. The file is rewritten in place: it is bind-mounted on /etc/hosts.
proc write_hosts_file {file hostname ip} {
    set fd [open $file w]
    puts $fd "127.0.0.1 localhost"
    if {$ip ne ""} {
        puts $fd "$ip $hostname"
    }
    close $fd
}

# Return true if sentinel id knows hostname:port as a replica that is down.
proc old_master_is_down_replica {id hostname port} {
    foreach replica [S $id SENTINEL REPLICAS mymaster] {
        if {[dict get $replica name] eq "$hostname:$port"} {
            return [string match *s_down* [dict get $replica flags]]
        }
    }
    return 0
}

write_hosts_file $hosts_file $master_hostname 127.0.0.1
# check_leaked_fds.tcl ignores the fds that the test process passed down to
# Sentinel by finding them in its grandparent, the test process. From inside
# the user namespace it cannot read the fds of a process outside it, so it
# would report every inherited fd (such as those the CI runner leaves open)
# as leaked by Sentinel: run the scripts of these instances without it.
set hosts_ns_prefix [list env -u LEAKED_FDS_FILE \
    unshare --user --map-root-user --mount \
    sh -c {mount --bind "$0" /etc/hosts && exec "$@"} $hosts_file]
if {[catch {exec {*}$hosts_ns_prefix true}]} {
    puts "Skipping: unprivileged user and mount namespaces are not available"
    file delete $hosts_file
    return
}

test "(pre-init) Restart the instances with a private /etc/hosts" {
    set ::exec_prefix $hosts_ns_prefix
    foreach type {redis sentinel} {
        foreach_${type}_id id {
            if {![instance_is_killed $type $id]} {
                kill_instance $type $id
            }
        }
    }
}

source "../tests/includes/init-tests.tcl"

set master_port [get_instance_attrib redis $master_id port]

test "Sentinels monitor the master by hostname" {
    set quorum [expr {[llength $::sentinel_instances]/2+1}]
    foreach_sentinel_id id {
        S $id SENTINEL CONFIG SET resolve-hostnames yes
        S $id SENTINEL CONFIG SET announce-hostnames yes
        S $id SENTINEL REMOVE mymaster
        S $id SENTINEL MONITOR mymaster $master_hostname $master_port $quorum
        S $id SENTINEL SET mymaster down-after-milliseconds 2000
        S $id SENTINEL SET mymaster failover-timeout 20000
    }
    foreach_redis_id id {
        if {$id != $master_id} {
            R $id replicaof $master_hostname $master_port
        }
    }
    set sentinels [llength $::sentinel_instances]
    foreach_sentinel_id id {
        wait_for_condition 1000 50 {
            [dict get [S $id SENTINEL MASTER mymaster] num-slaves] == $redis_slaves &&
            [dict get [S $id SENTINEL MASTER mymaster] num-other-sentinels] == ($sentinels-1)
        } else {
            fail "Sentinel $id did not discover the replicas and the other sentinels"
        }
    }
}

test "Failover happens while the master hostname does not resolve" {
    # Earlier tests may have left a replicaof line in its configuration
    # file: the old master must come back as a master.
    R $master_id config rewrite
    kill_instance redis $master_id
    write_hosts_file $hosts_file $master_hostname ""
    foreach_sentinel_id id {
        wait_for_condition 1000 50 {
            [lindex [S $id SENTINEL GET-MASTER-ADDR-BY-NAME mymaster] 1] != $master_port
        } else {
            fail "Sentinel $id did not fail over the master"
        }
    }
    set new_master_port [lindex [S 0 SENTINEL GET-MASTER-ADDR-BY-NAME mymaster] 1]

    # Before the hostname resolves again, every sentinel, the failover
    # leader included, must be done with the failover and know the old
    # master as a replica that is down: otherwise a sentinel could resolve
    # the new IP address when it registers the old master as a replica.
    foreach_sentinel_id id {
        wait_for_condition 1000 50 {
            ![string match *failover_in_progress* [dict get [S $id SENTINEL MASTER mymaster] flags]] &&
            [old_master_is_down_replica $id $master_hostname $master_port]
        } else {
            fail "Sentinel $id does not know the old master as a replica that is down"
        }
    }
}

test "The old master becomes a replica when it comes back with a new IP" {
    write_hosts_file $hosts_file $master_hostname 127.0.0.2
    set cfg [open [file join redis_$master_id redis.conf] a]
    puts $cfg "bind 127.0.0.2"
    puts $cfg "protected-mode no"
    close $cfg
    set_instance_attrib redis $master_id host 127.0.0.2
    restart_instance redis $master_id
    assert_equal [RI $master_id role] master

    wait_for_condition 1000 50 {
        [RI $master_id role] eq "slave" &&
        [RI $master_id master_port] == $new_master_port
    } else {
        fail "The old master was not turned into a replica of the new master"
    }
}

# All the tests share the same instances: restart them as they were.
test "(post-cleanup) Restart the instances without the private /etc/hosts" {
    foreach_sentinel_id id {
        S $id SENTINEL REMOVE mymaster
        S $id SENTINEL CONFIG SET resolve-hostnames no
        S $id SENTINEL CONFIG SET announce-hostnames no
    }
    foreach_redis_id id {
        R $id replicaof no one
        R $id config rewrite
    }
    foreach type {redis sentinel} {
        foreach_${type}_id id {
            kill_instance $type $id
        }
    }
    set ::exec_prefix {}

    set cfgfile [file join redis_$master_id redis.conf]
    set fd [open $cfgfile r]
    set lines [split [read $fd] "\n"]
    close $fd
    set fd [open $cfgfile w]
    puts -nonewline $fd [join [lsearch -all -inline -not -regexp $lines {^(bind|protected-mode) }] "\n"]
    close $fd
    set_instance_attrib redis $master_id host $::host

    restart_killed_instances
    file delete $hosts_file
}
