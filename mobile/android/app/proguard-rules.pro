# The ads SDK (google_mobile_ads) brings WorkManager with Room 2.2, whose own rule keeps the database classes but not
# their constructors, which Room calls by reflection. R8's full mode dropped WorkDatabase_Impl's, and the app closed
# at once on starting (2026-12-22)
-keep class * extends androidx.room.RoomDatabase { <init>(); }
