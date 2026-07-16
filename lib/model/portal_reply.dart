/// Parsed response from the gateway (config) endpoint.
///
/// Wire keys are `{ok, url, expires, message}` — the field names below
/// are renamed for internal readability but the JSON keys are read
/// verbatim in [PortalReply.fromMap].
class PortalReply {
  const PortalReply({
    required this.allowed,
    this.link,
    this.note,
    this.ttl,
  });

  final bool allowed;
  final String? link;
  final String? note;
  final int? ttl;

  factory PortalReply.fromMap(Map<String, dynamic> map) {
    return PortalReply(
      allowed: map['ok'] as bool? ?? false,
      link: map['url'] as String?,
      note: map['message'] as String?,
      ttl: map['expires'] as int?,
    );
  }

  factory PortalReply.failure(String note) =>
      PortalReply(allowed: false, note: note);

  bool get hasLink => link != null && link!.isNotEmpty;
}
