/// The statistics' layouts (canvas "düzen temaları", 2026-12-13), the same list as the desktop app's
/// api/settings.py LAYOUTS: Classic as the app always looked, the others dressing the statistics and the detail
/// pages, with Premium (plan.dart layouts). The ones not built yet are offered as coming soon.
library;

const classicLayout = 'klasik';

const layoutIds = [
  classicLayout, 'pixel', 'kaset', 'hifi', 'bilet', 'jukebox', 'fanzin', 'pano', 'tele', 'caz', 'synth', 'plak', 'uzay',
  'fantazi', 'kart', 'siber', 'buyu', 'manga', 'cini', 'ukiyo',
];

/// Built already
const readyLayouts = {classicLayout, 'pixel', 'kaset', 'hifi', 'bilet', 'jukebox', 'fanzin', 'pano', 'tele', 'caz', 'synth', 'plak',
  'uzay', 'fantazi', 'kart', 'siber', 'buyu', 'manga', 'cini', 'ukiyo'};

/// The synced setting, as on the desktop app
const layoutSetting = 'LAYOUT';

/// A small picture of the layout on a phone, for the light or the dark theme
String layoutPreview(String layout, bool dark) => 'assets/layouts/$layout-${dark ? 'dark' : 'light'}.webp';
