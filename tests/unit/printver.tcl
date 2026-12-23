start_server {} {
    set i [r info]
    regexp {refitdb_version:(.*?)\r\n} $i - version
    regexp {redis_git_sha1:(.*?)\r\n} $i - sha1
    puts "Testing RefitDB version $version ($sha1)"
}
