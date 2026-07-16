import 'dart:convert';

import '../config/toss_config.dart';
import '../model/portal_reply.dart';
import 'nexus_stash.dart';
import 'stealth_client.dart';

/// Posts the merged tracker body to the gateway endpoint and parses the
/// verdict. Caches the reply on success so returning launches can fall
/// back to the last-known-good link when the network later hiccups.
class HubPortal {
  HubPortal(this._stash);

  final NexusStash _stash;

  Future<PortalReply> query(Map<String, dynamic> body) async {
    final String endpoint = TossConfig.gatewayEndpoint;
    if (endpoint.isEmpty) {
      return PortalReply.failure('no-endpoint');
    }

    try {
      final dynamic response = await nexusHttp
          .post(
            Uri.parse(endpoint),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        return PortalReply.failure('http-${response.statusCode}');
      }

      final Map<String, dynamic> map =
          jsonDecode(response.body) as Map<String, dynamic>;
      final PortalReply reply = PortalReply.fromMap(map);

      if (reply.allowed && reply.hasLink) {
        await _stash.writeSavedLink(reply.link!);
        if (reply.ttl != null) await _stash.writeLinkTtl(reply.ttl!);
      }
      return reply;
    } catch (e) {
      return PortalReply.failure(e.toString());
    }
  }

  Future<String?> savedLink() => _stash.readSavedLink();
}
