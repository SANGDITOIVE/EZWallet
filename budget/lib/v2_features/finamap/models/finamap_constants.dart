/// Canonical constants for the official FinaMap feature module plugin.
const String kFinaMapPluginId = 'fina-map';
const String kFinaMapTabKey = 'finaMap';
const int kFinaMapPageIndex = 20;

/// Storage quotas specifically lifted for the official `fina-map` plugin
/// so per-entity keys (`pl:`, `lk:`, `mu:`, `px:`) do not hit the 100-key cap
/// enforced on generic sandboxed plugins. Per-value cap stays at 64 KiB.
const int kFinaMapMaxKeys = 50000;
const int kFinaMapMaxTotalBytes = 8 * 1024 * 1024; // 8 MiB UTF-8 total

/// Target maximum UTF-8 byte size for an encoded `px:` bucket JSON value.
/// Leaves ~20 KiB safety headroom below the 64 KiB DAO per-value ceiling.
const int kFinaMapPixelBucketTargetBytes = 44 * 1024;

/// All device-local FinaMap SharedPreferences keys MUST carry this prefix so
/// `settings.dart` excludes them from EZWallet JSON backup/restore.
const String kFinaMapDevicePrefPrefix = 'finamap_device_';
const String kFinaMapPrefDeltaSyncEnabled = 'finamap_device_delta_sync_enabled';
const String kFinaMapPrefSyncDisclosed = 'finamap_device_sync_disclosed';
const String kFinaMapPrefSuggestOnCreate = 'finamap_device_suggest_on_create';
const String kFinaMapPrefSuggestFromNoti = 'finamap_device_suggest_from_noti';
const String kFinaMapPrefSuggestFromVoiceOcr =
    'finamap_device_suggest_from_voice_ocr';
const String kFinaMapPrefHideAmountsOnMap = 'finamap_device_hide_amounts_on_map';
const String kFinaMapPrefVectorTileUrl = 'finamap_device_vector_tile_url';
const String kFinaMapPrefVectorTileFetchedAt =
    'finamap_device_vector_tile_fetched_at';
const String kFinaMapPrefGooglePlacesApiKey =
    'finamap_device_google_places_api_key';

/// Web Mercator pixel grid configuration.
/// At Z20, equatorial tile width is ~38.2m; across Vietnam (10°-21°N) it is
/// ~35.7m - 37.6m. Ground size scales by `cos(latitude)`.
const int kFinaMapBaseZoom = 20;
const double kFinaMapMaxGpsAccuracyMeters = 35.0;

/// Epoch day anchor for `firstVisitedDay` (`uint16`, 0..65535 -> up to year 2203).
final DateTime kFinaMapDayEpochLocal = DateTime(2024, 1, 1);

/// Per-entity key prefixes in `PluginStorageEntries`.
const String kFinaMapPrefixPlace = 'pl:';
const String kFinaMapPrefixTxLink = 'lk:';
const String kFinaMapPrefixManualRegion = 'mu:';
const String kFinaMapPrefixPixelBucket = 'px:';
const String kFinaMapPrefixTrackBucket = 'tr:';
const String kFinaMapPrefixPendingStay = 'st:';
const String kFinaMapKeyClearEpoch = 'meta:clear_epoch';
const String kFinaMapPrefixNotiQueueHint = 'ns:';
const String kFinaMapPrefixPendingHint = 'np:';
