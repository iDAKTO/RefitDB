set system_name [string tolower [exec uname -s]]
set system_supported 0

# We only support darwin or Linux with glibc
if {$system_name eq {darwin}} {
    set system_supported 1
} elseif {$system_name eq {linux}} {
    # Avoid the test on libmusl, which does not support backtrace
    set ldd [exec ldd src/refitdb-server]
    if {![string match {*libc.musl*} $ldd]} {
        set system_supported 1
    }
}

if {$system_supported} {
    set server_path [tmpdir server.log]
    start_server [list overrides [list dir $server_path]] {
        test "Server is able to generate a stack trace on selected systems" {
            r config set watchdog-period 200
            r debug sleep 1
            set pattern "*STACK TRACE*"
            set retry 10
            while {$retry} {
                set result [exec tail -100 < [srv 0 stdout]]
                if {[string match $pattern $result]} {
                    break
                }
                incr retry -1
                after 1000
            }
            if {$retry == 0} {
                error "assertion:expected stack trace not found into log file"
            }
        }
    }

    # Valgrind will complain that the process terminated by a signal, skip it.
    if {!$::valgrind} {
        # The crash memory test only delays the end of the report, so skip it.
        set server_path [tmpdir server1.log]
        start_server [list overrides [list dir $server_path crash-memcheck-enabled no]] {
            test "Crash report generated on SIGABRT" {
                set pid [s process_id]
                exec kill -SIGABRT $pid
                set pattern "*STACK TRACE*"
                set res [wait_for_log_messages 0 \"$pattern\" 0 50 100]
                if {$::verbose} { puts $res }
            }
        }

        set server_path [tmpdir server2.log]
        start_server [list overrides [list dir $server_path crash-memcheck-enabled no]] {
            test "Crash report points to the maintained issue tracker" {
                set pid [s process_id]
                exec kill -SIGABRT $pid
                wait_for_condition 50 100 {
                    [string match "*REFITDB BUG REPORT END*" [exec tail -1000 < [srv 0 stdout]]]
                } else {
                    fail "crash report not found in the log file"
                }
                set result [exec tail -1000 < [srv 0 stdout]]
                assert_match "*https://github.com/iDAKTO/RefitDB/issues*" $result
                assert {![string match "*JohnSully*" $result]}
            }
        }
    }

}
