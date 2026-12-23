/* 255.255.255 marks a development build, as in Redis and KeyDB: keep it on the
 * main branch. The real versions are only set on the release/x.y branches. */
#define REFITDB_REAL_VERSION "7.0.0-beta.1"
/* The Redis version whose features RefitDB provides. Clients and modules read it
 * (redis_version in INFO, version in HELLO, RedisModule_GetServerVersion) to know
 * which commands they can use. Keep the two definitions in sync. */
#define REDIS_COMPAT_VERSION "6.2.6"
#define REDIS_COMPAT_VERSION_NUM 0x00060206
extern const char *REDIS_SET_VERSION;   // The compatibility version, unless overriden by the config

enum VersionCompareResult
{
    EqualVersion,
    OlderVersion,
    NewerVersion,
    IncompatibleVersion,
};

struct SymVer
{
    long major;
    long minor;
    long build;
};

#ifdef __cplusplus
extern "C"
{
#endif

struct SymVer parseVersion(const char *version);
enum VersionCompareResult compareVersion(struct SymVer *pver);

#ifdef __cplusplus
}
#endif
