/// Reading numbers that arrive over the wire.
///
/// MySQL decimal columns are serialised by Laravel as JSON strings, so a rating
/// arrives as "4.9" rather than 4.9. A straight `as num` cast on one of those
/// throws a _TypeError during build and takes the whole screen down - which is
/// exactly what happened to the dashboard when it started reading
/// google_rating. Whether a given field is a number or a string depends on its
/// column type, which is not something a screen should have to know, so every
/// numeric field off the API is parsed through here.
library;

double asDouble(dynamic raw) {
  if (raw == null) return 0;
  if (raw is num) return raw.toDouble();
  return double.tryParse(raw.toString()) ?? 0;
}

int asInt(dynamic raw) => asDouble(raw).toInt();
