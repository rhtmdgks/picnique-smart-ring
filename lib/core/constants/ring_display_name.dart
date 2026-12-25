/// Presentation-only brand alias. Keep scan results, device identifiers, SDK
/// commands and persisted names unchanged so connecting uses the real device.
String ringDisplayName(String rawName) =>
    rawName.trim().toUpperCase() == 'SY17-B' ? 'ROSA0.40' : rawName;
