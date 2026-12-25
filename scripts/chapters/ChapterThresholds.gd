extends RefCounted

# Thresholds shared by two or more chapter modules (Ch1+Ch2, or all four). Kept in their
# own file rather than on ChapterModel.gd itself so Ch0..Ch4 can preload just this file
# without a circular preload back to the spine (which preloads all five chapter modules).
const TRUST_SUCCESS_MIN: float = 25.0
const RESOURCE_MIN: float = 20.0
const STRONG_TRUST_OPTIONAL: float = 45.0
const WARN_TRUST: float = 25.0
const WARN_RESOURCE: float = 25.0
